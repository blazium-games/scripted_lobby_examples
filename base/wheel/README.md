# base/wheel

Spin the lucky wheel from a lobby.

| Action id | Params | Event | Calls |
|---|---|---|---|
| `wheel_spin` | none | `wheel_result` `{ peer_id, slice, reward, paid, free_spins }` or `wheel_failed` | `wheel` / `spin` |
| `wheel_state` | none | `wheel_state` `{ peer_id, day, used, extra }` | reads `wheel:state` of the player |

The logic rolls the slice and charges extra spins; the lobby never rolls. `wheel_failed` carries `status`, `key` (from the logic, such as `plan_limit`) and `code` (from the platform).

Needs `{"uses": ["sapi"]}` and the `wheel` logic published for the game (extra spins also need the `economy` logic). See [`../README.md`](../README.md) for the rules all base packs share.
