# Étage Data de MISSION3.md : la base PostgreSQL managée (RDS), partagée par les serveurs App a et App b.
# Base principale dans Data a, réplica en lecture dans Data b : si la zone a tombe, on promeut le réplica
# (le Learner Lab interdit le Multi-AZ). Aucune adresse publique, aucune route vers internet.

# Mot de passe généré par OpenTofu : il n'est jamais dans le dépôt, seulement dans l'état local.
resource "random_password" "db" {
  length  = 32
  special = false
}

resource "aws_db_subnet_group" "data" {
  name        = "logisud-data"
  description = "Sous-reseaux Data a et Data b"
  subnet_ids  = [aws_subnet.this["data-a"].id, aws_subnet.this["data-b"].id]

  tags = {
    Name = "logisud-data"
  }
}

resource "aws_db_instance" "main" {
  identifier     = "logisud-db-a"
  engine         = "postgres"
  engine_version = "16"
  instance_class = var.db_instance_class

  allocated_storage = 20
  storage_type      = "gp3"
  storage_encrypted = true

  db_name  = "logisud"
  username = "logisud"
  password = random_password.db.result

  db_subnet_group_name   = aws_db_subnet_group.data.name
  vpc_security_group_ids = [aws_security_group.db.id]
  availability_zone      = local.zones["a"]
  publicly_accessible    = false
  multi_az               = false

  # Une sauvegarde par jour, nécessaire au réplica.
  backup_retention_period = 1

  # tofu destroy supprime la base sans instantané final ni protection : rien ne reste, rien ne coûte.
  skip_final_snapshot = true
  deletion_protection = false
  apply_immediately   = true

  tags = {
    Name = "logisud-db-a"
  }
}

resource "aws_db_instance" "replica" {
  count = var.db_replica ? 1 : 0

  identifier          = "logisud-db-b"
  replicate_source_db = aws_db_instance.main.identifier
  instance_class      = var.db_instance_class

  # Hérité de la base principale : le déclarer évite qu'OpenTofu veuille recréer le réplica.
  storage_encrypted = true

  vpc_security_group_ids = [aws_security_group.db.id]
  availability_zone      = local.zones["b"]
  publicly_accessible    = false

  skip_final_snapshot = true
  deletion_protection = false
  apply_immediately   = true

  tags = {
    Name = "logisud-db-b"
  }
}
