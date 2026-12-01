# Règles d'équipe

## Projet réalisé seul : écarts assumés

Le projet est mené par une seule personne (Oxttan), qui est à la fois référent Git et référent AWS.
GitHub interdit d'approuver sa propre pull request, d'où trois adaptations, à faire valider par l'intervenant :

- protection de `main` : pull request obligatoire, mais **0 approbation requise** (sinon aucun merge possible) ;
- environnement `prod` : le relecteur requis est l'auteur lui-même (`Prevent self-review` désactivé) ;
- la relecture consiste à lire le plan posté en commentaire **avant** de merger, puis à relire le plan de prod avant d'approuver.

Les autres protections restent actives et s'appliquent aussi à l'administrateur : pas de push direct sur `main`,
pas de force-push, prod déployable uniquement depuis `main`.

## Git

- On ne pousse **jamais** directement sur `main` : une branche par changement, nommée `type/sujet`
  (`feat/page-message`, `fix/sg-egress`, `docs/readme`).
- Travail par branches dans le dépôt d'équipe, **jamais par fork** (un fork ne reçoit pas les secrets).
- Chacun commite depuis son poste, sous son propre nom et son propre e-mail Git.
- Messages de commit : `type: description courte` (`feat`, `fix`, `docs`, `ci`, `refactor`, `test`).
- Une pull request = un sujet. Elle est relue et approuvée par **un autre membre** avant le merge.
- Le relecteur lit le **plan posté en commentaire** : un `destroy` inattendu bloque la PR.

## Terraform

- Avant chaque push : `terraform fmt -recursive` et `terraform -chdir=envs/dev validate`.
- Jamais d'`apply` à la main sur l'infrastructure partagée : seule la CI applique.
  Exceptions : destruction de fin de session et diagnostic, sur le poste du référent AWS ou en sa présence.
- `envs/dev` et `envs/prod` restent **identiques** hormis la clé du backend : toute différence passe par une variable.
- Le module d'équipe évolue par un **nouveau tag** (`v1.1.0`…), jamais en déplaçant un tag existant.
  On monte d'abord la version dans `envs/dev`, puis dans `envs/prod` dans la même PR une fois le plan relu.

## Secrets

- Aucun secret dans le code, les commits, les tickets, le chat d'équipe ou les captures d'écran.
- Jamais de `terraform.tfvars` ni de `*.tfstate` commité.
- Si un secret fuit : le signaler immédiatement, le régénérer (`scripts/ci-secrets.sh --init-app-secrets`
  puis incrémenter `app_secret_version`), et réécrire l'historique si nécessaire.

## Learner Lab

- Le référent AWS lance `scripts/ci-secrets.sh` à chaque Start Lab.
- **Fin de session = destruction** (voir README, section 8). Personne ne part en laissant un ALB allumé.
