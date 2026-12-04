#!/usr/bin/env bash
set -euo pipefail

chart=${1:-$(dirname "$0")/..}
: "${DEX_BINARY:?Set DEX_BINARY to the Dex executable from the chart image}"
: "${DEX_WEB_DIR:?Set DEX_WEB_DIR to the web directory from the image}"
address="http://127.0.0.1:${DEX_TEST_PORT:-15556}"
temporary_root=${TMPDIR:-$HOME/.cache/tmp}
mkdir -p "$temporary_root"
work=$(mktemp -d "$temporary_root/dex-client-grants.XXXXXX")
server_pid=
cleanup() {
  if [[ -n "$server_pid" ]]; then
    kill "$server_pid" 2>/dev/null || true
    wait "$server_pid" 2>/dev/null || true
  fi
  rm -rf "$work"
}
trap cleanup EXIT
umask 077

cat > "$work/values.yaml" <<'YAML'
oidc:
  issuerAddress: dex.example.test
  grantTypes: [authorization_code, refresh_token, client_credentials, "urn:ietf:params:oauth:grant-type:device_code", "urn:ietf:params:oauth:grant-type:token-exchange"]
  giantswarm:
    connectors:
      mock:
        connectorType: mockCallback
        connectorName: Mock
        config: {}
  staticClients:
    gsCLIAuth:
      clientID: cli-public
    muster:
      clientID: login-explicit
      clientSecret: ""
      redirectURI: http://127.0.0.1:15557/callback
      grantTypes: [authorization_code, refresh_token]
  extraStaticClients:
    login-default:
      name: Login
      secret: ""
      redirectURIs: [http://127.0.0.1:15557/callback]
    application:
      name: Application
      secret: ""
      grantTypes: [client_credentials]
    exchange:
      name: Exchange
      secret: ""
      grantTypes: ["urn:ietf:params:oauth:grant-type:token-exchange"]
YAML

client_secret=$(head -c 32 /dev/urandom | od -An -tx1 | tr -d ' \n')
TEST_CLIENT_SECRET="$client_secret" yq -i '
  .oidc.staticClients.muster.clientSecret = strenv(TEST_CLIENT_SECRET) |
  .oidc.extraStaticClients.login-default.secret = strenv(TEST_CLIENT_SECRET) |
  .oidc.extraStaticClients.application.secret = strenv(TEST_CLIENT_SECRET) |
  .oidc.extraStaticClients.exchange.secret = strenv(TEST_CLIENT_SECRET)
' "$work/values.yaml"
for client in login-default login-explicit application exchange; do
  printf 'user = "%s:%s"\n' "$client" "$client_secret" > "$work/$client.curl"
done

helm template dex-app "$chart" -f "$work/values.yaml" -s templates/secret-gs.yaml |
  yq -r '.stringData."config.yaml"' > "$work/rendered.yaml"
ADDRESS="$address" WEB_DIR="$DEX_WEB_DIR" yq '
  .issuer = strenv(ADDRESS) |
  .web.http = (strenv(ADDRESS) | sub("http://", "")) |
  .telemetry.http = "127.0.0.1:0" |
  .storage = {"type": "memory"} |
  .frontend.dir = strenv(WEB_DIR)
' "$work/rendered.yaml" > "$work/config.yaml"

"$DEX_BINARY" serve "$work/config.yaml" > "$work/server.log" 2>&1 &
server_pid=$!
ready=false
for ((attempt = 0; attempt < 50; attempt++)); do
  if curl --silent --fail "$address/.well-known/openid-configuration" > "$work/discovery.json"; then
    ready=true
    break
  fi
  kill -0 "$server_pid" 2>/dev/null || break
  sleep 0.2
done
if [[ "$ready" != true ]]; then
  cat "$work/server.log" >&2
  exit 1
fi
jq -e '.grant_types_supported | index("client_credentials") != null' "$work/discovery.json" > /dev/null

for client in login-default login-explicit; do
  status=$(curl --silent --show-error --output "$work/response.json" --write-out '%{http_code}' \
    --config "$work/$client.curl" --data 'grant_type=client_credentials&scope=openid' "$address/token")
  if [[ "$status" != 400 ]]; then
    printf '%s: expected HTTP 400 for client_credentials, received %s\n' "$client" "$status" >&2
    exit 1
  fi
  jq -e '.error == "unauthorized_client" and (has("access_token") | not)' "$work/response.json" > /dev/null
  printf '%s: client_credentials refused with unauthorized_client\n' "$client"
done

status=$(curl --silent --show-error --output "$work/response.json" --write-out '%{http_code}' \
  --config "$work/application.curl" --data 'grant_type=client_credentials&scope=openid+profile' "$address/token")
[[ "$status" == 200 ]]
jq -e '.access_token != null and .id_token != null and .expires_in > 0 and (has("refresh_token") | not)' \
  "$work/response.json" > /dev/null
printf 'application: client_credentials issued tokens without a refresh token\n'

for client in login-default login-explicit; do
  status=$(curl --silent --show-error --output "$work/authorization.html" --write-out '%{http_code}' \
    --get --data-urlencode "client_id=$client" --data-urlencode 'response_type=code' \
    --data-urlencode 'scope=openid' --data-urlencode 'state=protocol-test' \
    --data-urlencode 'redirect_uri=http://127.0.0.1:15557/callback' "$address/auth")
  [[ "$status" == 302 || "$status" == 303 ]]
  printf '%s: authorization_code accepted\n' "$client"
done

exchange_form=(--data 'grant_type=urn:ietf:params:oauth:grant-type:token-exchange'
  --data 'connector_id=mock' --data 'scope=openid'
  --data 'subject_token=protocol-test'
  --data 'subject_token_type=urn:ietf:params:oauth:token-type:id_token'
  --data 'requested_token_type=urn:ietf:params:oauth:token-type:id_token')

status=$(curl --silent --show-error --output "$work/response.json" --write-out '%{http_code}' \
  --data 'client_id=cli-public' "${exchange_form[@]}" "$address/token")
if [[ "$status" != 400 ]]; then
  printf 'cli-public: expected HTTP 400 for token exchange, received %s\n' "$status" >&2
  exit 1
fi
jq -e '.error == "unauthorized_client" and (has("access_token") | not)' "$work/response.json" > /dev/null
printf 'cli-public: token exchange refused with unauthorized_client\n'

status=$(curl --silent --show-error --output "$work/response.json" --write-out '%{http_code}' \
  --config "$work/exchange.curl" "${exchange_form[@]}" "$address/token")
[[ "$status" == 200 ]]
jq -e '.access_token != null' "$work/response.json" > /dev/null
printf 'exchange: token exchange issued a token\n'

verifier=dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk
challenge=E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM
redirect_uri=http://localhost:8085/oauth/callback
curl --silent --show-error --max-time 10 --cookie-jar "$work/cookies" \
  --dump-header "$work/headers" --output "$work/authorization.html" \
  --get --data-urlencode 'client_id=cli-public' --data-urlencode 'response_type=code' \
  --data-urlencode 'scope=openid offline_access' --data-urlencode 'state=protocol-test' \
  --data-urlencode "code_challenge=$challenge" --data-urlencode 'code_challenge_method=S256' \
  --data-urlencode "redirect_uri=$redirect_uri" "$address/auth"
callback=
for ((redirects = 0; redirects < 10; redirects++)); do
  location=$(awk 'tolower($1) == "location:" {sub(/\r$/, "", $2); print $2}' "$work/headers")
  case "$location" in
    "$redirect_uri"\?*) callback=$location; break ;;
    "$address"/*) ;;
    /*) location=$address$location ;;
    *) printf '%s\n' 'Authorization did not redirect to Dex or the registered callback' >&2; exit 1 ;;
  esac
  curl --silent --show-error --fail --max-time 10 --cookie "$work/cookies" --cookie-jar "$work/cookies" \
    --dump-header "$work/headers" --output "$work/authorization.html" "$location"
done
[[ "$callback" == *'state=protocol-test'* ]]
code=$(printf '%s\n' "$callback" | sed -n 's/.*[?&]code=\([^&]*\).*/\1/p')
[[ -n "$code" ]]
status=$(curl --silent --show-error --max-time 10 --output "$work/response.json" --write-out '%{http_code}' \
  --data 'client_id=cli-public' --data 'grant_type=authorization_code' \
  --data-urlencode "redirect_uri=$redirect_uri" --data-urlencode "code=$code" \
  --data-urlencode "code_verifier=$verifier" "$address/token")
