#!/usr/bin/env bash
# Mission 2 : crée le serveur Logisud sur AWS (une instance EC2 avec l'application et sa base),
# chronomètre chaque étape, puis affiche l'adresse de l'application et le temps total.
# Usage, depuis la racine du dépôt : bash scripts/server-up.sh

set -euo pipefail

cd "$(dirname "$0")/.."

# Sous Git Bash (Windows), empêche la conversion des chemins comme /aws/service/... en chemins Windows.
export MSYS_NO_PATHCONV=1

NAME=logisud-server
INSTANCE_TYPE=${INSTANCE_TYPE:-t3.small}
# Profil d'instance fourni par le Learner Lab. Son rôle, LabRole, contient AmazonSSMManagedInstanceCore :
# le serveur s'enregistre auprès de Session Manager, qui permet de l'administrer sans SSH.
INSTANCE_PROFILE=LabInstanceProfile
UBUNTU_AMI_PARAM=/aws/service/canonical/ubuntu/server/24.04/stable/current/amd64/hvm/ebs-gp3/ami-id

# Sortie texte de l'AWS CLI, sans les retours chariot qu'elle ajoute sous Windows.
awstext() {
  aws "$@" --output text | tr -d '\r'
}

# Chronométrage : lap "libellé" note la durée de l'étape qui vient de se terminer.
start=$(date +%s)
last=$start
timings=""
lap() {
  local now
  now=$(date +%s)
  timings+=$(printf '  %4d s   %s' $((now - last)) "$1")$'\n'
  last=$now
}

# Un seul serveur à la fois : on ne paie pas deux machines par erreur.
existing=$(awstext ec2 describe-instances \
  --filters "Name=tag:Name,Values=$NAME" "Name=instance-state-name,Values=pending,running,stopping,stopped" \
  --query 'Reservations[].Instances[].InstanceId')
if [ -n "$existing" ]; then
  echo "Un serveur $NAME existe déjà ($existing). Lancez d'abord : bash scripts/server-down.sh" >&2
  exit 1
fi

echo "1/6  Recherche de la dernière image Ubuntu 24.04 et du VPC par défaut"
ami=$(awstext ssm get-parameter --name "$UBUNTU_AMI_PARAM" --query Parameter.Value)
vpc=$(awstext ec2 describe-vpcs --filters Name=is-default,Values=true --query 'Vpcs[0].VpcId')
lap "Image Ubuntu et VPC"

echo "2/6  Création du groupe de sécurité (pare-feu) $NAME"
old_sg=$(awstext ec2 describe-security-groups \
  --filters "Name=group-name,Values=$NAME" "Name=vpc-id,Values=$vpc" \
  --query 'SecurityGroups[0].GroupId')
if [ "$old_sg" != "None" ]; then
  aws ec2 delete-security-group --group-id "$old_sg" >/dev/null
fi
sg=$(awstext ec2 create-security-group --group-name "$NAME" \
  --description "Logisud mission 2 - web only, admin through Session Manager" \
  --vpc-id "$vpc" --query GroupId)
# Seul le site web (port 80) est ouvert. Aucun port d'administration : pas de SSH (22).
aws ec2 authorize-security-group-ingress --group-id "$sg" --protocol tcp --port 80 --cidr 0.0.0.0/0 >/dev/null
lap "Groupe de sécurité"

echo "3/6  Lancement de l'instance $INSTANCE_TYPE"
# Pas de paire de clés : personne ne peut se connecter en SSH, même avec une clé.
instance=$(awstext ec2 run-instances \
  --image-id "$ami" \
  --instance-type "$INSTANCE_TYPE" \
  --iam-instance-profile "Name=$INSTANCE_PROFILE" \
  --security-group-ids "$sg" \
  --user-data file://scripts/server-user-data.sh \
  --metadata-options HttpTokens=required \
  --tag-specifications "ResourceType=instance,Tags=[{Key=Name,Value=$NAME}]" \
  --query 'Instances[0].InstanceId')
lap "Lancement de l'instance"

echo "4/6  Attente du démarrage de $instance"
aws ec2 wait instance-running --instance-ids "$instance"
ip=$(awstext ec2 describe-instances --instance-ids "$instance" \
  --query 'Reservations[0].Instances[0].PublicIpAddress')
lap "Démarrage de la machine"

echo "5/6  Attente de l'application sur http://$ip (installation de Docker et démarrage, quelques minutes)"
deadline=$((start + 900))
until curl -fsS --max-time 5 "http://$ip/health/live" >/dev/null 2>&1; do
  if [ "$(date +%s)" -ge "$deadline" ]; then
    echo "L'application ne répond pas après 15 minutes." >&2
    echo "Voir le journal : bash scripts/server-shell.sh, puis sudo tail -50 /var/log/cloud-init-output.log" >&2
    exit 1
  fi
  sleep 10
done
lap "Installation de Docker et de l'appli"

echo "6/6  Attente de l'accès d'administration par Session Manager"
until [ "$(awstext ssm describe-instance-information \
  --filters "Key=InstanceIds,Values=$instance" \
  --query 'InstanceInformationList[0].PingStatus')" = "Online" ]; do
  if [ "$(date +%s)" -ge "$deadline" ]; then
    echo "Le serveur ne s'est pas enregistré auprès de Session Manager après 15 minutes." >&2
    exit 1
  fi
  sleep 5
done
lap "Enregistrement dans Session Manager"

elapsed=$(( $(date +%s) - start ))
echo
echo "Serveur prêt en $((elapsed / 60)) min $((elapsed % 60)) s"
echo "  Application    : http://$ip"
echo "  Instance       : $instance"
echo "  Administration : bash scripts/server-shell.sh   (Session Manager, aucun port SSH ouvert)"
echo
echo "Chronométrage :"
printf '%s' "$timings"
printf '  %4d s   %s\n' "$elapsed" "Total"
