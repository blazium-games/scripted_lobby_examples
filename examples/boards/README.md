# boards

Leaderboards through `board(name)`.

```json
{ "boards": ["wins"] }
```

`boards` lists at most 16 names of 1 to 64 characters. Using a name that is not listed raises `{ code = "not_declared", scope = "board" }`.

| Call | Returns |
|---|---|
| `wins:submit(score, { user?, mode? })` | Nothing. `mode` is `best` (default), `lowest`, `latest` or `sum`. `user` must be a player in the lobby; it defaults to the calling player. |
| `wins:top(n?, { offset?, ascending? })` | Rows `{ rank, user, score }`. `n` is 1 to 100 (default 10). |
| `wins:rank(user?, { ascending? })` | `rank, score`, or `nil` when the player has no score. |
| `wins:around(user?, n?)` | Rows around a player. `n` is 1 to 25 (default 5) on each side. |
| `wins:count()` | Number of players with a score. |
| `wins:reset()` | Clears the board. Be careful: this is not undoable. |

Notes: use lowercase `a-z 0-9 _ -` in board names. `board(name, { channel = "current" })` picks the lobby's own release channel; other channels are refused. Calls count against the plan's data operation limit for the callback.

Exact row tables: [`payloads/data/board_rows.json`](../../payloads/data/board_rows.json).
