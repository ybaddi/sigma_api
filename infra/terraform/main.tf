# 10 VMs Ubuntu 24.04 réparties sur 2 réseaux, comme dans ../vagrant :
#   réseau 1 (192.168.56.0/24) : net1-vm1..5 (.11 à .15) -> apache2 + mysql
#   réseau 2 (192.168.57.0/24) : net2-vm1..5 (.11 à .15) -> postgresql

locals {
  scripts_dir = "${path.module}/../vagrant/scripts" # scripts partagés avec Vagrant

  networks = {
    net1 = { cidr = "192.168.56.0/24", az = 0, scripts = ["apache.sh", "mysql.sh"], public_ports = [80] }
    net2 = { cidr = "192.168.57.0/24", az = 1, scripts = ["postgresql.sh"], public_ports = [] }
  }

  vms = merge([
    for net, opts in local.networks : {
      for i in range(1, var.vms_per_network + 1) : "${net}-vm${i}" => {
        network = net
        ip      = cidrhost(opts.cidr, 10 + i)
        scripts = opts.scripts
      }
    }
  ]...)

  public_ports = merge([
    for net, opts in local.networks : {
      for port in opts.public_ports : "${net}-${port}" => { network = net, port = port }
    }
  ]...)
}

# --- Réseau ---

data "aws_availability_zones" "available" {
  state = "available"
}

resource "aws_vpc" "main" {
  cidr_block           = "192.168.56.0/21"
  enable_dns_hostnames = true
  tags                 = { Name = var.project }
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id
  tags   = { Name = var.project }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id
  tags   = { Name = "${var.project}-public" }

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }
}

resource "aws_subnet" "net" {
  for_each = local.networks

  vpc_id                  = aws_vpc.main.id
  cidr_block              = each.value.cidr
  availability_zone       = data.aws_availability_zones.available.names[each.value.az]
  map_public_ip_on_launch = true # accès Internet pour apt, sans NAT Gateway
  tags                    = { Name = "${var.project}-${each.key}" }
}

resource "aws_route_table_association" "net" {
  for_each = aws_subnet.net

  subnet_id      = each.value.id
  route_table_id = aws_route_table.public.id
}

# --- Pare-feu : un groupe par réseau, aucun trafic entre les deux réseaux ---

resource "aws_security_group" "net" {
  for_each = local.networks

  name        = "${var.project}-${each.key}"
  description = "VMs du reseau ${each.key}"
  vpc_id      = aws_vpc.main.id
  tags        = { Name = "${var.project}-${each.key}" }
}

resource "aws_vpc_security_group_ingress_rule" "ssh" {
  for_each = aws_security_group.net

  security_group_id = each.value.id
  description       = "SSH administrateur"
  cidr_ipv4         = var.ssh_allowed_cidr
  ip_protocol       = "tcp"
  from_port         = 22
  to_port           = 22
}

resource "aws_vpc_security_group_ingress_rule" "public" {
  for_each = local.public_ports

  security_group_id = aws_security_group.net[each.value.network].id
  description       = "Port public ${each.value.port}"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = each.value.port
  to_port           = each.value.port
}

resource "aws_vpc_security_group_ingress_rule" "internal" {
  for_each = aws_security_group.net

  security_group_id            = each.value.id
  description                  = "Trafic entre les VMs du meme reseau"
  referenced_security_group_id = each.value.id
  ip_protocol                  = "-1"
}

resource "aws_vpc_security_group_egress_rule" "all" {
  for_each = aws_security_group.net

  security_group_id = each.value.id
  description       = "Sortie Internet"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

# --- VMs ---

# Dernière image Ubuntu 24.04 arm64 publiée par Canonical
data "aws_ssm_parameter" "ubuntu" {
  name = "/aws/service/canonical/ubuntu/server/24.04/stable/current/arm64/hvm/ebs-gp3/ami-id"
}

resource "aws_key_pair" "admin" {
  key_name   = "${var.project}-admin"
  public_key = file(pathexpand(var.ssh_public_key_path))
}

resource "aws_instance" "vm" {
  for_each = local.vms

  ami                    = data.aws_ssm_parameter.ubuntu.insecure_value
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.net[each.value.network].id
  private_ip             = each.value.ip
  vpc_security_group_ids = [aws_security_group.net[each.value.network].id]
  key_name               = aws_key_pair.admin.key_name
  tags                   = { Name = "${var.project}-${each.key}" }

  # Exécuté une seule fois, au premier démarrage
  user_data = join("\n", concat(
    ["#!/usr/bin/env bash", "hostnamectl set-hostname ${each.key}"],
    [for s in each.value.scripts : file("${local.scripts_dir}/${s}")],
  ))

  # Modifier un script recrée les VMs concernées (et efface leurs données)
  user_data_replace_on_change = true

  root_block_device {
    volume_type = "gp3"
    volume_size = 8
    encrypted   = true
  }

  metadata_options {
    http_tokens = "required" # IMDSv2
  }

  lifecycle {
    ignore_changes = [ami] # une nouvelle image Ubuntu ne doit pas recréer les VMs
  }

  # apt a besoin d'Internet dès le premier démarrage
  depends_on = [
    aws_route_table_association.net,
    aws_vpc_security_group_egress_rule.all,
  ]
}
