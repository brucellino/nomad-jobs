// Indico image for platform deployment
packer {
  required_plugins {
    docker = {
      source = "github.com/hashicorp/docker"
      version = "~> 1"
    }
  }
}

local "github_token" {
  expression = vault("hashiatho.me-v2/data/github", "indicotoken")
  sensitive = true
}
source "docker" "indico-base-amd64" {
  image = "ubuntu:24.04" // https://docs.getindico.io/en/stable/installation/production/deb/#debian-ubuntu
  commit = true
  # platform = "linux/amd64" #linux/arm64
  changes = [
    "ENTRYPOINT /bin/bash",
    "USER indico",
    "WORKDIR /opt/indico"
  ]
}
# source "docker" "indico-base-arm64" {
#   image = "ubuntu:24.04"
#   commit = true
#   platform = "linux/arm64"
#   changes = [
#     "LABEL org.opencontainers.image.source https://github.com/hashi-at-home/nomad-jobs",
#     "ENTRYPOINT [\"/bin/bash\"]",
#     "USER indico",
#     "WORKDIR /opt/indico"
#   ]
# }

build {
  sources = ["source.docker.indico-base-amd64"]

  # Add mise
  provisioner "shell" {
    inline = [
      "apt update -qq",
      "apt install -yy -qq extrepo",
      "extrepo enable mise",
      "apt update -qq",
      "apt install -y mise",
    ]
  }

  # Provide the Mise configuration file
  provisioner "file" {
    source = "mise.bootstrap.toml"
    destination = "/root/mise.bootstrap.toml"
  }
  provisioner "file" {
    source = "mise.indico.toml"
    destination = "/root/mise.indico.toml"
  }
  # And the application dependencies
  provisioner "file" {
    source = "requirements.txt"
    destination = "/root/requirements.txt"
  }

  # Bootstrap the machine
  provisioner "shell" {
    inline_shebang = "/bin/bash -e"
    inline = [
      "cd /root",
      "env",
      "ls -lht",
      "whoami",
      "mise trust mise.bootstrap.toml",
      "mise bootstrap plan",
      "mise bootstrap",
      "mise bootstrap plan",
      "ls -lht /opt/indico"
    ]
    env = {
      MISE_ENV = "bootstrap"
    }
  }

  # Configure the application -- as user indico this time.
  # We need to provide a custom execute_command so that the script runs as
  # indico user previously provisioned, and does not b0rk the perms
  provisioner "shell" {
    execute_command = "sudo -u indico -i -H -S /bin/bash -eux '{{.Path}}'"
    inline_shebang = "/bin/bash -e"
    inline = [
      "cd /opt/indico",
      "env",
      "ls -lht",
      "whoami",
      "mise trust",
      "mise completion bash --install",
      "eval \"$(mise activate bash)\"",
      "mise install",
      "uv venv",
      "mise tasks run install"
    ]
  }
  provisioner "shell" {
    execute_command = "sudo -u indico -i -H -S /bin/bash -eux '{{.Path}}'"
    inline_shebang = "/bin/bash -e"
    inline = [
      "eval \"$(mise activate bash)\"",
      "mise doctor",
      "source .venv/bin/activate",
      "python --version",
      "indico --version"
    ]
  }

  post-processors {
    post-processor "docker-tag" {
      repository = "ghcr.io/hashi-at-home/indico"
      tags = ["latest-amd64"]
    }
    post-processor "docker-push" {
      login = true
      login_server = "ghcr.io"
      login_username = "brucellino"
      login_password = local.github_token
    }
  }
}