[[ "$status" == 200 ]]
jq -e '.access_token != null and .id_token != null and .refresh_token != null and .token_type == "bearer"' \
  "$work/response.json" > /dev/null
printf 'cli-public: authorization code redeemed with S256 PKCE\n'

status=$(curl --silent --show-error --max-time 10 --output "$work/device.json" --write-out '%{http_code}' \
  --data 'client_id=cli-public' --data 'scope=openid offline_access' \
  --data-urlencode "code_challenge=$challenge" --data 'code_challenge_method=S256' "$address/device/code")
[[ "$status" == 200 ]]
jq -e '.device_code != null and .user_code != null and .verification_uri_complete != null' "$work/device.json" > /dev/null
verification_uri=$(jq -r .verification_uri_complete "$work/device.json")
curl --silent --show-error --fail --max-time 10 --output "$work/device.html" "$verification_uri"
verification_action=$(sed -n 's/.*<form[^>]*action="\([^"]*\)".*/\1/p' "$work/device.html")
[[ "$verification_action" == /device/auth/verify_code ]]
status=$(curl --silent --show-error --location --max-redirs 10 --max-time 10 \
  --cookie "$work/cookies" --cookie-jar "$work/cookies" --output "$work/device-approved.html" --write-out '%{http_code}' \
  --data-urlencode "user_code=$(jq -r .user_code "$work/device.json")" "$address$verification_action")
[[ "$status" == 200 ]]
status=$(curl --silent --show-error --max-time 10 --output "$work/response.json" --write-out '%{http_code}' \
  --data 'client_id=cli-public' --data 'grant_type=urn:ietf:params:oauth:grant-type:device_code' \
  --data-urlencode "device_code=$(jq -r .device_code "$work/device.json")" \
  --data-urlencode "code_verifier=$verifier" "$address/token")
[[ "$status" == 200 ]]
jq -e '.access_token != null and .id_token != null and .refresh_token != null and .token_type == "bearer"' \
  "$work/response.json" > /dev/null
printf 'cli-public: approved device code redeemed with S256 PKCE\n'
