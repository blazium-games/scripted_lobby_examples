-- chat-filter: accept or reject chat with _can_peer_chat.
--
-- Return exactly true to allow the message. false, nil or any other value rejects it (CHAT_REJECTED).
-- If the callback is absent the engine allows chat. If the callback raises an error the engine ALSO allows the
-- message, so keep the body simple and defensive.

local MAX_LENGTH = 200 -- bytes (#msg); the engine already caps a message at 256 bytes
local MIN_GAP_MS = 500 -- at most two messages per second per player
local BLOCKED = { "spoiler", "forbidden" } -- placeholder words

-- Script variables are best-effort scratch space: they are shared by every lobby that uses this pack on the server and
-- are lost when an idle script engine is reaped. Good enough for a rate limit, never for anything you must keep.
local last_sent_ms = {}
local tracked = 0

local function rate_limited(peer_id)
	local now = system.get_time_since_epoch()
	local last = last_sent_ms[peer_id]
	if last ~= nil and now - last < MIN_GAP_MS then
		return true
	end
	if last == nil then
		tracked += 1
		if tracked > 512 then -- keep the table small
			last_sent_ms = {}
			tracked = 0
		end
	end
	last_sent_ms[peer_id] = now
	return false
end

function _can_peer_chat(peer, lobby, msg, meta)
	if #msg == 0 or #msg > MAX_LENGTH then
		return false
	end

	local lowered = string.lower(msg)
	for _, word in ipairs(BLOCKED) do
		if string.find(lowered, word, 1, true) then
			return false
		end
	end

	-- meta is the optional table the client sent with the message. Nested tables arrive as nil.
	if meta.channel ~= nil and meta.channel ~= "all" then
		return false
	end

	return not rate_limited(peer:get_id())
end
