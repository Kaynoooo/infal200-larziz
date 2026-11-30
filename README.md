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
