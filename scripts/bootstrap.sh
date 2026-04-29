#!/usr/bin/env bash
set -euo pipefail

# Installs local dev dependencies needed to work on this repo.

command -v terraform >/dev/null 2>&1 || {
  echo "terraform not found — install from https://developer.hashicorp.com/terraform/install"
  exit 1
}

command -v aws >/dev/null 2>&1 || {
  echo "aws CLI not found — install from https://aws.amazon.com/cli/"
  exit 1
}

command -v kubectl >/dev/null 2>&1 || {
  echo "kubectl not found"
  exit 1
}

echo "All tools present."
