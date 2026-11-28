--!strict
local M = {}

export type Config = {
	route: string,
	language: string,
	device_name: string,
	enabled: boolean,
	master_volume: number,
	sounds: { [string]: string },
	volumes: { [string]: number },
	only_unfocused: boolean,
	queue: string,
	queue_size: number,
	done_min_seconds: number,
	long_run_minutes: number,
	quiet_hours: string,
	active_within_seconds: number,
	max_sound_seconds: number,
}

local KINDS = { "alert", "waiting", "yield", "done", "failed", "exit", "long_run", "disconnect" }
local DEFAULT_FILES = {
	alert = "alert.wav",
	waiting = "waiting.wav",
	yield = "yield.wav",
	done = "done.wav",
	failed = "failed.wav",
	exit = "exit.wav",
	long_run = "long_run.wav",
	disconnect = "disconnect.wav",
}
local DEFAULT_VOLUMES = {
	alert = 0.8,
	waiting = 0.8,
	yield = 0.6,
	done = 0.5,
	failed = 0.7,
	exit = 0.7,
	long_run = 0.45,
	disconnect = 0.7,
}
local SOUND_KEYS = {}
for _, kind in KINDS do
	SOUND_KEYS[kind] = true
end
local ROUTES = { all = true, primary = true, silent = true, active = true }
local QUEUES = { priority = true, drop = true, fifo = true }

local function copy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local out = {}
	for k, v in value do
		out[k] = copy(v)
	end
	return out
end

function M.kinds(): { string }
	return KINDS
end

function M.defaults(plugin_dir: string, sep: string?): Config
	local s = sep or "/"
	local dir = plugin_dir .. s .. "sounds"
	local sounds: { [string]: string } = {}
	local volumes: { [string]: number } = {}
	for _, kind in KINDS do
		local file = DEFAULT_FILES[kind]
		sounds[kind] = if file ~= nil then dir .. s .. file else ""
		volumes[kind] = DEFAULT_VOLUMES[kind]
	end
	return {
		route = "all",
		language = "auto",
		device_name = "",
		enabled = true,
		master_volume = 1.0,
		sounds = sounds,
		volumes = volumes,
		only_unfocused = true,
		queue = "priority",
		queue_size = 1,
		done_min_seconds = 30,
		long_run_minutes = 30,
		quiet_hours = "",
		active_within_seconds = 600,
		max_sound_seconds = 20,
	}
end

function M.clone(cfg: Config): Config
	return copy(cfg) :: Config
end

function M.is_kind(kind: string): boolean
	return SOUND_KEYS[kind] == true
end

local function trim(s: string): string
	return (string.gsub(s, "^%s*(.-)%s*$", "%1"))
end

local function strip_comment(line: string): string
	local single = false
	local double = false
	local i = 1
	while i <= #line do
		local c = string.sub(line, i, i)
		if c == "\\" and (single or double) then
			i += 2
		elseif c == "'" and not double then
			single = not single
			i += 1
		elseif c == '"' and not single then
			double = not double
			i += 1
		elseif c == "#" and not single and not double then
			return string.sub(line, 1, i - 1)
		else
			i += 1
		end
	end
	return line
end

local function unquote(s: string): string?
	if #s < 2 then
		return nil
	end
	local first = string.sub(s, 1, 1)
	if first ~= '"' and first ~= "'" then
		return nil
	end
	if string.sub(s, -1) ~= first then
		return nil
	end
	local inner = string.sub(s, 2, -2)
	if first == '"' then
		inner = string.gsub(inner, '\\"', '"')
		inner = string.gsub(inner, "\\\\", "\\")
	else
		inner = string.gsub(inner, "\\'", "'")
	end
	return inner
end

local function is_absolute(path: string): boolean
	if string.sub(path, 1, 1) == "/" then
		return true
	end
	if string.match(path, "^[A-Za-z]:[\\/]") ~= nil then
		return true
	end
	return string.sub(path, 1, 2) == "\\\\"
end

local function resolve_path(path: string, base: string, home: string, sep: string, plugin_dir: string?): (string, string?)
	if string.sub(path, 1, 8) == "@plugin/" or string.sub(path, 1, 8) == "@plugin\\" then
		if plugin_dir == nil or plugin_dir == "" then
			return path, "plugin directory is unknown"
		end
		local rest = string.gsub(string.sub(path, 9), "[/\\]", sep)
		return plugin_dir .. sep .. rest, nil
	end
	if string.sub(path, 1, 1) == "~" then
		if home == "" then
			return path, "home directory is unknown"
		end
		path = home .. string.sub(path, 2)
	end
	if is_absolute(path) then
		return path, nil
	end
	return base .. sep .. path, nil
end

local function valid_quiet_hours(value: string): boolean
	if value == "" then
		return true
	end
	local h1, m1, h2, m2 = string.match(value, "^(%d%d?):(%d%d)%-(%d%d?):(%d%d)$")
	if h1 == nil then
		return false
	end
	local function ok(h: string, m: string): boolean
		local hn = tonumber(h) :: number
		local mn = tonumber(m) :: number
		return hn >= 0 and hn <= 23 and mn >= 0 and mn <= 59
	end
	return ok(h1, m1) and ok(h2, m2)
