-- host-change-and-leave: keep a roster and the host current with _on_peer_joined, _on_peer_leave and _on_host_changed.
--
-- All three are informational: the engine ignores their return values. The Lobby handle has no "host" or "member count"
-- getter, so the pack keeps its own copy in the lobby's public data.

local function publish_roster(lobby)
	local members = lobby:get_members() -- an array of player id strings
	lobby:set_data("member_count", #members)
	lobby:broadcast("roster", { members = members, host = lobby:get_data("host") })
end

function _on_lobby_created(peer, lobby)
	lobby:set_data("host", peer:get_id())
	return true
end

function _on_peer_joined(peer, lobby)
	publish_roster(lobby)
end

-- Runs after the player has been removed from the member list, so get_members() no longer contains them.
-- When the leaver was the host, the engine picks a new host and calls _on_host_changed right after this function.
function _on_peer_leave(peer, lobby)
	publish_roster(lobby)
end

-- peer is the NEW host (not the player who left).
function _on_host_changed(peer, lobby)
	local new_host = peer:get_id()
	lobby:set_data("host", new_host)
	lobby:broadcast("host_is", { peer_id = new_host })
end
