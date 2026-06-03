terraform {
  required_providers {
    libvirt = {
      source  = "dmacvicar/libvirt"
      version = "~> 0.7"
    }
  }
}

provider "libvirt" {
  uri = "qemu:///system"
}

# ── Base image ──────────────────────────────────────────────────────────────

resource "libvirt_volume" "ubuntu_base" {
  name   = "ubuntu-22.04-base.qcow2"
  source = "https://cloud-images.ubuntu.com/jammy/current/jammy-server-cloudimg-amd64.img"
  pool   = "default"
  format = "qcow2"
}

# ── VM disks ─────────────────────────────────────────────────────────────────

resource "libvirt_volume" "worker_disk" {
  name           = "worker.qcow2"
  base_volume_id = libvirt_volume.ubuntu_base.id
  pool           = "default"
  size           = 10737418240 # 10 GiB
}

resource "libvirt_volume" "db_disk" {
  name           = "db.qcow2"
  base_volume_id = libvirt_volume.ubuntu_base.id
  pool           = "default"
  size           = 10737418240
}

# ── Network ──────────────────────────────────────────────────────────────────

resource "libvirt_network" "lab_net" {
  name      = "lab4-net"
  mode      = "nat"
  addresses = ["192.168.100.0/24"]
  dhcp {
    enabled = true
  }
  dns {
    enabled = true
  }
}

# ── Cloud-init: worker ────────────────────────────────────────────────────────

data "template_file" "worker_user_data" {
  template = file("${path.module}/cloud-init/worker-user-data.yaml")
  vars = {
    student_ssh_key = var.student_ssh_key
    ansible_ssh_key = var.ansible_ssh_key
    teacher_ssh_key = var.teacher_ssh_key
  }
}

resource "libvirt_cloudinit_disk" "worker_init" {
  name      = "worker-init.iso"
  pool      = "default"
  user_data = data.template_file.worker_user_data.rendered
}

# ── Cloud-init: db ────────────────────────────────────────────────────────────

data "template_file" "db_user_data" {
  template = file("${path.module}/cloud-init/db-user-data.yaml")
  vars = {
    student_ssh_key = var.student_ssh_key
    ansible_ssh_key = var.ansible_ssh_key
    teacher_ssh_key = var.teacher_ssh_key
  }
}

resource "libvirt_cloudinit_disk" "db_init" {
  name      = "db-init.iso"
  pool      = "default"
  user_data = data.template_file.db_user_data.rendered
}

# ── VMs ──────────────────────────────────────────────────────────────────────

resource "libvirt_domain" "worker" {
  name   = "lab4-worker"
  memory = 1024
  vcpu   = 1

  cloudinit = libvirt_cloudinit_disk.worker_init.id

  disk {
    volume_id = libvirt_volume.worker_disk.id
  }

  network_interface {
    network_id     = libvirt_network.lab_net.id
    wait_for_lease = true
    hostname       = "worker"
  }

  console {
    type        = "pty"
    target_port = "0"
    target_type = "serial"
  }
}

resource "libvirt_domain" "db" {
  name   = "lab4-db"
  memory = 1024
  vcpu   = 1

  cloudinit = libvirt_cloudinit_disk.db_init.id

  disk {
    volume_id = libvirt_volume.db_disk.id
  }

  network_interface {
    network_id     = libvirt_network.lab_net.id
    wait_for_lease = true
    hostname       = "db"
  }

  console {
    type        = "pty"
    target_port = "0"
    target_type = "serial"
  }
}
