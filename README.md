# INFAL200

Logisud, une entreprise régionale de transport, fait tourner son application de suivi des livraisons sur deux serveurs vieillissants, dans un petit datacenter. Le contrat d'hébergement se termine dans trois mois, et les pics de fin de mois saturent déjà les machines. Votre équipe joue le cabinet de conseil chargé de migrer cette application vers AWS, de préparer son exploitation et de défendre le résultat devant la direction.

Le guide du module, [docs/GUIDE.md](docs/GUIDE.md), fait référence pour les missions, le calendrier et les livrables. Ce README n'est qu'un aide-mémoire : en cas d'écart, c'est le guide qui l'emporte.

## Par où commencer

1. Suivez [docs/ONBOARDING.md](docs/ONBOARDING.md) : dépôt d'équipe, outils, identifiants, puis `make check`.
2. Lisez [app/README.md](app/README.md), qui décrit tout ce dont l'application a besoin et tout ce qu'elle expose. Vous ne modifiez pas son code : vous la conditionnez, la déployez, migrez ses données et préparez son exploitation.
3. Lisez [docs/LEARNER_LAB.md](docs/LEARNER_LAB.md) avant de toucher à AWS.
4. Ouvrez [le guide](docs/GUIDE.md) à la mission 1.

## Les règles de base

- Vous recevez des besoins et des contraintes, pas des instructions. La façon d'y répondre vous appartient. La documentation officielle, les moteurs de recherche et les assistants d'IA sont permis, et même attendus.
- Chaque membre doit pouvoir expliquer n'importe quelle ligne commitée dans ce dépôt.
- Committez tôt et souvent, chacun sous son propre nom.
- Ne committez jamais d'identifiants, de fichiers d'état ni de fichiers `.env`. Le `.gitignore` couvre déjà les cas habituels, gardez-le ainsi.
- Détruisez ce que vous avez créé sur AWS à la fin de chaque séance.

## Les missions

