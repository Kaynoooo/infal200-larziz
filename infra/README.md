# infra

Code OpenTofu de Logisud Tracker. `tofu apply` lancé depuis ce dossier construit la plateforme dans le Learner Lab, `tofu destroy` la supprime.

## Mission 2 : un serveur EC2

| Fichier | Contenu |
| --- | --- |
| `versions.tf` | Version d'OpenTofu, fournisseur AWS, région, étiquettes communes |
| `variables.tf` | Réglages du serveur (type, AMI, zone, paire de clés, adresses d'administration) |
| `main.tf` | VPC et sous-réseau par défaut, groupe de sécurité, instance EC2, attente de l'application |
| `outputs.tf` | Adresse de l'application, IP, DNS, commande SSH |
| `mission2/user-data.sh` | Script de démarrage : Docker, puis les conteneurs `db` et `app` |
| `terraform.tfvars.example` | Modèle des valeurs à fournir |

Ce qui est créé :

| Ressource | Valeur |
| --- | --- |
| Instance `logisud-m2` | Amazon Linux 2023 (`ami-000d209a4fc9822c4`), `t3.micro`, paire `vockey`, profil `LabInstanceProfile`, 8 Gio gp3, IMDSv2 obligatoire |
| Réseau | VPC par défaut, sous-réseau par défaut de `us-east-1b`, IP publique |
| Groupe de sécurité `logisud-m2` | TCP 8000 ouvert à tous (application), TCP 22 réservé aux adresses de `admin_cidrs`, sortie libre |

## Déployer

Prérequis : le lab est démarré, `aws sts get-caller-identity` répond (voir [LEARNER_LAB.md](../docs/LEARNER_LAB.md)), `tofu`, `bash` et `curl` sont installés (WSL ou Linux).

```bash
cd infra
cp terraform.tfvars.example terraform.tfvars   # puis mettez vos adresses dans admin_cidrs
tofu init
time tofu apply
```

`tofu apply` ne rend la main que lorsque l'application répond sur `/health/live` : la durée affichée par `time` est celle de la reconstruction complète. Les sorties donnent l'adresse de l'application et la commande SSH.

```bash
tofu output app_url
$(tofu output -raw ssh_command)
```

## Durée de reconstruction

Mesure du 1er décembre 2026, `tofu apply` dans un compte où le serveur n'existe pas :

| Étape | Durée |
| --- | --- |
| Groupe de sécurité | 20 s |
| Règles du pare-feu et lancement de l'instance | 16 s |
| Installation de Docker, téléchargement des images, démarrage des conteneurs | 1 min 34 s |
| **Total, jusqu'à ce que `/health/live` réponde** | **environ 2 min 10 s** |

L'essentiel du temps est passé sur le serveur lui-même, dans `mission2/user-data.sh` (mise à jour des paquets, Docker, images).

## Administrer

Seules les adresses listées dans `admin_cidrs` atteignent le port 22, et il faut la clé privée de la paire `vockey` (`~/.ssh/labsuser`, droits 400). Pour ajouter un membre de l'équipe, ajoutez son adresse en `/32` puis relancez `tofu apply` : seul le groupe de sécurité change.

Sur le serveur :

```bash
sudo docker ps                                  # état des conteneurs
sudo tail -50 /var/log/cloud-init-output.log    # journal du script de démarrage
```

## À savoir avec le Learner Lab

- À la fin de la session, l'instance s'arrête puis redémarre au prochain **Start Lab**. Les conteneurs repartent seuls (`--restart unless-stopped`), mais l'adresse IP publique change : `tofu apply -refresh-only` met les sorties à jour.
- Modifier `mission2/user-data.sh` recrée le serveur au prochain `tofu apply`, et les données de la base sont perdues.
- En fin de séance : `tofu destroy`.
- L'état (`terraform.tfstate`) reste sur le poste de celui qui a lancé `tofu apply` et ne va jamais dans Git.
