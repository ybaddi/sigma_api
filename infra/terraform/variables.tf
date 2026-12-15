variable "region" {
  description = "Région AWS"
  type        = string
  default     = "us-east-2"
}

variable "project" {
  description = "Préfixe du nom des ressources"
  type        = string
  default     = "sigma"
}

variable "vms_per_network" {
  description = "Nombre de VMs par réseau"
  type        = number
  default     = 5
}

variable "instance_type" {
  description = "Type d'instance, obligatoirement ARM (Graviton) car l'AMI est arm64"
  type        = string
  default     = "t4g.micro" # 1 Go de RAM, comme les VMs Vagrant
}

variable "ssh_public_key_path" {
  description = "Clé publique SSH installée sur les VMs"
  type        = string
  default     = "~/.ssh/id_ed25519.pub"
}

variable "ssh_allowed_cidr" {
  description = "Adresse autorisée à se connecter en SSH, par exemple 203.0.113.10/32"
  type        = string

  validation {
    condition     = can(cidrhost(var.ssh_allowed_cidr, 0)) && var.ssh_allowed_cidr != "0.0.0.0/0"
    error_message = "Donne un CIDR valide (ton IP suivie de /32), pas 0.0.0.0/0."
  }
}
