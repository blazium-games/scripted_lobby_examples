# lobby-rpc

Lets a Scripted API logic call a handler in a running lobby.

**Lobby side (this pack).** `_lobby_rpc_register(name, handler)`, called at load time. The wrapper `lobby.rpc.register` that the docs mention lives in the engine's own `scripts/global/lobby.lua`, which a pack does not load, so the pack calls the global function.

**API side (not in this repo).** A logic with `"lobby"` in `uses` runs `lobby.call(lobby_id, "announce", { text = "..." })`. See the API examples repo: <https://github.com/blazium-games/scripted_api_examples>, and the platform table in the Scripted API reference linked from the README.

| Rule | Value |
|---|---|
| Names | `a-z 0-9 _ -`, up to 64 characters |
| Names per pack | 64 |
| Body | A JSON object, delivered to the handler as a table |
| Budget | 50 ms |
| Unknown name | HTTP 404, code `unknown_rpc` |
| Reply | Whatever the handler returns, if it can be turned into JSON |
| Refusal | `error({ code = "...", message = "..." })`. Any other error becomes code `script_error` (the message is cut to 200 characters). |

The handler runs with the lobby as context, so `_lobby_get_current()` returns it. If the API call names a player who is in the lobby, that player is also the calling player for `data.user` and similar calls.

The handler runs on the game thread. A broadcast it queues is sent the next time the lobby runs a callback or a tick; the empty `_on_lobby_tick` in `main.luau` sends it within one tick.

Example bodies and replies: [`payloads/rpc/`](../../payloads/rpc).
