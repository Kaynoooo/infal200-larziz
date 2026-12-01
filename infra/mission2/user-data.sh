#!/bin/bash
# Installe Docker et lance Logisud Tracker au démarrage de l'instance.
# Exécuté une seule fois, en root, au premier démarrage (user data EC2).
# Journal sur le serveur : /var/log/cloud-init-output.log
dnf update -y
dnf install -y docker
systemctl enable --now docker

# Récupère l'image publiée par la mission 1.
docker pull ghcr.io/kaynoooo/infal200-larziz:latest

# Lance la base et l'appli (version simplifiée : un seul serveur).
# --restart unless-stopped : les conteneurs repartent seuls quand le Learner Lab
# arrête puis redémarre l'instance (fin de session, End Lab / Start Lab).
docker network create logisud
docker run -d --name db --network logisud --restart unless-stopped \
  -e POSTGRES_USER=logisud -e POSTGRES_PASSWORD=logisud -e POSTGRES_DB=logisud \
  postgres:16
docker run -d --name app --network logisud --restart unless-stopped -p 8000:8000 \
  -e DATABASE_URL=postgresql://logisud:logisud@db:5432/logisud \
  ghcr.io/kaynoooo/infal200-larziz:latest
