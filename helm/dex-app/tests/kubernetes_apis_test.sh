#!/usr/bin/env bash
set -euo pipefail
chart=${1:-$(dirname "$0")/..}
if rejection=$(helm template dex-app "$chart" --kube-version 1.24.0 2>&1); then
  printf '%s\n' 'Kubernetes 1.24 was accepted' >&2
  exit 1
fi
[[ $rejection == *"kubeVersion"* ]]
rendered=$(helm template dex-app "$chart" --kube-version 1.25.0 --set deployDexK8SAuthenticator=true)
[[ $rendered == *'kind: PodDisruptionBudget'* ]]
[[ $rendered != *'kind: PodSecurityPolicy'* && $rendered != *'networking.k8s.io/v1beta1'* ]]
printf '%s\n' 'Kubernetes version floor and supported APIs verified.'
