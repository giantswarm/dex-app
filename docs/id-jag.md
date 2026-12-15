# ID-JAG issuance

Dex can issue an Identity Assertion JWT Authorization Grant (ID-JAG) through
[OAuth token exchange (RFC 8693)](https://www.rfc-editor.org/rfc/rfc8693.html),
following [draft-ietf-oauth-identity-assertion-authz-grant-06](https://www.ietf.org/archive/id/draft-ietf-oauth-identity-assertion-authz-grant-06.html).
The client exchanges its own Dex ID token for an ID-JAG, then presents the
ID-JAG to the Resource Authorization Server using the
[JWT bearer grant (RFC 7523)](https://www.rfc-editor.org/rfc/rfc7523.html#section-2.1).
That authorization server issues the access token the client uses at the
protected resource, such as an MCP server.

Issuance is off by default. The bundled Dex image, `2.46.1-gs.10`, contains
[giantswarm/dex#109](https://github.com/giantswarm/dex/pull/109), including
upstream dexidp/dex#4611, dexidp/dex#5150, dexidp/dex#5179,
dexidp/dex#5180 and dexidp/dex#5181, and
[giantswarm/dex#110](https://github.com/giantswarm/dex/pull/110), carrying
dexidp/dex#5239, and
[giantswarm/dex#111](https://github.com/giantswarm/dex/pull/111), carrying
dexidp/dex#5267. Enabling issuance needs two settings:

- `oidc.tokenExchange.tokenTypes` lists `urn:ietf:params:oauth:token-type:id-jag`.
- Each client that may obtain ID-JAGs sets `idJAGPolicies`: the audiences
  (Resource Authorization Server issuers) and the scopes it may request. A
  client without a policy cannot obtain one, and a public client cannot have
  one. The chart rejects a configured policy when issuance is disabled or
  the client is public.

The server needs the token-exchange grant in `oidc.grantTypes` when that list
is set. To issue grants, the client and the connector that issued the subject
ID token must also permit token exchange in their respective `grantTypes`.
An empty server list uses Dex's defaults. Empty client or connector lists do
not restrict token exchange. The client authenticates to Dex with its client
secret. Its registration and
authentication at the Resource Authorization Server are independent.

| Setting or parameter | Meaning |
|---|---|
| `idJAGPolicies.allowedAudiences` | Resource Authorization Server issuer identifiers, matching the ID-JAG `aud` claim. These are not MCP resource identifiers. |
| `idJAGPolicies.allowedScopes` | Scopes Dex may include for this client across its allowed audiences. Requested scopes are intersected with this list; an entirely refused nonempty request fails. An omitted scope requests an unscoped grant, even when the list is empty. The Resource Authorization Server applies its own policy. |
| `idJAGPolicies.audienceClientIDs` | Each allowed issuer's registration of this client, used as the ID-JAG `client_id`. Omit an entry only when that ID equals the client's Dex ID. |
| `idJAGPolicies.audienceClaims` | Per allowed issuer, the subject ID token claims copied into its ID-JAGs; only `groups`. With a verified email the ID-JAG also carries `email_verified`. |
| Token request `resource` | The protected resource identifier, distinct from `audience`. MCP clients must send the discovered resource identifier unchanged. Dex supports one resource per ID-JAG request. |
| Token request `connector_id` | Optional. Dex's extension naming the connector that issued the subject ID token; without it Dex reads the connector from the token. When sent it must match. This is not an OAuth-standard parameter. |

`idJAGPolicies` and its field names are upstream Dex configuration, not
standard OAuth metadata. The token type
`urn:ietf:params:oauth:token-type:id-jag`, JWT header type `oauth-id-jag+jwt`,
and the `aud`, `client_id`, `resource` and `scope` claims are defined by the
ID-JAG draft. `oidc.tokenExchange.tokenTypes` mirrors Dex's
`oauth2.tokenExchange.tokenTypes`; it enables ID-JAG issuance but does not
restrict ordinary ID-token or access-token exchange.

```yaml
oidc:
  tokenExchange:
    tokenTypes:
    - urn:ietf:params:oauth:token-type:id-jag
  staticClients:
    muster:
      grantTypes: [authorization_code, refresh_token]
      idJAGPolicies:
        allowedAudiences:
        - https://authorization.example.com
        allowedScopes:
        - mcp
        audienceClientIDs:
          https://authorization.example.com: muster-backend-client
```

This example stages the policy on an already configured confidential `muster`
client while keeping token exchange disabled. Retain any other login grants
that client needs. After activation, its ID-JAG request sends
`audience=https://authorization.example.com` and, for example,
`resource=https://mcp.example.com/mcp`. Audience and resource can share a host,
but must be taken from their respective metadata rather than inferred from
each other.

For an existing client, enable issuance in two stages. Upstream
[dexidp/dex#5179](https://github.com/dexidp/dex/pull/5179) types newly issued
access tokens as `at+jwt` for clients with a policy, but previously issued
untyped access tokens can still pass as ID tokens until they expire:

1. Enable the ID-JAG token type and configure the policy with an explicit
   client `grantTypes` list that excludes token exchange, for example
   `[authorization_code, refresh_token]` when those are the client's existing
   login grants. Keep every grant the client still needs. Empty is not a
   restriction. Roll out this configuration to every Dex replica.
2. Wait the maximum remaining lifetime of all access tokens issued before
   that rollout completed. Dex uses `expiry.idTokens` for access tokens too;
   account for the previous value, not only the current value.
3. Add `urn:ietf:params:oauth:grant-type:token-exchange` to the client's grant
   list. Verify its ID token succeeds and its access token is refused.

The `at+jwt` header distinguishes token purpose; it does not make Dex's access
tokens a complete implementation of RFC 9068. Check consumers of these
clients' access tokens before enabling their policies.

These settings configure only Dex's IdP Authorization Server role. They do
not implement ID-JAG redemption, MCP authorization discovery, per-resource
access-token validation, user or group access policy, or A2A authentication.
This issuance path accepts Dex ID tokens issued to the requesting client. It
does not implement actor-token delegation, refresh-token subjects, multiple
resources, or group claims. This flow uses `scope` and `resource`, not Rich
Authorization Requests. Do not send `authorization_details`: the carried
upstream implementation ignores it. Its rejection is addressed separately in
[dexidp/dex#5237](https://github.com/dexidp/dex/pull/5237) and is not carried here.
The Resource Authorization Server must validate the resource and scopes.
