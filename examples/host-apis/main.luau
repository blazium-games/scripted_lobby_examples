-- host-apis: progress and analytics calls on the Lobby handle.
--
--   lobby:unlock_achievement(user, slug)      -> boolean
--   lobby:set_stat(user, slug, integer)       -> boolean
--   lobby:record_event(user, name, fields?)   -> boolean   (fields: at most 4 KiB of JSON)
--   lobby:set_presence(user, status)          -> boolean   (status: at most 40 characters)
--   lobby:analytics(event, build?)            -> table or nil, "unavailable"
--
-- `user` is the User handle the engine passed to the running callback (the `peer` argument), NOT an id string. The player
-- must be a member of the lobby. A false result means the call was refused or could not be delivered: slugs and event
-- names up to 64 characters, and the definition (achievement, stat or funnel event) must exist and list
-- scripted_lobby among its writers (presence needs scripted_lobby in presence_writers). Check the result and carry on; never loop on it.
--
-- These calls are made through the host. The pack never sees a token.

function _on_lobby_created(peer, lobby)
	lobby:set_state("in_game")
	return true
end

function _can_peer_action(peer, lobby, action_id)
	return action_id == "finish_round" or action_id == "event_stats"
end

function on_action(peer, lobby, args)
	if args.action_id == "finish_round" then
		local score = args.params.score
		if type(score) ~= "number" or score < 0 or score > 1000000 then
			return { error = "score must be 0 to 1000000", code = "bad_score" }
		end
		score = math.floor(score)

		local unlocked = lobby:unlock_achievement(peer, "first_round")
		local stat_ok = lobby:set_stat(peer, "best_score", score) -- the stat's own rule decides how it combines
		local event_ok = lobby:record_event(peer, "round_finished", { score = score, mode = "casual" })
		lobby:set_presence(peer, "Finished a round") -- only that player's own connection is notified

		return { unlocked = unlocked, stat = stat_ok, event = event_ok }
	end

	if args.action_id == "event_stats" then
		-- Reads totals for one registered event. Returns nil plus "unavailable" when the lookup could not be made.
		local totals, reason = lobby:analytics("round_finished")
		if totals == nil then
			return { error = "analytics are not available", code = reason or "unavailable" }
		end
		return { totals = totals }
	end

	return { error = "Unhandled action", code = "unhandled" }
end
