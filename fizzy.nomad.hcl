job "fizzy" {
  constraint {
    attribute = "${attr.cpu.arch}"
    value     = "amd64"
  }
  group "server" {
    network {
      port "http" {
        to = "80"
      }
    }
    task "fizzy" {
      resources {
        cpu    = 1000
        memory = 2048
      }
      driver = "docker"
      config {
        image = "ghcr.io/basecamp/fizzy:main"
        ports = ["http"]
      }
      env {
        DISABLE_SSL     = true
        SECRET_KEY_BASE = "abcdefg"
      }
    }
  }
}
