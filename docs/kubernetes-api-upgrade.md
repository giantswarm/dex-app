# Upgrading

## Removed Kubernetes APIs

This chart requires Kubernetes 1.25 or newer. It uses `networking.k8s.io/v1` Ingress and `policy/v1` PodDisruptionBudget. It does not create PodSecurityPolicy or the authenticator RBAC that granted access to it. The authenticator uses the namespace's default ServiceAccount.

A release installed before Kubernetes 1.25 may still contain `policy/v1beta1` PodSecurityPolicy in its stored Helm manifest. Removing the template does not repair that stored manifest. Before upgrading such a release on Kubernetes 1.25 or newer, follow the [Helm mapkubeapis migration instructions](https://github.com/helm/helm-mapkubeapis) to remove obsolete API entries. Back up the release metadata and check the plugin's dry-run output first.

## Multiple customer authenticators

With more than one customer connector, each authenticator has its own `/connectors/<id>/` path on the login host, with its callback at `/connectors/<id>/callback`. The chart registers these callbacks in Dex. A single customer authenticator keeps `/` and `/callback`.
