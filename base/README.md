# Base lobbies

Three small lobby packs that sit in front of the base logics of the Scripted API. The lobby asks; the logic decides and pays. The logic sources are in the API repo's templates: <https://github.com/blazium-games/scripted_api_examples> (this repo does not copy them).

| Pack | Does | Logic it needs |
|---|---|---|
| [`hub/`](hub) | One `hub_status` message: is the daily reward claimable, how many spins were used today | reads the stored state of `daily` and `wheel` |
| [`daily/`](daily) | `daily_claim`, `daily_dispenser`, `daily_state` | `daily` |
| [`wheel/`](wheel) | `wheel_spin`, `wheel_state` | `wheel` |

Each folder is one pack: `main.luau` plus `blazium.json` (`{"uses": ["sapi"]}`). Zip the two files of one folder (stored, not compressed, no `.as` files) and publish it as the lobby pack of a channel, as described in the scripted lobbies section of the multiplayer docs (linked from the top-level README).

How they work, and what to know:

- **All three work without a waiting room.** `_on_lobby_created` calls `lobby:set_state("in_game")`, because the engine runs `on_action` only while the lobby is `in_game` (the one exception is the `start_game` action).
- **`sapi.call` is always POST.** The logics' GET `status` actions cannot be called from a lobby. The `daily` and `wheel` packs read the stored per-player state with `sapi.read("user", "daily:state", id, fn)` and `"wheel:state"` instead, and the hub combines those two reads. The hub logic's own `bootstrap` action is GET-only too, so the hub pack does not call it.
- **Answers are broadcasts.** `sapi.call` and `sapi.read` finish later in a callback that has no calling player. The callback sends the result with `lobby:broadcast`, so every member of the lobby receives it. Each payload carries `peer_id`; a client shows it only to the player it is for. There is no way to message a single player from a lobby callback.
- **The empty `_on_lobby_tick`** makes the engine flush those broadcasts within one tick; without it they would wait for the next callback.
- **Logic errors and platform errors differ.** A logic answers `r.body.error.key` (`already_claimed`, `cooling_down`, ...); the platform answers `r.code` (`feature_disabled`, `unknown_logic`, ...). The packs forward both.
- **Rate limits live in the logics.** The daily logic allows 30 calls per minute per player and the wheel 20, so the lobby does not add its own counter.
- **The `peer` is a member.** `sapi.call` needs the player to be a member of the lobby, which they are while the callback runs.

Wrap or extend a base pack with your own rules: [`examples/extend-base`](../examples/extend-base).
