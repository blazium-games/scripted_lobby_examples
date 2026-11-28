# lobby-data-scope

The persistent store, declared in `blazium.json`:

```json
{ "data": { "read": ["lobby", "user"], "write": ["lobby", "user"] } }
```

Scopes are `global` (also spelled `game`), `channel`, `user` and `lobby`. A write grant also allows reads of that scope. A call to a scope that is not declared raises `{ ok = false, code = "not_declared" }`.

| Call | Meaning |
|---|---|
| `data.lobby:incr(key, delta)` | Add to a number, return the new value. Lobby keys live a day past the last write. |
| `data.user:set(key, value, { ttl = seconds })` | Write for the calling player. `data.user(id)` names another player who is in the lobby. |
| `data.lobby:get_versioned(key)` | Value and version (`0` for a missing key). |
| `data.lobby:cas(key, version, value)` | Write only if the version still matches. Returns `true` or `false`. A `cas` cannot follow another write to the same key in one callback. |

Also available on every scope: `get`, `get_many` (up to 100 keys), `delete`, `list({ prefix, after, limit })` which returns the rows and a cursor. A `nil` value in `set` deletes the key. Keys are 1 to 128 characters of `A-Z a-z 0-9 _ . : -`.

Things to know:

- Methods use a colon: `data.lobby:get("k")`. A dot raises an error telling you so.
- Writes of one callback apply together when it returns. If it raises or runs out of budget they are dropped.
- Failures raise a table (`code`, `message`, maybe `scope`). Catch it with `pcall`, as the `try` helper does.
- Public data on the live lobby (`lobby:set_data`) is a separate thing: it is shown in listings, lives in memory and is capped at 32 keys of 2 KiB, 8 KiB in total.
- The persistent store is separate from the Scripted API's own data. See [`sapi-call-and-read`](../sapi-call-and-read) to reach that one.
- The owner must turn on the lobby data capability for the game, otherwise calls raise `feature_disabled`.
