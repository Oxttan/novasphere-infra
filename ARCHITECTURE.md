# Architecture

## Schéma

```
                         Internet
                            │  HTTP :80
                ┌───────────▼────────────┐
                │  ALB  (SG alb : 80 ← 0.0.0.0/0)
                │  listener 80 → target group (health check GET /)
                └──────┬──────────────┬──┘
     VPC 10.0.0.0/16   │ :80          │ :80      (SG web : 80 ← SG alb uniquement, pas de 22)
   ┌───────────────────┼──────────────┼──────────────────────────────┐
   │  subnet public AZ a               subnet public AZ b           │
   │  ┌──────────────┐                ┌──────────────┐              │
   │  │ EC2 (ASG)    │                │ EC2 (ASG)    │  min 2, health_check_type = ELB
   │  │ nginx        │                │ nginx        │  Launch Template : IMDSv2, AL2023
   │  └──────┬───────┘                └──────┬───────┘              │
   │         └──── HTTPS :443 sortant ───────┘ via Internet Gateway  │
   └──────────────────────────┬──────────────────────────────────────┘
                              ▼
          SSM Parameter Store  /novasphere/<env>/app_secret  (SecureString)
          lu au démarrage grâce à LabInstanceProfile

   GitHub Actions ──(identifiants de session du lab)──► S3 novasphere-tfstate-<compte>
                                                         novasphere/dev/terraform.tfstate
                                                         novasphere/prod/terraform.tfstate
                                                         (+ .tflock, verrou natif)
```

`dev` et `prod` sont deux copies complètes et indépendantes de ce schéma (deux VPC, deux ALB, deux states).

## Décisions et alternatives écartées

| Décision | Alternative écartée | Raison |
|---|---|---|
| Répertoires `envs/dev` et `envs/prod` | Workspaces Terraform | Interdits par le cahier des charges ; un répertoire par environnement rend le backend et l'environnement visibles dans l'arborescence et évite d'appliquer sur le mauvais workspace. |
| Verrou `use_lockfile = true` | Table DynamoDB | Verrou natif S3 depuis Terraform 1.10 ; une ressource de moins à créer et à payer. |
| Nom du bucket passé à `terraform init -backend-config` | Nom en dur dans `backend.tf` | Le bucket dépend du lab du référent ; le suppléant peut redéployer sans modifier le code. |
| Module d'équipe dans son propre dépôt, appelé par tag | Module local `./modules` | Exigé ; garantit que dev et prod utilisent strictement la même version, et qu'une évolution passe d'abord par un nouveau tag. |
| VPC du registre `terraform-aws-modules/vpc/aws` | VPC écrit à la main | Exigé ; module maintenu et éprouvé. |
| Subnets publics, pas de NAT Gateway | Instances en subnet privé + NAT | Une NAT coûte environ 0,045 $/h par zone ; le SG des instances n'accepte de toute façon que l'ALB. |
| Script d'amorçage (nginx + lecture du secret) | AMI Packer | Plus simple, reproductible, lisible ; l'AMI préconstruite n'est pas l'extension choisie. |
| Amazon Linux 2023 | Ubuntu | AWS CLI préinstallée, pas besoin d'installer quoi que ce soit pour lire Parameter Store. |
| Règles SG en ressources séparées | Blocs `ingress`/`egress` en ligne | Évite le cycle ALB ↔ web ; forme recommandée par le provider. |
| `instance_refresh` sur l'ASG | Remplacement manuel des instances | Un changement du Launch Template (ex. message de la page) se déploie seul, sans coupure, par la CI. |
| Secret en `value_wo` + variable `ephemeral` | `value` classique | La valeur n'est jamais écrite dans le plan ni dans le state. |
| Secret généré par `openssl rand` directement dans GitHub | Secret choisi et tapé par un membre | Personne ne connaît la valeur, rien à fuiter. |
| Apply de prod refait un plan après approbation | Plan de prod en artefact | Les artefacts d'un dépôt public sont téléchargeables ; refaire le plan dans le job protégé évite de publier un plan. |

## Extension choisie : tests de module

`terraform test` sur le module `terraform-aws-webstack`, exécuté dans sa CI (`.github/workflows/ci.yml`).
Les tests utilisent `mock_provider "aws"` : ils ne demandent aucun identifiant et ne créent rien, ce qui
les rend compatibles avec le Learner Lab et rapides (quelques secondes).

Ce qu'ils vérifient :

- IMDSv2 exigé, `health_check_type = "ELB"`, ASG d'au moins 2 instances ;
- le SG des instances ne s'ouvre qu'au SG de l'ALB, sans CIDR et sans port 22 ;
- le script de démarrage d'un environnement lit le chemin du secret de cet environnement ;
- les validations refusent un environnement inconnu, un seul subnet, `min_size < 2`.

Doc : https://developer.hashicorp.com/terraform/language/tests
