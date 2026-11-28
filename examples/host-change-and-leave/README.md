# host-change-and-leave

Tracks who is in the lobby and who hosts it.

| Callback | When the engine calls it |
|---|---|
| `_on_peer_joined(peer, lobby)` | After a player has been added. |
| `_on_peer_leave(peer, lobby)` | After a player has been removed. `peer` is the player who left. |
| `_on_host_changed(peer, lobby)` | After the host left and another player took over. `peer` is the **new** host. It runs right after `_on_peer_leave`. |

All three results are ignored. If the lobby is disbanded (the last player leaves, or the host leaves a lobby that disbands with its host), `_on_peer_leave` still runs once, but `_on_host_changed` does not.

The `Lobby` handle has no host getter, so this pack records `host` in the lobby's public data from `_on_lobby_created` and `_on_host_changed`. Other recipes read it back with `lobby:get_data("host")`.
