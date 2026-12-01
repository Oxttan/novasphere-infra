# NovaSphere — infrastructure multi-environnements

Infrastructure web sur AWS (Learner Lab, `us-east-1`) en deux environnements, `dev` et `prod`,
déployée par GitHub Actions avec Terraform. Chaque environnement sert une page via un
Application Load Balancer, devant un groupe d'auto-scaling de deux instances minimum, qui lisent
leur secret dans Parameter Store au démarrage.

- Module de la pile web : `https://github.com/Oxttan/terraform-aws-webstack` (appelé par tag)
- Architecture et décisions : [ARCHITECTURE.md](ARCHITECTURE.md)
- Secrets, IAM, scan : [SECURITE.md](SECURITE.md)
- Règles d'équipe : [CONTRIBUTING.md](CONTRIBUTING.md)

## Arborescence

```
envs/dev, envs/prod       un répertoire par environnement, même code, state séparé
.github/workflows/        terraform-pr.yml (PR) et terraform-apply.yml (merge, prod, dérive)
scripts/                  création du bucket de state, mise à jour des secrets du dépôt
```

## Déployer de zéro

### 1. Prérequis (poste du référent AWS)

| Outil | Version | Vérification |
|---|---|---|
| Terraform | ≥ 1.11 | `terraform version` |
| AWS CLI | v2 | `aws --version` |
| GitHub CLI | ≥ 2.40 | `gh auth status` |
| Bash | Git Bash sous Windows | |

Les autres membres n'ont besoin que de Terraform (pour `fmt` et `validate`) : ils lisent le plan dans la pull request.

### 2. Identifiants du Learner Lab

1. Ouvrir le Learner Lab, cliquer **Start Lab**, attendre le voyant vert.
2. **AWS Details** → **AWS CLI : Show** → copier le bloc dans `~/.aws/credentials` sous `[default]`.
3. Vérifier : `aws sts get-caller-identity`.

Ces identifiants expirent au bout de 4 heures : refaire 2 et l'étape 4 à chaque Start Lab.

### 3. Bucket du state (une seule fois par lab)

```bash
bash scripts/create-state-bucket.sh
```

Crée `novasphere-tfstate-<id-du-compte>` (versionné, chiffré, accès public bloqué) et renseigne la variable de dépôt `TF_STATE_BUCKET`.

### 4. Secrets et variables du dépôt GitHub

```bash
gh variable set OWNER --body "equipe-novasphere"
bash scripts/ci-secrets.sh --init-app-secrets   # la première fois
bash scripts/ci-secrets.sh                      # à chaque Start Lab ensuite
```

Résultat attendu dans **Settings → Secrets and variables → Actions** :

| Type | Nom | Contenu |
|---|---|---|
| Secret | `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN` | identifiants de session du lab |
| Secret | `DEV_APP_SECRET`, `PROD_APP_SECRET` | secrets applicatifs générés aléatoirement |
| Variable | `TF_STATE_BUCKET` | nom du bucket de state |
| Variable | `OWNER` | tag Owner |

### 5. Réglages du dépôt (une seule fois)

- **Settings → Environments** : créer `dev` (sans règle) et `prod` avec **Required reviewers** = les autres membres.
- **Settings → Branches → main** : pull request obligatoire, 1 approbation, approbations annulées par un nouveau push, pas de force-push, règle appliquée aux administrateurs.
- **Settings → Collaborators** : membres de l'équipe et intervenant, en écriture. Travail par branches, jamais par fork.

### 6. Déployer par la chaîne (voie normale)

```bash
git switch -c feat/ma-modif
# modifier, puis :
terraform -chdir=envs/dev fmt
git commit -am "feat: ..." && git push -u origin feat/ma-modif
gh pr create --fill
```

1. La PR déclenche `terraform-pr` : fmt, validate, **plan de dev et de prod postés en commentaire**, scan checkov.
2. Un autre membre relit et approuve, puis merge.
3. `terraform-apply` applique **dev** à partir du fichier de plan, puis attend l'**approbation** de l'environnement `prod`.
4. Les URL des ALB s'affichent dans le résumé du run.

Premier déploiement : lancer **Actions → terraform-apply → Run workflow → mode `deploy`**.

### 7. Vérifier

```bash
curl -s http://<alb_dns_name>/
```

La page affiche `NovaSphere — environnement : dev` (ou `prod`), `Secret chargé : oui` et une empreinte sha256 tronquée à 8 caractères, **jamais la valeur**.

Vérifier le secret côté instance, sans SSH, par Session Manager (console EC2 → instance → Connect → Session Manager) :

```bash
sudo stat /etc/novasphere/app_secret    # existe, droits 600, propriétaire root
```

Vérifier que le secret n'est pas dans le state :

```bash
cd envs/dev
terraform init -backend-config="bucket=$(gh variable get TF_STATE_BUCKET)"
terraform state pull | grep -n "app_secret"   # seuls le chemin et value_wo_version apparaissent, jamais la valeur
```

Détecter une dérive : **Actions → terraform-apply → Run workflow → mode `drift`** (`plan -detailedexitcode`, le job échoue s'il y a un écart).

### 8. Détruire (fin de CHAQUE session de travail)

Un ALB oublié consomme le budget du lab. Sur le poste du référent :

```bash
export TF_VAR_owner=equipe-novasphere
for e in prod dev; do
  export TF_VAR_environment=$e
  export TF_VAR_app_secret=destruction-sans-importance  # value_wo n'est pas relu à la destruction
  terraform -chdir=envs/$e init -input=false -backend-config="bucket=novasphere-tfstate-$(aws sts get-caller-identity --query Account --output text)"
  terraform -chdir=envs/$e destroy -auto-approve
done
```

Le bucket de state est conservé (gratuit à cette échelle). Le redéploiement complet prend quelques minutes via le mode `deploy`.

### Suppléant : le référent AWS est absent

1. Le suppléant fait **Start Lab** dans son propre lab, puis les étapes 2, 3 et 4 depuis son poste.
2. Il lance le mode `deploy`. Aucun fichier du dépôt n'est modifié : le nom du bucket est une variable du dépôt.

## Démonstration (soutenance)

1. PR préparée : changer `page_message` (variable `TF_VAR_page_message` ou valeur par défaut dans `envs/*/variables.tf`).
2. Lire le plan de la PR à voix haute : nouvelle version du Launch Template, instance refresh de l'ASG.
3. Merger, montrer `apply-dev`, approuver `apply-prod`.
4. Recharger les deux URL : nouveau message, `Secret chargé : oui`.
