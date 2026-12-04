# Dex image

`dex.image.repository`, `dex.image.tag`, `dex.image.digest` and `dex.image.pullPolicy`
use the upstream chart's image fields. A non-empty field takes precedence over the
corresponding `dex.dex.image` setting. An empty repository uses
`<dex.dex.image.registry>/<dex.dex.image.name>`; an empty tag or pull policy uses the
existing `dex.dex.image.tag` or `dex.dex.image.pullPolicy` value.

A non-empty digest selects `repository@digest` instead of `repository:tag`:

```yaml
dex:
  image:
    digest: sha256:0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef
```

This keeps the chart's image repository and pins it by digest. To select another
repository, set `dex.image.repository` as well. Without a digest, at least one of
`dex.image.tag` and `dex.dex.image.tag` must be non-empty.
