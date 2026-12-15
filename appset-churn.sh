#!/bin/sh
# How often did the ApplicationSet controller rewrite each Application?
# One that is rewritten again and again has something else changing a field
# the ApplicationSet also sets.
#
#   ./appset-churn.sh              last 10 minutes, current context
#   ./appset-churn.sh 1h --context prod
set -eu
since=${1:-10m}
[ $# -gt 0 ] && shift

kubectl -n "${ARGOCD_NAMESPACE:-argocd}" logs "$@" --since="$since" --tail=-1 \
  -l app.kubernetes.io/name=argocd-applicationset-controller |
  sed -n 's/.*msg="updated Application".* application=\([^ ]*\).*/\1/p' |
  sort | uniq -c | sort -rn
