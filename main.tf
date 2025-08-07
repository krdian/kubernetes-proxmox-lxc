
resource "random_password" "password" {
  length           = 16
  special          = true
  override_special = "!#$%-_=+:?"
}

locals {
  nodes = var.nodes
}

resource "proxmox_lxc" "kube01" {
  target_node  = var.target_node
  hostname     = "kube01"
  ostemplate   = var.ostemplate
  password     = random_password.password.result
  unprivileged = false
  onboot       = true
  start        = true
  template     = false

  memory = var.memory
  swap   = var.swap

  rootfs {
    storage = var.rootfs
    size    = var.rootfs_size
  }



  network {
    name   = var.network_name
    bridge = var.network_bridge
    ip     = var.network_ip
  }

  nameserver = var.nameserver
  provisioner "file" {
    source      = "./scripts/provision.sh"
    destination = "/tmp/provision.sh"
  }
  provisioner "remote-exec" {
    inline = [
      "echo lxc.apparmor.profile: unconfined >> /etc/pve/lxc/${self.vmid}.conf",
      "echo lxc.cap.drop: >> /etc/pve/lxc/${self.vmid}.conf",
      "echo lxc.cgroup.devices.allow: a >> /etc/pve/lxc/${self.vmid}.conf",
      "echo lxc.mount.auto: proc:rw sys:rw >> /etc/pve/lxc/${self.vmid}.conf",
      "echo lxc.mount.entry: /proc/sys/net/netfilter/nf_conntrack_max /proc/sys/net/netfilter/nf_conntrack_max none bind,create=file 0 0 >> /etc/pve/lxc/${self.vmid}.conf",
      "pct start ${self.vmid}",
      "pct push ${self.vmid} /boot/config-$(uname -r) /boot/config-$(uname -r)",
      "pct exec ${self.vmid} -- bash -c 'echo ${file("scripts/provision.sh")}'",
      "pct shutdown ${self.vmid}",
    ]
  }

  connection {
    host = var.target_node_ip
    #type = "ssh"
    user         = "root"
    private_key  = file("/Users/krdian/.ssh/id_rsa")
    timeout      = "30m"
    agent        = false
    bastion_host = "10.8.0.7"
    bastion_user = "krdian"
  }

  ssh_public_keys = var.ssh_public_keys

  #hookscript = "local:snippets/hookscript.sh"

  lifecycle {
    ignore_changes = [
      target_node
    ]
  }
}

resource "proxmox_lxc" "kube" {
  for_each    = toset(local.nodes)
  target_node = var.target_node
  hostname    = "kube${each.key}"
  clone       = proxmox_lxc.kube01.hostname
  full        = true
  onboot      = true
  start       = true

  rootfs {
    storage = var.rootfs
    size    = var.rootfs_size
  }

  memory = var.memory
  swap   = var.swap

  nameserver = var.nameserver

  depends_on = [proxmox_lxc.kube01]

  lifecycle {
    ignore_changes = [
      target_node
    ]
  }
}

locals {
  instances = [for instance in proxmox_lxc.kube : instance.vmid]
}

resource "null_resource" "kubeadm_init" {
  connection {
    host         = var.target_node_ip
    user         = "root"
    private_key  = file("/Users/krdian/.ssh/id_rsa") # @TODO: Path to your private key
    timeout      = "30m"
    agent        = false
    bastion_host = "10.8.0.7"
    bastion_user = "krdian"
  }

  provisioner "file" {
    source      = "./scripts/containerd-fix.sh"
    destination = "/tmp/containerd-fix.sh"
  }

  provisioner "remote-exec" {
    inline = [
      "pct start ${proxmox_lxc.kube01.vmid}",
      "for i in ${join(" ", local.instances)}; do pct start $i; done",
      "pct exec ${proxmox_lxc.kube01.vmid} -- bash -c 'kubeadm init --pod-network-cidr=10.96.0.0/16 --upload-certs' | tee /tmp/kubeadm-init.out",
      "grep -A1 'kubeadm join' /tmp/kubeadm-init.out > /tmp/kubeadm-join-command",
      "pct exec ${proxmox_lxc.kube01.vmid} -- bash -c 'mkdir -p $HOME/.kube'",
      "pct exec ${proxmox_lxc.kube01.vmid} -- bash -c 'sudo cp -rf /etc/kubernetes/admin.conf $HOME/.kube/config'",
      "pct exec ${proxmox_lxc.kube01.vmid} -- bash -c 'sudo chown $(id -u):$(id -g) $HOME/.kube/config'",
      "for i in ${join(" ", local.instances)}; do cat /tmp/kubeadm-join-command | pct exec $i -- bash; done",
      "pct exec ${proxmox_lxc.kube01.vmid} -- bash -c 'kubectl apply -f https://docs.projectcalico.org/manifests/calico.yaml'",
      "for i in ${join(" ", local.instances)}; do pct exec $i -- bash -c 'echo ${file("scripts/containerd-fix.sh")}'; done",
    ]
  }

  depends_on = [
    proxmox_lxc.kube01,
    proxmox_lxc.kube,
    local.instances
  ]
}

