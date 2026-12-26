#!/usr/bin/env bash
# Runs a k6 script inside the cluster and prints its summary.
# Usage: tests/load.sh <scale|rollout> [namespace] [NAME=value ...]
set -euo pipefail
script=$1; namespace=${2:-demo-prod}; shift $(( $# > 1 ? 2 : 1 ))
cd "$(dirname "$0")"
job="k6-$script"

kubectl -n "$namespace" delete job "$job" --ignore-not-found >/dev/null
kubectl -n "$namespace" create configmap k6-scripts --from-file=k6 --dry-run=client -o yaml | kubectl apply -f - >/dev/null
env=""; for pair in "$@"; do env+="{name: ${pair%%=*}, value: \"${pair#*=}\"},"; done
kubectl apply -f - >/dev/null <<YAML
apiVersion: batch/v1
kind: Job
metadata: { name: $job, namespace: $namespace }
spec:
  backoffLimit: 0
  ttlSecondsAfterFinished: 600
  template:
    metadata:
      labels: { demo-api-client: "true" }   # lets it through the network policy
    spec:
      restartPolicy: Never
      securityContext: { runAsNonRoot: true, runAsUser: 12345, seccompProfile: { type: RuntimeDefault } }
      containers:
        - name: k6
          image: grafana/k6:2.4.0
          args: [run, --quiet, /scripts/$script.js]
          env: [${env%,}]
          securityContext: { allowPrivilegeEscalation: false, capabilities: { drop: [ALL] } }
          volumeMounts: [{ name: scripts, mountPath: /scripts }]
      volumes: [{ name: scripts, configMap: { name: k6-scripts } }]
YAML
kubectl -n "$namespace" wait --for=condition=Ready pod -l "job-name=$job" --timeout=90s >/dev/null
kubectl -n "$namespace" logs -f "job/$job"
for _ in {1..20}; do
  state=$(kubectl -n "$namespace" get job "$job" -o jsonpath='{.status.succeeded}/{.status.failed}')
  case $state in 1/*) echo "PASSED"; exit 0 ;; */1) echo "FAILED"; exit 1 ;; esac
  sleep 1
done
echo "UNKNOWN: the job has not reported a result"; exit 2
