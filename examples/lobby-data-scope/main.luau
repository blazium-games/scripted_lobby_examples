-- lobby-data-scope: the persistent data store (data.lobby, data.user) next to the lobby's in-memory public data.
--
-- Two different things have similar names:
--   lobby:get_data / lobby:set_data   public data on the live lobby. Shown in listings. 32 keys, 2 KiB each, 8 KiB total.
--   data.lobby / data.user / ...      the persistent store the manifest declares. Own quotas by plan, own TTL rules.
-- This pack uses both. blazium.json declares data.read and data.write for the "lobby" and "user" scopes.
--
-- Rules for the store: call methods with a colon (data.lobby:get("k")); writes of one callback apply together when it
-- returns and are dropped if it raises; a refused call RAISES a table { ok = false, code, message }, so use pcall.

local function now_ms()
	return system.get_time_since_epoch()
end

local function try(fn, ...)
	local ok, result = pcall(fn, ...)
	if ok then
		return result
	end
	-- result is { ok = false, code = "...", message = "..." }, for example code "over_plan_limit" or "data_unavailable"
	if type(result) == "table" then
		return nil, result.code
	end
	return nil, "script_error"
end

function _on_lobby_created(peer, lobby)
	lobby:set_state("in_game") -- no waiting room, so actions work at once
	return true
end

function _on_peer_joined(peer, lobby)
	-- Count joins for this lobby in the store. incr returns the new number. The key is deleted with the lobby's data.
	local visits = try(function()
		return data.lobby:incr("visits", 1)
	end)
	if visits ~= nil then
		lobby:set_data("visits", visits) -- mirror it in public data so clients see it in the listing
	end

	-- data.user acts for the calling player. data.user(id) would name another player who is in the lobby.
	try(function()
		data.user:set("last_seen_ms", now_ms(), { ttl = 30 * 86400 }) -- expire after 30 days
	end)
end

function _can_peer_action(peer, lobby, action_id)
	return action_id == "save_settings" or action_id == "load_settings"
end

function on_action(peer, lobby, args)
	if args.action_id == "load_settings" then
		-- get_versioned returns the value and its version (0 when the key does not exist).
		local value, version = data.lobby:get_versioned("settings")
		return { settings = value, version = version }
	end

	if args.action_id == "save_settings" then
		local rounds = args.params.rounds
		if type(rounds) ~= "number" or rounds < 1 or rounds > 20 then
			return { error = "rounds must be 1 to 20", code = "bad_rounds" }
		end
		-- Compare-and-set: succeed only if nobody wrote since the client read version `expected`.
		local expected = tonumber(args.params.version) or 0
		local swapped = data.lobby:cas("settings", expected, { rounds = rounds }, nil)
		if not swapped then
			return { error = "settings changed, reload and retry", code = "version_conflict" }
		end
		return { saved = true }
	end

	return { error = "Unhandled action", code = "unhandled" }
end
