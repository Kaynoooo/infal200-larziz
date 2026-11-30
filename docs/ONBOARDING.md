# Prise en main

Cette prise en main suit l'ouverture du module, le premier matin, et prend environ une heure. Un membre de chaque équipe crée le dépôt à l'étape 2, et chacun fait les autres étapes sur son propre poste. Vous avez terminé quand `make check` n'affiche plus que des lignes `OK`.

## 1. Les comptes

Il vous faut un compte GitHub gratuit. Si GitHub vous demande d'activer l'authentification à deux facteurs, faites-le.

Vous êtes déjà inscrits à trois cours AWS Academy : Learner Lab, Cloud Foundations et Cloud Security Foundations.
Ouvrez le Learner Lab une première fois, comme l'explique [LEARNER_LAB.md](LEARNER_LAB.md).

## 2. Créer le dépôt de l'équipe

Un seul membre de l'équipe s'en charge.

1. Ouvrez le dépôt modèle, https://github.com/infal200/infal200-lab, puis choisissez **Use this template** et **Create a new repository**.
2. Gardez votre propre compte comme propriétaire. Nommez le dépôt `infal200-<equipe>`, avec le nom de votre équipe en minuscules, sans accent ni espace, et rendez-le public.
3. Dans le nouveau dépôt, ouvrez **Settings**, **Collaborators**, **Add people**, puis invitez chacun de vos coéquipiers et le formateur, qui vous donnera son identifiant GitHub en cours.
4. Envoyez l'adresse du dépôt au formateur.

Chaque personne invitée accepte depuis l'e-mail que GitHub lui envoie, ou à l'adresse `https://github.com/<proprietaire>/infal200-<equipe>/invitations`.

## 3. Installer les outils

Sous Windows, travaillez dans WSL. Dans PowerShell lancé en administrateur, exécutez `wsl --install`, redémarrez, puis ouvrez **Ubuntu** depuis le menu Démarrer. Tapez toutes les commandes de ce guide dans le terminal Ubuntu et installez-y les outils ci-dessous, sauf Docker Desktop, qui s'installe sous Windows. Dans ses réglages, activez **Resources**, **WSL integration** pour Ubuntu. Gardez le dépôt dans votre dossier personnel Ubuntu, pas sous `/mnt/c`, et ouvrez-le dans VS Code avec `code .` depuis Ubuntu.

| Outil | Téléchargement |
| --- | --- |
| Git | https://git-scm.com/downloads |
| GitHub CLI | https://cli.github.com |
| Docker Desktop, ou Docker Engine sous Linux | https://docs.docker.com/get-started/get-docker/ |
| AWS CLI v2 | https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html |
| OpenTofu 1.8 ou plus récent | https://opentofu.org/docs/intro/install/ |
| Make | Souvent déjà présent ; sous Ubuntu, `sudo apt install make` |
| Un éditeur de code, par exemple VS Code | https://code.visualstudio.com |

> Si WSL n'est pas possible sur votre poste, Git Bash, installé avec Git pour Windows, convient aussi. Installez alors la version Windows de chaque outil, et lancez `bash scripts/check.sh` partout où ce guide indique `make check`.

## 4. Se connecter à GitHub et cloner le dépôt

```bash
git config --global user.name "Prénom Nom"
git config --global user.email "vous@example.com"
gh auth login
gh repo clone <proprietaire>/infal200-<equipe>
cd infal200-<equipe>
```

Utilisez une adresse e-mail enregistrée sur votre compte GitHub, sinon vos commits ne vous seront pas attribués. Quand `gh auth login` vous pose ses questions, choisissez **GitHub.com** et **HTTPS**, acceptez d'authentifier Git avec vos identifiants GitHub, puis connectez-vous par le navigateur.

## 5. Les identifiants AWS

1. Dans le Learner Lab, choisissez **Start Lab**, puis **AWS Details**, et **Show** à côté de **AWS CLI**.
2. Copiez tout le bloc dans `~/.aws/credentials`, en créant le dossier `~/.aws` s'il n'existe pas. Dans WSL, `~` désigne votre dossier personnel Ubuntu, pas celui de Windows.
3. La première fois seulement, réglez la région avec `aws configure set region us-east-1`.

Ces identifiants expirent avec la session du lab. Copiez-les à nouveau chaque fois qu'une commande AWS se plaint d'identifiants absents ou expirés. Ils n'appartiennent qu'à vous : ils ne vont jamais dans le dépôt ni dans les secrets GitHub, et vous ne les prêtez pas à un coéquipier. La section 2 du [guide](GUIDE.md) explique comment l'équipe travaille sans compte partagé.

## 6. Vérifier votre poste

Depuis la racine du dépôt de votre équipe :

```bash
make check
```

Chaque ligne `FAIL` vous dit quoi faire. Corrigez, relancez la vérification, et recommencez jusqu'à ce que tout soit `OK`.

## En cas de problème

| Symptôme | Cause probable |
| --- | --- |
| `Permission denied` ou `403` au moment de pousser | L'invitation n'est pas encore acceptée, ou vous avez cloné le modèle au lieu du dépôt de votre équipe |
| `Repository not found` au moment de cloner | L'invitation n'est pas encore acceptée, ou le propriétaire ou le nom du dépôt contient une faute de frappe |
| Vos commits ne sont pas reliés à votre profil GitHub | Votre `user.email` ne fait pas partie des adresses listées sur GitHub, dans **Settings**, **Emails** |
| `ExpiredToken` ou `Unable to locate credentials` | La session du lab est terminée : choisissez **Start Lab** et copiez à nouveau les identifiants |
| `Cannot connect to the Docker daemon` | Docker ne tourne pas |
| `docker: command not found` dans WSL | Docker ne tourne pas, ou son intégration WSL est désactivée pour Ubuntu |
| `make: command not found` | Make n'est pas installé : `sudo apt install make` |
