#!/usr/bin/env bash
# Render every overlay and validate all manifests against Kubernetes + Argo CD schemas.
set -euo pipefail

K8S_VERSION="${K8S_VERSION:-1.30.0}"
CRD_SCHEMAS='https://raw.githubusercontent.com/datreeio/CRDs-catalog/main/{{.Group}}/{{.ResourceKind}}_{{.ResourceAPIVersion}}.json'

status=0
for overlay in apps/*/overlays/*; do
  echo ">> $overlay"
  kustomize build "$overlay" | kubeconform -strict -summary \
    -kubernetes-version "$K8S_VERSION" \
    -schema-location default -schema-location "$CRD_SCHEMAS" || status=1
done

echo ">> argocd manifests"
kubeconform -strict -summary -kubernetes-version "$K8S_VERSION" \
  -schema-location default -schema-location "$CRD_SCHEMAS" argocd/ || status=1

exit $status
