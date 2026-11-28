# custom-actions

Handles client actions with the two callbacks that matter: the gate `_can_peer_action(peer, lobby, action_id)` and the handler `on_action(peer, lobby, args)`.

Request flow for one action, in order:

1. The lobby must be in the `in_game` state, unless the action id is `start_game` (otherwise the client gets `NOT_IN_GAME`).
2. `_can_peer_action` runs. `true` continues. `false` or `nil` refuses with `ACTION_NOT_ALLOWED`. `{ error, code }` refuses with your text and code.
   - If the callback is absent, only the engine's short list of registered ids (`move`, `attack`, `use_item`) continues. Any other id is refused with `Action is not registered`. So a pack with its own ids must define this callback.
3. `on_action` runs with `args.action_id` and `args.params`. A returned table (or value) is the success answer. `{ error = "text", code = "short_code" }` becomes a protocol error. `code` is at most 32 letters, digits or underscores; the text is cut to 160 characters.

Things this recipe shows:

- Host tracking: the `Lobby` handle has no host getter, so the pack stores the host in `lobby:set_data("host", id)` from `_on_lobby_created` and `_on_host_changed`.
- `start_game` moves the lobby to `in_game` with `lobby:set_state("in_game")`.
- Nested objects in `params` reach `on_action` as JSON strings. Decode them with `system.decode_json`. See [`payloads/callbacks/on_action_args_nested.json`](../../payloads/callbacks/on_action_args_nested.json).

A client action payload is at most 8 KiB and an action id at most 64 characters.