end

function M.parse(
	text: string,
	base: string,
	home: string,
	seed: Config?,
	sep: string?,
	plugin_dir: string?
): (Config, { string })
	local cfg = if seed ~= nil then M.clone(seed) else M.defaults(base, sep)
	local problems: { string } = {}
	local line_no = 0
	for raw in string.gmatch(text, "[^\r\n]+") do
		line_no += 1
		local line = trim(strip_comment(raw))
		if line ~= "" then
			local key, value = string.match(line, "^([A-Za-z_][%w_]*)%s*=%s*(.-)%s*$")
			if key == nil or value == nil or value == "" then
				table.insert(problems, "line " .. line_no .. ": expected key = value")
			elseif SOUND_KEYS[key] then
				local quoted = unquote(value)
				if quoted == nil then
					table.insert(problems, "line " .. line_no .. ": " .. key .. " expects a quoted path")
				elseif quoted == "" then
					cfg.sounds[key] = ""
				else
					local path, err = resolve_path(quoted, base, home, sep or "/", plugin_dir)
					if err ~= nil then
						table.insert(problems, "line " .. line_no .. ": " .. key .. ": " .. err)
					else
						cfg.sounds[key] = path
					end
				end
			elseif key ~= "master_volume" and string.match(key, "^([a-z_]+)_volume$") ~= nil then
				local kind = string.match(key, "^([a-z_]+)_volume$") :: string
				local n = tonumber(value)
				if not M.is_kind(kind) then
					table.insert(problems, "line " .. line_no .. ": unknown key " .. key)
				elseif n == nil or n < 0 or n > 1 then
					table.insert(problems, "line " .. line_no .. ": " .. key .. " expects 0.0 to 1.0")
				else
					cfg.volumes[kind] = n :: number
				end
			elseif key == "route" then
				local quoted = unquote(value)
				if quoted == nil or not ROUTES[quoted] then
					table.insert(problems, "line " .. line_no .. ": route expects all, primary, silent or active")
				else
					cfg.route = quoted
				end
			elseif key == "language" then
				local quoted = unquote(value)
				if quoted ~= "auto" and quoted ~= "ja" and quoted ~= "en" then
					table.insert(problems, "line " .. line_no .. ": language expects auto, ja or en")
				else
					cfg.language = quoted
				end
			elseif key == "queue" then
				local quoted = unquote(value)
				if quoted == nil or not QUEUES[quoted] then
					table.insert(problems, "line " .. line_no .. ": queue expects priority, drop or fifo")
				else
					cfg.queue = quoted
				end
			elseif key == "device_name" then
				local quoted = unquote(value)
				if quoted == nil then
					table.insert(problems, "line " .. line_no .. ": device_name expects a quoted string")
				else
					cfg.device_name = quoted
				end
			elseif key == "quiet_hours" then
				local quoted = unquote(value)
				if quoted == nil or not valid_quiet_hours(quoted) then
					table.insert(problems, "line " .. line_no .. ": quiet_hours expects \"HH:MM-HH:MM\" or \"\"")
				else
					cfg.quiet_hours = quoted
				end
			elseif key == "enabled" or key == "only_unfocused" then
				if value == "true" then
					cfg[key] = true
				elseif value == "false" then
					cfg[key] = false
				else
					table.insert(problems, "line " .. line_no .. ": " .. key .. " expects true or false")
				end
			elseif key == "master_volume" then
				local n = tonumber(value)
				if n == nil or n < 0 or n > 1 then
					table.insert(problems, "line " .. line_no .. ": master_volume expects 0.0 to 1.0")
				else
					cfg.master_volume = n :: number
				end
			elseif key == "queue_size" then
				local n = tonumber(value)
				if n == nil or n < 1 or n > 10 or n % 1 ~= 0 then
					table.insert(problems, "line " .. line_no .. ": queue_size expects an integer from 1 to 10")
				else
					cfg.queue_size = n :: number
				end
			elseif key == "done_min_seconds" or key == "min_seconds" then
				local n = tonumber(value)
				if n == nil or n < 0 then
					table.insert(problems, "line " .. line_no .. ": " .. key .. " expects seconds >= 0")
				else
					cfg.done_min_seconds = n :: number
				end
			elseif key == "long_run_minutes" then
				local n = tonumber(value)
				if n == nil or n < 0 then
					table.insert(problems, "line " .. line_no .. ": long_run_minutes expects minutes >= 0")
				else
					cfg.long_run_minutes = n :: number
				end
			elseif key == "active_within_seconds" then
				local n = tonumber(value)
				if n == nil or n < 0 then
					table.insert(problems, "line " .. line_no .. ": active_within_seconds expects seconds >= 0")
				else
					cfg.active_within_seconds = n :: number
				end
			elseif key == "max_sound_seconds" then
				local n = tonumber(value)
				if n == nil or n <= 0 then
					table.insert(problems, "line " .. line_no .. ": max_sound_seconds expects seconds > 0")
				else
					cfg.max_sound_seconds = n :: number
				end
			else
				table.insert(problems, "line " .. line_no .. ": unknown key " .. key)
			end
		end
	end
	return cfg, problems
end

return M
