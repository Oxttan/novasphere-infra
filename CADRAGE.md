# Fiche de cadrage (séance 8)

> À compléter par l'équipe puis faire valider par l'intervenant **avant le premier plan**.
> Recopier ici la version validée.

## Équipe

| Membre | Rôle |
|---|---|
| _Nom Prénom_ | Référent Git |
| _Nom Prénom_ | Référent AWS (son Learner Lab porte toute l'infrastructure) |
| _Nom Prénom_ | Suppléant AWS |
| _Nom Prénom_ | |

## Contexte métier

NovaSphere est une plateforme interne qui publie la page d'état de ses services.
Elle doit être disponible en deux environnements, `dev` pour valider les changements et `prod` pour les utilisateurs.
Chaque environnement doit résister à la perte d'une instance ou d'une zone de disponibilité.
Les déploiements passent uniquement par une chaîne relue et approuvée.
Le secret applicatif de chaque environnement ne doit être connu de personne et ne jamais apparaître en clair.

## Ce que servent les instances

Une page HTML servie par nginx sur `/`, qui affiche l'environnement, un message, l'instance et sa zone,
et la preuve de lecture du secret (« Secret chargé : oui » + empreinte sha256 tronquée), jamais sa valeur.

## Extension choisie

**Tests de module** : `terraform test` sur le module `terraform-aws-webstack`, exécuté dans la CI du module.
Exige : Terraform ≥ 1.7 (`mock_provider`). Aucune ressource AWS supplémentaire, aucun coût, aucune NAT Gateway.

## Ce que l'équipe écarte, et pourquoi

- HTTPS : pas de domaine dans le lab, et ACM pas forcément autorisé.
- Base de données RDS : coût et temps de création, hors besoin d'une page d'état.
- NAT Gateway et subnets privés : coût horaire, sans gain de sécurité ici (SG web fermé à l'ALB).
- Workspaces : interdits par le cahier des charges.

## Validation

Validée par l'intervenant le : ____ / ____ / ______
