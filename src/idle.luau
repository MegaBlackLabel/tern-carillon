--!strict
-- OS input-idle detection for route = "active".
local M = {}

function M.argv(os_name: string, plugin_dir: string?, sep: string?, out_path: string?): { string }?
	if os_name == "windows" then
		local dir = plugin_dir or "."
		local s = sep or "\\"
		return {
			"wscript.exe",
			"//Nologo",
			dir .. s .. "scripts" .. s .. "idle.vbs",
			dir .. s .. "scripts" .. s .. "idle.ps1",
			out_path or "",
		}
	end
	if os_name == "macos" then
		return {
			"sh",
			"-c",
			"/usr/sbin/ioreg -c IOHIDSystem -d 1 | /usr/bin/awk '/HIDIdleTime/ {gsub(/[^0-9]/,\"\",$NF); print int($NF/1000000000); exit}'",
		}
	end
	if os_name == "linux" then
		return { "xprintidle" }
	end
	return nil
end

function M.parse(os_name: string, stdout: string, status: number): number?
	if status ~= 0 then
		return nil
	end
	local text = string.match(stdout or "", "%-?%d+%.?%d*")
	local value = tonumber(text)
	if value == nil or value < 0 then
		return nil
	end
	if os_name == "windows" or os_name == "linux" then
		return value / 1000
	end
	if os_name == "macos" then
		return value
	end
	return nil
end

function M.supported(os_name: string): boolean
	return os_name == "windows" or os_name == "macos" or os_name == "linux"
end

return M
