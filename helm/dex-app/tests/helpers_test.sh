#!/usr/bin/env bash
set -euo pipefail

chart=${1:-$(dirname "$0")/..}
definitions() {
  sed -n 's/.*{{-\{0,1\} define "\([^"]*\)".*/\1/p' "$1" | LC_ALL=C sort
}
shared=$(comm -12 <(definitions "$chart/templates/_helpers.tpl") <(definitions "$chart/charts/dex/templates/_helpers.tpl"))
expected=$(printf '%s\n' dex.chart dex.labels dex.name dex.selectorLabels | LC_ALL=C sort)
if [[ $shared != "$expected" ]]; then
  printf 'Unexpected upstream helper overrides:\n%s\nExpected:\n%s\n' "$shared" "$expected" >&2
  exit 1
fi
printf '%s\n' 'Only the four intentional Dex helper overrides are defined in the parent chart.'
