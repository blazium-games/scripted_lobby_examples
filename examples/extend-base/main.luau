-- extend-base: put your own rule in front of a base logic.
--
-- This is base/daily's claim, with a lobby guard added: a player can claim in this lobby only when
--   1. at least two players are in the lobby (a "party claim"), and
--   2. that player has no claim in flight (stops double clicks from sending two calls).
-- The guard decides whether to ASK. The "daily" logic still decides whether the claim is allowed and pays it.
-- Never copy the logic's rules into the lobby, and never pay a reward from here: change the daily logic (API repo) for that.
--
-- Pattern for any wrapper:
--   validate input -> check your rule -> mark busy -> sapi.call -> clear busy in the callback -> broadcast the answer.
-- Clear the busy mark in EVERY branch of the callback, including failures, or the player stays locked out until the
-- lobby ends. (The mark is public lobby data, so it is gone when the lobby is.)
--
-- Client message:  game_action  { action_id = "party_claim", params = {} }
-- Events sent:     party_claimed | party_claim_failed
-- Needs:           "uses": ["sapi"]

local MIN_PLAYERS = 2

function _on_lobby_created(peer, lobby)
	lobby:set_state("in_game")
	return true
end

function _can_peer_action(peer, lobby, action_id)
	return action_id == "party_claim"
end

-- Broadcasts queued from a sapi callback are sent the next time this lobby runs a callback or a tick.
function _on_lobby_tick(lobby, dt_ms) end

function on_action(peer, lobby, args)
	if args.action_id ~= "party_claim" then
		return { error = "Unhandled action", code = "unhandled" }
	end

	local peer_id = peer:get_id()

	-- Guard 1: the lobby rule. Refuse here, with a clear code the client can show.
	if #lobby:get_members() < MIN_PLAYERS then
		return { error = "Wait for another player", code = "need_party" }
	end

	-- Guard 2: one claim in flight per player.
	local busy_key = "claiming_" .. peer_id
	if lobby:get_data(busy_key) ~= nil then
		return { error = "A claim is already running", code = "busy" }
	end
	lobby:set_data(busy_key, true)

	local ok, err = pcall(function()
		sapi.call("daily", { action = "claim", user = peer_id }, function(r)
			lobby:set_data(busy_key, nil) -- clear on every path
			if r.ok and r.body and r.body.data then
				lobby:broadcast("party_claimed", { peer_id = peer_id, reward = r.body.data.reward, streak = r.body.data.streak })
			else
				local e = r.body and r.body.error
				lobby:broadcast("party_claim_failed", { peer_id = peer_id, key = e and e.key, code = r.code, status = r.status })
			end
		end)
	end)

	if not ok then
		-- The call was refused before it started (not_declared, rate_limited, busy, over_plan_limit, ...).
		lobby:set_data(busy_key, nil)
		return { error = "Could not start the claim", code = type(err) == "table" and err.code or "script_error" }
	end
	return { queued = true }
end
