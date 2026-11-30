# INFAL200 – Expertise des infrastructures virtuelles et cloud

## Avant de commencer

Pendant cinq jours, votre équipe va jouer le rôle d'un cabinet de conseil. Votre client, une entreprise de transport, vous confie la migration de son application vers AWS. Vous allez la déployer, migrer ses données, puis défendre vos choix devant sa direction.

Vous ne trouverez pas de marche à suivre dans ce document. Vous y trouverez le contexte, les besoins du client et le calendrier. Les solutions techniques vous appartiennent, tout comme l'organisation de votre équipe et de votre dépôt. Ce qu'on vous demandera, c'est de savoir les justifier.

Vous pouvez utiliser de la documentation, des moteurs de recherche et des assistants d'IA, comme en entreprise. En contrepartie, chaque membre de l'équipe doit pouvoir expliquer n'importe quelle ligne de votre dépôt.

> En cas de doute sur une date ou un livrable, c'est ce document qui fait foi. Sa version à jour se trouve dans le dépôt modèle, à l'adresse https://github.com/infal200/infal200-lab/blob/main/docs/GUIDE.md.

## 1. Logisud

Logisud est une PME régionale de transport et de logistique. Ses agences utilisent une application maison, « Logisud Tracker », pour créer les livraisons, suivre leur statut et joindre la photo du colis remis.

L'application tourne aujourd'hui sur deux serveurs vieillissants, hébergés dans un petit datacenter : l'un pour le site web, l'autre pour la base PostgreSQL. Trois problèmes ont poussé la direction à agir. Le contrat d'hébergement se termine dans trois mois. Les pics de fin de mois saturent le serveur web, au point que les agences ne peuvent plus rien saisir pendant plusieurs heures. Enfin, personne ne sait reconstruire ces serveurs, car leur configuration n'est écrite nulle part.

La direction attend de vous une application hébergée sur AWS qui encaisse les pics sans intervention humaine, et une infrastructure qu'on puisse reconstruire à l'identique. Les données doivent être migrées sans perte, avec un plan de retour arrière. Elle veut aussi savoir à tout moment si l'application va bien, et que les coûts soient maîtrisés et justifiés.

Logisud vous mandate pour concevoir la nouvelle plateforme, la déployer et migrer les données vous-mêmes. À la fin de la mission, vous lui remettez le dossier de migration et une plateforme que son équipe interne saura reconstruire seule à partir de votre code OpenTofu, puis exploiter au quotidien.

L'équipe de développement de Logisud vous livre l'application telle quelle. Commencez par lire son [`README`](../app/README.md), qui décrit tout ce dont elle a besoin et tout ce qu'elle expose.

D'autres éléments de contexte arriveront en cours de route, et votre dossier de migration devra en tenir compte.

## 2. Les règles du jeu

### Les contraintes

Vous ne touchez pas au code de l'application. Votre travail consiste à la conditionner, la configurer, la déployer, migrer ses données et préparer son exploitation.

La plateforme est hébergée sur AWS, dans le Learner Lab d'AWS Academy, et son infrastructure se décrit avec OpenTofu.

Le Learner Lab est un vrai compte AWS, mais bridé. Vous n'avez accès qu'aux régions `us-east-1` et `us-west-2`. Vous ne pouvez pas créer d'utilisateur, de groupe ni de rôle IAM, et vous vous servirez du rôle `LabRole` et du profil d'instance `LabInstanceProfile`, déjà en place. Le compte accepte au plus 9 instances et 32 vCPU par région, des instances jusqu'à la taille `large` et des bases RDS jusqu'à `db.t3.medium`, sans Multi-AZ. Quand une limite du Learner Lab vous empêche de répondre entièrement à un besoin, faites au mieux, et expliquez ce que vous feriez sur un vrai compte.

Une session dure 4 heures. À la fin, les instances EC2 s'arrêtent et vos identifiants ne fonctionnent plus. Le fichier `docs/LEARNER_LAB.md` de votre dépôt explique comment travailler avec ces sessions. Ne cliquez jamais sur **Reset** : ce bouton efface tout votre compte, sans vous rendre le budget déjà dépensé.

Chacun de vous dispose de son propre compte, avec 50 $ de crédits. Si ce budget est épuisé, le compte est supprimé avec tout ce qu'il contient. Attention, **End Lab** arrête les instances EC2 mais pas le reste. Une base RDS, un répartiteur de charge, une passerelle NAT ou une adresse IP élastique continuent de coûter entre deux séances. Détruisez donc ce que vous avez créé à la fin de chaque séance.

Enfin, aucun identifiant AWS, aucun mot de passe d'une base déployée, aucun fichier `.env` ni aucun fichier d'état d'OpenTofu ne doit se retrouver dans le dépôt.

