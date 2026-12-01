# Mission 3 : le réseau de docs/MISSION3.md.
# Trois étages de sous-réseaux (public, app, data) doublés dans deux zones de disponibilité.
# Chaque étage ne parle qu'à celui du dessous, et l'étage Data n'a aucune route vers internet.

locals {
  zones = {
    a = "${var.region}a"
    b = "${var.region}b"
  }

  # Plages de MISSION3.md. Le 3e octet donne l'étage : 0 public, 1 app, 2 data, 3 réserve (non créée).
  subnets = {
    public-a = { tier = "public", zone = "a", cidr = "10.20.0.0/27" }
    public-b = { tier = "public", zone = "b", cidr = "10.20.0.32/27" }
    app-a    = { tier = "app", zone = "a", cidr = "10.20.1.0/26" }
    app-b    = { tier = "app", zone = "b", cidr = "10.20.1.64/26" }
    data-a   = { tier = "data", zone = "a", cidr = "10.20.2.0/28" }
    data-b   = { tier = "data", zone = "b", cidr = "10.20.2.16/28" }
  }

  # 10.20.1.0/25 couvre exactement les deux sous-réseaux App : seuls autorisés à joindre la base.
  app_tier_cidr = "10.20.1.0/25"

  # 10.20.2.0/27 couvre exactement les deux sous-réseaux Data (base principale et réplica).
  data_tier_cidr = "10.20.2.0/27"

  # Une NAT dans la zone a, ou une par zone (question ouverte de MISSION3.md, variable nat_per_zone).
  nat_zones = var.nat_per_zone ? ["a", "b"] : ["a"]
}

# Le réseau privé de Logisud chez AWS : 1 024 adresses.
resource "aws_vpc" "main" {
  cidr_block           = "10.20.0.0/22"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "logisud"
  }
}

# Le routeur de bordure : la seule porte entre le VPC et internet.
resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "logisud"
  }
}

resource "aws_subnet" "this" {
  for_each = local.subnets

  vpc_id            = aws_vpc.main.id
  cidr_block        = each.value.cidr
  availability_zone = local.zones[each.value.zone]

  tags = {
    Name = "logisud-${each.key}"
    Tier = each.value.tier
  }
}

# NAT : les serveurs de l'étage App sortent sur internet (paquets, dépôt, images Docker,
# Session Manager) sans pouvoir être joints depuis internet.
resource "aws_eip" "nat" {
  for_each = toset(local.nat_zones)

  domain = "vpc"

  tags = {
    Name = "logisud-nat-${each.key}"
  }
}

resource "aws_nat_gateway" "this" {
  for_each = toset(local.nat_zones)

  allocation_id = aws_eip.nat[each.key].id
  subnet_id     = aws_subnet.this["public-${each.key}"].id

  tags = {
    Name = "logisud-nat-${each.key}"
  }

  depends_on = [aws_internet_gateway.main]
}

# Tables de routage, l'équivalent du routeur inter-VLAN.

# Public : internet dans les deux sens, par l'internet gateway.
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = {
    Name = "logisud-public"
  }
}

# App : internet en sortie seulement, par la NAT de sa zone (ou celle de la zone a).
resource "aws_route_table" "app" {
  for_each = local.zones

  vpc_id = aws_vpc.main.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.this[var.nat_per_zone ? each.key : "a"].id
  }

  tags = {
    Name = "logisud-app-${each.key}"
  }
}

# Data : aucune route vers internet, seulement la route locale du VPC.
resource "aws_route_table" "data" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "logisud-data"
  }
}

resource "aws_route_table_association" "this" {
  for_each = local.subnets

  subnet_id = aws_subnet.this[each.key].id
  route_table_id = (
    each.value.tier == "public" ? aws_route_table.public.id :
    each.value.tier == "app" ? aws_route_table.app[each.value.zone].id :
    aws_route_table.data.id
  )
}

# Défense en profondeur sur l'étage Data (ACL stateless, comme sur une interface de routeur) :
# n'entre que PostgreSQL depuis l'étage App, ne sort que la réponse vers l'étage App,
# et les deux sous-réseaux Data se parlent entre eux (réplication). Tout le reste est refusé.
resource "aws_network_acl" "data" {
  vpc_id     = aws_vpc.main.id
  subnet_ids = [aws_subnet.this["data-a"].id, aws_subnet.this["data-b"].id]

  ingress {
    rule_no    = 100
    action     = "allow"
    protocol   = "tcp"
    cidr_block = local.app_tier_cidr
    from_port  = 5432
    to_port    = 5432
  }

  ingress {
    rule_no    = 110
    action     = "allow"
    protocol   = "-1"
    cidr_block = local.data_tier_cidr
    from_port  = 0
    to_port    = 0
  }

  egress {
    rule_no    = 100
    action     = "allow"
    protocol   = "tcp"
    cidr_block = local.app_tier_cidr
    from_port  = 1024
    to_port    = 65535
  }

  egress {
    rule_no    = 110
    action     = "allow"
    protocol   = "-1"
    cidr_block = local.data_tier_cidr
    from_port  = 0
    to_port    = 0
  }

  tags = {
    Name = "logisud-data"
  }
}
