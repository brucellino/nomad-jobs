job "digitalocean" {
  constraint {
    attribute = "${attr.cpu.arch}"
    value     = "amd64"
  }
  datacenters = ["dc1"]
  type        = "system"

  group "csi" {
    task "plugin" {
      driver = "docker"

      config {
        image = "digitalocean/do-csi-plugin:v4.7.1"
        args = [
          "--endpoint=${CSI_ENDPOINT}",
          "--token=",
          "--region=ams3",
          "--url=https://api.digitalocean.com/",
        ]

        // privileged = true
      }

      csi_plugin {
        id        = "digitalocean"
        type      = "monolith"
        mount_dir = "/csi"
      }

      resources {
        cpu    = 500
        memory = 256
      }
    }
  }
}
