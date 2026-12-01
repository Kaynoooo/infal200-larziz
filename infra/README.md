# infra

Code OpenTofu de Logisud Tracker. `tofu apply` lancé depuis ce dossier construit toute la plateforme du schéma de [MISSION3.md](../docs/MISSION3.md) dans le Learner Lab, `tofu destroy` la supprime entièrement.

## Ce qui est construit

```
                          Internet
                             │ TCP 80
                             v
                     internet gateway
              ┌──────────────┴──────────────┐
   Public a 10.20.0.0/27           Public b 10.20.0.32/27
   répartiteur de charge, NAT      répartiteur de charge
              │ HTTP depuis sg-alb          │
   App a 10.20.1.0/26              App b 10.20.1.64/26
   serveur logisud-app-a           serveur logisud-app-b
              │ TCP 5432 depuis sg-app      │
   Data a 10.20.2.0/28             Data b 10.20.2.16/28
   base RDS principale  ─réplication─>  réplica RDS
```

| Fichier | Contenu |
| --- | --- |
| `versions.tf` | Version d'OpenTofu, fournisseurs AWS et random, région, étiquettes communes |
| `variables.tf` | NAT par zone, réplica, types d'instance, profil d'instance |
| `network.tf` | VPC `10.20.0.0/22`, 6 sous-réseaux, internet gateway, NAT, tables de routage, NACL Data |
| `security.tf` | Groupes de sécurité `sg-alb`, `sg-app`, `sg-db` et leurs règles |
| `alb.tf` | Répartiteur de charge sur Public a + b, groupe cible avec les deux serveurs, contrôle `/health/ready` |
| `server.tf` | Serveurs `logisud-app-a` (App a) et `logisud-app-b` (App b), attente de la plateforme |
| `app-user-data.sh.tftpl` | Script de démarrage des serveurs : Docker, dump chargé une seule fois dans RDS, application |
| `database.tf` | Base RDS PostgreSQL 16 principale (Data a), réplica (Data b), mot de passe généré |
| `outputs.tf` | Adresse de l'application, serveurs, commandes Session Manager, bases, VPC, sous-réseaux, NAT |
| `terraform.tfvars.example` | Valeurs que l'on peut changer, aucune n'est obligatoire |

| Étage | Zone a | Zone b | Route vers internet | Entrée autorisée |
| --- | --- | --- | --- | --- |
| Public | `10.20.0.0/27` | `10.20.0.32/27` | Dans les deux sens (internet gateway) | `sg-alb` : TCP 80 depuis internet |
| App | `10.20.1.0/26` | `10.20.1.64/26` | En sortie seulement (NAT) | `sg-app` : TCP 80 depuis `sg-alb` |
| Data | `10.20.2.0/28` | `10.20.2.16/28` | Aucune | `sg-db` : TCP 5432 depuis `sg-app` (et entre les deux bases), NACL limitée à `10.20.1.0/25` et `10.20.2.0/27` |

## Déployer

Prérequis : le lab est démarré, `aws sts get-caller-identity` répond (voir [LEARNER_LAB.md](../docs/LEARNER_LAB.md)), `tofu`, `bash`, `curl` et l'AWS CLI sont installés (WSL ou Linux).

```bash
cd infra
tofu init
time tofu apply
```

`tofu apply` ne rend la main que lorsque les deux serveurs sont en bonne santé dans le répartiteur, que l'application répond et que Session Manager voit les deux serveurs. La base est créée en premier, puis chargée avec le dump (500 livraisons) par le premier serveur qui démarre.

```bash
tofu output app_url
curl -fsS "$(tofu output -raw app_url)/api/stats"
```

L'adresse de l'application est celle du répartiteur de charge : elle ne change pas quand le lab redémarre les serveurs.

## Supprimer

```bash
tofu destroy
```

Tout le schéma est supprimé, dans le bon ordre : serveurs, répartiteur, réplica puis base (sans instantané final), NAT et son adresse IP, sous-réseaux, VPC. Rien ne reste, rien ne continue de coûter.

## Administrer : Session Manager

Les serveurs n'ont ni adresse publique, ni port SSH, ni clé. Il faut des identifiants AWS valides pour ce compte, puis :

```bash
tofu output shell_commands
```

Il faut une fois le plugin Session Manager sur le poste ([installation](https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager-working-with-install-plugin.html)). Sans plugin : console AWS, **EC2**, l'instance, **Connect**, onglet **Session Manager**.

Sur un serveur :

```bash
sudo docker ps                                  # le conteneur app
sudo tail -50 /var/log/cloud-init-output.log    # journal de l'installation
```

## Si une zone tombe

- Le répartiteur, présent dans Public a et b, envoie tout le trafic au serveur restant.
- La base principale est dans Data a. Si la zone a tombe, on promeut le réplica de Data b (`aws rds promote-read-replica --db-instance-identifier logisud-db-b`), puis on pointe les serveurs vers lui. Le Learner Lab interdit le Multi-AZ, qui ferait cette bascule tout seul.
- Avec une seule NAT (dans la zone a), le serveur de la zone b répond toujours, mais un nouveau serveur ne pourrait plus s'installer : `nat_per_zone = true` ajoute une NAT dans la zone b.

## Limites actuelles

- Les photos envoyées par les agences restent sur le disque du serveur qui les a reçues : elles passeront dans S3 en mission 6.
- Deux serveurs fixes : l'Auto Scaling (mission 4) les fera grandir et rétrécir avec la charge.
- Le mot de passe de la base est dans l'état local d'OpenTofu et dans le script de démarrage des serveurs (visible par les seuls détenteurs d'identifiants du compte), jamais dans le dépôt.

## Coûts et Learner Lab

- La NAT (environ 0,045 $/h), son adresse IP, le répartiteur (environ 0,0225 $/h) et les deux bases RDS (environ 0,018 $/h chacune) continuent de coûter après **End Lab** : lancez `tofu destroy` en fin de séance.
- **End Lab** arrête les serveurs ; au **Start Lab** suivant, ils redémarrent et l'application repart seule.
- Une nouvelle image Ubuntu ne remplace pas les serveurs qui tournent : elle sert aux prochains.
- Modifier `app-user-data.sh.tftpl` recrée les serveurs au prochain `tofu apply` ; les données restent dans RDS.
- L'état (`terraform.tfstate`) reste sur le poste de celui qui a lancé `tofu apply` et ne va jamais dans Git.
- `scripts/server-up.sh` et `server-down.sh` restent la version mission 2 (un serveur avec sa base, VPC par défaut) : ils ne touchent pas à cette plateforme.
