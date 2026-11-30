#!/usr/bin/env bash
# Mission 2 : ouvre un terminal sur le serveur Logisud avec Session Manager, sans SSH ni clé.
# Seule une personne qui a des identifiants AWS valides pour ce compte peut le faire.
# Prérequis : le plugin Session Manager de l'AWS CLI (voir docs/MISSION2.md).
# Usage, depuis la racine du dépôt : bash scripts/server-shell.sh

set -euo pipefail

export MSYS_NO_PATHCONV=1

NAME=logisud-server

instance=$(aws ec2 describe-instances \
  --filters "Name=tag:Name,Values=$NAME" "Name=instance-state-name,Values=running" \
  --query 'Reservations[0].Instances[0].InstanceId' --output text | tr -d '\r')

if [ "$instance" = "None" ]; then
  echo "Aucun serveur $NAME en marche. Lancez : bash scripts/server-up.sh" >&2
  exit 1
fi

if ! command -v session-manager-plugin >/dev/null 2>&1; then
  echo "Le plugin Session Manager n'est pas installé sur ce poste." >&2
  echo "  Windows : winget install Amazon.SessionManagerPlugin, puis rouvrez le terminal" >&2
  echo "  Sans plugin : console AWS, EC2, instance $instance, Connect, onglet Session Manager" >&2
  exit 1
fi

exec aws ssm start-session --target "$instance"
