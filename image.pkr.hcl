# Plugin that lets Packer build with QEMU
packer {
  required_plugins {
    qemu = {
      source  = "github.com/hashicorp/qemu"
      version = "~> 1.1"
    }
  }
}

# The Git commit this image is built from, passed in by the justfile
variable "commit" {
  type = string
}

# Temporary VM that is span up to build in
#   which is then saved as a new image
source "qemu" "ubuntu" {
  # Start from Ubuntu's image, and check its hash
  disk_image   = true
  iso_url      = "build/ubuntu-24.04-server-cloudimg-amd64.img"
  iso_checksum = "file:build/SHA256SUMS"

  # The VM
  accelerator       = "kvm"
  cpus              = 2
  memory            = 2048
  disk_size         = "10G"
  headless          = true
  efi_boot          = true
  efi_firmware_code = "/usr/share/OVMF/OVMF_CODE_4M.fd"
  efi_firmware_vars = "/usr/share/OVMF/OVMF_VARS_4M.fd"

  # First-boot settings: the same idea as seed.img
  cd_label = "cidata"
  cd_content = {
    "meta-data" = "instance-id: packer-build\n"
    "user-data" = <<-EOT
      #cloud-config
      users:
        - name: packer
          shell: /bin/bash
          sudo: ALL=(ALL) NOPASSWD:ALL
          ssh_authorized_keys:
            - ${file(pathexpand("~/.ssh/vm_key.pub"))}
    EOT
  }

  # How Packer logs in, and how it shuts the VM down
  ssh_username         = "packer"
  ssh_private_key_file = pathexpand("~/.ssh/vm_key")
  shutdown_command     = "sudo sh -c 'rm -f /etc/sudoers.d/90-cloud-init-users; userdel -rf packer; poweroff'"

  # Where the finished image goes
  output_directory = "build/image"
  vm_name          = "cerebrium.qcow2"
  format           = "qcow2"
}

# What to change inside the VM
build {
  sources = ["source.qemu.ubuntu"]

  provisioner "shell" {
    inline = [
      # Don't change anything until first boot has finished
      "cloud-init status --wait",
      # Turn off automatic updates
      "echo 'APT::Periodic::Update-Package-Lists \"0\";' | sudo tee /etc/apt/apt.conf.d/20auto-upgrades",
      "echo 'APT::Periodic::Unattended-Upgrade \"0\";' | sudo tee -a /etc/apt/apt.conf.d/20auto-upgrades",
    ]
  }
  # Keep the build VM's identity, so a test can check that it's gone
  provisioner "file" {
    direction   = "download"
    source      = "/etc/machine-id"
    destination = "build/image/build-machine-id"
  }
  provisioner "file" {
    direction   = "download"
    source      = "/etc/ssh/ssh_host_ed25519_key.pub"
    destination = "build/image/build-host-key.pub"
  }

  # Record what went into the image: the commit and every package's version
  provisioner "shell" {
    inline = [
      "echo '${var.commit}' | sudo tee /etc/image-commit",
      "dpkg-query --show | sudo tee /etc/image-packages > /dev/null",
    ]
  }
  provisioner "file" {
    direction   = "download"
    sources     = ["/etc/image-commit", "/etc/image-packages"]
    destination = "build/image/"
  }

  # Remove what must be different on every machine
  provisioner "shell" {
    inline = [
      # Forget this first boot, so cloud-init runs again on the next machine
      "sudo cloud-init clean --logs --machine-id",
      "sudo rm -f /etc/ssh/ssh_host_*",
    ]
  }
}
