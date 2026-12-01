#!/bin/bash
# Exécuté une seule fois, en root, au premier démarrage du serveur (user data EC2).
# Installe Docker, récupère le dépôt et lance l'application avec l'image publiée sur ghcr.io.
# Journal sur le serveur : /var/log/cloud-init-output.log

set -euxo pipefail

export DEBIAN_FRONTEND=noninteractive
# cloud-init ne définit pas toujours HOME, dont git et docker ont besoin.
export HOME=/root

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
# Le test permet de relancer le script à la main sans erreur.
if [ ! -d /opt/logisud/.git ]; then
  git clone --depth 1 https://github.com/Kaynoooo/infal200-larziz.git /opt/logisud
fi
cd /opt/logisud

# Réglages du serveur, écrits une seule fois :
# - l'application répond sur le port 80 du serveur, le port web standard ;
# - la base reçoit un mot de passe aléatoire, généré sur le serveur, au lieu de « logisud »,
#   la valeur par défaut écrite dans compose.yaml : le mot de passe de la base déployée
#   n'est ainsi jamais dans le dépôt.
# set +x : le mot de passe ne s'affiche pas dans le journal cloud-init.
# Si .env existe déjà, on le garde : la base a été créée avec ce mot de passe.
if [ ! -f .env ]; then
  set +x
  db_password=$(od -An -N16 -tx1 /dev/urandom | tr -d ' \n')
  (umask 077 && printf 'APP_PORT=80\nPOSTGRES_PASSWORD=%s\n' "$db_password" > .env)
  unset db_password
  set -x
fi

# Même démarrage qu'en local, mais avec l'image publiée, sans rien construire.
# Plusieurs essais : un raté réseau passager vers ghcr.io laissait sinon le serveur sans application.
for attempt in 1 2 3 4 5; do
  docker compose pull && break
  if [ "$attempt" -eq 5 ]; then
    echo "Images introuvables après 5 essais" >&2
    exit 1
  fi
  sleep 15
done
docker compose up -d --no-build
