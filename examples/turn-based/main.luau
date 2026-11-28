-- turn-based: turns with Lobby:set_turn_order, end_turn, skip_turn, rotate_turn_to and start_timer.
--
-- Turn changes are Lobby METHODS. There is no begin_turn or end_turn hook that the engine calls, and no hook for a turn
-- timeout: the timeout below is a timer you start yourself with lobby:start_timer.
--
-- The Lobby handle has no "who has the turn" getter, so this pack keeps its own copy in the lobby's public data
-- (turn_order, turn_owner, turn_deadline_ms) and re-aligns the engine with lobby:rotate_turn_to after every change.

local TURN_SECONDS = 30
local ACTIONS = { start_game = true, play = true, end_turn = true }

local function now_ms()
	return system.get_time_since_epoch()
end

local function index_of(list, value)
	for i, v in ipairs(list) do
		if v == value then
			return i
		end
	end
	return nil
end

-- Hand the turn to `owner`: record it, tell everyone, and start the timeout timer.
local function announce_turn(lobby, owner)
	lobby:rotate_turn_to(owner) -- keep the engine's turn owner equal to ours
	lobby:set_data("turn_owner", owner)
	lobby:set_data("turn_deadline_ms", now_ms() + TURN_SECONDS * 1000)
	lobby:broadcast("your_turn", { peer_id = owner, seconds = TURN_SECONDS })
	-- A timer cannot be cancelled and a lobby holds at most 32. The deadline check in turn_timeout ignores stale ones.
	lobby:start_timer("turn_timeout", TURN_SECONDS + 1)
end

-- The player after `owner` in our stored order.
local function next_owner(lobby, owner)
	local order = lobby:get_data("turn_order") or {}
	if #order == 0 then
		return nil
	end
	local at = index_of(order, owner) or 0
	return order[(at % #order) + 1]
end

function _on_lobby_created(peer, lobby)
	lobby:set_data("host", peer:get_id())
	return true
end

function _on_host_changed(peer, lobby)
	lobby:set_data("host", peer:get_id())
end

-- By the time this runs the player is already out of the member list and the ENGINE has already repaired its turn order.
-- Repair our copy the same way: when the leaver held the turn, the turn passes to the player now in their slot.
function _on_peer_leave(peer, lobby)
	local order = lobby:get_data("turn_order")
	if order == nil then
		return
	end
	local leaver = peer:get_id()
	local at = index_of(order, leaver)
	if at == nil then
		return
	end
	table.remove(order, at)
	lobby:set_data("turn_order", order)
	if #order > 0 and lobby:get_data("turn_owner") == leaver then
		announce_turn(lobby, order[at] or order[1])
	end
end

function _can_peer_action(peer, lobby, action_id)
	if not ACTIONS[action_id] then
		return { error = "Unknown action", code = "unknown_action" }
	end
	local id = peer:get_id()
	if action_id == "start_game" and lobby:get_data("host") ~= id then
		return { error = "Only the host can start", code = "not_host" }
	end
	if (action_id == "play" or action_id == "end_turn") and lobby:get_data("turn_owner") ~= id then
		return { error = "It is not your turn", code = "not_your_turn" }
	end
	return true
end

function on_action(peer, lobby, args)
	local id = args.action_id

	if id == "start_game" then
		local members = lobby:get_members()
		table.sort(members) -- a stable order
		lobby:set_turn_order(members) -- the first player in the list holds the turn
		lobby:set_data("turn_order", members)
		lobby:set_state("in_game")
		announce_turn(lobby, members[1])
		return { started = true, order = members }
	end

	if id == "play" then
		lobby:broadcast("played", { peer_id = peer:get_id(), move = args.params.move })
		return { ok = true }
	end

	if id == "end_turn" then
		lobby:end_turn() -- advances the engine's turn index
		local owner = next_owner(lobby, peer:get_id())
		if owner ~= nil then
			announce_turn(lobby, owner)
		end
		return { ok = true, turn_owner = owner }
	end

	return { error = "Unhandled action", code = "unhandled" }
end

-- Broadcasts queued by a timer are only sent the next time this lobby runs a callback. An empty tick function is enough
-- to send them within one tick, so the "your_turn" event of a timeout reaches the players.
function _on_lobby_tick(lobby, dt_ms) end

-- Timer callbacks receive { lobby_id = "..." } and nothing else. _lobby_get_current() returns the lobby that is running.
function turn_timeout(args)
	local lobby = _lobby_get_current()
	if lobby == nil then
		return
	end
	local deadline = lobby:get_data("turn_deadline_ms")
	if deadline == nil or now_ms() < deadline then
		return -- the turn already changed; this timer is stale
	end
	local owner = lobby:get_data("turn_owner")
	-- skip_turn(owner) only works when the engine agrees that `owner` holds the turn.
	if owner ~= nil and lobby:skip_turn(owner) then
		local nxt = next_owner(lobby, owner)
		if nxt ~= nil then
			announce_turn(lobby, nxt)
		end
	end
end
