# Client grant restrictions

Each static client gets a `grantTypes` list, Dex's per-client grant restriction. Dex
refuses any other grant for that client with `unauthorized_client`. The list only
narrows `oidc.grantTypes`; it never enables a grant the installation leaves off.

- A built-in client (`oidc.staticClients.<name>`) without `grantTypes` gets every grant
  but `client_credentials`. The schema refuses `client_credentials` on a built-in
  client, `dexK8SAuthenticator` included.
- An extra client (`oidc.extraStaticClients`, list or map form) without `grantTypes`
  gets the same list. An application that needs `client_credentials` lists it.
- `allowedConnectors` on a built-in client limits the connectors it signs in through.
  Empty allows every connector.

```yaml
oidc:
  grantTypes:
  - authorization_code
  - refresh_token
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
