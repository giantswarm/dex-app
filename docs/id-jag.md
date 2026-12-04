# ID-JAG issuance

Dex can issue ID-JAGs (Identity Assertion JWT Authorization Grants,
draft-ietf-oauth-identity-assertion-authz-grant) through token exchange. A
client exchanges an ID token Dex issued to it for an ID-JAG naming one
Resource Authorization Server, which redeems it for its own access token.

It is off by default. It needs a Dex image that carries upstream
dexidp/dex#4611, and two settings:

- `oidc.tokenExchange.tokenTypes` lists `urn:ietf:params:oauth:token-type:id-jag`.
- Each client that may obtain ID-JAGs sets `idJAGPolicies`: the audiences
  (Resource Authorization Server issuers) and the scopes it may request. A
  client without a policy cannot obtain one, and a public client cannot have
  one. The chart refuses both mistakes at render time, as Dex would at start.

The client also needs the token-exchange grant: in `oidc.grantTypes` when that
list is set, and in the client's own `grantTypes` when it narrows them.

```yaml
oidc:
  tokenExchange:
    tokenTypes:
    - urn:ietf:params:oauth:token-type:id-jag
  staticClients:
    muster:
      idJAGPolicies:
        allowedAudiences:
        - https://mcp-kubernetes.example.com
        allowedScopes:
        - mcp
  extraStaticClients:
    gateway:
      idJAGPolicies:
        allowedAudiences:
        - https://chat.example.com
```
