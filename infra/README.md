# infra

Ce dossier accueille le code OpenTofu de l'équipe.

Vous pouvez commencer à l'écrire dès la mission 2, ou construire d'abord à la main et passer au code ensuite. À la revue de la mission 7, `tofu apply` lancé depuis ce dossier doit reconstruire toute la plateforme dans un compte Learner Lab vide, et `tofu destroy` doit tout supprimer.

Le fichier d'état, le dossier `.terraform/` et les fichiers `.tfvars` ne vont jamais dans Git : le `.gitignore` racine les en tient déjà à l'écart. Vous pouvez committer un fichier `.tfvars.example` pour montrer quelles valeurs sont attendues.

L'organisation des fichiers dans ce dossier vous appartient. Remplacez ce README par un autre qui explique votre découpage et la façon de déployer.
