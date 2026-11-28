# chat-filter

Filters chat with `_can_peer_chat(peer, lobby, msg, meta)`.

| Result | Effect |
|---|---|
| `true` | The message is broadcast to the lobby. |
| `false`, `nil`, a string, a table | The sender gets `CHAT_REJECTED`. Only a boolean `true` allows. |
| Callback absent | Allowed. |
| Callback raises an error | **Allowed.** The engine treats a failed call like an absent one. |

Rules in this recipe: length 1 to 200 bytes, a small placeholder word list, a `meta.channel` check, and two messages per second per player.

`meta` is the optional table the client sent. Only top-level strings, numbers and booleans arrive; nested tables arrive as `nil`. Exact tables: [`payloads/callbacks/can_peer_chat_args.json`](../../payloads/callbacks/can_peer_chat_args.json).
