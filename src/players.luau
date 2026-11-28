--!strict
local M = {}

local function fmt(v: number): string
	return string.format("%.2f", v)
end

local function clamp(v: number): number
	if v < 0 then
		return 0
	end
	if v > 1 then
		return 1
	end
	return v
end

local IOS = "ios"
local WINDOWS = "windows"
local MACOS = "macos"
local LINUX = "linux"

function M.capabilities(os: string, backend: string): { volume: boolean }
	if os == LINUX and (backend == "pw-play" or backend == "paplay" or backend == "ffplay" or backend == "play") then
		return { volume = true }
	end
	if os == MACOS then
		return { volume = true }
	end
	return { volume = false }
end

function M.argv(os: string, backend: string, path: string, volume: number, script_path: string?): { string }?
	if os == IOS then
		return nil
	end
	local v = clamp(volume)
	if os == WINDOWS then
		return {
			"wscript.exe",
			"//Nologo",
			script_path or "play.vbs",
			path,
		}
	end
	if os == MACOS then
		if v < 0.999 then
			return { "afplay", "-v", fmt(v), path }
		end
		return { "afplay", path }
	end
	if os == LINUX then
		if backend == "pw-play" then
			return { "pw-play", "--volume=" .. fmt(v), path }
		elseif backend == "paplay" then
			return { "paplay", "--volume=" .. tostring(math.floor(v * 65536 + 0.5)), path }
		elseif backend == "ffplay" then
			return {
				"ffplay",
				"-nodisp",
				"-autoexit",
				"-loglevel",
				"quiet",
				"-volume",
				tostring(math.floor(v * 100 + 0.5)),
				path,
			}
		elseif backend == "play" then
			return { "play", "-q", "-v", fmt(v), path }
		elseif backend == "aplay" then
			return { "aplay", "-q", path }
		end
	end
	return nil
end

function M.from_probe(stdout: string): string?
	local name = string.match(stdout, "^%s*([%w-]+)")
	if name == "pw-play" or name == "paplay" or name == "aplay" or name == "ffplay" or name == "play" then
		return name
	end
	return nil
end

function M.probe_argv(): { string }
	return {
		"sh",
		"-c",
		"for p in pw-play paplay aplay ffplay play; do command -v $p >/dev/null 2>&1 && { echo $p; exit 0; }; done; exit 1",
	}
end

return M
