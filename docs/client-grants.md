# Client grant restrictions

An optional `grantTypes` list sets Dex's per-client grant restriction. Dex
refuses any other grant for that client with `unauthorized_client`. The list only
narrows `oidc.grantTypes`; it never enables a grant the installation leaves off.

- A built-in client (`oidc.staticClients.<name>`) without `grantTypes` gets
  `authorization_code`, `refresh_token` and
  `urn:ietf:params:oauth:grant-type:device_code`. Token exchange needs an
  explicit list: Dex accepts an empty secret from a public client, so a public
  client allowed to exchange could turn any ID token a login connector's issuer
  signed for another application into a token for this installation. The
  schema refuses `client_credentials` on a built-in client,
  `dexK8SAuthenticator` included.
- A public extra client (`oidc.extraStaticClients`, list or map form, with
  `public: true`) without `grantTypes` gets the same three grants as a built-in
  client, for the same reason. A confidential extra client without `grantTypes`
  uses the server policy without a chart-generated grant list. Dex requires an
  application to opt in to `client_credentials` explicitly.
- `allowedConnectors` on a built-in client limits the connectors it signs in through.
  Empty allows every connector.

The example assumes a connector keyed `staff` is already configured.

```yaml
oidc:
  grantTypes:
  - authorization_code
  - refresh_token
  - urn:ietf:params:oauth:grant-type:device_code
  - urn:ietf:params:oauth:grant-type:token-exchange
  - client_credentials
  staticClients:
    muster:
      grantTypes: [authorization_code, refresh_token]
      allowedConnectors: [staff]
  extraStaticClients:
    application:
      name: Application
      secretRef:
        name: dex-client-application
        key: secret
      grantTypes: [client_credentials]
```

A `client_credentials` token identifies the application, not a person. What it may
do is decided by the RBAC of the service it calls.

The Dex image must support per-client `grantTypes`. An older image ignores the field
and lets every confidential client use `client_credentials` once `oidc.grantTypes`
lists it.

Run the chart checks with `make test-chart`. The protocol CI job uses the chart's
released image, extracts its binary and web assets without starting it, and runs
the protocol check in a resource-limited container without external networking:

```bash
bash helm/dex-app/tests/client_grants_container_test.sh
```

Set `CONTAINER_RUNTIME=podman` to use Podman. To use an already extracted binary
and web assets instead:

```bash
DEX_BINARY=/path/to/usr/local/bin/dex DEX_WEB_DIR=/path/to/srv/dex/web \
  bash helm/dex-app/tests/client_grants_protocol_test.sh
```

The protocol check uses loopback HTTP and in-memory storage. It verifies that
clients with default or explicit login grants cannot obtain application tokens,
an opted-in application can, and both login clients still accept authorization
code requests. It also verifies that a public built-in client is refused token
exchange, redeems an authorization code with S256 PKCE, and completes device
approval and code redemption with S256 PKCE. Both completed flows return access,
ID and refresh tokens. A client listing token exchange can use it.
