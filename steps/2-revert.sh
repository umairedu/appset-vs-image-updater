#!/bin/sh
# The problem: Image Updater writes the tag, the ApplicationSet takes it away.
cd "$(dirname "$0")/.." && . steps/lib.sh

k apply -f argocd/appset.yaml
wait_for 120 runs uat latest || fail "uat-hello did not sync"
k apply -f argocd/image-updater.yaml
sleep 20

echo "Watching for 60 seconds with the default ApplicationSet policy..."
measure 60
echo "  rollouts of the uat Deployment:        $rollouts"
echo "  rewrites by the ApplicationSet:        $updates"
echo "  Helm parameters on uat-hello now:      $(params uat-hello)"
[ "$rollouts" -ge 2 ] || fail "expected the tag to flip, but nothing rolled out"
