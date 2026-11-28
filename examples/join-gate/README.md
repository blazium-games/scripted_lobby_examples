# join-gate

Refuses a join from `_can_peer_join(peer, lobby)`.

- Allowed: return `true` (or nothing). The callback being absent also allows.
- Refused: return `false`, or `{ error = "text" }` to give the player a message. The client receives a `JOIN_REJECTED` error.
- A script error refuses the join (fail closed).

The rules here: the player must not be banned (`lobby:is_banned(id)` takes the player id string), the lobby must not be marked `closed` in its public data, and it must have fewer than 8 members.

To close the lobby later, call `lobby:set_data("closed", true)` from an action (see [`custom-actions`](../custom-actions)) and ban someone with `lobby:ban(id, "reason", 3600)`.
