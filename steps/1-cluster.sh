#!/bin/sh
# kind cluster with a registry, Argo CD and Argo CD Image Updater.
cd "$(dirname "$0")/.." && . steps/lib.sh

kind create cluster --name tags --config cluster/kind.yaml
k apply -f cluster/registry.yaml
k -n registry rollout status deployment/registry --timeout=120s

helm --kube-context "$ctx" upgrade --install argocd argo-cd \
  --repo https://argoproj.github.io/argo-helm --version 10.20.0 \
  --namespace argocd --create-namespace -f cluster/argocd-values.yaml --wait --timeout 5m
helm --kube-context "$ctx" upgrade --install argocd-image-updater argocd-image-updater \
  --repo https://argoproj.github.io/argo-helm --version 1.5.0 \
  --namespace argocd -f cluster/image-updater-values.yaml --wait --timeout 3m

k apply -f argocd/chart-repo.yaml
push_build 1
helm package helm/hello -d .tmp >/dev/null
helm push .tmp/hello-0.1.0.tgz "oci://$registry/charts" --plain-http
rm -rf .tmp
