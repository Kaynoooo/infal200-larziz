# infra

Code OpenTofu de Logisud Tracker. `tofu apply` lancé depuis ce dossier construit la plateforme dans le Learner Lab, `tofu destroy` la supprime.

## Mission 2 : un serveur EC2

Le code décrit le même serveur que `scripts/server-up.sh` (voir [MISSION2.md](../docs/MISSION2.md)) : même image, même type, même pare-feu et même script de démarrage, `scripts/server-user-data.sh`, partagé entre les deux.

| Fichier | Contenu |
| --- | --- |
| `versions.tf` | Version d'OpenTofu, fournisseur AWS, région, étiquettes communes |
| `variables.tf` | Nom, type d'instance, profil d'instance |
| `main.tf` | Image Ubuntu, VPC par défaut, groupe de sécurité, instance EC2, attente du serveur |
| `outputs.tf` | Adresse de l'application, IP, commande Session Manager |
| `terraform.tfvars.example` | Valeurs que l'on peut changer, aucune n'est obligatoire |

Ce qui est créé :

| Ressource | Valeur |
| --- | --- |
| Instance `logisud-server` | Dernière Ubuntu 24.04 de Canonical, `t3.small`, profil `LabInstanceProfile`, **sans paire de clés**, IMDSv2 obligatoire |
| Groupe de sécurité `logisud-server` | TCP 80 ouvert à tous, aucun port d'administration, sortie libre |
| Réseau | VPC par défaut, IP publique |

## Déployer

Prérequis : le lab est démarré, `aws sts get-caller-identity` répond (voir [LEARNER_LAB.md](../docs/LEARNER_LAB.md)), `tofu`, `bash`, `curl` et l'AWS CLI sont installés (WSL ou Linux).

```bash
cd infra
tofu init
time tofu apply
```

`tofu apply` ne rend la main que lorsque l'application répond sur `/health/live` et que le serveur est « Online » dans Session Manager : la durée affichée par `time` est celle de la reconstruction complète.

```bash
tofu output app_url
curl -fsS "$(tofu output -raw app_url)/health/live"
```

## Administrer : Session Manager

Le serveur n'a ni port SSH ouvert, ni clé SSH. Il faut des identifiants AWS valides pour ce compte, puis :

```bash
$(tofu output -raw shell_command)
```

Il faut une fois le plugin Session Manager sur le poste ([installation](https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager-working-with-install-plugin.html)). Sans plugin : console AWS, **EC2**, l'instance `logisud-server`, **Connect**, onglet **Session Manager**.

Sur le serveur :

```bash
sudo docker compose -f /opt/logisud/compose.yaml ps   # état des conteneurs
sudo tail -50 /var/log/cloud-init-output.log           # journal de l'installation
```

## Scripts ou OpenTofu

Les deux créent le même serveur avec le même nom : `scripts/server-shell.sh` fonctionne aussi sur un serveur créé par OpenTofu. Pour un serveur créé par OpenTofu, supprimez-le avec `tofu destroy` plutôt qu'avec `scripts/server-down.sh`, sinon OpenTofu ne sait plus ce qui existe.

## À savoir avec le Learner Lab

- À la fin de la session, l'instance s'arrête puis redémarre au prochain **Start Lab**. Les conteneurs repartent seuls (`restart: unless-stopped`), mais l'adresse IP publique change : `tofu apply -refresh-only` met les sorties à jour.
- Une nouvelle image Ubuntu ne remplace pas le serveur qui tourne : elle sert au prochain serveur créé.
- Modifier `scripts/server-user-data.sh` recrée le serveur au prochain `tofu apply`, et les données de la base sont perdues.
- En fin de séance : `tofu destroy`.
- L'état (`terraform.tfstate`) reste sur le poste de celui qui a lancé `tofu apply` et ne va jamais dans Git.
