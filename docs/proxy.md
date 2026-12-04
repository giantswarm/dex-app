# Proxy configuration

`cluster.proxy.http`, `cluster.proxy.https` and `cluster.proxy.noProxy` supply Dex's `HTTP_PROXY`, `HTTPS_PROXY` and `NO_PROXY` environment variables. Entries supplied by `dex.env` or `dex.envVars` take precedence, and generated proxy entries never duplicate their names.

Generated `NO_PROXY` includes the Kubernetes API Service IP through Kubernetes' `$(KUBERNETES_SERVICE_HOST)` expansion, loopback and in-cluster DNS suffixes. Include the installation's pod and Service CIDRs in `cluster.proxy.noProxy` for other cluster IPs. An explicit `NO_PROXY` override must include these bypasses itself.

Chart-level overrides apply where no admission policy replaces them. Installations using the platform's `inject-proxy-env` Kyverno policy receive that policy's proxy values when Pods are created; its mutation takes precedence over chart values. The chart also supports installations without that policy.
