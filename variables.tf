variable "nameserver" {
  type = string
}
variable "ssh_public_keys" {
  type = string
}
variable "nodes" {
  type    = list(string)
  default = []
}
variable "ostemplate" {
  type = string
}
variable "memory" {
  type = number
}
variable "swap" {
  type = number
}
variable "rootfs" {
  type = string
}
variable "rootfs_size" {
  type = string
}
variable "network_name" {
  type = string
}
variable "network_bridge" {
  type = string
}
variable "network_ip" {
  type = string
}
variable "target_node" {
  type = string
}
variable "target_node_ip" {
  type = string
}
variable "pm_api_url" {
  description = "Proxmox API URL"
  type        = string
}

variable "pm_api_token_secret" {
  description = "Proxmox API Token Secret"
  type        = string
}

variable "pm_api_token_id" {
  description = "Proxmox API Token ID"
  type        = string
  default     = "terraform-prov@pve!terraform"
}

variable "k8s_version" {
  description = "Kubernetes version"
  type        = string
  default     = "v1.33"
}
variable "private_key_path" {
  description = "Path to the private SSH key"
  type        = string
  default     = "~/.ssh/id_rsa"
}
variable "bastion_host" {
  description = "Bastion host IP or hostname"
  type        = string
}
variable "bastion_user" {
  description = "Bastion host username"
  type        = string
}