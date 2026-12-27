#!/usr/bin/env bash
set -euo pipefail

cluster=${1:?Usage: bash check-onboarding.sh <cluster-name>}

kubectl get clustersecretstore argocd-prd-store
kubectl -n argocd get externalsecret "${cluster}-cluster-external-secret"
kubectl -n argocd get secret "${cluster}-cluster-secret" -L argocd.argoproj.io/secret-type
argocd cluster list
