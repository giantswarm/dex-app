# Upstream chart patches

| Patch | Upstream mechanism | Exit |
| --- | --- | --- |
| `sync/patches/servicemonitor/000-servicemonitor.patch` | ServiceMonitor `jobLabel` selects the Service's `app.kubernetes.io/name` label. | Tracked in [dexidp/helm-charts#178](https://github.com/dexidp/helm-charts/issues/178). Remove this patch when the vendored upstream release selects a Service label key. |
