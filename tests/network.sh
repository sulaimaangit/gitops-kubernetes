#!/usr/bin/env bash
# Checks the network policy from the outside in and from the inside out.
# Usage: tests/network.sh [namespace]
set -uo pipefail
namespace=${1:-demo-prod}
failures=0

# call <pod name> <namespace> <label value>: prints "answered" or "blocked"
call() {
  kubectl -n "$2" delete pod "$1" --ignore-not-found --now >/dev/null 2>&1
  kubectl apply -f - >/dev/null <<YAML
apiVersion: v1
kind: Pod
metadata: { name: $1, namespace: $2, labels: { demo-api-client: "$3" } }
spec:
  restartPolicy: Never
  automountServiceAccountToken: false
  securityContext: { runAsNonRoot: true, runAsUser: 12345, seccompProfile: { type: RuntimeDefault } }
  containers:
    - name: caller
      image: grafana/k6:2.4.0
      command: [sh, -c, "wget -qO- -T 4 http://demo-api.$namespace/api/version && echo && echo answered || echo blocked"]
      securityContext: { allowPrivilegeEscalation: false, capabilities: { drop: [ALL] } }
YAML
  for _ in {1..40}; do
    case $(kubectl -n "$2" get pod "$1" -o jsonpath='{.status.phase}') in Succeeded|Failed) break ;; esac
    sleep 1
  done
  kubectl -n "$2" logs "$1" | tail -1
  kubectl -n "$2" delete pod "$1" --now >/dev/null 2>&1
}

expect() {   # expect <description> <wanted> <actual>
  if [ "$2" = "$3" ]; then echo "ok    $1: $3"; else echo "WRONG $1: wanted $2, got ${3:-nothing}"; failures=$((failures + 1)); fi
}

results=$(mktemp -d)
call net-allowed "$namespace" "true" > "$results/allowed" &
call net-unlabelled "$namespace" "false" > "$results/unlabelled" &
call net-outside default "true" > "$results/outside" &
wait
expect "labelled pod, same namespace" answered "$(cat "$results/allowed")"
expect "pod without the label" blocked "$(cat "$results/unlabelled")"
expect "labelled pod, another namespace" blocked "$(cat "$results/outside")"

# The Kubernetes API answers any pod that can reach it, so a timeout here means blocked.
address=$(kubectl get service kubernetes -n default -o jsonpath='{.spec.clusterIP}')
outbound=$(kubectl -n "$namespace" exec deploy/demo-api -- sh -c "nc -z -w 3 $address 443 && echo answered || echo blocked" 2>/dev/null)
expect "API connecting out" blocked "$outbound"

rm -r "$results"
[ "$failures" -eq 0 ] && echo PASSED || { echo FAILED; exit 1; }
