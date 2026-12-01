# infra

Code OpenTofu de Logisud Tracker. `tofu apply` lancé depuis ce dossier construit la plateforme dans le Learner Lab, `tofu destroy` la supprime.

## Ce qui est construit

Le réseau de la mission 3 ([MISSION3.md](../docs/MISSION3.md)), avec le serveur de la mission 2 ([MISSION2.md](../docs/MISSION2.md)) dans l'étage App :

```
Internet ── TCP 80 ──> répartiteur de charge (Public a + b, sg-alb)
                              │ HTTP, depuis sg-alb
                              v
                       serveur logisud-server (App a, sg-app, sans IP publique)
                              │ sorties par la NAT (paquets, dépôt, images, Session Manager)
                              v
                       NAT (Public a) ──> internet gateway ──> Internet

Data a + b (sg-db, NACL) : aucune route vers internet, prêts pour la base de la mission 6
```

| Fichier | Contenu |
| --- | --- |
| `versions.tf` | Version d'OpenTofu, fournisseur AWS, région, étiquettes communes |
| `variables.tf` | NAT par zone, zone du serveur, type d'instance, profil d'instance |
| `network.tf` | VPC `10.20.0.0/22`, 6 sous-réseaux, internet gateway, NAT, tables de routage, NACL Data |
| `security.tf` | Groupes de sécurité `sg-alb`, `sg-app`, `sg-db` et leurs règles |
| `alb.tf` | Répartiteur de charge, groupe cible (contrôle `/health/live`), écoute sur le port 80 |
| `server.tf` | Serveur Ubuntu 24.04 `t3.small` avec `scripts/server-user-data.sh`, attente de la plateforme |
| `outputs.tf` | Adresse de l'application, serveur, commande Session Manager, VPC, sous-réseaux, IP des NAT |
| `terraform.tfvars.example` | Valeurs que l'on peut changer, aucune n'est obligatoire |

| Étage | Zone a | Zone b | Route vers internet | Groupe de sécurité |
| --- | --- | --- | --- | --- |
| Public | `10.20.0.0/27` | `10.20.0.32/27` | Dans les deux sens (internet gateway) | `sg-alb` : TCP 80 depuis internet |
| App | `10.20.1.0/26` | `10.20.1.64/26` | En sortie seulement (NAT) | `sg-app` : TCP 80 depuis `sg-alb` |
| Data | `10.20.2.0/28` | `10.20.2.16/28` | Aucune | `sg-db` : TCP 5432 depuis `sg-app`, plus une NACL qui n'accepte que `10.20.1.0/25` |

## Déployer

Prérequis : le lab est démarré, `aws sts get-caller-identity` répond (voir [LEARNER_LAB.md](../docs/LEARNER_LAB.md)), `tofu`, `bash`, `curl` et l'AWS CLI sont installés (WSL ou Linux).

```bash
cd infra
tofu init
time tofu apply
```

`tofu apply` ne rend la main que lorsque l'application répond à travers le répartiteur de charge et que le serveur est « Online » dans Session Manager : la durée affichée par `time` est celle de la reconstruction complète.

```bash
tofu output app_url
curl -fsS "$(tofu output -raw app_url)/health/live"
```

L'adresse de l'application est celle du répartiteur de charge : elle ne change pas quand le lab redémarre le serveur.

## Administrer : Session Manager

Le serveur n'a ni adresse publique, ni port SSH, ni clé. Il faut des identifiants AWS valides pour ce compte, puis :

```bash
$(tofu output -raw shell_command)
```

Il faut une fois le plugin Session Manager sur le poste ([installation](https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager-working-with-install-plugin.html)). Sans plugin : console AWS, **EC2**, l'instance `logisud-server`, **Connect**, onglet **Session Manager**.

Sur le serveur :

```bash
sudo docker compose -f /opt/logisud/compose.yaml ps   # état des conteneurs
sudo tail -50 /var/log/cloud-init-output.log           # journal de l'installation
```

## Limites actuelles

- Un seul serveur, avec sa base dans un conteneur : si sa zone tombe, l'application s'arrête. `server_zone = "b"` puis `tofu apply` le recrée dans l'autre zone, avec une base rechargée depuis le dump. La vraie tenue à la perte d'une zone viendra avec l'Auto Scaling (mission 4) et la base managée (mission 6).
- Une seule NAT par défaut : `nat_per_zone = true` en ajoute une dans la zone b.

## Coûts et Learner Lab

- La NAT (environ 0,045 $/h), son adresse IP et le répartiteur de charge (environ 0,0225 $/h) continuent de coûter après **End Lab** : lancez `tofu destroy` en fin de séance.
- **End Lab** arrête le serveur ; au **Start Lab** suivant, il redémarre et les conteneurs repartent seuls.
- Une nouvelle image Ubuntu ne remplace pas le serveur qui tourne : elle sert au prochain serveur créé.
- Modifier `scripts/server-user-data.sh` recrée le serveur au prochain `tofu apply`, et les données de la base sont perdues.
- L'état (`terraform.tfstate`) reste sur le poste de celui qui a lancé `tofu apply` et ne va jamais dans Git.
- `scripts/server-up.sh` et `server-down.sh` restent la version mission 2, dans le VPC par défaut : n'utilisez pas les deux en même temps, et supprimez un serveur créé par OpenTofu avec `tofu destroy`.
