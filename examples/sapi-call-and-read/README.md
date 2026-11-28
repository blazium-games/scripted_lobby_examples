# sapi-call-and-read

Calls the Scripted API's logics from a lobby. The logic names (`daily`, `wheel`, `hub`, ...) come from the base scripts in the API examples repo: <https://github.com/blazium-games/scripted_api_examples>. They are not copied here.

```json
{ "uses": ["sapi"] }
```

## `sapi.call(logic, { action?, body?, user?, idempotency_key? }, fn)`

- `logic` is lowercase letters, digits, `-` or `_` (up to 64). `action` looks like `claim` or `custom/craft`.
- It always reaches the API as a **POST**. An action that the logic only defines for `GET` (for example `daily/status` or `hub/bootstrap`) answers `404 unknown_action`.
- `user` must be a player in the lobby. It defaults to the calling player, and is empty inside a timer, tick or async callback, so pass it explicitly there.
- `body` is encoded as JSON, at most 64 KiB.
- A callback may call `sapi.call` again. Calls between services nest at most 4 deep (`call_depth`).
- `idempotency_key` (optional) makes a retry of the same logical call safe.

## `sapi.read(scope, key, [user_id,] fn)`

`scope` is `global`, `channel` or `user`. A `user` read needs the player id as the third argument.

## The callback table

| Field | Meaning |
|---|---|
| `ok` | `true` for a 2xx status. |
| `status` | HTTP status of the answer. |
| `body` | The parsed JSON answer. A logic written with the base `router` answers `{ ok, data, ... }` or `{ ok = false, error = { key, message } }`. |
| `found`, `value`, `version` | Copied up from `body` when present. This is what `sapi.read` answers. |
| `code` | From `body.error.code` when the platform itself refused (not the logic). |
| `error` | Transport-level error text when there was one. |

Real tables are in [`payloads/sapi/`](../../payloads/sapi).

## Rules

- The callback has a 20 ms budget and no calling player. Keep it to a broadcast and a little data work.
- A refused call raises a table `{ ok = false, code, message }` before anything is sent: `not_declared` (add `sapi` to `uses`), `bad_request`, `bad_value`, `forbidden` (the user is not in the lobby), `call_depth`, `busy`, `feature_disabled`, `not_configured`, `over_plan_limit`, `rate_limited`. Use `pcall` when you must survive it.
- Internal calls count against per-plan limits (per callback and per hour). At the pinned engine commit the counters only log when they are over; do not build on that.
- The owner must enable the lobby capability for the game, or calls answer `feature_disabled`.
- A broadcast queued from the callback is sent the next time that lobby runs a callback or a tick. The recipe defines an empty `_on_lobby_tick` so it goes out within one tick.
