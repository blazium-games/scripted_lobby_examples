-- minimal-lobby: the smallest useful lobby pack.
-- Every function below is a GLOBAL callback that the engine looks up by name. Leave one out and the engine uses its default.

-- Runs once, right after a player creates the lobby. Return false or { error = "..." } to refuse the lobby.
function _on_lobby_created(peer, lobby)
	lobby:set_max_players(4) -- the engine also caps this by the game's plan
	lobby:set_data("created_ms", system.get_time_since_epoch()) -- public data, visible in lobby listings
	return true
end

-- Informational: the return value is ignored.
function _on_peer_joined(peer, lobby)
	lobby:broadcast("welcome", { peer_id = peer:get_id() })
end
