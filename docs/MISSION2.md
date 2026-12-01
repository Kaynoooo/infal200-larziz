# Mission 2 : un serveur dans le cloud

L'application et sa base tournent sur **un seul serveur EC2**, créé par un script versionné. Le script refait toujours le même serveur, sans aucune étape à la main, et chronomètre chaque étape.

## Utilisation

Prérequis : le lab est démarré et `aws sts get-caller-identity` fonctionne (voir [LEARNER_LAB.md](LEARNER_LAB.md)).

```bash
bash scripts/server-up.sh      # crée le serveur, puis affiche son adresse et le chronométrage
bash scripts/server-shell.sh   # ouvre un terminal sur le serveur (Session Manager)
bash scripts/server-down.sh    # supprime le serveur et son pare-feu
```

Le script refuse de créer un deuxième serveur si le premier existe encore : il faut d'abord lancer `server-down.sh`.

### Avec OpenTofu

Le même serveur est aussi décrit en code dans [`infra/`](../infra/README.md), avec le même script de démarrage :

```bash
cd infra
tofu init                                  # la première fois sur un poste
time tofu apply                            # crée le serveur et attend qu'il réponde
$(tofu output -raw shell_command)          # terminal sur le serveur (Session Manager)
tofu destroy                               # supprime le serveur et son pare-feu
```

Utilisez l'un ou l'autre, pas les deux à la fois : un serveur créé par OpenTofu se supprime avec `tofu destroy`.

## Chronométrage

`server-up.sh` mesure chaque étape et affiche un résumé à la fin. Mesure du 30 novembre 2026 :

| Étape | Durée |
| --- | --- |
| Image Ubuntu et VPC | 13 s |
| Groupe de sécurité | 7 s |
| Lancement de l'instance | 5 s |
| Démarrage de la machine | 7 s |
| Installation de Docker et de l'appli | 67 s |
| Enregistrement dans Session Manager | 5 s |
| **Total, jusqu'à ce que l'application réponde avec ses 500 livraisons** | **1 min 44 s** |

L'essentiel du temps, environ deux tiers, est l'installation de Docker et le téléchargement des images au premier démarrage du serveur.

## Ce que fait le script, étape par étape

| Étape | Ce qui se passe |
| --- | --- |
| 1 | Il récupère la dernière image **Ubuntu 24.04** officielle (publiée par Canonical dans AWS) et le réseau par défaut (VPC). |
| 2 | Il crée un **groupe de sécurité**, c'est-à-dire un pare-feu, qui n'ouvre que le port **80** (le site web). Aucun port d'administration n'est ouvert. |
| 3 | Il lance une instance **t3.small** avec le profil **LabInstanceProfile** et le script de démarrage `server-user-data.sh`, **sans paire de clés SSH**. |
| 4 | Il attend que la machine soit démarrée et récupère son adresse IP publique. |
| 5 | Il interroge `http://IP/health/live` toutes les 10 secondes, jusqu'à ce que l'application réponde. |
| 6 | Il attend que le serveur apparaisse « Online » dans **Session Manager**, pour que l'administration soit possible. |

Au premier démarrage, la machine exécute `scripts/server-user-data.sh` (le « user data » d'EC2) :
1. installation de Docker et de Docker Compose (les mises à jour de sécurité passent par le miroir Ubuntu d'AWS, car `security.ubuntu.com` répond très lentement depuis le lab) ;
2. téléchargement du dépôt (`compose.yaml`, dump de la base, photos) dans `/opt/logisud` ;
3. création d'un fichier `.env` avec le port 80 et un **mot de passe de base aléatoire**, généré sur le serveur et jamais écrit dans le dépôt ;
4. `docker compose pull`, puis `docker compose up -d --no-build`, comme en local, avec l'image publiée sur ghcr.io par la CI.

## Administrer le serveur : Session Manager

Le serveur n'a **ni port SSH ouvert, ni clé SSH**. On l'administre avec **AWS Systems Manager Session Manager** :
- le serveur porte le rôle `LabRole` (via `LabInstanceProfile`), qui lui permet de s'enregistrer auprès de Session Manager ;
- pour ouvrir une session, il faut des **identifiants AWS valides pour ce compte**. Comme chaque étudiant a son propre compte Learner Lab, **personne d'autre que vous ne peut administrer ce serveur** ;
- chaque session est tracée par AWS, contrairement à une connexion SSH.

Deux façons d'ouvrir un terminal :
- **Depuis votre poste** : installez une fois le plugin Session Manager (`winget install Amazon.SessionManagerPlugin` sous Windows, [autres systèmes](https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager-working-with-install-plugin.html)), puis `bash scripts/server-shell.sh`.
- **Sans rien installer** : console AWS, **EC2**, l'instance `logisud-server`, **Connect**, onglet **Session Manager**, **Connect**.

Commandes utiles une fois connecté :

```bash
sudo docker compose -f /opt/logisud/compose.yaml ps   # état des conteneurs
sudo tail -50 /var/log/cloud-init-output.log           # journal de l'installation
```

## Pourquoi ces choix

- **Un script plutôt que des clics dans la console** : la direction ne veut plus dépendre d'un serveur que personne ne sait reconstruire. Le script est dans Git, donc tout le monde peut recréer le serveur à l'identique et savoir combien de temps ça prend.
- **Même `compose.yaml` qu'en local** : on ne maintient qu'une seule façon de lancer l'application. La base reste invisible depuis internet, car elle n'a aucun port publié.
- **Image de ghcr.io** : le serveur ne construit rien, il télécharge l'image testée par la CI.
- **Session Manager plutôt que SSH** : aucun port d'administration exposé sur internet, aucune clé à garder ou à se passer, et l'accès est réservé aux identifiants AWS du compte.
- **IMDSv2 obligatoire** (`HttpTokens=required`) : protège les informations internes de la machine contre certaines attaques web.
- **t3.small** (2 vCPU, 2 Go) : suffisant pour l'application et PostgreSQL, et dans les limites du Learner Lab.

## À savoir avec le Learner Lab

- À la fin de la session, ou avec **End Lab**, l'instance s'arrête. Elle redémarre au prochain **Start Lab**, et les conteneurs repartent seuls (`restart: unless-stopped`), mais **l'adresse IP publique change**.
- Les données sont sur le disque du serveur : elles survivent à un arrêt, pas à `server-down.sh`.
- En fin de séance : `bash scripts/server-down.sh`.
