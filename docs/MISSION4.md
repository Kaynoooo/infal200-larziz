# Mission 4 : l'élasticité

Les pics de fin de mois sont la principale raison de la migration. L'application doit encaisser une montée en charge sans que personne n'intervienne, revenir ensuite à sa taille normale, et continuer de répondre si un serveur tombe.

**État :** construit en OpenTofu dans [`infra/server.tf`](../infra/server.tf), testé dans le Learner Lab le 2 décembre 2026.

## Ce qui a été construit

| Élément | Rôle |
| --- | --- |
| Modèle de serveur (`aws_launch_template.app`) | Ce que l'Auto Scaling lance à chaque ajout : Ubuntu 24.04, `t3.small`, script de démarrage `app-user-data.sh.tftpl`, IMDSv2, mesure du processeur chaque minute |
| Groupe Auto Scaling `logisud-app` | Garde entre 2 et 6 serveurs, répartis sur App a et App b, et les inscrit lui-même dans le répartiteur de charge |
| Règle de suivi de cible (`aws_autoscaling_policy.cpu`) | Maintient le processeur moyen du groupe autour de 50 % : ajoute des serveurs au-dessus, en retire en dessous |
| Contrôle de santé ELB | Un serveur que le répartiteur juge malade (`/health/ready`) est remplacé automatiquement |
| `load_test` | Ouvre `POST /api/load/cpu` seulement pendant un test de charge |
| [`scripts/load-test.sh`](../scripts/load-test.sh) | Envoie la charge, relève l'état du groupe toutes les 30 s, résume les durées |

Le minimum de 2 serveurs garde un serveur par zone : si une zone ou un serveur tombe, l'autre répond pendant que le groupe en relance un. Le maximum de 6 reste sous le plafond de 9 instances du Learner Lab.

## Comment ça marche

1. Chaque serveur envoie son taux d'utilisation du processeur à CloudWatch, chaque minute.
2. La règle compare la moyenne du groupe à la cible de 50 %. Au-dessus pendant 3 minutes, elle calcule combien de serveurs il faudrait pour revenir à 50 % et relève la capacité voulue du groupe.
3. Le groupe lance les serveurs manquants à partir du modèle. Chacun installe Docker, télécharge l'image et démarre l'application, qui lit la base RDS partagée.
4. Le répartiteur ne lui envoie du trafic qu'une fois `/health/ready` en bonne santé.
5. Quand la charge retombe, la règle attend 15 minutes de processeur bas avant de retirer des serveurs, pour ne pas supprimer de serveurs pendant une simple accalmie. Le répartiteur cesse de leur envoyer des requêtes (30 s) avant qu'ils soient supprimés.

## Reproduire le test

Depuis `infra/`, avec des identifiants AWS valides :

```bash
tofu apply -var load_test=true     # ouvre POST /api/load/cpu sur les serveurs
cd ..
bash scripts/load-test.sh 10 8     # 10 min de charge, 8 requêtes de calcul en parallèle
cd infra && tofu apply             # referme l'endpoint de charge (ou tofu destroy)
```

Chaque requête occupe un processeur pendant 2 s. Le relevé complet est enregistré dans `docs/mission4-load-test-<date>.csv`.

## Résultats du test du 2 décembre 2026

Conditions : plateforme reconstruite de zéro par `tofu apply` (16 min 46 s), 8 requêtes de calcul en parallèle pendant 10 minutes, cible de 50 %. Relevé complet : [`mission4-load-test-20261202-0927.csv`](mission4-load-test-20261202-0927.csv).

| Temps | Serveurs voulus | En service | Sains | CPU moyen | Ce qui se passe |
| --- | --- | --- | --- | --- | --- |
| 0 à 3 min 32 | 2 | 2 | 2 | 83 à 91 % | Les 2 serveurs sont saturés |
| 4 min 13 | **4** | 2 | 2 | 91 % | L'Auto Scaling demande 2 serveurs de plus |
| 5 min 34 | 4 | 4 | **4** | 88 % | Les 2 nouveaux serveurs reçoivent du trafic |
| 7 min 35 | **6** | 6 | 4 | 61 % | Encore au-dessus de la cible : il monte au maximum |
| 8 min 56 | 6 | 6 | **6** | 61 % | 6 serveurs sains, le processeur se rapproche de 50 % |
| 10 min | 6 | 6 | 6 | 53 % | Fin de la charge |
| 11 min 45 | 6 | 6 | 6 | 5 % | Le processeur est retombé |
| 26 min 10 | **5** | 5 | 5 | 2 % | Premier serveur retiré, 16 min après la fin de la charge |
| 28 min 52 | **2** | 2 | 2 | 2 % | Retour à la taille normale |

| Mesure | Valeur |
| --- | --- |
| Délai avant le premier ajout de serveurs | 4 min 13 s après le début de la charge |
| Délai entre la décision et des serveurs qui reçoivent du trafic | 1 min 20 s environ |
| Taille maximale | 6 serveurs, tous sains à 8 min 56 s |
| Retour à 2 serveurs | 18 min 52 s après la fin de la charge |
| Requêtes de calcul | 2 000 envoyées, 1 999 réussies (99,95 %) |
| Temps de réponse de `GET /api/stats` pendant le test | 245 à 891 ms, 280 ms la plupart du temps |

L'application est restée disponible pendant toute la montée et toute la descente.

## Lecture des résultats

- **Avant le premier ajout (4 min 13 s)** : la règle attend 3 mesures d'une minute au-dessus de la cible, pour ne pas réagir à un pic de quelques secondes. Le processeur n'a dépassé 50 % qu'à partir de la 2e minute.
- **Deux étapes de montée** : à 4 serveurs, le processeur restait à 88 %, au-dessus de la cible. La règle a donc ajouté deux serveurs de plus, jusqu'au maximum.
- **1 min 20 s pour un nouveau serveur** : démarrage de la machine, installation de Docker, téléchargement de l'image, puis deux contrôles de santé réussis du répartiteur.
- **Descente lente (16 min avant le premier retrait)** : c'est le comportement prévu de la règle de suivi de cible, prudente à la baisse. Elle retire ensuite un serveur par minute environ.

## Réglages possibles

- `cpu_target` : une cible plus basse (40 %) ajoute des serveurs plus tôt, une cible plus haute (70 %) coûte moins cher mais laisse moins de marge.
- Une descente plus rapide demanderait une règle par paliers avec ses propres alarmes CloudWatch, au prix de retraits plus fréquents.
- Une image de serveur préparée à l'avance (Docker et l'image de l'application déjà installés) réduirait le délai d'arrivée d'un nouveau serveur.

## À savoir avec le Learner Lab

- **End Lab** arrête les serveurs : le groupe les considère alors comme défaillants et cherche à les remplacer. Lancez `tofu destroy` avant la fin de chaque séance.
- 6 serveurs au plus ; 20 instances lancées en même temps désactiveraient le compte.
- Laissez `load_test` à `false` en dehors des tests : l'endpoint de charge permettrait à n'importe qui de faire grandir la plateforme, donc la facture.
