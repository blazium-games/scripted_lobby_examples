# host-apis

Progress and analytics calls that the pack makes through the host:

| Method | Arguments | Returns |
|---|---|---|
| `lobby:unlock_achievement(user, slug)` | `user` is the `User` handle of the running callback. `slug` is up to 64 characters. | `true` if the host accepted it |
| `lobby:set_stat(user, slug, value)` | `value` is an integer. | `true` / `false` |
| `lobby:record_event(user, name, fields?)` | `name` up to 64 characters, `fields` up to 4 KiB of JSON. | `true` / `false` |
| `lobby:set_presence(user, status)` | `status` up to 40 characters. Only notifies that player's own lobby connection. | `true` / `false` |
| `lobby:analytics(event, build?)` | An event name and an optional build. | A table, or `nil, "unavailable"` |

The first four need the player to be in the lobby, and the `User` handle must be the one the engine gave to the callback that is running now. An id string will not work.

The achievement, stat and funnel event must be defined for the game, and the definition has to list `scripted_lobby` among its writers. For presence, `presence_writers` must include `scripted_lobby`, and the client applies the notice only when the host's signature is present. Slug and event names that are too long are refused before any call is made. `false` just means "not recorded"; the pack can continue.

The `slug` and event names in `main.luau` (`first_round`, `best_score`, `round_finished`) are placeholders. Replace them with the ones you defined.

Docs: the Progress page linked from the README, and the lobby pack notes under multiplayer.
