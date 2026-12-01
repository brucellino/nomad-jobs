job "mesh-gateway-public" {
  datacenters = ["dc1"] # Your public datacenter
  type        = "service"

  constraint {
    attribute = "${attr.unique.hostname}"
    operator  = "=="
    value     = "ticklish"
  }

  group "gateway" {
    count = 1

    network {
      mode = "bridge"

      port "mesh_gateway" {
        to = 9901
      }

      port "admin_gateway" {
        to = 19000
      }
    }

    service {
      name = "mesh-gateway"
      port = "mesh_gateway"

      meta {
        version    = "public"
        datacenter = "public"
      }

      connect {
        gateway {
          mesh {
            # No upstreams needed for mesh gateway
          }
        }
      }

      check {
        name     = "mesh gateway health"
        type     = "tcp"
        port     = "mesh_gateway"
        interval = "10s"
        timeout  = "3s"
      }
    }

    task "envoy" {
      driver = "docker"

      config {
        image        = "envoyproxy/envoy:v1.24-latest"
        network_mode = "host"
      }

      lifecycle {
        hook    = "prestart"
        sidecar = false
      }

      resources {
        cpu    = 200
        memory = 128
      }
    }

    task "connect-proxy" {
      driver = "exec"

      config {
        command = "consul"
        args = [
          "connect", "envoy",
          "-mesh-gateway",
          "-register",
          "-service", "mesh-gateway",
          "-address", "${NOMAD_IP_mesh_gateway}:${NOMAD_PORT_mesh_gateway}",
          "-wan-address", "${NOMAD_IP_mesh_gateway}:${NOMAD_PORT_mesh_gateway}",
          "-bind-address", "0.0.0.0:8443",
          "-admin-bind", "127.0.0.1:19000"
        ]
        ports = ["mesh_gateway, admin_gateway"]
      }

      resources {
        cpu    = 100
        memory = 64
      }
    }
  }
}
