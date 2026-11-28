--!strict
-- Native file-picker argv and output handling. Tern itself has no file-dialog
-- API, so each desktop platform uses its own standard picker.
local M = {}

local function trim(s: string): string
	return (string.gsub(s, "^%s*(.-)%s*$", "%1"))
end

function M.argv(os_name: string, plugin_dir: string, sep: string, out_path: string, title: string): { string }?
	if os_name == "windows" then
		return {
			"wscript.exe",
			"//Nologo",
			plugin_dir .. sep .. "scripts" .. sep .. "pick.vbs",
			plugin_dir .. sep .. "scripts" .. sep .. "pick.ps1",
			out_path,
			title,
		}
	end
	if os_name == "macos" then
		local escaped = string.gsub(title, '"', '\\"')
		return {
			"osascript",
			"-e",
			'POSIX path of (choose file with prompt "' .. escaped .. '" of type {"public.audio"})',
		}
	end
	return nil
end

function M.linux_backends(): { string }
	return { "zenity", "kdialog" }
end

function M.linux_argv(backend: string, title: string): { string }?
	if backend == "zenity" then
		return {
			"zenity",
			"--file-selection",
			"--title=" .. title,
			"--file-filter=Audio files | *.wav *.mp3 *.flac *.ogg *.aiff",
		}
	end
	if backend == "kdialog" then
		return {
			"kdialog",
			"--getopenfilename",
			".",
			"Audio files (*.wav *.mp3 *.flac *.ogg *.aiff)",
		}
	end
	return nil
end

function M.clean(text: string?): string
	if text == nil then
		return ""
	end
	text = string.gsub(text, "^\239\187\191", "")
	return trim(text)
end

function M.parse(stdout: string?, status: number): string?
	if status ~= 0 then
		return nil
	end
	local path = M.clean(stdout)
	if path == "" then
		return nil
	end
	return path
end

return M
