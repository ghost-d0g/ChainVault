#vulnerable database vm
packer {
  required_plugins {
    qemu = {
      version = ">=1.1.0"
      source  = "github.com/hashicorp/qemu"
    }
  }
}
variable "base_image" {
  type    = string
  default = "../output-debian-base/debian13-base.qcow2"
}

variable "output_directory" {
  type    = string
  default = "output-db"
}

variable "cpus" {
  type    = number
  default = 2
}

variable "memory" {
  type    = number
  default = 2048
}

variable "accelerator" {
  type    = string
  default = "kvm"
}

variable "ssh_username" {
  type    = string
  default = "packer"
}

variable "ssh_password" {
  type    = string
  default = "packer"
}

source "qemu" "db" {
  qemuargs         =[["-cpu", "host"]]
  disk_image       = true
  iso_url          = var.base_image
  iso_checksum     = "none"
  skip_resize_disk      = true
  use_backing_file = false


  accelerator    = var.accelerator
  cpus           = var.cpus
  memory         = var.memory
  disk_interface = "virtio"
  net_device     = "virtio-net"
  format         = "qcow2"
  headless       = false

  output_directory = var.output_directory
  vm_name          = "debian13-db.qcow2"

  communicator     = "ssh"
  ssh_username     = var.ssh_username
  ssh_password     = var.ssh_password
  ssh_timeout      = "10m"
  shutdown_command = "echo '${var.ssh_password}' | sudo -S shutdown -P now"
}

build {
  sources = ["source.qemu.db"]

  provisioner "file" {
    source      = "../../provision"
    destination = "/tmp"
  }

  provisioner "shell" {
    execute_command = "echo '${var.ssh_password}' | sudo -S -E bash '{{ .Path}}'"
    inline = [
      "set -e",  
      "bash /tmp/provision/install_databases.sh",
      "bash /tmp/provision/install_mongodb.sh",
      "bash /tmp/provision/seed_data.sh",
      "bash /tmp/provision/weaken_databases.sh",
      "bash /tmp/provision/provision-backup.sh",
      "bash /tmp/provision/build_disk_image.sh /srv/backups/retired/old-backup-disk.img",
      "bash /tmp/provision/install_seaweedfs.sh",
      "bash /tmp/provision/weaken_seaweedfs.sh",
      "dpkg-query -W > /tmp/packages.txt",
      "rm -rf /tmp/provision",
    ]
  }

  provisioner "file" {
    source      = "/tmp/packages.txt"
    destination = "${var.output_directory}/packages.txt"
    direction   = "download"
  }
}

