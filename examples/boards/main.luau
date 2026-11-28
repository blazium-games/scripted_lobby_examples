-- boards: a leaderboard kept by the lobby service.
--
-- Declare every board name in blazium.json ("boards": ["wins"]). board(name) returns a handle: call its methods with a colon.
-- A refused call RAISES a table { ok = false, code, message, scope = "board" }.

local BOARD = "wins"

function _on_lobby_created(peer, lobby)
	lobby:set_state("in_game") -- no waiting room: actions are allowed at once
	return true
end

function _can_peer_action(peer, lobby, action_id)
	return action_id == "report_win" or action_id == "show_top"
end

function on_action(peer, lobby, args)
	local wins = board(BOARD)

	if args.action_id == "report_win" then
		-- A real game would decide the winner on the server. This recipe only shows the board calls.
		-- mode: "best" (default, keep the highest), "lowest", "latest" or "sum".
		wins:submit(1, { mode = "sum" }) -- for the calling player; { user = id } names another player in the lobby
		local rank, score = wins:rank() -- nil when the player has no score yet
		return { rank = rank, score = score }
	end

	if args.action_id == "show_top" then
		return {
			top = wins:top(10), -- { { rank, user, score }, ... } highest first. top(n, { offset, ascending })
			around_me = wins:around(nil, 2), -- two entries on each side of the calling player
			total = wins:count(),
		}
	end

	return { error = "Unhandled action", code = "unhandled" }
end