### Ce que vous décidez

Tout le reste vous appartient : la répartition du travail, la structure du dépôt, les outils que vous ajoutez, les services AWS et l'architecture que vous retenez. Ils doivent simplement répondre au besoin et respecter les contraintes ci-dessus. Un nouvel arrivant doit pouvoir se repérer dans votre dépôt en lisant son README.

### Ce qu'on attend de chacun

En revue comme lors de la présentation finale, les questions s'adressent à une personne précise et peuvent porter sur n'importe quelle ligne du dépôt. Répondre que c'est l'IA qui l'a écrite ne suffira pas.

Chacun committe sous son propre nom, pour que l'historique du dépôt montre qui a fait quoi. Et n'hésitez pas à aider les autres équipes, l'entraide est la bienvenue.

### Quand vous bloquez

Bloquer fait partie du travail, et savoir se débloquer est ce que ce module veut vous apprendre. Lisez le message d'erreur en entier, puis la documentation officielle de l'outil concerné. Si c'est une notion qui vous manque, le parcours Cloud Foundations a un module et souvent un lab guidé pour chaque thème, et le README du dépôt indique lequel ouvrir pour chaque mission. Si vous restez bloqués, appelez le formateur avec le message d'erreur exact et ce que vous avez déjà essayé.

### Travailler à plusieurs sur AWS

Il n'existe pas de compte AWS d'équipe. Chacun a le sien, et personne ne prête ses identifiants à un coéquipier. Ce que vous partagez, c'est le dépôt.

Chacun peut donc déployer votre code dans son propre compte pour travailler et tester, puis tout détruire en fin de séance. Pour les revues, la migration et la présentation finale, l'équipe choisit un compte qui héberge sa plateforme de référence. Seule la personne titulaire de ce compte y déploie, et toujours à partir du code poussé sur le dépôt. Vous pouvez changer de compte en cours de module, par exemple pour répartir les dépenses.

Le fichier d'état OpenTofu ne vaut que pour le compte où il a été créé, et vos identifiants expirent à chaque session. Aucun déploiement sur AWS ne peut donc partir de GitHub Actions.

Si la personne titulaire est absente le jour d'une revue, ou si son budget s'épuise, un autre membre doit pouvoir reconstruire la plateforme dans son propre compte à partir du dépôt. Mieux vaut l'avoir essayé avant d'en avoir besoin.

### Le premier matin

Le premier matin, vous formez des équipes de trois ou quatre personnes, qui resteront les mêmes jusqu'à la fin du module. Suivez ensuite le fichier `docs/ONBOARDING.md` du dépôt modèle (https://github.com/infal200/infal200-lab). Un membre de chaque équipe crée le dépôt d'équipe et y invite ses coéquipiers et le formateur. Chacun installe alors Docker, Git, la GitHub CLI, l'AWS CLI et OpenTofu, puis lance `make check` jusqu'à ce que tout soit au vert.

Vous êtes déjà inscrits à trois cours AWS Academy.

| Cours | Langue | À quoi il vous sert |
| --- | --- | --- |
| Learner Lab | Français | Votre compte AWS, pour toutes les missions |
| Cloud Foundations | Français | Des modules et des labs guidés pour combler une lacune, à suivre à votre rythme, et la préparation à AWS Certified Cloud Practitioner |
| Cloud Security Foundations | Anglais | Facultatif. Sécurité, IAM et conformité, utiles pour le dossier |

## 3. Calendrier

Les jours indiqués pour chaque mission sont des repères, pas des échéances. Avancez à votre rythme : mieux vaut finir une mission le lendemain, ou pendant l'intersession, en ayant compris ce que vous faites, que de tout boucler le jour même sans savoir l'expliquer.

Quand votre équipe estime qu'une mission est prête, demandez une revue au formateur, à n'importe quel moment de la journée. Elle dure une dizaine de minutes : vous montrez ce qui fonctionne, vous dites ce qui manque et vous expliquez vos choix. Vous pouvez regrouper plusieurs missions dans une même revue. Dites franchement ce qui manque, car une mission incomplète présentée honnêtement vaut mieux qu'une mission annoncée comme terminée qui ne l'est pas.

| Jour | Au programme |
| --- | --- |
| J1, lundi 30 novembre | Installation et accès, missions 1 et 2 |
| J2, mardi 1er décembre | Missions 3, 4 et 5 |
| J3, mercredi 2 décembre | Mission 6, début de la mission 7 |
| Intersession | Mission 7, dossier de migration et parcours Cloud Foundations, à votre rythme |
| J4, lundi 25 janvier | Reconstruction de la plateforme, missions 8 et 9 |
| J5, vendredi 29 janvier | Le matin, mission 10 et fin des missions en cours ; l'après-midi, présentations finales |

