-- base/hub: a lobby that tells a player what is waiting for them (daily reward, free spin) in one message.
--
-- The Scripted API has a "hub" logic whose bootstrap action does this on the server side, but that action is GET-only and
-- sapi.call always sends POST, so a lobby cannot call it (it would answer 404 unknown_action). This pack reads the stored
-- per-player state of the daily and wheel logics instead, with sapi.read, and works out the rest itself.
--
-- Client message:  game_action  { action_id = "hub_status", params = {} }
-- Event sent:      hub_status   (every member receives it; the payload carries peer_id)
--   { peer_id, today, daily = { claimable, streak, best }, wheel = { free_used_today, extra_used_today } }
-- "today" is the UTC day number (days since 1970-01-01), the same number the logics store.
-- Needs:           "uses": ["sapi"]
--
-- The wheel's free spins per day come from the logic's own configuration (default 1), so the pack reports how many
-- were used and leaves the comparison to the client or to a status call it makes through its own backend.

function _on_lobby_created(peer, lobby)
	lobby:set_state("in_game")
	return true
end

function _can_peer_action(peer, lobby, action_id)
	return action_id == "hub_status"
end

-- Broadcasts queued from a sapi callback are sent the next time this lobby runs a callback or a tick.
function _on_lobby_tick(lobby, dt_ms) end

function on_action(peer, lobby, args)
	if args.action_id ~= "hub_status" then
		return { error = "Unhandled action", code = "unhandled" }
	end

	local peer_id = peer:get_id()
	local today = math.floor(system.get_time_since_epoch() / 1000 / 86400)

	-- Two reads, one answer. Each callback runs on the game thread, one at a time, so a plain counter is safe.
	local pending = 2
	local daily_state, wheel_state

	local function finish()
		pending = pending - 1
		if pending > 0 then
			return
		end
		local d = daily_state or {}
		local w = wheel_state or {}
		lobby:broadcast("hub_status", {
			peer_id = peer_id,
			today = today,
			daily = {
				claimable = d.last ~= today,
				streak = d.streak or 0,
				best = d.best or 0,
			},
			wheel = {
				free_used_today = (w.day == today) and (w.used or 0) or 0,
				extra_used_today = (w.day == today) and (w.extra or 0) or 0,
			},
		})
	end

	sapi.read("user", "daily:state", peer_id, function(r)
		if r.ok and r.found then
			daily_state = r.value
		end
		finish()
	end)
	sapi.read("user", "wheel:state", peer_id, function(r)
		if r.ok and r.found then
			wheel_state = r.value
		end
		finish()
	end)

	return { queued = true }
end
