{{/*
Expand the name of the chart.
*/}}
{{- define "dex.name" -}}
dex
{{- end }}

{{- define "dexk8sauth.customer.path" -}}
{{- if gt (len (.values.oidc.customer.connectors | default list)) 1 -}}
{{- printf "/connectors/%s/" .id -}}
{{- else -}}/
{{- end -}}
{{- end -}}

{{/*
Namespace for all resources to be installed into
If not defined in values file then the helm release namespace is used
By default this is not set so the helm release namespace will be used

This gets around an problem within helm discussed here
https://github.com/helm/helm/issues/5358
*/}}
{{- define "dex.namespace" -}}
{{ .Values.namespaceOverride | default (.Release.Namespace | trunc 63 | trimSuffix "-") }}
{{- end -}}

{{/*
    Override the namespace for the serviceMonitor

    Fallback to the namespaceOverride if serviceMonitor.namespace is not set
*/}}
{{- define "dex.serviceMonitor.namespace" -}}
{{- if .Values.serviceMonitor.namespace }}
{{- .Values.serviceMonitor.namespace -}}
{{- else }}
{{- template "dex.namespace" . -}}
{{- end }}
{{- end -}}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "dex.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- $name := default .Chart.Name .Values.nameOverride }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "dex.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimAll "-._" -}}
{{- end -}}

