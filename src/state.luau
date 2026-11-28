--!strict
local M = {}

local function get(kv: any, key: string): any
	local ok, value = pcall(kv.get, key)
	if ok then
		return value
	end
	return nil
end

local function put(kv: any, key: string, value: any): boolean
	local ok = pcall(kv.set, key, value)
	return ok
end

function M.get_route(kv: any): string?
	local value = get(kv, "device_route")
	if type(value) == "string" and value ~= "" then
		return value
	end
	return nil
end

function M.set_route(kv: any, route: string?): boolean
	if route == nil then
		return put(kv, "device_route", nil)
	end
	return put(kv, "device_route", route)
end

function M.get_muted(kv: any): boolean
	return get(kv, "muted") == true
end

function M.set_muted(kv: any, muted: boolean): boolean
	return put(kv, "muted", muted == true)
end

function M.get_snooze(kv: any): number?
	local value = get(kv, "snooze_until")
	if type(value) == "number" then
		return value
	end
	return nil
end

function M.set_snooze(kv: any, until_ts: number?): boolean
	return put(kv, "snooze_until", until_ts)
end

function M.get_onboarded(kv: any): boolean
	return get(kv, "onboarded") == true
end

function M.set_onboarded(kv: any, done: boolean): boolean
	return put(kv, "onboarded", done == true)
end

function M.get_override(kv: any, key: string): any
	return get(kv, "override:" .. key)
end

function M.has_override(kv: any, key: string): boolean
	return get(kv, "override:" .. key) ~= nil
end

function M.set_override(kv: any, key: string, value: any): boolean
	return put(kv, "override:" .. key, value)
end

function M.clear_override(kv: any, key: string): boolean
	return put(kv, "override:" .. key, nil)
end

function M.claim(kv: any, now_ms: number, window_ms: number): boolean
	local at = get(kv, "last_chime")
	if type(at) == "number" and at <= now_ms and now_ms - at < window_ms then
		return false
	end
	put(kv, "last_chime", now_ms)
	return true
end

function M.get_focused(kv: any): { [string]: any }
	local value = get(kv, "focused")
	if type(value) == "table" then
		return value
	end
	return {}
end

function M.set_focused(kv: any, map: { [string]: any }): boolean
	return put(kv, "focused", map)
end

function M.get_device_id(kv: any, sha256: (string) -> string, seed: string): string
	local id = get(kv, "device_id")
	if type(id) == "string" and id ~= "" then
		return id
	end
	local raw = seed .. ":" .. tostring(os.time()) .. ":" .. tostring(math.random())
	id = string.sub(sha256(raw), 1, 12)
	put(kv, "device_id", id)
	return id
end

return M
