#!/bin/bash
# Exécuté une seule fois, en root, au premier démarrage du serveur (user data EC2).
# Installe Docker, récupère le dépôt et lance l'application avec l'image publiée sur ghcr.io.
# Journal sur le serveur : /var/log/cloud-init-output.log

set -euxo pipefail

export DEBIAN_FRONTEND=noninteractive

# security.ubuntu.com répond très lentement depuis le Learner Lab : on prend aussi les mises à jour
# de sécurité sur le miroir Ubuntu d'AWS, déjà utilisé pour le reste des paquets.
sources=/etc/apt/sources.list.d/ubuntu.sources
mirror=$(grep -m1 -oE 'http://[a-z0-9.-]+\.ec2\.archive\.ubuntu\.com/ubuntu' "$sources" || true)
if [ -n "$mirror" ]; then
  sed -i "s#http://security.ubuntu.com/ubuntu#$mirror#" "$sources"
fi

# Docker, son plugin Compose et Git, depuis les paquets Ubuntu.
apt-get update
apt-get install -y docker.io docker-compose-v2 git
systemctl enable --now docker

# Le dépôt apporte compose.yaml, le dump de la base et les photos d'origine.
git clone --depth 1 https://github.com/Kaynoooo/infal200-larziz.git /opt/logisud
cd /opt/logisud

# L'application répond sur le port 80 du serveur, le port web standard.
echo "APP_PORT=80" > .env

# Même démarrage qu'en local, mais avec l'image publiée, sans rien construire.
docker compose pull
docker compose up -d --no-build
