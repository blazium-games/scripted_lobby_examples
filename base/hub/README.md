# base/hub

Answers `hub_status` with whether today's daily reward can be claimed and how many wheel spins the player has used today.

- Action: `game_action` with `{ action_id = "hub_status", params = {} }`
- Event: `hub_status` with `{ peer_id, today, daily = { claimable, streak, best }, wheel = { free_used_today, extra_used_today } }`
- Needs: `{"uses": ["sapi"]}` and the `daily` and `wheel` logics published for the game. Missing state counts as "never used".

It reads the stored state of the two logics with `sapi.read`. It does not call the hub logic: that logic's `bootstrap` action is GET-only and a lobby can only POST. See [`../README.md`](../README.md) for the rules all base packs share.
