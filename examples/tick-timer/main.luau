-- tick-timer: a tiny _on_lobby_tick and a one-shot timer.
--
-- _on_lobby_tick(lobby, dt_ms) runs for EVERY scripted lobby on every server tick and has a 20 ms budget.
-- Keep it to a couple of reads. Do one small write now and then, never a loop over players or a data call.
-- Three overruns of a budget silence the lobby's script.

local HEARTBEAT_MS = 5000
local ROUND_SECONDS = 60

function _on_lobby_created(peer, lobby)
	lobby:set_data("last_heartbeat_ms", system.get_time_since_epoch())
	-- Call the global function round_end in 60 seconds. At most 32 timers per lobby.
	lobby:start_timer("round_end", ROUND_SECONDS)
	return true
end

function _on_lobby_tick(lobby, dt_ms)
	local now = system.get_time_since_epoch()
	local last = lobby:get_data("last_heartbeat_ms")
	if last ~= nil and now - last < HEARTBEAT_MS then
		return -- almost every tick ends here after one read
	end
	lobby:set_data("last_heartbeat_ms", now)
	lobby:broadcast("heartbeat", { server_ms = now, dt_ms = dt_ms })
end

-- A timer callback receives { lobby_id = "..." } and no player. The lobby handle comes from _lobby_get_current().
-- It can be any global function name: the name you pass to start_timer.
function round_end(args)
	local lobby = _lobby_get_current()
	if lobby == nil then
		return -- the lobby closed first
	end
	lobby:broadcast("round_over", { lobby_id = args.lobby_id })
end
