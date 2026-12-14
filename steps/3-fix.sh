#!/bin/sh
# The fix, in one of two forms:
#   ./steps/3-fix.sh create-delete        (what I run)
#   ./steps/3-fix.sh ignore-differences   (works on current Argo CD)
cd "$(dirname "$0")/.." && . steps/lib.sh

fix=${1:-create-delete}
k -n argocd patch applicationset hello --type merge --patch-file "argocd/fix-$fix.yaml"
wait_for 60 has_tag uat-hello || fail "no tag written to uat-hello"
sleep 15

echo "Watching for 60 seconds with $fix..."
measure 60
echo "  rollouts of the uat Deployment:        $rollouts"
echo "  rewrites by the ApplicationSet:        $updates"
echo "  Helm parameters on uat-hello now:      $(params uat-hello)"
[ "$rollouts" -eq 0 ] && [ "$updates" -eq 0 ] || fail "the tag is still being reverted"

# prod has never been synced. Do that once, like the first deploy of a service.
sync prod-hello
wait_for 120 k -n prod rollout status deployment/hello --timeout=5s || fail "prod-hello did not sync"
wait_for 60 has_tag prod-hello || fail "no tag written to prod-hello"
sync prod-hello

tag=$(params uat-hello | sed 's/.*image.tag=\([0-9]*\).*/\1/')
next=$((tag + 1))
wait_for 60 runs prod "$tag" || fail "prod is not on build $tag"
echo
echo "uat and prod both run build $tag. A new build arrives:"
push_build "$next"

wait_for 120 runs uat "$next" || fail "uat did not pick up build $next"
wait_for 60 has_tag prod-hello "$next" || fail "prod-hello has no pending tag $next"
sleep 5
status=$(k -n argocd get application prod-hello -o jsonpath='{.status.sync.status}')
echo "  uat  runs $(running uat)   (synced on its own)"
echo "  prod runs $(running prod)   ($status, image.tag=$next is waiting for a Sync)"
[ "$(running prod)" = "$registry/hello:$tag" ] && [ "$status" = OutOfSync ] || fail "prod should wait for a manual sync"

sync prod-hello
wait_for 120 runs prod "$next" || fail "prod did not sync to build $next"
echo "  prod runs $(running prod)   (after Sync)"
