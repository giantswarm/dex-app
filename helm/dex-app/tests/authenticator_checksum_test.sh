#!/usr/bin/env bash
set -euo pipefail

chart=${1:-$(dirname "$0")/..}
checksum() {
  helm template authenticator "$chart" --set deployDexK8SAuthenticator=true \
    --set oidc.customer.enabled=true --set isManagementCluster=true \
    --set oidc.issuerAddress=dex.example.test "${connector_values[@]}" "$@" \
    -s templates/dex-k8s-authenticator/deployment-customer.yaml |
    sed -n 's/^ *checksum\/config: //p'
}
for form in single list map; do
  connector_values=()
  case "$form" in
    single) connector_values=(--set oidc.customer.connectorConfig='issuer: https://hub.example.test');;
    list) connector_values=(--set-json 'oidc.customer.connectors=[{"id":"hub","connectorType":"oidc","connectorName":"Hub","config":{"issuer":"https://hub.example.test"}}]');;
    map) connector_values=(--set-json 'oidc.customer.connectors={"hub":{"connectorType":"oidc","connectorName":"Hub","config":{"issuer":"https://hub.example.test"}}}');;
  esac
  baseline=$(checksum)
  [[ $baseline =~ ^[0-9a-f]{64}$ && $baseline == "$(checksum)" ]]
  [[ $baseline != "$(checksum --set client.logoURI=https://logo.example.test/logo.svg)" ]]
  [[ $baseline != "$(checksum --set oidc.issuerAddress=other.example.test)" ]]
done
for removed in extraVolumes extraVolumeMounts dex.extraVolumes dex.extraVolumeMounts; do
  if rejection=$(helm template authenticator "$chart" --set-json "$removed=[]" 2>&1); then
    printf 'Removed value %s was accepted\n' "$removed" >&2
    exit 1
  fi
  [[ $rejection == *"schema"* && $rejection == *"${removed##*.}"* ]]
done
printf '%s\n' 'Authenticator config changes roll all connector forms; removed volume values are rejected.'
