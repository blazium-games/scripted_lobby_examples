# AGENTS.md — Authoring Rules for Scripted Lobby Packs (`games_slobby`)

Follow these rules whenever you create, edit or review a lobby pack in this repository. A pack is `main.luau` (any number of `.lua` / `.luau` files in a zip) plus an optional `blazium.json`.

Facts below were read from the engine source at the commit named in [`types/blazium_lobby.d.luau`](types/blazium_lobby.d.luau). If something is not here, do not guess: check the source or leave it out. Run `python3 scripts/validate.py` before you finish.

## 1. Hard rules

- **Luau only.** `os`, `debug`, `getfenv`, `setfenv` and `newproxy` are nil in a pack. Do not use `loadstring` or `require`. There is no file access (`system.read_file_as_string` returns `nil` inside a lobby callback).
- **Declare what you use** in `blazium.json`: `uses` (`config`, `secrets`, `sapi`, `http`), `data.read` / `data.write` (`game`, `global`, `channel`, `user`, `lobby`), `boards` (every board name), and `http.allow`. Writing a scope also lets you read it. An undeclared use raises `not_declared`.
- **Manifest fields.** The engine reads only `data`, `boards`, `uses` and `http`. `name`, `version`, `plan` and `channel` are not manifest fields: plan and channel come from the signed load request. The schema in [`schema/blazium.schema.json`](schema/blazium.schema.json) is stricter than the engine and rejects unknown fields on purpose.
- **HTTP only through the allow list.** `system.http_request` needs `"http"` in `uses` and a non-empty `http.allow` of host names (no scheme, port or path; HTTPS only; at most 32). It is asynchronous: handle the answer in the callback.
- **Never put a secret in code** or in a payload. Use `secrets.get` (needs `"secrets"`).
- **Placeholder hosts only** in examples: `api.example.invalid`, `example.com`. No real hostnames, no IP addresses, no keys, no staff or admin routes. `scripts/scan_public.py` fails on them.
- **Do not define engine hooks that do not exist.** `begin_turn`, `on_turn_timeout`, `_can_peer_ready`, a global `end_turn`, `on_connecting`, `on_authorized` and `on_connected` are not lobby hooks. Do not use the `lobby.rpc`, `lobby.public_data`, `lobby.peers`, `lobby.host` or `lobby.set` stubs. `validate.py` rejects them.
- **Be quick.** Budgets are in section 3. Three budget overruns silence the lobby's script.
- **Do not copy the Scripted API logic here.** It lives in <https://github.com/blazium-games/scripted_api_examples>. A lobby asks, the logic decides and pays.

## 2. Engine callbacks

A callback is a **global function** with one of these exact names. `peer` is the `User` handle of the player the callback is about; `lobby` is the `Lobby` handle.

| Function | Arguments | Result | Budget |
|---|---|---|---|
| `_on_lobby_created` | `peer, lobby` | `false` or `{ error }` refuses creation; `nil` and anything else allows. A script error refuses. | 1000 ms |
| `_can_peer_join` | `peer, lobby` | Same as above. | 1000 ms |
| `_on_peer_joined` | `peer, lobby` | Ignored. | 1000 ms |
| `_on_peer_leave` | `peer, lobby` | Ignored. The player is already out of the member list. | 1000 ms |
| `_on_host_changed` | `peer, lobby` | Ignored. `peer` is the NEW host. Runs right after `_on_peer_leave` when the host leaves. Not called when the lobby closes. | 1000 ms |
| `_can_peer_chat` | `peer, lobby, msg, meta` | Only `true` allows. `false`, `nil` or any non-boolean rejects. **A script error allows the message.** Absent: allowed. | 1000 ms |
| `_can_peer_action` | `peer, lobby, action_id` | `true` approves. `false` or `nil` refuses. `{ error, code? }` refuses with that text. Return only these: another value type counts as approval. Absent, or a script error: only the engine's own ids (`move`, `attack`, `use_item`) continue. | 1000 ms |
| `on_action` | `peer, lobby, args` | Any JSON-able value goes back to the client. `{ error, code? }` becomes a protocol error. | 1000 ms |
| `_on_lobby_tick` | `lobby, dt_ms` | Ignored. Runs for every lobby on every server tick. | **20 ms** |
| `_on_backend_result` | `body` | Ignored. | 20 ms |
| *any name you pass to* `lobby:start_timer(name, seconds)` | `{ lobby_id }` (no player) | Ignored. Use `_lobby_get_current()` to get the lobby. | 1000 ms |
| *handlers of* `_lobby_rpc_register(name, fn)` | the request body as a table | Reply value, or raise `{ code, message }`. | 50 ms |
| *callbacks of* `sapi.call`, `sapi.read`, `system.http_request` | one result table | Ignored. No calling player. | 20 ms |

Details that matter:

