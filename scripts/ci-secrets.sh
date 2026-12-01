#!/usr/bin/env bash
# À lancer par le référent AWS à CHAQUE Start Lab (identifiants valables 4 h) et avant la soutenance.
#
# Prérequis : AWS CLI et GitHub CLI (gh auth login) installés ; les identifiants du lab
# (AWS Details > AWS CLI > Show) collés dans ~/.aws/credentials sous [default].
#
# Les valeurs passent par l'entrée standard de "gh secret set" : elles n'apparaissent
# ni à l'écran, ni dans l'historique du shell, ni dans la liste des processus.
#
# Usage :
#   scripts/ci-secrets.sh                    # met à jour les 3 identifiants AWS
#   scripts/ci-secrets.sh --init-app-secrets # en plus, génère les secrets applicatifs (une seule fois)
set -euo pipefail

PROFILE="${AWS_PROFILE:-default}"
REPO="${GH_REPO:-$(gh repo view --json nameWithOwner -q .nameWithOwner)}"

echo "Dépôt cible : $REPO (profil AWS : $PROFILE)"

for pair in aws_access_key_id:AWS_ACCESS_KEY_ID \
  aws_secret_access_key:AWS_SECRET_ACCESS_KEY \
  aws_session_token:AWS_SESSION_TOKEN; do
  key="${pair%%:*}"
  name="${pair##*:}"
  if ! aws configure get "$key" --profile "$PROFILE" >/dev/null; then
    echo "ERREUR : $key absent du profil $PROFILE (~/.aws/credentials)" >&2
    exit 1
  fi
  aws configure get "$key" --profile "$PROFILE" | gh secret set "$name" --repo "$REPO"
  echo "  secret $name mis à jour"
done

# Vérifie que les identifiants fonctionnent (affiche le compte, pas les clés)
aws sts get-caller-identity --profile "$PROFILE" --query Account --output text |
  sed 's/^/  compte AWS du lab : /'

if [[ "${1:-}" == "--init-app-secrets" ]]; then
  # Secret aléatoire par environnement, que personne n'a besoin de voir
  for envname in DEV PROD; do
    openssl rand -base64 32 | tr -d '\n' | gh secret set "${envname}_APP_SECRET" --repo "$REPO"
    echo "  secret ${envname}_APP_SECRET généré"
  done
fi

echo "Terminé."
