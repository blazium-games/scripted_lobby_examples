-- custom-actions: client actions with _can_peer_action (the gate) and on_action (the handler).
--
-- A client sends op "game_action" with payload { action_id = "...", params = { ... } }.
-- Three things to know:
--   1. Actions only run while the lobby is in the "in_game" state, except the action id "start_game".
--   2. An action id the engine does not know is refused unless _can_peer_action approves it. So list your ids there.
--   3. on_action gets (peer, lobby, args) with args.action_id and args.params. Whatever it returns goes back to the client.
--      Return { error = "text", code = "short_code" } to answer with a protocol error instead.

local ACTIONS = {
	start_game = true,
	post_note = true,
	clear_notes = true,
}
local HOST_ONLY = { start_game = true, clear_notes = true }

-- The Lobby handle has no "host" getter, so remember the host in the lobby's public data.
function _on_lobby_created(peer, lobby)
	lobby:set_data("host", peer:get_id())
	return true
end

-- peer is the NEW host here.
function _on_host_changed(peer, lobby)
	lobby:set_data("host", peer:get_id())
end

-- The gate. true allows; false or nil refuses; { error, code } refuses with a message. A script error falls back to the
-- engine's own short list of registered ids, which does not contain yours.
function _can_peer_action(peer, lobby, action_id)
	if not ACTIONS[action_id] then
		return { error = "Unknown action", code = "unknown_action" }
	end
	if HOST_ONLY[action_id] and lobby:get_data("host") ~= peer:get_id() then
		return { error = "Only the host can do that", code = "not_host" }
	end
	return true
end

-- Nested tables in args.params arrive as JSON strings. Decode them yourself.
local function table_param(value)
	if type(value) == "string" then
		return system.decode_json(value)
	end
	return value
end

function on_action(peer, lobby, args)
	local id = args.action_id
	local params = args.params

	if id == "start_game" then
		lobby:set_state("in_game") -- the engine broadcasts state_changed
		return { started = true }
	end

	if id == "post_note" then
		local text = params.text
		if type(text) ~= "string" or #text == 0 or #text > 140 then
			return { error = "text must be 1 to 140 characters", code = "bad_text" }
		end
		local style = table_param(params.style) -- optional nested table, e.g. { color = "red" }
		lobby:broadcast("note", { from = peer:get_id(), text = text, style = style })
		return { ok = true }
	end

	if id == "clear_notes" then
		lobby:broadcast("notes_cleared", {})
		return { ok = true }
	end

	return { error = "Unhandled action", code = "unhandled" }
end
