# Token exchange delegation

A client listed in `oidc.tokenExchange.delegation` may send an `actor_token` next
to the `subject_token` ([RFC 8693](https://www.rfc-editor.org/rfc/rfc8693.html)).
Dex verifies both. The issued token keeps the person as `sub` and names the
service or agent that acts for them in `act`.

```yaml
oidc:
  tokenExchange:
    delegation:
    - clientID: gateway
      actorConnectors: [agents]
      allowedAudiences: [backend]
      allowedScopes: [tools:read]
```

| Setting | Meaning |
|---|---|
| `clientID` | The client that exchanges the tokens. A public client is refused. |
| `actorConnectors` | The connectors that may verify the actor token. The client cannot use one of them as `connector_id` for a subject token. |
| `allowedAudiences` | Client IDs the token may name with the `audience` parameter, besides the client's own. Each must list the client in `trustedPeers`. List only backends that read `act`: others see a token of the person. |
| `allowedScopes` | Scopes the token may carry beyond Dex's standard ones. |

Both tokens must name the exchanging client in `aud`, also when a connector
verifies them. An actor connector with `validateTokenExchangeAudience` requires
its own `clientID` there too.

The client and both connectors must permit token exchange in their `grantTypes`
when they set the list. Without a `connector_id`, the subject token is one Dex
issued. The list is empty by default, and Dex then refuses every `actor_token`.
