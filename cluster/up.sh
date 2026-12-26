#!/usr/bin/env bash
# Creates the cluster, installs Argo CD and hands everything else over to git.
set -euo pipefail
cd "$(dirname "$0")/.."
ARGOCD_VERSION=v3.6.7

kind get clusters 2>/dev/null | grep -qx gitops || kind create cluster --config cluster/kind.yaml --wait 120s
kubectl config use-context kind-gitops

kubectl create namespace argocd --dry-run=client -o yaml | kubectl apply -f -
# Server-side, because Argo CD's definitions are too large for a normal apply.
kubectl apply -n argocd --server-side --force-conflicts \
  -f "https://raw.githubusercontent.com/argoproj/argo-cd/$ARGOCD_VERSION/manifests/install.yaml"
# Look for new commits every minute instead of every three. GitHub cannot call into a
# cluster on this PC to announce them.
kubectl patch configmap argocd-cm -n argocd --type merge \
  -p '{"data":{"timeout.reconciliation":"60s","timeout.reconciliation.jitter":"0s"}}'
kubectl rollout restart -n argocd statefulset/argocd-application-controller deployment/argocd-repo-server
# The first run has to download the images, which is slow on a home connection.
kubectl wait -n argocd --for=condition=Available deployment --all --timeout=900s

kubectl apply -f deploy/argocd/root.yaml
echo "Done. Follow along with: kubectl get applications -n argocd -w"
