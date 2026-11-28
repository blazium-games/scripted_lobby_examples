# turn-based

Turns, driven by methods on the `Lobby` handle:

| Method | Used for |
|---|---|
| `lobby:set_turn_order(peer_ids)` | Sets the order from a list of player id strings. The first one holds the turn. Ids that are not in the lobby are dropped. |
| `lobby:end_turn()` | Advances the engine's turn index by one (wraps around). |
| `lobby:skip_turn(peer_id?)` | Same advance, and with an id it only works if that player holds the turn. Used for the timeout. |
| `lobby:rotate_turn_to(peer_id)` | Jumps to one player. Used to keep the engine and the pack's own record equal. |
| `lobby:start_timer(name, seconds)` | Calls the global function `name` later with `{ lobby_id = "..." }`. |

**Not engine hooks.** `begin_turn`, a global `end_turn`, `on_turn_timeout` and `_can_peer_ready` are never called by the engine. If a pack defines functions with those names, they are only its own helpers. This recipe's timeout is the timer `turn_timeout`, which the pack starts itself.

Details worth knowing:

- There is no getter for the current turn owner on the handle. The pack mirrors it in the lobby's public data (`turn_owner`, `turn_order`, `turn_deadline_ms`).
- When a player leaves, the engine repairs its own turn order and runs `_on_peer_leave`. The pack repairs its copy the same way: the turn passes to whoever now sits in the leaver's slot.
- Timers cannot be cancelled and a lobby can hold 32. The pack records a deadline and ignores a timer that fires early.
- A broadcast queued inside a timer callback is only sent the next time that lobby runs a callback or a tick. The empty `_on_lobby_tick` in `main.luau` makes the timeout's `your_turn` event go out within one tick.
- Turn methods use player id strings (`peer:get_id()`, `lobby:get_members()`), not the `User` handle.
- In `_on_peer_leave` the player is already gone from `lobby:get_members()`.
