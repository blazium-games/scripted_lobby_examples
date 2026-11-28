# base/daily

Claim the daily reward and the cooldown dispensers from a lobby.

| Action id | Params | Event | Calls |
|---|---|---|---|
| `daily_claim` | none | `daily_claimed` or `daily_failed` | `daily` / `claim` |
| `daily_dispenser` | `{ id }` (up to 32 characters, for example `free_chest`) | `daily_dispensed` or `daily_failed` | `daily` / `dispenser` |
| `daily_state` | none | `daily_state` `{ peer_id, last, streak, best }` | reads `daily:state` of the player |

`daily_failed` carries `status`, `key` (from the logic, such as `already_claimed` with `next_claim_in`, or `cooling_down` with `ready_in`) and `code` (from the platform, such as `feature_disabled`).

Needs `{"uses": ["sapi"]}` and the `daily` logic published for the game. See [`../README.md`](../README.md) for the rules all base packs share.
