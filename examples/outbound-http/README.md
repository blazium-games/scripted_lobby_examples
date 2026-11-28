# outbound-http

Third-party HTTPS calls from a lobby pack. `api.example.invalid` is a placeholder that can never resolve; put your own host in the allow list.

```json
{ "uses": ["http"], "http": { "allow": ["api.example.invalid"] } }
```

`uses: ["http"]` with an empty or missing `http.allow` is refused when the pack loads. `http.allow` holds at most 32 host names (no scheme, port or path; a leading `*.` matches subdomains).

## Limits per plan

| | Free | Grow | Scale |
|---|---|---|---|
| Calls per callback | 2 | 4 | 8 |
| Calls per hour (per game) | 120 | 5000 | 50000 |
| Timeout | 3 s | 5 s | 8 s |
| Response size | 64 KiB | 256 KiB | 1 MiB |

The request body is at most 64 KiB. Redirects and private addresses are refused. Extra call over a limit raises `over_plan_limit` or `rate_limited`.

## Call forms

```lua
system.http_request("https://api.example.invalid/ping", function(r) end)
system.http_request({ url = "...", method = "POST", headers = { ["Content-Type"] = "application/json" }, body = { a = 1 }, timeout_ms = 2000 }, function(r) end)
```

A table `body` is sent as JSON. Methods: `GET`, `POST`, `PUT`, `PATCH`, `DELETE`. Allowed headers: `Accept`, `Accept-Language`, `Authorization`, `Cache-Control`, `Content-Type`, `Idempotency-Key`, `If-*`, `X-*` (not `X-Blazium*`, `X-Forwarded*` or `X-Real-Ip`). Anything else raises `bad_value`.

Take keys from `secrets.get`, never from the source.

The callback table and the raised error table are in [`payloads/sapi/`](../../payloads/sapi) (`http_*.json`). The callback has a 20 ms budget and no calling player.
