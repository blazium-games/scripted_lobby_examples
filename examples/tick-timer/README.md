# tick-timer

Two ways to run code without a client request.

**Tick.** `_on_lobby_tick(lobby, dt_ms)` runs for every scripted lobby on every server tick. The budget is 20 ms. Here almost every call is one `get_data` and a comparison, and about every 5 seconds it writes once and broadcasts a heartbeat. Do not loop over members, call `data.*` in bulk or build big tables here.

**Timer.** `lobby:start_timer("round_end", 60)` makes the engine call the global function `round_end` once, 60 seconds later, with the table `{ lobby_id = "..." }`.

- The name can be any global function the pack defines (the delay is 0 to 24 hours).
- The callback has no player and no lobby argument. `_lobby_get_current()` returns the running lobby.
- A lobby holds at most 32 pending timers. `start_timer` returns `false` when it refuses.
- Timers cannot be cancelled. Store a deadline in the lobby's data and ignore a timer that fires early (see [`turn-based`](../turn-based)).
- A broadcast queued from a timer is sent the next time the lobby runs a callback or a tick. Having a tick function, as here, makes that happen within one tick.
- A timer callback has a 1000 ms budget.
