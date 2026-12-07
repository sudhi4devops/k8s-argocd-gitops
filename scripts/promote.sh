#!/usr/bin/env bash
# Promote the image tag running in one environment to the next.
# Usage: ./scripts/promote.sh <from-env> <to-env>   e.g. ./scripts/promote.sh staging prod
set -euo pipefail

FROM="${1:?usage: promote.sh <from-env> <to-env>}"
TO="${2:?usage: promote.sh <from-env> <to-env>}"
APP_DIR="apps/orders-api/overlays"

tag=$(awk '/newTag:/ {print $2}' "$APP_DIR/$FROM/kustomization.yaml")
if [[ -z "$tag" ]]; then
  echo "No image tag found in $FROM" >&2
  exit 1
fi

(cd "$APP_DIR/$TO" && kustomize edit set image "ghcr.io/sudhi4devops/python-microservice-cicd:$tag")
echo "Promoted orders-api $tag: $FROM -> $TO"
git --no-pager diff --stat
