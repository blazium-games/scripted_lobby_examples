# Blazium scripted lobby examples

Copy-and-adapt Luau for **scripted lobbies** on Blazium Games (the `games_slobby` lobby service): small packs that decide who may join, what players may do, how turns and timers run, and how a lobby talks to the Scripted API.

Each pack is a folder with a `main.luau` and a `blazium.json`. Take one, change it, validate it, zip it (stored, no compression) and publish it as the lobby pack of a channel.

> **Status:** examples, not a product. Every callback and method used here was checked against the engine source (see [Source pinned](#source-pinned)). If a detail is missing from this repo, it was not confirmed, and it is listed under [Not included](#not-included).

## Contents

| Path | What |
|---|---|
| [`examples/`](examples) | 15 recipes, one folder each (`main.luau`, `blazium.json`, `README.md`) |
| [`base/`](base) | Three lobbies in front of the base logics of the Scripted API: `hub`, `daily`, `wheel` |
| [`types/blazium_lobby.d.luau`](types/blazium_lobby.d.luau) | Type declarations of everything a lobby pack can use, for `luau-lsp` |
| [`schema/blazium.schema.json`](schema/blazium.schema.json) | JSON Schema (draft 2020-12) for `blazium.json` |
| [`payloads/`](payloads) | Example argument tables, replies and results, with where each comes from |
| [`scripts/validate.py`](scripts/validate.py), [`scripts/scan_public.py`](scripts/scan_public.py) | The checks CI runs |
| [`AGENTS.md`](AGENTS.md), [`llms.txt`](llms.txt) | Rules and map for AI authoring tools |

The sibling repository for Scripted API logic is <https://github.com/blazium-games/scripted_api_examples>. Nothing from it is copied here.

## Recipes

| Recipe | Shows |
|---|---|
| [`minimal-lobby`](examples/minimal-lobby) | The smallest pack: `_on_lobby_created` |
| [`join-gate`](examples/join-gate) | Refusing a player in `_can_peer_join` |
| [`chat-filter`](examples/chat-filter) | `_can_peer_chat` (only `true` allows, a script error allows) |
| [`custom-actions`](examples/custom-actions) | `_can_peer_action` and `on_action`, nested params, host-only actions |
| [`turn-based`](examples/turn-based) | `end_turn`, `rotate_turn_to`, `skip_turn`, `start_timer` (not a `begin_turn` hook) |
| [`host-change-and-leave`](examples/host-change-and-leave) | `_on_peer_leave` and `_on_host_changed` |
| [`tick-timer`](examples/tick-timer) | `_on_lobby_tick` with its 20 ms budget, and a one-shot timer |
| [`lobby-data-scope`](examples/lobby-data-scope) | `data.lobby` and `data.user`, manifest `data` |
| [`boards`](examples/boards) | `board(name)`: `submit`, `top`, `rank`, `around`, `count` |
| [`secrets-and-config`](examples/secrets-and-config) | `config.get` and `secrets.get` |
| [`sapi-call-and-read`](examples/sapi-call-and-read) | `sapi.call` and `sapi.read` callbacks |
| [`lobby-rpc`](examples/lobby-rpc) | `_lobby_rpc_register`, called from the API side |
| [`host-apis`](examples/host-apis) | `unlock_achievement`, `set_stat`, `record_event`, `analytics`, `set_presence` |
| [`outbound-http`](examples/outbound-http) | `system.http_request` with `http.allow` |
| [`extend-base`](examples/extend-base) | A lobby guard around a base `daily` claim |

## Check a pack

```bash
pip install -r requirements.txt          # jsonschema
# luau-analyze and luau-compile, Luau 0.743, on PATH (or LUAU_ANALYZE / LUAU_COMPILE)
python3 scripts/validate.py
python3 scripts/scan_public.py
```

`validate.py` runs `luau-analyze` and `luau-compile --null` on every `.luau` file, validates every `blazium.json` against the schema, checks that each pack's global functions are real engine hooks (and that none is a removed or global-only one), checks that the manifest declares what the code uses, resolves Markdown links, and runs the public scan. CI does the same on every push and pull request: [`.github/workflows/ci.yml`](.github/workflows/ci.yml).

**Luau version.** `games_slobby` vendors Luau tag **0.743** (commit `9d7748a4f324213a18cb8283fa2a77c330225fa0`). CI downloads that release's `luau-ubuntu.zip` and checks its SHA-256 before use.

**Why the types file is not analyzed.** `luau-analyze` 0.743 has no option for definition files and cannot parse `declare`. The analyzer sees the same globals through [`.luaurc`](.luaurc) (nonstrict mode), and `validate.py` checks the structure of the types file. Editors with `luau-lsp` can load the file as a definition file.

## Source pinned

The types, the payloads and the notes were written from `blazium-games/games_slobby`, branch `master`, commit `c161dbbf9f339110c602d41c3eb74cd9b7116113`, and from the logic templates in `blazium-games/games_sapi` (commit `98c95cbfe813e282bfa337dd17e803ab69762c6f`). The engine can change after that commit; the types header is the place to update.

## Documentation

- Scripted lobbies: <https://docs.blazium.games/docs/multiplayer#scripted-lobbies>
- Lobby data: <https://docs.blazium.games/docs/multiplayer#lobby-data>
- Scripted API guide: <https://docs.blazium.games/docs/scripted-api>
- Scripted API reference: <https://docs.blazium.games/docs/scripted-api-reference>
- Plan limits: <https://docs.blazium.games/docs/plans#lobby-limits>
- Progress, stats and events: <https://docs.blazium.games/docs/progress>

## Not included

Left out on purpose, because it could not be confirmed as a working, public feature of a lobby pack:

- `begin_turn`, `on_turn_timeout`, `_can_peer_ready`, and a global `end_turn` as engine hooks. They are not hooks. Turns change through `Lobby` methods.
- The `lobby` module of the engine's `scripts/global/lobby.lua` (`public_data`, `peers`, `host`, `set`). Its fields are stubs and the module is not loaded in a pack. A pack calls `_lobby_rpc_register` directly.
- `on_connecting`, `on_authorized`, `on_connected` and the `Connection` handle. They belong to the server's global scripts.
- `system.read_file_as_string`. It returns `nil` inside a lobby callback.
- A recipe for `_on_backend_result(body)`. The engine calls it, but this repo has no public source for what feeds it, so it is only declared in the types.
- GET-only actions of the base logics (`hub/bootstrap`, `daily/status`, `wheel/status`). `sapi.call` always sends POST, so a lobby cannot reach them. See [`base/`](base).
- Sending a message to a single player from a callback, cancelling a timer, and getters for the host, the member count, the current turn and the lobby id. The `Lobby` handle has none; packs keep that state in `lobby:set_data`.
- What happens when the internal call limits are turned from "log only" to "enforce". Nothing here promises it.
- `http_request` without an allow list, request signing, cookies and redirects.
- Anything for staff, administration or unreleased features.
