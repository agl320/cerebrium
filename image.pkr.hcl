# Plugin that lets Packer build with QEMU
packer {
  required_plugins {
    qemu = {
      source  = "github.com/hashicorp/qemu"
      version = "~> 1.1"
    }
  }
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
        - name: lab
          shell: /bin/bash
          sudo: ALL=(ALL) NOPASSWD:ALL
          ssh_authorized_keys:
            - ${file(pathexpand("~/.ssh/vm_key.pub"))}
    EOT
  }

  # How Packer logs in, and how it shuts the VM down
  ssh_username         = "lab"
  ssh_private_key_file = pathexpand("~/.ssh/vm_key")
  shutdown_command     = "sudo poweroff"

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
}