Quelques dates à ne pas manquer :

| Date | Ce qui est attendu |
| --- | --- |
| Mercredi 2 décembre, 17 h | Toutes vos ressources AWS détruites, pour qu'aucune ressource oubliée ne consomme vos crédits pendant l'intersession |
| Vendredi 15 janvier | Une première version du dossier de migration sur le dépôt, si vous voulez un retour écrit du formateur avant le 25 janvier |
| Lundi 25 janvier, 9 h | Le code de la mission 7 sur le dépôt, pour reconstruire la plateforme avant la migration |
| Vendredi 29 janvier, avant votre présentation | La version finale du dossier de migration sur le dépôt |

## 4. Les missions

Chaque mission part d'un besoin de Logisud, suivi de ce que vous devrez pouvoir montrer en revue. Pour y arriver, c'est à vous de voir.

### Mission 1 : conteneuriser l'application (jour 1, matin)

Installer l'application sur un poste prend des heures, et personne ne peut garantir que ce qui tourne en production est bien ce qui a été testé. Logisud voudrait pouvoir lancer l'application et sa base n'importe où, en une seule commande, avec les données actuelles, et que l'application reparte d'elle-même si elle s'arrête. Elle voudrait aussi une image unique, sûre et légère, qu'on puisse déployer telle quelle dans le cloud.

En revue, montrez l'application qui tourne sur vos postes avec les données du dump, qui retrouve ses données et ses photos après un redémarrage, et qui repart seule quand son processus s'arrête. Votre image doit être publiée dans un registre d'où vos serveurs pourront la récupérer.

### Mission 2 : un serveur dans le cloud (jour 1, après-midi)

Avant d'aller plus loin, la direction veut voir l'application tourner sur AWS dans une configuration aussi simple que possible, avec l'application et sa base sur un seul serveur. Elle ne veut plus jamais dépendre d'un serveur que personne ne sait reconstruire.

En revue, l'application doit répondre sur AWS. Vous devez pouvoir recréer un serveur identique avec un script versionné, et savoir combien de temps cela prend. Personne d'autre que vous ne doit pouvoir administrer ce serveur.

### Mission 3 : le réseau (jour 2, matin)

Dans le datacenter, la base n'était joignable que depuis le serveur web, derrière un pare-feu. Logisud attend au moins le même niveau d'isolement sur AWS. La plateforme doit aussi survivre à la perte d'une zone de disponibilité.

En revue, présentez un schéma de votre réseau avec les plages d'adresses et les flux autorisés. Vous devrez savoir le rapprocher de ce que vous connaissez déjà, les VLAN, les routeurs et les pare-feu.

### Mission 4 : l'élasticité (jour 2, après-midi)

Les pics de fin de mois sont la principale raison de cette migration. L'application doit encaisser une montée en charge sans que personne n'intervienne, puis revenir à sa taille normale. Elle doit aussi continuer de répondre si un serveur tombe.

En revue, montrez un test de charge qui fait grandir puis rétrécir la plateforme, chiffres et durées à l'appui. L'application sait simuler une charge sur le processeur : voyez son README.

### Mission 5 : le serverless (jour 2, fin d'après-midi)

Chaque soir de semaine, le directeur des opérations veut recevoir les chiffres de la journée : le nombre de livraisons effectuées dans la journée, et celles encore en cours ou en incident. Un e-mail ou un message dans un outil de discussion lui conviennent, tant qu'il n'a rien à aller chercher. Il ne veut pas d'un serveur de plus à maintenir pour ça.

Ces chiffres sont déjà disponibles dans la base, et par l'API de l'application (`GET /api/stats`, décrite dans son README).

En revue, déclenchez le rapport à la demande et montrez ce qu'il produit. Ce sera encore mieux s'il part tout seul chaque soir de semaine, à heure fixe, et qu'il arrive vraiment chez son destinataire.

### Mission 6 : les données managées (jour 3, matin)

Logisud ne veut plus gérer elle-même un serveur de base de données. Les sauvegardes, les mises à jour et les pannes doivent devenir l'affaire du fournisseur.

Les photos des colis remis sont aujourd'hui stockées sur le disque du serveur web. Logisud aimerait les stocker dans le cloud. Passé un mois, elles ne sont presque plus consultées, et passé un an, on peut les supprimer.

En revue, l'application doit utiliser une base managée qu'on ne peut pas joindre depuis internet, et stocker ses photos dans le cloud.

### Mission 7 : l'infrastructure en code (jour 3, après-midi, à terminer pendant l'intersession)

