#!/usr/bin/env bash
set -euo pipefail

ENVIRONMENT="${1:-staging}"

echo "Deploying to ${ENVIRONMENT}..."

pushd "$(dirname "$0")/../terraform" >/dev/null

terraform init -input=false
terraform workspace select "${ENVIRONMENT}" || terraform workspace new "${ENVIRONMENT}"
terraform apply -input=false -auto-approve

popd >/dev/null

echo "Deploy to ${ENVIRONMENT} complete."
