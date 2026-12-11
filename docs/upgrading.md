# Upgrading

## ServiceAccount naming

The chart uses the upstream Dex chart's `serviceAccountName` helper. With `dex.serviceAccount.create: true`, an empty `dex.serviceAccount.name` uses the subchart fullname (`dex` by default). The Deployment and both RBAC bindings reference that account. Upgrading from a release-derived ServiceAccount name to `dex` rolls the pods once.

Set `dex.serviceAccount.name` to the existing account's name to preserve it during an upgrade.

With `dex.serviceAccount.create: false`, an empty name uses the namespace's `default` ServiceAccount. Set `dex.serviceAccount.name` to use another existing account.

## Resource names and ownership

`dex.fullnameOverride` sets the subchart object names. The parent Ingress and HTTPRoute backends use the subchart's Service name, including when an empty override lets the upstream helper derive the name from the release.

The ServiceMonitor reads its `job` value from the Service's `app.kubernetes.io/name` label, so renaming the Service keeps `job="dex"`.

The parent chart owns the configuration Secret, Ingress and PodDisruptionBudget. Keep `dex.configSecret.create`, `dex.ingress.enabled` and `dex.podDisruptionBudget.enabled` false. Enabling those subchart resources is rejected by the values schema. Configure ingress through the parent `ingress` values, or use `route` for Gateway API.
