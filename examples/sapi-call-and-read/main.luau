-- sapi-call-and-read: reach the Scripted API (games_sapi) from a lobby with sapi.call and sapi.read.
--
-- Both calls are ASYNCHRONOUS. They return at once and run your callback later, so on_action cannot return the result.
-- Send it with lobby:broadcast from the callback instead. The callback receives one table:
--   { ok, status, error?, body?, found?, value?, version?, code? }     (exact examples: payloads/sapi/)
-- It runs with a 20 ms budget and WITHOUT a calling player: capture what you need in the closure, and name the player
-- with user = id when you call again. A call needs "sapi" in "uses" in blazium.json.

function _on_lobby_created(peer, lobby)
	lobby:set_state("in_game")
	return true
end

function _can_peer_action(peer, lobby, action_id)
	return action_id == "claim_daily" or action_id == "read_motd"
end

-- Broadcasts queued from a callback that no player triggered are sent the next time this lobby runs a callback or a tick.
-- An empty tick function sends them within one tick.
function _on_lobby_tick(lobby, dt_ms) end

function on_action(peer, lobby, args)
	local peer_id = peer:get_id()

	if args.action_id == "claim_daily" then
		-- Runs the logic named "daily", action "claim", for this player. The platform sends it as POST.
		sapi.call("daily", { action = "claim", user = peer_id }, function(r)
			if r.ok then
				lobby:broadcast("daily_claimed", { peer_id = peer_id, result = r.body })
			else
				-- Two kinds of failure. A logic answers with body.error.key ("already_claimed"); the platform itself
				-- answers with r.code ("feature_disabled", "unknown_logic", ...). r.error is a transport message.
				local key = r.body and r.body.error and r.body.error.key
				lobby:broadcast("daily_failed", { peer_id = peer_id, status = r.status, key = key, code = r.code })
			end
		end)
		return { queued = true } -- the real answer arrives as a broadcast
	end

	if args.action_id == "read_motd" then
		-- sapi.read(scope, key, callback). scope is "global", "channel" or "user". For "user" add the player id:
		-- sapi.read("user", key, peer_id, callback).
		sapi.read("global", "motd", function(r)
			if r.ok and r.found then
				lobby:broadcast("motd", { text = r.value, version = r.version })
			end
		end)
		return { queued = true }
	end

	return { error = "Unhandled action", code = "unhandled" }
end
