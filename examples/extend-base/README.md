# extend-base

Starts from [`base/daily`](../../base/daily) and adds a lobby rule in front of the claim: at least two players must be present, and a player can have only one claim in flight.

The split to keep:

| The lobby decides | The logic decides |
|---|---|
| Who may ask, and when (party size, host only, round state) | Whether today's reward is due, the streak, the amount, the payout |
| Input checks | Anything that touches coins, gems or items |

Notes:

- `sapi.call` can be refused before it starts (it raises). The example wraps it in `pcall` and clears its busy mark on that path too.
- The busy mark is a key in the lobby's public data (`lobby:set_data`), which is capped at 32 keys and 2 KiB per value, so use few and clear them. Per-player marks need a player count below that cap.
- `lobby:get_data` and `lobby:set_data` work inside a callback of the same lobby, including the `sapi.call` callback.
- To change the reward itself, edit the `daily` logic in the Scripted API (see <https://github.com/blazium-games/scripted_api_examples>). A lobby can't and shouldn't.
