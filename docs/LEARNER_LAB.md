# Le Learner Lab d'AWS Academy

## Ouvrir le lab

Dans AWS Academy, ouvrez le cours Learner Lab, puis le module **Lancer l'atelier pour étudiants de l'AWS Academy**. La barre du lab reste en anglais. Vous y trouvez les boutons **Start Lab**, **End Lab**, **AWS Details**, **Readme** et **Reset**, le lien **AWS** qui ouvre la console, le minuteur de la session et le compteur de budget.

## Les identifiants

Le Learner Lab vous donne des identifiants temporaires, valables uniquement pendant la session en cours.

Vous les trouvez sous **AWS Details**, **AWS CLI**. Rangez-les dans le fichier d'identifiants AWS standard de votre poste, `~/.aws/credentials`, où l'AWS CLI, OpenTofu et les SDK AWS les lisent sans autre réglage. La commande `aws sts get-caller-identity` vous dit s'ils fonctionnent. Quand elle échoue, copiez-les à nouveau.

Ne les collez jamais dans un fichier de ce dépôt, et ne les prêtez pas à un coéquipier. La section 2 du [guide](GUIDE.md) explique comment l'équipe travaille sans compte partagé.

## Les sessions

Une session dure 4 heures. À la fin, les identifiants cessent de fonctionner et les instances EC2 s'arrêtent, puis redémarrent au prochain **Start Lab**. Tout le reste peut continuer de tourner, bases RDS comprises.

Choisir à nouveau **Start Lab** avant que le minuteur n'atteigne 0:00 le remet à 4 heures. Prenez l'habitude de le faire au début de chaque demi-journée.

Un groupe Auto Scaling considère une instance arrêtée comme défaillante et cherche à la remplacer. Ne laissez donc pas une plateforme tourner au-delà de la fin d'une session.

Ne choisissez jamais **Reset**. Ce bouton efface définitivement tout votre compte, sans vous rendre le budget déjà dépensé.

## Les limites

| Limite | Ce que cela veut dire pour vous |
| --- | --- |
| Régions `us-east-1` et `us-west-2` uniquement | Travaillez dans `us-east-1` |
| Impossible de créer des utilisateurs, des groupes ou des rôles IAM | Servez-vous du rôle `LabRole` et du profil d'instance `LabInstanceProfile`, déjà en place |
| 9 instances et 32 vCPU au plus par région | Limitez vos groupes Auto Scaling à 6 instances |
| 20 instances lancées en même temps désactivent le compte | Surveillez tout groupe Auto Scaling ou script qui lance des instances en boucle |
| Types d'instance jusqu'à `large` | `t3.micro` ou `t3.small` suffisent |
| RDS jusqu'à `db.t3.medium`, sans Multi-AZ | `db.t3.micro` dans une seule zone suffit |
| 50 $ de crédits par étudiant | Chacun a son propre compte et son propre budget, affiché sous la forme « Used $X of $50 ». Si ce budget est épuisé, le compte est supprimé avec tout ce qu'il contient |
| Une paire de clés `vockey` existe déjà dans `us-east-1` | Sa clé privée se trouve sous **AWS Details** |
| Le compte contient déjà des ressources du Learner Lab : fonctions Lambda, règles EventBridge, rôles | N'y touchez pas, même pour faire le ménage : le lab en a besoin |
| D'autres restrictions ne sont écrites nulle part | Un outil comme OpenTofu peut échouer là où la console réussit. Lisez bien les messages d'erreur. |

## Le budget

**End Lab** arrête les instances EC2, mais les bases RDS, les répartiteurs de charge, les passerelles NAT et les adresses IP élastiques continuent de tourner, et de coûter des crédits entre deux séances. Avant de partir :

1. Lancez `tofu destroy` dès que votre infrastructure est décrite en code. Avant cela, supprimez vos ressources à la main.
2. Vérifiez dans la console qu'il ne reste ni instance, ni répartiteur de charge, ni base de données, ni passerelle NAT, ni adresse IP élastique.
3. Regardez le budget restant sur la page du Learner Lab, en gardant en tête qu'il n'est pas mis à jour en temps réel (entre 6 et 8 heures de délai).
