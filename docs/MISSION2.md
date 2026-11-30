# Mission 2 : un serveur dans le cloud

L'application et sa base tournent sur **un seul serveur EC2**, créé par un script versionné. Le script refait toujours le même serveur, en quelques minutes et sans aucune étape à la main.

## Utilisation

Prérequis : le lab est démarré et `aws sts get-caller-identity` fonctionne (voir [LEARNER_LAB.md](LEARNER_LAB.md)).

```bash
bash scripts/server-up.sh     # crée le serveur et affiche son adresse et le temps total
bash scripts/server-down.sh   # supprime le serveur et son pare-feu
```

Le script refuse de créer un deuxième serveur si le premier existe encore : il faut d'abord lancer `server-down.sh`.

**Temps mesuré : 1 min 36 s** (le 30 novembre 2026), du lancement du script jusqu'à ce que l'application réponde avec ses 500 livraisons.

## Ce que fait le script, étape par étape

| Étape | Ce qui se passe |
| --- | --- |
| 1 | Il récupère la dernière image **Ubuntu 24.04** officielle (publiée par Canonical dans AWS) et le réseau par défaut (VPC). |
| 2 | Il crée un **groupe de sécurité**, c'est-à-dire un pare-feu : le port **80** (site web) est ouvert à tout le monde, le port **22** (SSH, administration) seulement à l'adresse IP de la personne qui lance le script. |
| 3 | Il lance une instance **t3.small** avec la clé **vockey** et le script de démarrage `server-user-data.sh`. |
| 4 | Il attend que la machine soit démarrée et récupère son adresse IP publique. |
| 5 | Il interroge `http://IP/health/live` toutes les 10 secondes jusqu'à ce que l'application réponde, puis affiche le temps total. |

Au premier démarrage, la machine exécute `scripts/server-user-data.sh` (le « user data » d'EC2) :
1. installation de Docker et de Docker Compose (les mises à jour de sécurité passent par le miroir Ubuntu d'AWS, car `security.ubuntu.com` répond très lentement depuis le lab : sans ça, l'installation prenait plus de 10 minutes) ;
2. téléchargement du dépôt (`compose.yaml`, dump de la base, photos) dans `/opt/logisud` ;
3. `docker compose pull` puis `docker compose up -d --no-build`, exactement comme en local, avec l'image publiée sur ghcr.io par la CI.

## Pourquoi ces choix

- **Un script plutôt que des clics dans la console** : la direction ne veut plus dépendre d'un serveur que personne ne sait reconstruire. Le script est dans Git, donc tout le monde peut recréer le serveur à l'identique.
- **Même `compose.yaml` qu'en local** : on ne maintient qu'une seule façon de lancer l'application. La base reste invisible depuis internet, car elle n'a aucun port publié.
- **Image de ghcr.io** : le serveur ne construit rien, il télécharge l'image testée par la CI.
- **Personne d'autre ne peut administrer le serveur** : SSH n'est ouvert que depuis votre adresse IP, et seule la clé privée `vockey` de votre Learner Lab (`labsuser.pem`, sous **AWS Details**) permet de se connecter.
- **IMDSv2 obligatoire** (`HttpTokens=required`) : protège les informations internes de la machine contre certaines attaques web.
- **t3.small** (2 vCPU, 2 Go) : suffisant pour l'application et PostgreSQL, et dans les limites du Learner Lab.

## Se connecter au serveur

Téléchargez `labsuser.pem` depuis **AWS Details** (bouton **Download PEM**), puis :

```bash
ssh -i labsuser.pem ubuntu@ADRESSE_IP
sudo docker compose -f /opt/logisud/compose.yaml ps   # état des conteneurs
sudo tail -50 /var/log/cloud-init-output.log           # journal de l'installation
```

## À savoir avec le Learner Lab

- À la fin de la session, ou avec **End Lab**, l'instance s'arrête. Elle redémarre au prochain **Start Lab**, et les conteneurs repartent seuls (`restart: unless-stopped`), mais **l'adresse IP publique change**.
- Les données sont sur le disque du serveur : elles survivent à un arrêt, pas à `server-down.sh`.
- En fin de séance : `bash scripts/server-down.sh`.
