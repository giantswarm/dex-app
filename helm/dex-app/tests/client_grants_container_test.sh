#!/usr/bin/env bash
set -euo pipefail

repository_root=$(git rev-parse --show-toplevel)
container_runtime=${CONTAINER_RUNTIME:-docker}
utility_image=gsoci.azurecr.io/giantswarm/alpine-k8s@sha256:13dc944ef9f90986517337e9145e0f25457a825ff2b5c285e06252542326e5aa
temporary_root=${TMPDIR:-$HOME/.cache/tmp}
mkdir -p "$temporary_root"
work_directory=$(mktemp -d "$temporary_root/dex-client-grants-image.XXXXXX")
container_id=
cleanup() {
  if [[ -n "$container_id" ]]; then
    "$container_runtime" rm "$container_id" >/dev/null
  fi
  rm -rf "$work_directory"
}
trap cleanup EXIT

dex_image=$("$container_runtime" run --rm --network=none --read-only --memory=256m --cpus=1 --pids-limit=64 \
  --security-opt=label=disable --cap-drop=ALL --security-opt=no-new-privileges \
  --mount "type=bind,src=$repository_root,dst=/src,readonly" --entrypoint yq "$utility_image" \
  -r '.dex.dex.image | .registry + "/" + .name + ":" + .tag' /src/helm/dex-app/values.yaml)
container_id=$("$container_runtime" create --network=none "$dex_image")
mkdir "$work_directory/dex"
"$container_runtime" cp "$container_id:/usr/local/bin/dex" "$work_directory/dex/dex"
"$container_runtime" cp "$container_id:/srv/dex/web" "$work_directory/dex/web"
"$container_runtime" rm "$container_id" >/dev/null
container_id=

user_options=(--user "$(id -u):$(id -g)")
if [[ ${container_runtime##*/} == podman ]]; then
  user_options+=(--userns=keep-id)
fi
"$container_runtime" run --rm --network=none --read-only --memory=512m --cpus=2 --pids-limit=256 \
  --security-opt=label=disable --cap-drop=ALL --security-opt=no-new-privileges \
  "${user_options[@]}" --tmpfs /tmp:rw,noexec,nosuid,size=64m \
  --mount "type=bind,src=$repository_root,dst=/src,readonly" \
  --mount "type=bind,src=$work_directory,dst=/work" \
  --workdir /src --env HOME=/tmp --env TMPDIR=/work \
  --env DEX_BINARY=/work/dex/dex --env DEX_WEB_DIR=/work/dex/web \
  --entrypoint /bin/bash "$utility_image" helm/dex-app/tests/client_grants_protocol_test.sh
