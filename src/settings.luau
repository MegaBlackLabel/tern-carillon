--!strict
local state = require("./state")
local config = require("./config")

local M = {}

local function valid_quiet_hours(value: string): boolean
	if value == "" then
		return true
	end
	local h1, m1, h2, m2 = string.match(value, "^(%d%d?):(%d%d)%-(%d%d?):(%d%d)$")
	if h1 == nil then
		return false
	end
	local function valid(h: string, m: string): boolean
		local hn = tonumber(h) :: number
		local mn = tonumber(m) :: number
		return hn >= 0 and hn <= 23 and mn >= 0 and mn <= 59
	end
	return valid(h1, m1) and valid(h2, m2)
end

local function number_in_range(value: any, min: number, max: number): boolean
	return type(value) == "number" and value >= min and value <= max
end

function M.apply(kv: any, key: string, value: any, now_s: number): (boolean, string)
	if key == "route" then
		if value ~= "all" and value ~= "primary" and value ~= "silent" and value ~= "active" then
			return false, "route must be all, primary, silent or active"
		end
		state.set_route(kv, value)
		return true, "ok"
	end
	if key == "language" then
		if value ~= "auto" and value ~= "ja" and value ~= "en" then
			return false, "language must be auto, ja or en"
		end
		state.set_override(kv, "language", value)
		return true, "ok"
	end
	if key == "mute" then
		if type(value) ~= "boolean" then
			return false, "mute expects true or false"
		end
		state.set_muted(kv, value)
		return true, "ok"
	end
	if key == "snooze" then
		if type(value) ~= "number" or value < 0 then
			return false, "snooze expects minutes >= 0"
		end
		if value == 0 then
			state.set_snooze(kv, nil)
		else
			state.set_snooze(kv, now_s + value * 60)
		end
		return true, "ok"
	end
	if key == "only_unfocused" then
		if type(value) ~= "boolean" then
			return false, "only_unfocused expects true or false"
		end
		state.set_override(kv, "only_unfocused", value)
		return true, "ok"
	end
	if key == "master_volume" then
		if not number_in_range(value, 0, 1) then
			return false, "master_volume expects 0.0 to 1.0"
		end
		state.set_override(kv, "master_volume", value)
		return true, "ok"
	end
	if key == "done_min_seconds" then
		if type(value) ~= "number" or value < 0 then
			return false, "done_min_seconds expects seconds >= 0"
		end
		state.set_override(kv, "done_min_seconds", value)
		return true, "ok"
	end
	if key == "quiet_hours" then
		if type(value) ~= "string" or not valid_quiet_hours(value) then
			return false, "quiet_hours expects \"HH:MM-HH:MM\" or \"\""
		end
		state.set_override(kv, "quiet_hours", value)
		return true, "ok"
	end

	local kind = string.match(key, "^sound:(.+)$")
	if kind ~= nil then
		if not config.is_kind(kind) then
			return false, "unknown sound " .. kind
		end
		if type(value) ~= "string" then
			return false, "sound path expects a string"
		end
		state.set_override(kv, "sound:" .. kind, value)
		return true, "ok"
	end

	kind = string.match(key, "^volume:(.+)$")
	if kind ~= nil then
		if not config.is_kind(kind) then
			return false, "unknown sound " .. kind
		end
		if not number_in_range(value, 0, 1) then
			return false, "volume expects 0.0 to 1.0"
		end
		state.set_override(kv, "volume:" .. kind, value)
		return true, "ok"
	end

	local reset_key = string.match(key, "^reset:(.+)$")
	if reset_key ~= nil then
		if reset_key == "route" then
			state.set_route(kv, nil)
		elseif reset_key == "mute" then
			state.set_muted(kv, false)
		elseif reset_key == "snooze" then
			state.set_snooze(kv, nil)
		else
			state.clear_override(kv, reset_key)
		end
		return true, "ok"
	end

	return false, "unknown setting " .. key
end

return M
