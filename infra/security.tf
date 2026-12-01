# Les groupes de sécurité de MISSION3.md : chaque étage n'accepte que le groupe de l'étage précédent.
# La source d'une règle est un autre groupe, pas une plage d'adresses : un serveur ajouté
# avec une nouvelle IP passe sans changer les règles.
# AWS interdit les noms de groupe commençant par « sg- » : sg-alb, sg-app et sg-db sont leurs étiquettes Name.

resource "aws_security_group" "alb" {
  name        = "logisud-alb"
  description = "sg-alb - repartiteur de charge, HTTP depuis internet"
  vpc_id      = aws_vpc.main.id

  tags = {
    Name = "sg-alb"
  }
}

resource "aws_security_group" "app" {
  name        = "logisud-app"
  description = "sg-app - serveurs de l application, HTTP depuis sg-alb"
  vpc_id      = aws_vpc.main.id

  tags = {
    Name = "sg-app"
  }
}

resource "aws_security_group" "db" {
  name        = "logisud-db"
  description = "sg-db - base PostgreSQL, 5432 depuis sg-app"
  vpc_id      = aws_vpc.main.id

  tags = {
    Name = "sg-db"
  }
}

# sg-alb : le web depuis internet, et seulement vers les serveurs de l'application.
resource "aws_vpc_security_group_ingress_rule" "alb_http" {
  security_group_id = aws_security_group.alb.id
  description       = "HTTP depuis internet"
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_egress_rule" "alb_to_app" {
  security_group_id            = aws_security_group.alb.id
  description                  = "Vers les serveurs de l application"
  ip_protocol                  = "tcp"
  from_port                    = local.app_port
  to_port                      = local.app_port
  referenced_security_group_id = aws_security_group.app.id
}

# sg-app : le port de l'application depuis sg-alb uniquement. Aucun port d'administration.
resource "aws_vpc_security_group_ingress_rule" "app_from_alb" {
  security_group_id            = aws_security_group.app.id
  description                  = "Application depuis sg-alb"
  ip_protocol                  = "tcp"
  from_port                    = local.app_port
  to_port                      = local.app_port
  referenced_security_group_id = aws_security_group.alb.id
}

# Sortie par la NAT : paquets, dépôt, images Docker, Session Manager, et la base (mission 6).
resource "aws_vpc_security_group_egress_rule" "app_all" {
  security_group_id = aws_security_group.app.id
  description       = "Sorties du serveur, par la NAT"
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}

# sg-db : PostgreSQL depuis sg-app uniquement. Aucune sortie.
resource "aws_vpc_security_group_ingress_rule" "db_from_app" {
  security_group_id            = aws_security_group.db.id
  description                  = "PostgreSQL depuis sg-app"
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
  referenced_security_group_id = aws_security_group.app.id
}

# Entre les deux bases de l'étage Data (principale en Data a, réplica en Data b).
resource "aws_vpc_security_group_ingress_rule" "db_from_db" {
  security_group_id            = aws_security_group.db.id
  description                  = "PostgreSQL entre Data a et Data b"
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
  referenced_security_group_id = aws_security_group.db.id
}
