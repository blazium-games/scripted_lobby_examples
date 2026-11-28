-- secrets-and-config: remote config and write-only secrets.
--
-- config.get(name, default) reads a value the owner set for the game (JSON of any shape). It returns the default when unset.
-- secrets.get(name) reads a write-only secret and returns a string, or nil when the secret does not exist.
-- Both need "config" / "secrets" in "uses" in blazium.json. Never put a secret in the source code or in a broadcast.
-- A refused call raises a table { ok = false, code, message }. A secret that cannot be decrypted raises code "secret_unreadable".

local DEFAULT_RULES = { max_notes = 5, greeting = "Welcome" }

function _on_lobby_created(peer, lobby)
	lobby:set_state("in_game")
	local rules = config.get("lobby_rules", DEFAULT_RULES)
	lobby:set_data("greeting", rules.greeting or DEFAULT_RULES.greeting)
	lobby:set_data("max_notes", rules.max_notes or DEFAULT_RULES.max_notes)
	return true
end

function _can_peer_action(peer, lobby, action_id)
	return action_id == "check_invite"
end

function on_action(peer, lobby, args)
	if args.action_id == "check_invite" then
		local expected = secrets.get("invite_code") -- nil when it is not set
		if expected == nil then
			return { error = "invites are not configured", code = "not_configured" }
		end
		-- Compare, then answer yes or no. Never send the secret itself to a client.
		return { valid = args.params.code == expected }
	end
	return { error = "Unhandled action", code = "unhandled" }
end
