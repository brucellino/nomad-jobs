variable "root_username" {
  description = "Username which will be assigned root user privileges"
  type        = string
}

variable "root_password" {
  description = "Password for the root user"
  type        = string
}

variable "minio_storage_size" {
  description = "Size of the minio storage"
  type        = number
  default     = 10737418204
}

job "minio" {
  // vault {
  //   policies = ["default"]
  // }
  meta {
    auto-backup      = true
    backup-schedule  = "@daily"
    backup-target-db = "postgres"
  }
  datacenters = ["dc1"]
  type        = "service"

  constraint {
    distinct_hosts = true
  }

  constraint {
    attribute = "${attr.cpu.arch}"
    value     = "arm64"
  }

  constraint {
    attribute = "${meta.minio_server}"
    operator  = "="
    value     = "true"
  }
  constraint {
    operator = "distinct_hosts"
    value    = "true"
  }


  group "server-1" {
    update {
      max_parallel      = 0
      health_check      = "checks"
      canary            = 0
      min_healthy_time  = "10s"
      healthy_deadline  = "5m"
      progress_deadline = "10m"
    }
    reschedule {
      attempts       = 1
      interval       = "10m"
      unlimited      = false
      delay          = "5s"
      delay_function = "constant"
    }

    migrate {
      max_parallel     = 1
      health_check     = "checks"
      min_healthy_time = "10s"
      healthy_deadline = "10s"
    }

    volume "buckets" {
      type      = "host"
      source    = "scratch"
      read_only = false
    }

    network {
      port "api" {
        static = 9000
      }

      port "console" {
        static = 9001
      }

      port "broker" {}
    }

    task "minio" {
      driver = "raw_exec"
      artifact {
        source      = "https://dl.min.io/server/minio/release/linux-${attr.cpu.arch}/minio"
        destination = "${NOMAD_ALLOC_DIR}/minio"
        mode        = "file"
        options {
          checksum = "sha256:5a809b0c6c7c9bb83df0ef412eb438a18af79bd8f7c70de449837f7c836cc49f"
        }
      }

      config {
        command = "${NOMAD_ALLOC_DIR}/minio"
        args = [
          "server",
          "/minio{1...2}",
          "--address=${NOMAD_ADDR_api}",
          "--console-address=${NOMAD_ADDR_console}"
        ]
      }

      env {
        MINIO_ROOT_USER     = var.root_username
        MINIO_ROOT_PASSWORD = var.root_password
        MINIO_SERVER_URL    = "http://${NOMAD_ADDR_api}"
        // MINIO_VOLUMES="http://minio{1...2}.service.consul/minio{1...2}"
        MINIO_NOTIFY_REDIS_ENABLE_PRIMARY          = "on"
        MINIO_NOTIFY_REDIS_REDIS_ADDRESS_PRIMARY   = "http://redis-cache.service.consul:6379"
        MINIO_NOTIFY_REDIS_KEY_PRIMARY             = "bucketevents"
        MINIO_NOTIFY_REDIS_FORMAT_PRIMARY          = "namespace"
        MINIO_NOTIFY_REDIS_ENABLE_SECONDARY        = "on"
        MINIO_NOTIFY_REDIS_REDIS_ADDRESS_SECONDARY = "https://redis-cache.service.consul:6379"
        MINIO_NOTIFY_REDIS_KEY_SECONDARY           = "bucketevents"
        MINIO_NOTIFY_REDIS_FORMAT_SECONDARY        = "namespace"
      }

      resources {
        cpu    = 1200
        memory = 512
      }

      // constraint {
      //   attribute = "${attr.unique.storage.bytesfree}"
      //   operator = ">="
      //   value = "${var.minio_storage_size}"
      // }

      service {
        tags = ["minio", "s3", "api", "urlprefix-/buckets"]
        port = "api"
        name = "minio1"
        check {
          name     = "mino-healthy"
          type     = "http"
          port     = "api"
          method   = "GET"
          interval = "60s"
          timeout  = "5s"
          path     = "/minio/health/live"

          check_restart {
            limit = 2
            grace = "10s"
          }
        }
      }

      service {
        tags = ["minio", "s3", "console", "urlprefix-/minio1-console redirect=9001,http://minio-console.service.consul"]
        port = "console"
        name = "minio1-console"
        check {
          name     = "console-ready"
          type     = "tcp"
          port     = "console"
          interval = "60s"
          timeout  = "5s"
        }
      }
    }
  } // group server 1
}
