#!/usr/bin/env bash
# Mission 2 : supprime le serveur Logisud et son groupe de sécurité, pour ne plus rien payer.
# Usage, depuis la racine du dépôt : bash scripts/server-down.sh

set -euo pipefail

export MSYS_NO_PATHCONV=1

NAME=logisud-server

awstext() {
  aws "$@" --output text | tr -d '\r'
}

instances=$(awstext ec2 describe-instances \
  --filters "Name=tag:Name,Values=$NAME" "Name=instance-state-name,Values=pending,running,stopping,stopped" \
  --query 'Reservations[].Instances[].InstanceId')

if [ -n "$instances" ]; then
  echo "Suppression de l'instance $instances"
  # $instances n'est pas entre guillemets : il peut contenir plusieurs identifiants.
  aws ec2 terminate-instances --instance-ids $instances >/dev/null
  aws ec2 wait instance-terminated --instance-ids $instances
else
  echo "Aucune instance $NAME"
fi

sg=$(awstext ec2 describe-security-groups --filters "Name=group-name,Values=$NAME" \
  --query 'SecurityGroups[0].GroupId')
if [ "$sg" != "None" ]; then
  echo "Suppression du groupe de sécurité $sg"
  aws ec2 delete-security-group --group-id "$sg" >/dev/null
fi

echo "Terminé : plus rien ne tourne pour $NAME."