{{/*
Common labels
*/}}
{{- define "dex.labels" -}}
helm.sh/chart: {{ include "dex.chart" . }}
{{ include "dex.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- if .Values.commonLabels}}
{{ toYaml .Values.commonLabels }}
{{- end }}
application.giantswarm.io/team: {{ index .Chart.Annotations "io.giantswarm.application.team" | default "shield" | quote }}
giantswarm.io/service-type: "managed"
{{- end }}

{{/*
Selector labels
*/}}
{{- define "dex.selectorLabels" -}}
app.kubernetes.io/name: {{ include "dex.name" . }}
app.kubernetes.io/component: {{ include "dex.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Create the name of the service account to use
*/}}
{{- define "dex.serviceAccountName" -}}
{{- if .Values.serviceAccount.create }}
{{- default (include "dex.fullname" .) .Values.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.serviceAccount.name }}
{{- end }}
{{- end }}

{{/*
Create the name of the secret containing the config file to use
*/}}
{{- define "dex.configSecretName" -}}
{{- if .Values.configSecret.create }}
{{- default (include "dex.fullname" .) .Values.configSecret.name }}
{{- else }}
{{- default "default" .Values.configSecret.name }}
{{- end }}
{{- end }}

{{/*
Common dex-k8s-authenticator labels
*/}}
{{- define "dexk8sauth.labels.common" -}}
helm.sh/chart: {{ include "dex.chart" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
giantswarm.io/service-type: "managed"
{{- end -}}

{{/*
Selector dex-k8s-authenticator customer labels
*/}}
{{- define "dexk8sauth.customer.labels.selector" -}}
app.kubernetes.io/name: dex-k8s-authenticator-customer
app.kubernetes.io/component: dex-k8s-authenticator-customer
{{- end -}}

{{/*
Abstract the knowledge to know if it needs a Giant Swarm connector or not
*/}}
{{- define "has-giantswarm-connector" -}}
{{- if .Values.oidc.giantswarm.connectorConfig.clientID -}}
  {{- printf "true" }}
{{- else -}}
  {{- printf "false" }}
{{- end -}}
{{- end -}}

{{/*
Abstract the knowledge to know if its installed on a workload cluster or not
*/}}
{{- define "is-workload-cluster" -}}
{{- if .Values.isWorkloadCluster -}}
  {{- printf "true" }}
{{- else if .Values.isManagementCluster -}}
  {{- printf "false" }}
{{- else if and .Values.baseDomain .Values.clusterID -}}
  {{- printf "true" }}
{{- else -}}
  {{- printf "false" }}
{{- end -}}
{{- end -}}

{{/*
Gather and print trusted peers of a static client from various sources
*/}}
{{- define "trusted-peers" -}}
  {{- if . }}
    {{- $trustedPeers := uniq ( compact . ) -}}
    {{- if $trustedPeers }}
      {{- print "trustedPeers:" | nindent 6 -}}
      {{- if $trustedPeers -}}
        {{- $trustedPeers | toYaml | nindent 6 -}}
      {{- end -}}
    {{- end -}}
  {{- end -}}
{{- end -}}

{{/*
oidc.extraStaticClients as a YAML list. A list is returned as is. In the map
form the key is the client id, so map entries from several values sources merge
by id; an entry's own `id` is replaced by its key and `idEnv` is refused, since
the key already names the client.
*/}}
{{- define "dex.extraStaticClients" -}}
{{- if kindIs "map" . -}}
  {{- $clients := list -}}
  {{- range $id, $client := . -}}
    {{- if not (kindIs "map" $client) -}}
      {{- fail (printf "dex-app: extra static client %q must be an object" $id) -}}
    {{- end -}}
    {{- if $client.idEnv -}}
      {{- fail (printf "dex-app: extra static client %q: idEnv cannot be used in the map form, the key is the client id" $id) -}}
    {{- end -}}
    {{- $clients = append $clients (set (deepCopy $client) "id" $id) -}}
  {{- end -}}
  {{- toYaml $clients -}}
{{- else -}}
  {{- toYaml (. | default list) -}}
{{- end -}}
{{- end -}}

{{/*
Clean up and print extra static clients. A client declaring its secret as a
reference (`secretRef: {name, key}`) is printed with `secretEnv` naming the
variable the Deployment sets from that Secret; dex reads it at start-up. A
public client without grantTypes gets the login grants (dex.loginGrantTypes).
*/}}
{{- define "print-clean-extra-static-clients" -}}
  {{- if . }}
    {{- $extraStaticClients := list nil -}}
    {{- range . -}}
      {{- $client := omit . "trustedPeerOf" -}}
      {{- if and .public (not .grantTypes) -}}
        {{- $client = set $client "grantTypes" (include "dex.loginGrantTypes" . | fromJsonArray) -}}
      {{- end -}}
      {{- if .secretRef -}}
        {{- $client = set (omit $client "secretRef") "secretEnv" (include "dex.staticClient.secretEnvName" .id) -}}
      {{- end -}}
      {{- $extraStaticClients = append $extraStaticClients $client -}}
    {{- end -}}
    {{- compact $extraStaticClients | toYaml | nindent 4 -}}
  {{- end -}}
{{- end -}}

{{/*
Name of the environment variable carrying a referenced static client secret,
derived from the client id: DEX_CLIENT_SECRET_<id upper-cased, [^A-Za-z0-9] -> _>.
*/}}
{{- define "dex.staticClient.secretEnvName" -}}
DEX_CLIENT_SECRET_{{ regexReplaceAll "[^A-Za-z0-9]" . "_" | upper }}
{{- end -}}

{{/*
The secret line of a pre-defined static client: `secret: <inline value>` or,
for a client declared with `clientSecretRef`, `secretEnv: <variable>`. The
reference takes precedence: an inline `clientSecret` next to it is ignored.
Takes a dict with `id` (the client id) and `client` (the client's values).
*/}}
{{- define "dex.staticClient.secretField" -}}
{{- if .client.clientSecretRef -}}
secretEnv: {{ include "dex.staticClient.secretEnvName" .id }}
{{- else -}}
secret: {{ .client.clientSecret }}
{{- end -}}
{{- end -}}

{{- /*
The grants of a client that names none and must not run a token exchange:
Dex accepts an empty client secret from a public client, so an unrestricted
public client could exchange any ID token a login connector's issuer signed
for another application. Every built-in client, and every public extra client
without grantTypes, gets them.
*/ -}}
{{- define "dex.loginGrantTypes" -}}
{{- list "authorization_code" "refresh_token" "urn:ietf:params:oauth:grant-type:device_code" | toJson -}}
{{- end -}}

{{- define "dex.staticClient.authorization" -}}
grantTypes: {{ .grantTypes | default (include "dex.loginGrantTypes" . | fromJsonArray) | toJson }}
{{- with .allowedConnectors }}
allowedConnectors: {{ . | toJson }}
{{- end }}
{{- with .idJAGPolicies }}
idJAGPolicies: {{ . | toJson }}
{{- end }}
{{- end -}}

{{- define "dex.staticClients.validate" -}}
{{- if and (has "urn:ietf:params:oauth:token-type:id-jag" (.Values.oidc.tokenExchange.tokenTypes | default list)) .Values.oidc.grantTypes (not (has "urn:ietf:params:oauth:grant-type:token-exchange" .Values.oidc.grantTypes)) -}}
{{- fail "ID-JAG issuance requires urn:ietf:params:oauth:grant-type:token-exchange in oidc.grantTypes" -}}
{{- end -}}
{{- $known := dict -}}
{{- if .Values.oidc.giantswarm.connectorConfig.clientID -}}
{{- $_ := set $known "giantswarm" true -}}
{{- end -}}
{{- if .Values.oidc.customer.connectorConfig -}}
{{- $_ := set $known "customer" true -}}
{{- end -}}
{{- range $owner := list .Values.oidc.giantswarm .Values.oidc.customer -}}
{{- range $id, $connector := $owner.connectors -}}
{{- if kindIs "slice" $owner.connectors -}}{{- $id = $connector.id -}}{{- end -}}
{{- $_ := set $known $id true -}}
{{- end -}}
{{- end -}}
{{- $clients := include "dex.extraStaticClients" .Values.oidc.extraStaticClients | fromYamlArray -}}
{{- range $name, $client := .Values.oidc.staticClients -}}
{{- $clients = append $clients (merge (dict "id" $name "public" (has $name (list "grafana" "gsCLIAuth" "happa"))) (deepCopy $client)) -}}
{{- end -}}
{{- range $clients -}}
{{- $id := .id -}}
{{- range .allowedConnectors -}}
{{- if not (hasKey $known .) -}}
{{- fail (printf "client %s: unknown allowedConnectors id %s" $id .) -}}
{{- end -}}
{{- end -}}
{{- if and (has "client_credentials" (.grantTypes | default list)) (not (has "client_credentials" ($.Values.oidc.grantTypes | default list))) -}}
{{- fail (printf "client %s: client_credentials must be enabled in oidc.grantTypes" $id) -}}
{{- end -}}
{{- if .idJAGPolicies -}}
{{- if not (has "urn:ietf:params:oauth:token-type:id-jag" ($.Values.oidc.tokenExchange.tokenTypes | default list)) -}}
{{- fail (printf "client %s: idJAGPolicies needs urn:ietf:params:oauth:token-type:id-jag in oidc.tokenExchange.tokenTypes" $id) -}}
{{- end -}}
{{- if .public -}}
{{- fail (printf "client %s: a public client cannot have idJAGPolicies" $id) -}}
{{- end -}}
{{- $allowedAudiences := .idJAGPolicies.allowedAudiences -}}
{{- range $audience, $_ := .idJAGPolicies.audienceClientIDs -}}
{{- if not (has $audience $allowedAudiences) -}}
{{- fail (printf "client %s: idJAGPolicies.audienceClientIDs key %s must be in allowedAudiences" $id $audience) -}}
{{- end -}}
{{- end -}}
{{- range $audience, $_ := .idJAGPolicies.audienceClaims -}}
{{- if not (has $audience $allowedAudiences) -}}
{{- fail (printf "client %s: idJAGPolicies.audienceClaims key %s must be in allowedAudiences" $id $audience) -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- end -}}

{{/*
The further redirect URIs of a pre-defined static client (`extraRedirectURIs`),
one list item each, indented to follow the client's `redirectURI`. Takes the
list; renders nothing when it is empty or unset.
*/}}
{{- define "dex.staticClient.extraRedirectURIs" -}}
{{- range . }}
{{- printf "- %s" . | nindent 6 }}
{{- end }}
{{- end -}}

{{/*
The pre-defined static clients that authenticate with a secret, as their values
keys in the order they are validated. The public ones (grafana, gsCLIAuth,
happa) have no secret; dex-k8s-authenticator, always rendered, is handled apart.
*/}}
{{- define "dex.staticClients.confidential" -}}
gitopsui mcpCapi mcpKubernetes mcpPrometheus muster
{{- end -}}

{{/*
Whether a pre-defined static client has a secret source, clientSecret or
clientSecretRef (both at once: the reference is used, the inline value ignored).
A client with a clientID and neither is left out of the configuration, as it
was before v3.1.0, and named in NOTES.txt. Takes the client's values; prints
"true" or nothing.
*/}}
{{- define "dex.staticClient.hasSecret" -}}
{{- if or .clientSecret .clientSecretRef }}true{{ end -}}
{{- end -}}

{{/*
The pre-defined static clients left out of the configuration — a clientID
without a secret source — as a YAML list of {key, id} for NOTES.txt.
*/}}
{{- define "dex.staticClients.withoutSecret" -}}
{{- range $name := (include "dex.staticClients.confidential" . | splitList " ") -}}
{{- $client := index $.Values.oidc.staticClients $name -}}
{{- if and $client.clientID (not (include "dex.staticClient.hasSecret" $client)) }}
- key: {{ $name }}
  id: {{ $client.clientID | quote }}
{{- end -}}
{{- end -}}
{{- end -}}

{{/*
The pre-defined static clients whose inline clientSecret is ignored — set next
to a clientSecretRef, which takes precedence — as a YAML list of {key, id} for
NOTES.txt, so the dead value gets deleted from the values that carry it.
*/}}
{{- define "dex.staticClients.withIgnoredInlineSecret" -}}
{{- range $name := (include "dex.staticClients.confidential" . | splitList " ") -}}
{{- $client := index $.Values.oidc.staticClients $name -}}
{{- if and $client.clientID $client.clientSecret $client.clientSecretRef }}
- key: {{ $name }}
  id: {{ $client.clientID | quote }}
{{- end -}}
{{- end -}}
{{- end -}}

{{/*
Validates one static client's secret sources — at most one of the inline value,
the environment variable name and the Secret reference; none only on a public
client or on one that is left out without a secret (`optional`) — and prints it
as a YAML list item {id, env, name, key} when it is a reference, nothing
otherwise. Takes a dict with `id`, `secret`, `secretEnv`, `secretRef`, `public`,
`optional` and `fields` (the field names for the error message).
*/}}
{{- define "dex.staticClient.secretRef" -}}
{{- $id := .id -}}
{{- $sources := 0 -}}
{{- if .secret }}{{ $sources = add1 $sources }}{{ end -}}
{{- if .secretEnv }}{{ $sources = add1 $sources }}{{ end -}}
{{- if .secretRef }}{{ $sources = add1 $sources }}{{ end -}}
{{- if gt $sources 1 -}}
  {{- fail (printf "dex-app: static client %q sets more than one of %s; set exactly one" $id .fields) -}}
{{- else if and (eq $sources 0) (not .public) (not .optional) -}}
  {{- fail (printf "dex-app: static client %q sets none of %s; set exactly one" $id .fields) -}}
{{- end -}}
{{- with .secretRef -}}
  {{- if not (and .name .key) -}}
    {{- fail (printf "dex-app: static client %q: the secret reference needs name and key" $id) -}}
  {{- end -}}
- id: {{ $id | quote }}
  env: {{ include "dex.staticClient.secretEnvName" $id }}
  name: {{ .name | quote }}
  key: {{ .key | quote }}
{{ end -}}
{{- end -}}

{{/*
Every static client whose secret is a reference to a Kubernetes Secret, as a
YAML list of {id, env, name, key}: the Deployment sets one environment variable
per item from the referenced key and the dex configuration names that variable
in `secretEnv`. Every static client is validated on the way: a pre-defined
client uses the reference when it has one (an inline value next to it is
ignored and named in NOTES.txt) and is left out with neither
(dex.staticClient.hasSecret); dex-k8s-authenticator and a confidential extra
client need exactly one of the inline value and the reference, so rendering
either template fails naming the client. Two ids that map to the same variable
name fail as well: the variable would carry only one of the two secrets.
*/}}
{{- define "dex.staticClients.secretRefs" -}}
{{- $clients := .Values.oidc.staticClients -}}
{{- $refs := "" -}}
{{- range $name := (include "dex.staticClients.confidential" . | splitList " ") -}}
  {{- $client := index $clients $name -}}
  {{- if $client.clientID -}}
    {{- $inline := $client.clientSecret -}}
    {{- if $client.clientSecretRef }}{{ $inline = "" }}{{ end -}}
    {{- $refs = print $refs (include "dex.staticClient.secretRef" (dict "id" $client.clientID "secret" $inline "secretRef" $client.clientSecretRef "optional" true "fields" (printf "oidc.staticClients.%s.clientSecret and .clientSecretRef" $name))) -}}
  {{- end -}}
{{- end -}}
{{- if or .Values.isManagementCluster (eq (include "is-workload-cluster" .) "true") -}}
  {{- $refs = print $refs (include "dex.staticClient.secretRef" (dict "id" "dex-k8s-authenticator" "secret" $clients.dexK8SAuthenticator.clientSecret "secretRef" $clients.dexK8SAuthenticator.clientSecretRef "fields" "oidc.staticClients.dexK8SAuthenticator.clientSecret (a chart default; set it to \"\" to use the reference) and .clientSecretRef")) -}}
{{- end -}}
{{- range (include "dex.extraStaticClients" .Values.oidc.extraStaticClients | fromYamlArray) -}}
  {{- if and .secretRef (not .id) -}}
    {{- fail (printf "dex-app: extra static client %q: secretRef needs a literal id, not idEnv" (.name | default .idEnv)) -}}
  {{- end -}}
  {{- $refs = print $refs (include "dex.staticClient.secretRef" (dict "id" (.id | default .idEnv) "secret" .secret "secretEnv" .secretEnv "secretRef" .secretRef "public" .public "fields" "secret, secretEnv and secretRef")) -}}
{{- end -}}
{{- $envs := list -}}
{{- range ($refs | fromYamlArray) -}}
  {{- if has .env $envs -}}
    {{- fail (printf "dex-app: static client %q: another client's id also maps to the variable %s; client ids must differ after [^A-Za-z0-9] -> _" .id .env) -}}
  {{- end -}}
  {{- $envs = append $envs .env -}}
{{- end -}}
{{- $refs -}}
{{- end -}}

{{/*
The referenced client Secrets as a projected volume for the dex container: one
file per referenced static client, named like the client's environment
variable and holding the referenced key's current value. The kubelet rewrites
the files after the Secret changes; the environment variable keeps the value
dex started from, so the two differ exactly when a client secret has been
rotated (dex.clientSecrets.livenessProbe). Takes the list of
dex.staticClients.secretRefs.
*/}}
{{- define "dex.clientSecrets.volume" -}}
- name: client-secrets
  projected:
    sources:
    {{- range . }}
    - secret:
        name: {{ .name | quote }}
        {{- if .optional }}
        optional: true
        {{- end }}
        items:
        - key: {{ .key | quote }}
          path: {{ .env }}
    {{- end }}
{{- end -}}

{{- define "dex.clientSecrets.mountPath" -}}
/etc/dex-client-secrets
{{- end -}}

{{- define "dex.clientSecrets.volumeMount" -}}
- name: client-secrets
  mountPath: {{ include "dex.clientSecrets.mountPath" . }}
  readOnly: true
{{- end -}}

{{/*
The liveness probe of the dex container while static clients reference
Secrets: the upstream /healthz/live check, then one comparison per referenced
client of the Secret's current value (its projected file) with the value dex
started from (the environment variable of the same name). A rotated client
secret fails the probe naming the client's variable, the kubelet restarts the
container, the environment is resolved from the Secret again and dex starts
with the new secret: a rotation reaches dex within about a minute (the
kubelet's volume refresh, then three failed probes) without a roll of the
Deployment or a controller watching the Secrets. Dex itself reads a client
secret only at start-up, from `secret` or `secretEnv`. BusyBox wget honours
http_proxy but not no_proxy, so `-Y off` keeps the loopback check off a
cluster proxy injected into the pod. Takes the list of
dex.staticClients.secretRefs.
*/}}
{{- define "dex.clientSecrets.livenessProbe" -}}
exec:
  command:
    - sh
    - -ec
    - |
      wget -Y off -q -T 2 -O /dev/null http://127.0.0.1:5558/healthz/live
      cd {{ include "dex.clientSecrets.mountPath" . }}
      for name in{{ range . }} {{ .env }}{{ end }}; do
        [ "$(cat "$name" 2>/dev/null || true)" = "$(printenv "$name" || true)" ] && continue
        echo "the referenced Secret behind $name changed: restarting dex to load it"
        exit 1
      done
timeoutSeconds: 5
{{- end -}}

{{/*
Checks if any services in addition to Kubernetes are defined in values
*/}}
{{- define "is-any-service-listed" -}}
{{- $ok := false -}}
{{- range $k, $v := .Values.services -}}
{{- if ne $k "kubernetes" }}
{{- $ok = or $ok (ne (len $v.address) 0) -}}
{{- end -}}
{{- end -}}
{{- printf "%v" $ok -}}
{{- end -}}

{{/*
Pod scheduling constraints: renders the `nodeSelector` and `tolerations` fields,
merging the `architecture` shorthand into the explicit values for both.

Giant Swarm arm64 node pools carry a `kubernetes.io/arch=arm64:NoSchedule`
taint, so a pod bound to arm64 needs the node selector *and* the matching
toleration: with only the selector it stays Pending, with only the toleration
it may be scheduled onto any pool.

The toleration is therefore derived from the *effective* `kubernetes.io/arch`
selector, whichever of the two values set it, so pinning through `nodeSelector`
alone is as safe as pinning through `architecture`. It is skipped when an
explicit toleration already covers that taint, matching on the fields that
decide coverage rather than on the whole dict.

A `nodeSelector` that sets `kubernetes.io/arch` to something other than
`architecture` is a contradiction rather than a preference to arbitrate, so it
fails the render instead of silently discarding one of the two.
Emits nothing when unset, so rendered output is unchanged for existing users.
*/}}
{{- define "dex-app.podScheduling" -}}
{{- $nodeSelector := deepCopy (.Values.nodeSelector | default dict) -}}
{{- $tolerations := .Values.tolerations | default list -}}
{{- with .Values.architecture -}}
{{- if and (hasKey $nodeSelector "kubernetes.io/arch") (ne (index $nodeSelector "kubernetes.io/arch") .) -}}
{{- fail (printf "architecture=%s conflicts with nodeSelector.%q=%s; set only one" . "kubernetes.io/arch" (index $nodeSelector "kubernetes.io/arch")) -}}
{{- end -}}
{{- $nodeSelector = merge (dict "kubernetes.io/arch" .) $nodeSelector -}}
{{- end -}}
{{- if eq (index $nodeSelector "kubernetes.io/arch" | default "") "arm64" -}}
{{- $tolerated := false -}}
{{- range $tolerations -}}
{{- if and (eq (.key | default "") "kubernetes.io/arch") (has (.effect | default "") (list "" "NoSchedule")) -}}
{{- if or (eq (.operator | default "Equal") "Exists") (eq (.value | default "") "arm64") -}}
{{- $tolerated = true -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- if not $tolerated -}}
{{- $tolerations = concat $tolerations (list (dict "key" "kubernetes.io/arch" "operator" "Equal" "value" "arm64" "effect" "NoSchedule")) -}}
{{- end -}}
{{- end -}}
{{- $scheduling := dict -}}
{{- if $nodeSelector -}}{{- $_ := set $scheduling "nodeSelector" $nodeSelector -}}{{- end -}}
{{- if $tolerations -}}{{- $_ := set $scheduling "tolerations" $tolerations -}}{{- end -}}
{{- with $scheduling }}{{ toYaml . }}{{ end -}}
{{- end -}}

{{/*
Dex refuses an empty keysRotationPeriod once signer.type is local, so the
period always resolves to a value: oidc.signer, then oidc.expiry.signingKeys,
then the 6h Dex applies when neither is set.
*/}}
{{- define "dex.signer.keysRotationPeriod" -}}
{{- $signer := .Values.oidc.signer | default dict -}}
{{- $expiry := .Values.oidc.expiry | default dict -}}
{{- $signer.keysRotationPeriod | default $expiry.signingKeys | default "6h" -}}
{{- end -}}