Personne ne savait reconstruire les anciens serveurs. Cette fois, la plateforme doit pouvoir être reconstruite entièrement à partir de votre dépôt, puis détruite sans laisser de trace ni de facture.

En revue, en partant d'un compte vide, votre code doit reconstruire une plateforme qui fonctionne, sans aucune étape manuelle, puis la détruire entièrement.

### Mission 8 : la migration (jour 4, matin)

C'est le jour de la bascule. Les données de production, c'est-à-dire la base et les photos des colis (`app/data/` dans votre dépôt), doivent arriver sur la nouvelle plateforme sans perte, et sans que la base soit exposée à internet. Les agences ne doivent rien perdre de ce qu'elles auront saisi avant la bascule.

La direction veut un plan qu'elle puisse suivre étape par étape. Rédigez-le dans un fichier Markdown de votre dépôt, par exemple `docs/migration.md`, qui donne :

- ce qui doit être prêt avant le jour de la bascule ;
- les étapes dans l'ordre, avec qui fait quoi et combien de temps chacune prend ;
- ce qu'on vérifie après chaque étape ;
- les critères qui décident de poursuivre ou de revenir en arrière ;
- la marche à suivre pour revenir en arrière.

En revue, déroulez ce plan, puis montrez les données en place avec la preuve qu'il n'en manque aucune, photos comprises.

### Mission 9 : l'observabilité (jour 4, après-midi)

L'équipe d'exploitation veut savoir à tout moment si l'application va bien, et être prévenue avant les agences quand ce n'est pas le cas. Les développeurs veulent la même visibilité sur leur poste, avec l'environnement local de la mission 1.

L'application fournit déjà de quoi l'observer : deux points de santé (`/health/live` et `/health/ready`), des journaux au format JSON sur sa sortie standard, et des métriques au format Prometheus sur `/metrics`.

| Métrique | Type | Ce qu'elle mesure |
| --- | --- | --- |
| `http_requests_total` | compteur | Requêtes reçues, par méthode, route et code de réponse |
| `http_request_duration_seconds` | histogramme | Durée des requêtes, par méthode et route |
| `logisud_deliveries` | jauge | Nombre de livraisons, par statut |
| `logisud_database_ready` | jauge | 1 quand la base répond, 0 sinon |

AWS mesure aussi beaucoup de choses de son côté, sur le répartiteur de charge, les instances ou la base.

En revue, montrez un tableau de bord en local et un autre sur AWS, qui se recréent avec la plateforme plutôt qu'être refaits à la main, et dites ce que chaque graphique permet de voir. Provoquez ensuite une vraie panne, par exemple en arrêtant une instance ou en coupant l'accès à la base, et montrez l'alerte qui arrive.

### Mission 10 : FinOps (jour 5, matin)

La direction veut savoir combien la plateforme coûtera chaque mois, et comment ce coût se compare à celui d'un hébergeur européen comme OVHcloud. Elle attend aussi vos propositions pour le réduire.

En revue, présentez une estimation mensuelle dont vous citez les sources, la comparaison, et des économies chiffrées dont une partie est déjà appliquée dans votre code. Expliquez aussi ce que vous avez consommé jusqu'ici sur le budget du Learner Lab.

## 5. Le dossier de migration

Ce dossier s'adresse à la direction de Logisud, qui doit pouvoir prendre sa décision en le lisant. Expliquez-y ce que vous recommandez et pourquoi, ce que cela coûte, comment se déroule la bascule et comment revenir en arrière. Dites aussi quels risques subsistent et comment la plateforme sera exploitée au quotidien. Le dossier doit tenir compte de tous les éléments de contexte communiqués pendant le module.

La forme est libre, dans la limite de quinze pages, et le dossier vit dans votre dépôt. Si vous en poussez une première version d'ici le vendredi 15 janvier, le formateur vous fera un retour écrit avant le 25 janvier. La version finale accompagne votre présentation du 29 janvier.

## 6. La présentation finale

Le vendredi 29 janvier après-midi, chaque équipe présente son travail à la direction de Logisud. Vous avez 10 minutes pour présenter et faire une démonstration en direct sur votre plateforme, puis 5 minutes pour répondre aux questions. Elles peuvent venir du formateur comme des autres étudiants, et s'adresser à chacun d'entre vous. Il n'y a pas de note : c'est l'occasion de défendre vos choix comme devant un vrai client.

## 7. Certification

La certification AWS Certified Cloud Practitioner valide les bases du cloud AWS. Le parcours Cloud Foundations, auquel vous êtes inscrits sur AWS Academy, y prépare. Le module ne prévoit pas de temps pour cela : si elle vous intéresse, suivez le parcours à votre rythme et passez l'examen de votre côté.
