#!/usr/bin/env bash
# Crée le bucket S3 du state (une fois par lab). Le Learner Lab interdit la ressource
# Terraform aws_s3_bucket : le bucket se crée donc à la CLI.
# Versionné (retour arrière sur un state abîmé), chiffré, accès public bloqué.
#
# Usage : scripts/create-state-bucket.sh   (puis renseigne la variable TF_STATE_BUCKET du dépôt)
set -euo pipefail

REGION="us-east-1"
ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
BUCKET="novasphere-tfstate-${ACCOUNT_ID}"

if aws s3api head-bucket --bucket "$BUCKET" 2>/dev/null; then
  echo "Le bucket $BUCKET existe déjà."
else
  # us-east-1 : pas de --create-bucket-configuration
  aws s3api create-bucket --bucket "$BUCKET" --region "$REGION"
  echo "Bucket $BUCKET créé."
fi

aws s3api put-bucket-versioning --bucket "$BUCKET" \
  --versioning-configuration Status=Enabled

aws s3api put-bucket-encryption --bucket "$BUCKET" \
  --server-side-encryption-configuration \
  '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"},"BucketKeyEnabled":true}]}'

aws s3api put-public-access-block --bucket "$BUCKET" \
  --public-access-block-configuration \
  BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true

echo "Versioning, chiffrement et blocage d'accès public appliqués."

if command -v gh >/dev/null; then
  gh variable set TF_STATE_BUCKET --body "$BUCKET"
  echo "Variable de dépôt TF_STATE_BUCKET = $BUCKET"
else
  echo "Renseigner la variable de dépôt TF_STATE_BUCKET = $BUCKET (Settings > Secrets and variables > Actions > Variables)"
fi
