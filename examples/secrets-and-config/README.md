# secrets-and-config

```json
{ "uses": ["config", "secrets"] }
```

- `config.get(name, default)`: remote config for the game, one JSON value per name. A value set for the lobby's release channel wins over one set for all channels. Returns `default` when nothing is set.
- `secrets.get(name)`: a write-only secret. Returns the string, or `nil` when it does not exist. The owner sets secrets and config outside the pack (the `chauffeur lobby config` and `chauffeur lobby secret` commands, or the lobby tab of the game editor; see the docs linked from the README).

Rules for this recipe's code:

- Never write a secret into the source, a lobby's public data, a broadcast or an action reply.
- Compare on the server and send back a yes or no.
- Use `pcall` if a missing secret store must not fail the whole callback: an unreadable secret raises `secret_unreadable`.
- The plan caps how many config values and secrets a game can hold.
