-- join-gate: decide who may join with _can_peer_join.
-- The engine already checks the password and the player cap. This gate adds your own rules on top.

local MAX_PER_LOBBY = 8 -- an example house rule, lower than the plan's cap

-- Runs before a player is admitted. Return:
--   true / nil                           allow
--   false                                refuse ("Join rejected by script")
--   { error = "text" }                   refuse with your own text (the client sees JOIN_REJECTED)
-- A script error also refuses the join.
function _can_peer_join(peer, lobby)
	local id = peer:get_id()

	if lobby:is_banned(id) then
		return { error = "You are banned from this lobby" }
	end

	if lobby:get_data("closed") == true then
		return { error = "This lobby is closed to new players" }
	end

	if #lobby:get_members() >= MAX_PER_LOBBY then
		return { error = "This lobby is full" }
	end

	return true
end

-- Whoever creates the lobby is its first member. Mark it open.
function _on_lobby_created(peer, lobby)
	lobby:set_data("closed", false)
	return true
end
