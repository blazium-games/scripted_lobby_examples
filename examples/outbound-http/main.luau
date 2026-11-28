-- outbound-http: call a third-party HTTPS API with system.http_request.
--
-- Declare it first, in blazium.json:   { "uses": ["http"], "http": { "allow": ["api.example.invalid"] } }
-- The allow list holds host names only (no scheme, port or path; "*.example.invalid" matches subdomains). HTTPS only.
--
-- The call is ASYNCHRONOUS: it returns at once and runs your callback later (20 ms budget, no calling player).
--   system.http_request("https://api.example.invalid/path", fn)
--   system.http_request({ url, method?, headers?, body?, timeout_ms? }, fn)
-- The callback gets   { ok, status, body, headers, json?, error?, message? }   (exact examples: payloads/sapi/).
--   ok      true only for a 2xx answer with no error
--   json    the parsed body, present when the answer's Content-Type is JSON
--   error   a short code: dns_failed, blocked_address, timeout, too_large, redirect, tls_failed, unavailable, bad_url
-- A refused call RAISES { ok = false, code, message } before anything is sent (use pcall): http_disabled, not_declared,
-- bad_value, over_plan_limit, rate_limited, feature_disabled, busy, not_available.
--
-- Facts to design around: redirects are refused, private addresses are refused, request bodies are at most 64 KiB, only
-- some headers may be set (Accept, Accept-Language, Authorization, Cache-Control, Content-Type, Idempotency-Key, If-*, X-*),
-- and the plan limits how many calls one callback may make, how many per hour, the timeout and the response size.
-- Never put a key in the source: read it with secrets.get (add "secrets" to "uses").

local BASE = "https://api.example.invalid"

function _on_lobby_created(peer, lobby)
	lobby:set_state("in_game")
	return true
end

function _can_peer_action(peer, lobby, action_id)
	return action_id == "fetch_tip"
end

-- Broadcasts queued from the HTTP callback are sent the next time this lobby runs a callback or a tick.
function _on_lobby_tick(lobby, dt_ms) end

function on_action(peer, lobby, args)
	if args.action_id ~= "fetch_tip" then
		return { error = "Unhandled action", code = "unhandled" }
	end

	local topic = args.params.topic
	if type(topic) ~= "string" then
		return { error = "topic is required", code = "bad_topic" }
	end
	if not string.match(topic :: string, "^[a-z0-9_-]+$") then
		return { error = "topic is lowercase letters, digits, - or _", code = "bad_topic" }
	end

	local ok, err = pcall(function()
		system.http_request({
			url = BASE .. "/v1/tips/" .. topic,
			method = "GET",
			headers = { Accept = "application/json" },
			timeout_ms = 2000, -- capped by the plan's timeout
		}, function(r)
			if r.ok and r.json ~= nil then
				lobby:broadcast("tip", { topic = topic, tip = r.json.tip })
			else
				lobby:broadcast("tip_failed", { topic = topic, status = r.status, error = r.error })
			end
		end)
	end)

	if not ok then
		-- err is the raised table, for example { ok = false, code = "rate_limited", message = "..." }
		local code = type(err) == "table" and err.code or "script_error"
		return { error = "could not start the request", code = code }
	end
	return { queued = true } -- the answer arrives as a broadcast
end
