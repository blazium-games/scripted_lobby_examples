# Payloads

Example tables for the things a lobby pack receives and returns. Every file is plain JSON with placeholder ids and values. Lua tables are shown as JSON objects; `nil` is shown as `null` and means "the key is absent in Lua".

They were written from reading the games_slobby source at the commit named in [`../types/blazium_lobby.d.luau`](../types/blazium_lobby.d.luau) and from the base logic templates of the Scripted API. They are not captured from a running server, so check a shape against your own logs before depending on a detail.

| File | What it shows | Where it comes from (games_slobby `src/`) |
|---|---|---|
| [`callbacks/can_peer_chat_args.json`](callbacks/can_peer_chat_args.json) | What the client sends in a chat message, and the `msg` and `meta` the callback gets | `loop/GameThread.cpp` (`call_chat_callback_with_userdata`) |
| [`callbacks/on_action_args.json`](callbacks/on_action_args.json) | A flat `game_action` and the `args` table `on_action` gets | `loop/GameThread.cpp` (`call_on_action_with_userdata`) |
| [`callbacks/on_action_args_nested.json`](callbacks/on_action_args_nested.json) | The same with a nested object and an array in `params`: they arrive as JSON strings | same |
| [`errors/action_replies.json`](errors/action_replies.json) | The reply the client gets for a success, a script `{ error, code }`, and each refusal before the script runs | `loop/GameThread.cpp`, `protocol/Envelope.cpp` |
| [`sapi/call_ok.json`](sapi/call_ok.json) | `sapi.call` callback table after a logic answered 200 | `scripting/SapiApi.cpp` (`push_result`), `games_sapi` template `lib/router.luau` |
| [`sapi/call_logic_error.json`](sapi/call_logic_error.json) | A logic answered 409 `already_claimed` | same |
| [`sapi/call_platform_error.json`](sapi/call_platform_error.json) | The platform answered `unknown_logic` | `scripting/SapiApi.cpp`, `games_sapi/src/script/Runtime.cpp` |
| [`sapi/read_found.json`](sapi/read_found.json), [`sapi/read_missing.json`](sapi/read_missing.json) | `sapi.read` callback tables | `scripting/SapiApi.cpp` |
| [`sapi/http_ok.json`](sapi/http_ok.json), [`sapi/http_error.json`](sapi/http_error.json), [`sapi/http_refused.json`](sapi/http_refused.json) | `system.http_request` callback tables and the table a refused call raises | `scripting/HttpApi.cpp`, `scripting/HttpApi.h` |
| [`rpc/announce.json`](rpc/announce.json) | Body and replies of the `lobby-rpc` recipe | `loop/GameThread.cpp` (rpc handling), `scripting/ScriptApi.cpp` |
| [`data/board_rows.json`](data/board_rows.json) | Rows from `board:top`, `board:rank`, `board:around` | `scripting/DataApi.cpp` |

The `sapi/` folder also holds the `http_*` files because both calls finish through a callback with the same shape.
