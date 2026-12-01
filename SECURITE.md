# Sécurité

## Où vivent les secrets

| Secret | Où il vit | Où il ne doit jamais être |
|---|---|---|
| Identifiants de session du lab (`AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN`) | `~/.aws/credentials` du référent ; secrets du dépôt GitHub | code, historique Git, logs (GitHub masque les secrets) |
| Secret applicatif `dev` | secret GitHub `DEV_APP_SECRET` → `TF_VAR_app_secret` → SSM `/novasphere/dev/app_secret` (SecureString) → `/etc/novasphere/app_secret` (600, root) sur les instances dev | code, state, plan, script de démarrage, page web, logs, instances prod |
| Secret applicatif `prod` | idem avec `PROD_APP_SECRET` et `/novasphere/prod/app_secret` | idem, et instances dev |

Mécanismes qui garantissent l'absence du secret :

- **Variable `ephemeral = true`** : Terraform refuse de l'écrire dans le plan ou le state.
- **`value_wo` (write-only)** sur `aws_ssm_parameter` : la valeur est transmise à AWS puis oubliée ; seul `value_wo_version` est stocké.
- **Le script de démarrage ne reçoit que le chemin** du paramètre (`templatefile`), jamais la valeur ; pas de `set -x`.
- **La page n'affiche que** « Secret chargé : oui » et une empreinte `sha256sum | cut -c1-8`.
- **Chaque environnement ne passe que son propre secret** (`matrix.env == 'prod' && PROD_APP_SECRET || DEV_APP_SECRET`).
- **`.gitignore`** : `*.tfstate*`, `*.tfvars`, `*.pem`, `.env`, `.terraform/`.
- **Secrets générés aléatoirement** dans GitHub par `scripts/ci-secrets.sh --init-app-secrets` : personne ne les connaît.

Vérification à refaire avant le gel :

```bash
terraform -chdir=envs/dev state pull | grep -c "<début du secret>"   # doit afficher 0
git log -p | grep -i "secret_access_key\|session_token"             # ne doit rien trouver de réel
```

## Politique IAM idéale de l'instance

Le Learner Lab interdit de créer un rôle : les instances utilisent `LabInstanceProfile` (rôle `LabRole`,
beaucoup trop large). Sur un compte classique, le rôle de l'instance **dev** aurait seulement :

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "LireSonSecret",
      "Effect": "Allow",
      "Action": "ssm:GetParameter",
      "Resource": "arn:aws:ssm:us-east-1:<ACCOUNT_ID>:parameter/novasphere/dev/*"
    },
    {
      "Sid": "DechiffrerAvecLaCleSSM",
      "Effect": "Allow",
      "Action": "kms:Decrypt",
      "Resource": "arn:aws:kms:us-east-1:<ACCOUNT_ID>:key/<id-de-la-cle-aws/ssm>",
      "Condition": {
        "StringEquals": { "kms:ViaService": "ssm.us-east-1.amazonaws.com" }
      }
    }
  ]
}
```

plus la politique gérée `AmazonSSMManagedInstanceCore` pour Session Manager.
Le rôle **prod** est identique avec `parameter/novasphere/prod/*` : une instance dev ne peut pas lire le secret de prod.

## Authentification de la CI : écart avec OIDC

| | Learner Lab (ce projet) | Compte AWS classique |
|---|---|---|
| Mécanisme | 3 identifiants de session copiés dans les secrets du dépôt | Fédération OIDC GitHub → rôle IAM |
| Secret AWS stocké dans GitHub | Oui (expire après 4 h) | Aucun |
| Durée de vie | 4 h, recopie à chaque Start Lab | Jeton de quelques minutes par job |
| Portée | Tout le lab, pour tout workflow du dépôt | Rôle restreint par condition `sub` (dépôt, environnement) |
| Pourquoi | `iam:CreateOpenIDConnectProvider` refusé dans le lab | |

Le modèle OIDC est écrit dans `envs/*/ci_oidc_compte_classique.tf.exemple` (non appliqué).
Risque résiduel du modèle lab : tout collaborateur peut lire les identifiants en modifiant un workflow dans sa branche.
Mesures : seuls l'équipe et l'intervenant sont collaborateurs, `permissions:` minimales, jamais `pull_request_target`, pas de travail par fork.

## Security Groups

| SG | Entrant | Sortant |
|---|---|---|
| ALB | TCP 80 depuis `0.0.0.0/0` | TCP 80 vers le SG web uniquement |
| web | TCP 80 depuis le SG ALB uniquement — **aucun port 22** | TCP 443 vers `0.0.0.0/0` (dnf, API SSM) |

Administration sans SSH : Session Manager, via le profil d'instance.

## Scan de sécurité (checkov)

Exécuté à chaque pull request (job `scan checkov` de `terraform-pr.yml`, `--soft-fail`).

> **À compléter avec la sortie réelle** du job sur le dépôt gelé (copier le résumé `Passed / Failed`).
> Les lignes ci-dessous sont les résultats attendus sur ce code et leur traitement.

| Contrôle | Ressource | Traitement |
|---|---|---|
| CKV_AWS_2 / CKV_AWS_103 : listener ALB en HTTP, pas de TLS | `aws_lb_listener.http` | **Accepté et documenté** : le lab ne fournit pas de domaine ; HTTPS n'est pas l'extension choisie. |
| CKV_AWS_260 : SG autorise 0.0.0.0/0 sur le port 80 | SG ALB | **Accepté** : c'est le point d'entrée public voulu ; les instances, elles, ne sont pas exposées. |
| CKV_AWS_150 : protection contre la suppression de l'ALB désactivée | `aws_lb.web` | **Accepté** : les ressources sont détruites à chaque fin de session (contrainte de budget du lab). |
| CKV_AWS_91 : logs d'accès de l'ALB désactivés | `aws_lb.web` | **Accepté** : nécessiterait un bucket S3 dédié, interdit en ressource Terraform dans le lab. |
| CKV2_AWS_28 : ALB sans WAF | `aws_lb.web` | **Accepté** : hors périmètre, coût. |
| CKV2_AWS_34 / CKV_AWS_337 : SecureString chiffré avec la clé gérée `aws/ssm` et non une CMK | `aws_ssm_parameter.app_secret` | **Accepté** : chiffrement effectif ; une CMK coûterait 1 $/mois et n'apporte rien à cette échelle. |
| CKV_AWS_130 : subnets publics attribuant une IP publique | module `vpc` | **Accepté** : choix « sans NAT Gateway » ; le SG web n'accepte que l'ALB. |
| CKV2_AWS_11 / CKV2_AWS_12 : VPC flow logs absents, SG par défaut | module `vpc` | Flow logs **acceptés** (coût) ; SG par défaut **corrigé** par le module vpc (`manage_default_security_group`, sans règle). |
| CKV_AWS_79 : IMDSv1 autorisé | Launch Template | **Corrigé** : `http_tokens = "required"`. |
| CKV_AWS_8 : volume EBS non chiffré | Launch Template | **Corrigé** : `encrypted = true`. |
| CKV_AWS_131 : en-têtes HTTP invalides non rejetés | `aws_lb.web` | **Corrigé** : `drop_invalid_header_fields = true`. |