- `on_action` runs only while the lobby state is `in_game` (the action id `start_game` is the one exception). A pack with no waiting room calls `lobby:set_state("in_game")` in `_on_lobby_created`.
- The client sends op `game_action` with `{ action_id, params }`. The payload is at most 8 KiB and the id at most 64 characters. In `args.params`, strings, numbers and booleans arrive as themselves; **objects and arrays arrive as JSON strings** (decode with `system.decode_json`). In chat `meta` nested values arrive as `nil`.
- An error `code` you return is cut to 32 letters, digits and underscores; the text to 160 characters.
- Chat: message at most 256 bytes, `meta` at most 2 KiB.

## 3. Budgets and limits

- A callback has 1000 ms and 1,000,000 instructions unless the table above says otherwise. The engine has 8 MiB of memory per pack.
- **Script variables are scratch space.** One engine serves every lobby of the pack on the server, and an idle engine is dropped after about 10 minutes. Never keep anything you must not lose in a top-level variable. Use `lobby:set_data`, `data.*` or boards.
- The `User` handle is rebuilt for every callback. `User:set_data` does not last beyond one callback.
- `lobby:set_data` (public lobby data, also shown in listings): at most 32 keys, 2 KiB per value, 8 KiB in total, keys up to 128 characters.
- `lobby:broadcast`: at most 8 KiB per payload, 32 events and 64 KiB per callback. It returns `false` when refused.
- `lobby:start_timer`: 0 to 86400 seconds, at most 32 per lobby, not cancellable.
- `data.*`: keys are 1 to 128 of `A-Za-z0-9_.:-`. Writes of one callback commit together when it returns and are dropped if it raises. A refused call raises a table `{ ok = false, code, message, scope? }` — use `pcall`. Lobby data expires a day after its last write.
- `sapi.call` nests at most 4 deep, body at most 64 KiB, and the player must be a member of the lobby. `system.http_request` limits per plan are in [`examples/outbound-http`](examples/outbound-http).
- The server counts internal calls against per-plan limits that are only logged for now. Do not rely on either behavior.

## 4. Known behavior at the pinned commit

- **Answers to async calls are broadcasts.** `sapi.call`, `sapi.read`, `system.http_request` and RPC handlers finish later with no calling player. Send results with `lobby:broadcast`. There is no way to message one player; put `peer_id` in the payload.
- **Broadcasts are sent only after a lobby callback, `on_action` or `_on_lobby_tick`.** One queued from a timer, an async callback or an RPC handler waits until that lobby next runs one of them. Define an empty `function _on_lobby_tick(lobby, dt_ms) end` to send it within one tick.
- **There is no host getter, member count, current-turn getter or lobby id** on the `Lobby` handle. Keep them in `lobby:set_data` (set the host in `_on_lobby_created` and `_on_host_changed`).
- Methods that name a player (`kick`, `ban`, `is_banned`, `set_turn_order`, `rotate_turn_to`, `skip_turn`) take the player id **string** (`peer:get_id()`). `unlock_achievement`, `set_stat`, `record_event` and `set_presence` take the `User` handle of the callback that is running.
- `skip_turn(id)` works only for the player who holds the turn. The engine repairs the turn order when a player leaves and sends `turn_changed`.
- `sapi.call` is always a POST to `/{logic}/{action}`. GET-only actions (`hub/bootstrap`, `daily/status`, `wheel/status`) answer `unknown_action`.
- `_lobby_get_current()` is an engine function. It returns the running lobby inside any callback, including timers.
- *Observed in the source, not run:* the 64 KiB per-callback byte counter behind `lobby:broadcast` appears to be reset only on the tick path. A pack that broadcasts a lot and defines no tick function may therefore see `broadcast` return `false` earlier than expected. Check the return value, and keep payloads small.

## 5. Decision checklist

1. Does a callback already exist for this? Use the table in section 2. If not, it is not an engine hook.
2. Who decides: the lobby or a logic? Anything with currency, rewards or fairness belongs in the Scripted API.
3. Must the state survive the lobby? Then it is not a script variable. Choose `lobby:set_data` (this lobby), `data.*` (stored), or a board.
4. Does the answer arrive later? Then use a callback, broadcast the result, and add the empty tick.
5. Does it touch the network? `http.allow`, the callback, a plan limit, a timeout, no secrets in code.
6. Is every `uses`, `data` scope, board name and allow-list host declared in `blazium.json`?
7. Is it fast? No loops over players in `_on_lobby_tick`, no work you cannot bound.
8. `python3 scripts/validate.py` and `python3 scripts/scan_public.py` pass.

## 6. Global names

Pack globals: `system`, `data`, `board`, `config`, `secrets`, `sapi`, `_lobby_rpc_register`, `_lobby_get_current`. Handles: `User`, `Lobby`. Everything is typed in [`types/blazium_lobby.d.luau`](types/blazium_lobby.d.luau). Keep this file and [`llms.txt`](llms.txt) in step with that list and with the API repo's AGENTS.md.
