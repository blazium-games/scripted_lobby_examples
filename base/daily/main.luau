-- base/daily: a lobby that lets its players claim the daily reward and the cooldown dispensers.
--
-- The rewards come from the "daily" logic of the Scripted API (games_sapi template daily). This pack only asks for them:
--   sapi.call("daily", { action = "claim", user = id })
--   sapi.call("daily", { action = "dispenser", user = id, body = { id = "free_chest" } })
-- The logic checks the day, the streak, the cooldown and pays the reward. The lobby never decides any of that.
-- Both calls are POST. The logic's GET status action cannot be reached from a lobby, so "daily_state" reads the
-- player's stored state ("daily:state", user scope) with sapi.read instead.
--
-- The answer arrives later, in a callback with no calling player, so it is sent to the lobby with lobby:broadcast.
-- Every member receives it; the payload carries peer_id so a client can show it only to its own player.
--
-- Client message:  game_action  { action_id = "daily_claim", params = {} }
-- Events sent:     daily_claimed | daily_failed | daily_dispensed | daily_state
-- Needs:           "uses": ["sapi"]

local DISPENSER_ID_MAX = 32

function _on_lobby_created(peer, lobby)
	lobby:set_state("in_game") -- no waiting room: actions work at once
	return true
end

function _can_peer_action(peer, lobby, action_id)
	return action_id == "daily_claim" or action_id == "daily_dispenser" or action_id == "daily_state"
end

-- Broadcasts queued from a sapi callback are sent the next time this lobby runs a callback or a tick.
function _on_lobby_tick(lobby, dt_ms) end

local function failure(lobby, event, peer_id, r)
	-- A logic fails with body.error.key (for example "already_claimed" or "cooling_down"); the platform fails with r.code.
	local err = r.body and r.body.error
	lobby:broadcast(event, {
		peer_id = peer_id,
		status = r.status,
		key = err and err.key,
		code = r.code,
		next_claim_in = err and err.next_claim_in,
		ready_in = err and err.ready_in,
	})
end

function on_action(peer, lobby, args)
	local peer_id = peer:get_id()

	if args.action_id == "daily_claim" then
		sapi.call("daily", { action = "claim", user = peer_id }, function(r)
			if r.ok and r.body and r.body.data then
				local d = r.body.data
				lobby:broadcast("daily_claimed", {
					peer_id = peer_id,
					streak = d.streak,
					best = d.best,
					reward = d.reward,
					next_claim_in = d.next_claim_in,
				})
			else
				failure(lobby, "daily_failed", peer_id, r)
			end
		end)
		return { queued = true }
	end

	if args.action_id == "daily_dispenser" then
		local id = args.params.id
		if type(id) ~= "string" or #id == 0 or #id > DISPENSER_ID_MAX then
			return { error = "id is required", code = "bad_dispenser" }
		end
		sapi.call("daily", { action = "dispenser", user = peer_id, body = { id = id } }, function(r)
			if r.ok and r.body and r.body.data then
				lobby:broadcast("daily_dispensed", {
					peer_id = peer_id,
					id = id,
					reward = r.body.data.reward,
					ready_in = r.body.data.ready_in,
				})
			else
				failure(lobby, "daily_failed", peer_id, r)
			end
		end)
		return { queued = true }
	end

	if args.action_id == "daily_state" then
		-- last = UTC day number of the last claim (days since 1970-01-01), streak, best.
		sapi.read("user", "daily:state", peer_id, function(r)
			local s = r.ok and r.found and r.value or nil
			lobby:broadcast("daily_state", {
				peer_id = peer_id,
				last = s and s.last,
				streak = s and s.streak or 0,
				best = s and s.best or 0,
			})
		end)
		return { queued = true }
	end

	return { error = "Unhandled action", code = "unhandled" }
end
