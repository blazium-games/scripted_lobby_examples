-- base/wheel: a lobby where players spin the lucky wheel.
--
-- The spin comes from the "wheel" logic of the Scripted API (games_sapi template wheel):
--   sapi.call("wheel", { action = "spin", user = id })
-- The logic rolls the slice with its secure random number generator, counts the free spin of the day, charges extra spins
-- and pays the reward. The lobby only asks and relays the answer. Never roll the wheel in the lobby: lobby scripts are
-- easy to read and the result would not be fair or paid.
--
-- The logic's GET status action cannot be reached from a lobby (sapi.call always sends POST), so "wheel_state" reads
-- the stored state ("wheel:state", user scope) with sapi.read.
--
-- Client message:  game_action  { action_id = "wheel_spin", params = {} }
-- Events sent:     wheel_result | wheel_failed | wheel_state   (every member receives them; payloads carry peer_id)
-- Needs:           "uses": ["sapi"]

function _on_lobby_created(peer, lobby)
	lobby:set_state("in_game")
	return true
end

function _can_peer_action(peer, lobby, action_id)
	return action_id == "wheel_spin" or action_id == "wheel_state"
end

-- Broadcasts queued from a sapi callback are sent the next time this lobby runs a callback or a tick.
function _on_lobby_tick(lobby, dt_ms) end

function on_action(peer, lobby, args)
	local peer_id = peer:get_id()

	if args.action_id == "wheel_spin" then
		sapi.call("wheel", { action = "spin", user = peer_id }, function(r)
			if r.ok and r.body and r.body.data then
				local d = r.body.data
				lobby:broadcast("wheel_result", {
					peer_id = peer_id,
					slice = d.slice, -- 1-based index into the configured slices
					reward = d.reward,
					paid = d.paid, -- true when this was a charged extra spin
					free_spins = d.free_spins,
				})
			else
				-- body.error.key examples: "plan_limit" (no spins left today), "feature_missing" (a charged spin needs the
				-- economy logic), or whatever the economy logic answers when the player cannot pay
				local err = r.body and r.body.error
				lobby:broadcast("wheel_failed", { peer_id = peer_id, status = r.status, key = err and err.key, code = r.code })
			end
		end)
		return { queued = true }
	end

	if args.action_id == "wheel_state" then
		-- day = UTC day number of the stored counters (days since 1970-01-01), used = free spins used that day, extra = paid spins.
		sapi.read("user", "wheel:state", peer_id, function(r)
			local s = r.ok and r.found and r.value or nil
			lobby:broadcast("wheel_state", {
				peer_id = peer_id,
				day = s and s.day,
				used = s and s.used or 0,
				extra = s and s.extra or 0,
			})
		end)
		return { queued = true }
	end

	return { error = "Unhandled action", code = "unhandled" }
end
