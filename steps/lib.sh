# Shared by the numbered steps. Everything talks to the kind cluster by
# name, so your current kubectl context is not used.
set -eu

ctx=kind-tags
registry=localhost:30500
k() { kubectl --context "$ctx" "$@"; }

# params <app>: the Helm parameter overrides on an Application, e.g. "image.tag=3"
params() {
  k -n argocd get application "$1" \
    -o jsonpath='{range .spec.source.helm.parameters[*]}{.name}={.value} {end}'
}

# push_build <n>: what CI does for build number n
push_build() {
  DOCKER_BUILDKIT=1 docker build -q --build-arg BUILD="$1" -t "$registry/hello:$1" -t "$registry/hello:latest" helm/hello/image >/dev/null
  docker push -q "$registry/hello:$1" >/dev/null
  docker push -q "$registry/hello:latest" >/dev/null
  echo "pushed hello:$1 and hello:latest"
}

# wait_for <seconds> <command...>: retry until the command succeeds
wait_for() {
  n=$1; shift
  while [ "$n" -gt 0 ]; do
    if "$@" >/dev/null 2>&1; then return 0; fi
    sleep 3; n=$((n - 3))
  done
  return 1
}

# sync <app>: the same as pressing Sync in the UI or "argocd app sync"
sync() {
  k -n argocd patch application "$1" --type merge \
    -p '{"operation":{"initiatedBy":{"username":"walkthrough"},"sync":{"syncOptions":["CreateNamespace=true"]}}}' >/dev/null
}

# running <namespace>: the image the hello Deployment runs
running() {
  k -n "$1" get deployment hello -o jsonpath='{.spec.template.spec.containers[0].image}'
}

# measure <seconds>: sets $rollouts (new uat Deployment revisions) and
# $updates (times the ApplicationSet controller rewrote an Application)
measure() {
  rev='{.metadata.annotations.deployment\.kubernetes\.io/revision}'
  before=$(k -n uat get deployment hello -o jsonpath="$rev")
  since=$(date -u +%Y-%m-%dT%H:%M:%SZ)
  sleep "$1"
  after=$(k -n uat get deployment hello -o jsonpath="$rev")
  rollouts=$((after - before))
  updates=$(k -n argocd logs deployment/argocd-applicationset-controller --since-time="$since" | grep -c 'updated Application' || true)
}

# runs <namespace> <tag> and has_tag <app> [tag]: conditions for wait_for
runs() { [ "$(running "$1" 2>/dev/null)" = "$registry/hello:$2" ]; }
has_tag() { params "$1" 2>/dev/null | grep -q "image.tag=${2:-}"; }

fail() { echo "FAIL: $*" >&2; exit 1; }
