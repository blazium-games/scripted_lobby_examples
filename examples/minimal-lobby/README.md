# minimal-lobby

The smallest useful pack: one file, an empty manifest.

| Callback | What it does here |
|---|---|
| `_on_lobby_created(peer, lobby)` | Caps the lobby at 4 players and stores a creation time in the lobby's public data. |
| `_on_peer_joined(peer, lobby)` | Broadcasts a `welcome` event. The return value is ignored. |

Why `blazium.json` is `{}`: the manifest is optional. It only declares `data`, `boards`, `uses` and `http`, and this pack needs none of them.

Not shown: joining rules, chat, actions. See the other recipes in [`examples/`](../).