| # | Mission | Quand | Pour combler une lacune |
| --- | --- | --- | --- |
| 1 | Conteneuriser l'application | Jour 1, matin | [Documentation de Docker](https://docs.docker.com/get-started/) |
| 2 | Un serveur dans le cloud | Jour 1, après-midi | Cloud Foundations, module Calcul |
| 3 | Le réseau | Jour 2, matin | Cloud Foundations, module Mise en réseau |
| 4 | L'élasticité | Jour 2, après-midi | Cloud Foundations, module Mise à l'échelle automatique et surveillance |
| 5 | Le serverless | Jour 2, fin d'après-midi | Cloud Foundations, module Calcul (partie Lambda) |
| 6 | Les données managées | Jour 3, matin | Cloud Foundations, modules Stockage et Bases de données |
| 7 | L'infrastructure en code | Jour 3, après-midi, à terminer pendant l'intersession | [Documentation d'OpenTofu](https://opentofu.org/docs/) |
| 8 | La migration | Jour 4, matin | [Les stratégies de migration d'AWS](https://docs.aws.amazon.com/prescriptive-guidance/latest/large-migration-guide/migration-strategies.html) |
| 9 | L'observabilité | Jour 4, après-midi | Cloud Foundations, module Mise à l'échelle automatique et surveillance |
| 10 | FinOps | Jour 5, matin | Cloud Foundations, module Économie et facturation |

## Le dépôt

L'application se trouve dans `app/`, les documents du module dans `docs/`, et le code OpenTofu de l'équipe dans `infra/`. `make check` vérifie le poste d'un membre de l'équipe, et vous pouvez ajouter vos propres cibles au `Makefile` racine. Organisez le reste comme vous l'entendez, et tenez ce README à jour pour qu'un nouvel arrivant s'y retrouve.

| Fichier | Rôle |
| --- | --- |
| `app/Dockerfile` | Image de l'application |
| `compose.yaml` | Environnement local : application, base et données de production |
| `.env.example` | Réglages facultatifs de l'environnement local, à copier en `.env` |
| `.github/workflows/image.yml` | Construction et publication de l'image sur ghcr.io |
| `scripts/server-up.sh` | Création chronométrée du serveur AWS de la mission 2 |
| `scripts/server-user-data.sh` | Installation de Docker et lancement de l'application au premier démarrage du serveur |
| `scripts/server-shell.sh` | Terminal sur le serveur par Session Manager, sans SSH |
| `scripts/server-down.sh` | Suppression du serveur et de son pare-feu |
| `docs/MISSION2.md` | Le serveur de la mission 2 en détail : étapes, choix, accès |
| `docs/MISSION3.md` | Le réseau de la mission 3 : schéma, plages d'adresses et flux autorisés |

## Lancer l'application en local

Depuis la racine du dépôt, avec Docker et Compose v2 :

```bash
docker compose up -d --build
```

L'application répond sur http://localhost:8000.

- **Données.** Au premier démarrage, la base est chargée depuis `app/data/onprem-dump.sql` et les photos de `app/data/onprem-storage/` sont copiées dans le volume `photos`. La base et les photos vivent dans deux volumes nommés, `db-data` et `photos` : elles survivent à `docker compose down` comme aux redémarrages.
- **Repartir de zéro.** `docker compose down -v` supprime les volumes. Au démarrage suivant, la base repart du dump.
- **Reprise automatique.** `restart: unless-stopped` relance l'application ou la base si son processus s'arrête. Docker vérifie aussi `/health/live` toutes les 15 secondes, et `docker compose ps` affiche l'état de santé.
- **Base.** Elle n'est pas exposée sur le poste, seule l'application la joint. Pour l'interroger : `docker compose exec db psql -U logisud`.
- **Réglages.** Copiez `.env.example` en `.env` pour changer le mot de passe de la base, le port ou l'image. Le fichier `.env` ne se commite jamais.

## L'image

`app/Dockerfile` construit l'image en deux étapes : la première installe l'application dans un environnement virtuel, la seconde ne garde que cet environnement, sur `python:3.12-slim`. L'image tourne sous un utilisateur sans privilèges (uid 10001), sans `pip`, et Compose la lance en lecture seule, sans capacités Linux.

À chaque push sur `main` qui touche `app/`, GitHub Actions publie l'image sur `ghcr.io/kaynoooo/infal200-larziz`, avec les étiquettes `latest` et `sha-<commit>`. Une pull request se contente de la construire, pour vérifier le `Dockerfile`.

Pour que les serveurs puissent la télécharger sans identifiants, rendez le paquet public une fois, après sa première publication : sur GitHub, **Your profile**, **Packages**, `infal200-larziz`, **Package settings**, **Change visibility**, **Public**.

Pour lancer l'image publiée plutôt que la construire :

```bash
docker compose pull app
docker compose up -d --no-build
```

## Le serveur sur AWS (mission 2)

L'application et sa base tournent sur un seul serveur EC2, créé par un script. Le lab doit être démarré, avec des identifiants AWS valides (voir [docs/LEARNER_LAB.md](docs/LEARNER_LAB.md)).

```bash
bash scripts/server-up.sh      # crée le serveur, affiche son adresse et le chronométrage
bash scripts/server-shell.sh   # ouvre un terminal sur le serveur (Session Manager)
bash scripts/server-down.sh    # supprime le serveur, à faire en fin de séance
```

- **Chronométrage.** `server-up.sh` mesure chaque étape et le total : 1 min 44 s lors de la dernière mesure.
- **Accès.** Le pare-feu n'ouvre que le port 80. Le serveur n'a ni port SSH ni clé SSH : on l'administre par Session Manager, ce qui demande les identifiants AWS du compte. Personne d'autre que son titulaire ne peut donc l'administrer.
- **Base.** Elle reçoit un mot de passe aléatoire, généré sur le serveur, et n'est pas joignable depuis internet.

Le détail des étapes et des choix est dans [docs/MISSION2.md](docs/MISSION2.md).
