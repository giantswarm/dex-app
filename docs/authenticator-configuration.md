# Authenticator configuration

`client.logoURI` sets the logo for the Dex frontend and customer dex-k8s-authenticator. Compatibility overrides are read in this order: top-level `logoURI`, `dex.logoURI`, then `client.logoURI`. Remove the compatibility keys when moving to `client.logoURI`.

Customer authenticator pods carry a checksum of their configuration. Logo, issuer and connector configuration changes roll the pods, including list and map connector forms.

The removed `extraVolumes`, `extraVolumeMounts`, `dex.extraVolumes` and `dex.extraVolumeMounts` keys are rejected. Use `dex.volumes` and `dex.volumeMounts` instead.
