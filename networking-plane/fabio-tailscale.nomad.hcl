variable "fabio_version" {
  type        = string
  default     = "1.6.11"
  description = "Version of Fabio to use"
}
job "fabio" {
  datacenters = ["dc1"]
  type        = "system"
  meta {
    auto-backup      = true
    backup-schedule  = "@daily"
    backup-target-db = "postgres"
  }
  group "fabio" {
    network {
      mode = "bridge"
      port "lb" {
        static       = 9999
        host_network = "tailscale"
      }

      port "ui" {
        static       = 9998
        host_network = "tailscale"
      }
    }
    restart {
      attempts = 1
      interval = "2m"
      delay    = "15s"
      mode     = "delay"
    }

    task "fabio" {
      artifact {
        source      = "https://github.com/fabiolb/fabio/releases/download/v${var.fabio_version}/fabio-${var.fabio_version}-linux_${attr.cpu.arch}"
        destination = "local/fabio"
        mode        = "file"
      }

      driver = "exec"

      config {
        command = "local/fabio"
      }

      resources {
        cpu    = 100
        memory = 64
      }
    }
  }
}
