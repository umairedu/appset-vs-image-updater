#!/bin/sh
# What each fix costs: change the ApplicationSet template and see whether
# the existing Applications get the change.
cd "$(dirname "$0")/.." && . steps/lib.sh

before=$(params uat-hello)
k -n argocd patch applicationset hello --type json \
  -p '[{"op":"add","path":"/spec/template/spec/syncPolicy/syncOptions/-","value":"ApplyOutOfSyncOnly=true"}]'
sleep 30

policy=$(k -n argocd get applicationset hello -o jsonpath='{.spec.syncPolicy.applicationsSync}')
options=$(k -n argocd get application uat-hello -o jsonpath='{.spec.syncPolicy.syncOptions}')
echo "  ApplicationSet template now has: CreateNamespace=true, ApplyOutOfSyncOnly=true"
echo "  uat-hello has:                   $options"
echo "  Helm parameters on uat-hello:    $(params uat-hello)"

[ "$(params uat-hello)" = "$before" ] || fail "the tag override was lost"
case "$options" in
  *ApplyOutOfSyncOnly*) [ "$policy" != create-delete ] || fail "create-delete should not update existing Applications" ;;
  *) [ "$policy" = create-delete ] || fail "the template change should have reached uat-hello" ;;
esac
