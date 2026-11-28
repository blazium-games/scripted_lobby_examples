-- lobby-rpc: let the Scripted API call into a running lobby.
--
-- The API side runs   lobby.call(lobby_id, "announce", { text = "Server restarting soon" })
-- and the lobby answers with the handler registered under that name here.
--
-- Register handlers with the engine global _lobby_rpc_register(name, handler). The engine's own scripts/global/lobby.lua
-- wraps it as lobby.rpc.register(name, fn), but that module is not loaded inside a pack, so a pack calls the global.
--
-- Rules:
--   * Names: a-z 0-9 _ - up to 64 characters. At most 64 names per pack. An unknown name answers 404 unknown_rpc.
--   * The handler gets the request body as a table and returns any JSON-able value. It has a 50 ms budget.
--   * It runs on the game thread like every callback: be quick and never wait for anything.
--   * To refuse, raise a table:  error({ code = "bad_text", message = "text is required" }).
--     Other errors answer code "script_error".

local MAX_TEXT = 200

-- Run at load time. Registering the same name again replaces the handler.
_lobby_rpc_register("announce", function(body)
	local lobby = _lobby_get_current()
	if lobby == nil then
		error({ code = "no_lobby", message = "no lobby context" })
	end
	local text = body.text
	if type(text) ~= "string" or #text == 0 or #text > MAX_TEXT then
		error({ code = "bad_text", message = "text must be 1 to 200 characters" })
	end
	lobby:broadcast("announcement", { text = text })
	return { delivered_to = #lobby:get_members() }
end)

_lobby_rpc_register("set_phase", function(body)
	local lobby = _lobby_get_current()
	if lobby == nil then
		error({ code = "no_lobby", message = "no lobby context" })
	end
	if body.phase ~= "lobby" and body.phase ~= "game" then
		error({ code = "bad_phase", message = "phase is lobby or game" })
	end
	lobby:set_state(if body.phase == "game" then "in_game" else "in_lobby")
	return { phase = body.phase }
end)

-- A broadcast queued by an rpc handler is sent the next time this lobby runs a callback or a tick.
-- An empty tick function sends it within one tick.
function _on_lobby_tick(lobby, dt_ms) end
