job "cloudflare-tunnel" {
  datacenters = ["dc1"]
  type        = "service"
  constraint {
    attribute = "${attr.kernel.name}"
    value     = "linux"
  }

  constraint {
    attribute = "${attr.cpu.arch}"
    value     = "arm64"
  }
  # Pin to host ticklish for now
  constraint {
    attribute = "${attr.unique.hostname}"
    value     = "ticklish"
  }

  group "tunnel" {
    count = 1
    update {
      canary           = 1
      max_parallel     = 2
      health_check     = "checks"
      min_healthy_time = "30s"
      healthy_deadline = "5m"
      auto_revert      = true
      auto_promote     = true
    }

    restart {
      attempts = 3
      delay    = "30s"
      interval = "5m"
      mode     = "fail"
    }

    network {
      mode = "bridge"
      port "metrics" {
        to = 2000
      }
      dns {
        servers  = ["172.17.0.1"]
        searches = ["node.consul", "service.consul"]
      }
    }

    service {
      name = "cloudflared-tunnel-nomad"
      port = "metrics"
      tags = [
        "cloudflare",
        "tunnel",
        "nomad-api"
      ]

      check {
        name     = "nomad-tunnel-health"
        type     = "http"
        path     = "/ready"
        port     = "metrics"
        interval = "30s"
        timeout  = "5s"
      }
      check_restart {
        limit = 3
        grace = "30s"
      }
    }

    task "cloudflared" {
      vault {}
      driver = "docker"

      template {
        data        = <<-EOT
{{- with secret "hashiatho.me-v2/cloudflare" -}}
TUNNEL_TOKEN={{ .Data.data.cloudflare_access_nomad_token }}
{{ end }}
        EOT
        destination = "secrets/tunnel.env"
        env         = true
      }
      config {
        image = "cloudflare/cloudflared:latest"
        args = [
          "tunnel",
          "--no-autoupdate",
          "--metrics",
          "0.0.0.0:2000",
          "run",
          "--token",
          "${TUNNEL_TOKEN}"
        ]
      }
    }
  }

}
