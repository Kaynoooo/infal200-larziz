#!/usr/bin/env bash
# Mission 2 : crée le serveur Logisud sur AWS (une instance EC2 avec l'application et sa base),
# attend que l'application réponde, puis affiche son adresse et le temps total.
# Usage, depuis la racine du dépôt : bash scripts/server-up.sh

set -euo pipefail

cd "$(dirname "$0")/.."

# Sous Git Bash (Windows), empêche la conversion des chemins comme /aws/service/... en chemins Windows.
export MSYS_NO_PATHCONV=1

NAME=logisud-server
INSTANCE_TYPE=${INSTANCE_TYPE:-t3.small}
KEY_NAME=vockey   # paire de clés fournie par le Learner Lab, dont vous seul avez la clé privée
UBUNTU_AMI_PARAM=/aws/service/canonical/ubuntu/server/24.04/stable/current/amd64/hvm/ebs-gp3/ami-id

# Sortie texte de l'AWS CLI, sans les retours chariot qu'elle ajoute sous Windows.
awstext() {
  aws "$@" --output text | tr -d '\r'
}

start=$(date +%s)

# Un seul serveur à la fois : on ne paie pas deux machines par erreur.
existing=$(awstext ec2 describe-instances \
  --filters "Name=tag:Name,Values=$NAME" "Name=instance-state-name,Values=pending,running,stopping,stopped" \
  --query 'Reservations[].Instances[].InstanceId')
if [ -n "$existing" ]; then
  echo "Un serveur $NAME existe déjà ($existing). Lancez d'abord : bash scripts/server-down.sh" >&2
  exit 1
fi

echo "1/5  Recherche de la dernière image Ubuntu 24.04 et du VPC par défaut"
ami=$(awstext ssm get-parameter --name "$UBUNTU_AMI_PARAM" --query Parameter.Value)
vpc=$(awstext ec2 describe-vpcs --filters Name=is-default,Values=true --query 'Vpcs[0].VpcId')
my_ip=$(curl -fsS https://checkip.amazonaws.com | tr -d '[:space:]')

echo "2/5  Création du groupe de sécurité (pare-feu) $NAME"
old_sg=$(awstext ec2 describe-security-groups \
  --filters "Name=group-name,Values=$NAME" "Name=vpc-id,Values=$vpc" \
  --query 'SecurityGroups[0].GroupId')
if [ "$old_sg" != "None" ]; then
  aws ec2 delete-security-group --group-id "$old_sg" >/dev/null
fi
sg=$(awstext ec2 create-security-group --group-name "$NAME" \
  --description "Logisud mission 2 - web for everyone, SSH for the admin only" \
  --vpc-id "$vpc" --query GroupId)
# Le site web (port 80) est ouvert à tout le monde.
aws ec2 authorize-security-group-ingress --group-id "$sg" --protocol tcp --port 80 --cidr 0.0.0.0/0 >/dev/null
# L'administration (SSH, port 22) est ouverte seulement à l'adresse IP de la personne qui lance le script.
aws ec2 authorize-security-group-ingress --group-id "$sg" --protocol tcp --port 22 --cidr "$my_ip/32" >/dev/null

echo "3/5  Lancement de l'instance $INSTANCE_TYPE"
instance=$(awstext ec2 run-instances \
  --image-id "$ami" \
  --instance-type "$INSTANCE_TYPE" \
  --key-name "$KEY_NAME" \
  --security-group-ids "$sg" \
  --user-data file://scripts/server-user-data.sh \
  --metadata-options HttpTokens=required \
  --tag-specifications "ResourceType=instance,Tags=[{Key=Name,Value=$NAME}]" \
  --query 'Instances[0].InstanceId')

echo "4/5  Attente du démarrage de $instance"
aws ec2 wait instance-running --instance-ids "$instance"
ip=$(awstext ec2 describe-instances --instance-ids "$instance" \
  --query 'Reservations[0].Instances[0].PublicIpAddress')

echo "5/5  Attente de l'application sur http://$ip (installation de Docker et démarrage, quelques minutes)"
deadline=$((start + 900))
until curl -fsS --max-time 5 "http://$ip/health/live" >/dev/null 2>&1; do
  if [ "$(date +%s)" -ge "$deadline" ]; then
    echo "L'application ne répond pas après 15 minutes." >&2
    echo "Voir le journal : ssh -i labsuser.pem ubuntu@$ip 'sudo tail -50 /var/log/cloud-init-output.log'" >&2
    exit 1
  fi
  sleep 10
done

elapsed=$(( $(date +%s) - start ))
echo
echo "Serveur prêt en $((elapsed / 60)) min $((elapsed % 60)) s"
echo "  Application : http://$ip"
echo "  Instance    : $instance"
echo "  SSH         : ssh -i labsuser.pem ubuntu@$ip   (depuis $my_ip uniquement)"
