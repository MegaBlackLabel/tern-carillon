--!nonstrict
-- Carillon: sounds for the moments Tern needs you.
local config_mod = require("./config")
local policy = require("./policy")
local queue_mod = require("./queue")
local triggers = require("./triggers")
local players = require("./players")
local state = require("./state")
local diag_mod = require("./diagnostics")
local settings = require("./settings")
local idle_mod = require("./idle")
local panel = require("./panel")
local i18n = require("./i18n")
local filepicker = require("./filepicker")

local M = {}

local TICK_MS = 500
local CONFIG_EVERY_TICKS = 10
local MIN_GAP_MS = 500
local CLAIM_WINDOW_MS = 2000
local FOCUS_TTL_S = 10
local VERSION = "0.1.0"

local function sep_for(os_name: string): string
	return if os_name == "windows" then "\\" else "/"
end

local function clamp01(value: number): number
	if value < 0 then
		return 0
	end
	if value > 1 then
		return 1
	end
	return value
end

local function minute_of_day(): number
	local ok, t = pcall(os.date, "*t")
	if ok and type(t) == "table" then
		return (t.hour or 0) * 60 + (t.min or 0)
	end
	return 0
end

function M.wire(tern: any): any
	local sep = sep_for(tern.runtime.os)
	local plugin_dir = tern.plugin.dir
	local data_dir = tern.plugin.data
	local data_config = data_dir .. sep .. "config.toml"
	local idle_out = data_dir .. sep .. "idle.txt"
	local example_config = plugin_dir .. sep .. "config.example.toml"
	local script_path = plugin_dir .. sep .. "scripts" .. sep .. "play.vbs"
	local home = tern.getenv("HOME") or tern.getenv("USERPROFILE") or ""
	local kv = tern.kv

	local function path(dir: string, name: string): string
		return dir .. sep .. name
	end

	local function read_file(target: string): string?
		local ok, text = pcall(tern.fs.read, target, 64 * 1024)
		if ok and type(text) == "string" then
			return text
		end
		return nil
	end

	local function write_file(target: string, text: string): boolean
		return pcall(tern.fs.write, target, text)
	end

	local function file_exists(target: string): boolean
		local ok, exists = pcall(tern.fs.exists, target)
		return ok and exists == true
	end

	local cfg = config_mod.defaults(plugin_dir, sep)
	local problems: { string } = {}
	local config_source = "defaults"
	local config_text: string? = nil
	local queue = queue_mod.new(cfg.queue, cfg.queue_size)
	local diag = diag_mod.new(50)

	local function getenv(name: string): string
		local ok, value = pcall(tern.getenv, name)
		if ok and type(value) == "string" then
			return value
		end
		return ""
	end

	local language_env = {
		LANG = getenv("LANG"),
		LC_ALL = getenv("LC_ALL"),
		LC_MESSAGES = getenv("LC_MESSAGES"),
		LANGUAGE = getenv("LANGUAGE"),
	}

	local function language_setting(): string
		local value = state.get_override(kv, "language")
		if type(value) == "string" then
			return value
		end
		return cfg.language
	end

	local function apply_language(): string
		local language = i18n.resolve(language_setting(), language_env)
		i18n.set(language)
		return language
	end

	local function seed_config()
		if file_exists(data_config) then
			return
		end
		local example = read_file(example_config)
		if example ~= nil then
			write_file(data_config, example)
		end
	end

	local function load_config()
		local seed = config_mod.defaults(plugin_dir, sep)
		local source = "defaults"
		local text = read_file(data_config)
		local parsed, parsed_problems
		if text ~= nil then
			parsed, parsed_problems = config_mod.parse(text, data_dir, home, seed, sep, plugin_dir)
			source = data_config
			config_text = text
		else
			local bundled = read_file(path(plugin_dir, "config.toml")) or read_file(example_config)
			if bundled ~= nil then
				parsed, parsed_problems = config_mod.parse(bundled, plugin_dir, home, seed, sep, plugin_dir)
				source = "bundled"
				config_text = bundled
			else
				parsed, parsed_problems = seed, {}
				config_text = nil
			end
		end
		cfg = parsed
		problems = parsed_problems or {}
		config_source = source
		queue:set_mode(cfg.queue, cfg.queue_size)
		apply_language()
	end

	seed_config()
	load_config()
	pcall(tern.fs.mkdir, data_dir .. sep .. "sounds")

	local function note(kind: string, decision: string, reason: string, detail: string?)
		diag:add({ at = tern.now(), kind = kind, decision = decision, reason = reason, detail = detail })
	end


	local function override(key: string): any
		return state.get_override(kv, key)
	end

	local function effective_route(): string
		return state.get_route(kv) or cfg.route
	end

	local function effective_muted(): boolean
		return state.get_muted(kv)
	end

	local function effective_only_unfocused(): boolean
		local value = override("only_unfocused")
		if type(value) == "boolean" then
			return value
		end
		return cfg.only_unfocused
	end

	local function effective_quiet_hours(): string
		local value = override("quiet_hours")
		if type(value) == "string" then
			return value
		end
		return cfg.quiet_hours
	end

	local function effective_done_min(): number
		local value = override("done_min_seconds")
		if type(value) == "number" then
			return value
		end
		return cfg.done_min_seconds
	end

	local function effective_master_volume(): number
		local value = override("master_volume")
		if type(value) == "number" then
			return clamp01(value)
		end
		return clamp01(cfg.master_volume)
	end

	local function sound_for(kind: string): string
		local value = override("sound:" .. kind)
		if value ~= nil then
			return value
		end
		return cfg.sounds[kind] or ""
	end

	local function trigger_volume(kind: string): number
		local value = override("volume:" .. kind)
		if type(value) ~= "number" then
			value = cfg.volumes[kind] or 1
		end
		return clamp01((value :: number) * effective_master_volume())
	end

	local function focused_anywhere(pane_id: number): boolean
		local map = state.get_focused(kv)
		local now = os.time()
		for _, entry in map do
			if
				type(entry) == "table"
				and entry.pane == pane_id
				and type(entry.at) == "number"
				and now - (entry.at :: number) <= FOCUS_TTL_S
			then
				return true
			end
		end
		return false
	end

	local function update_focus(cx: any)
		local map = state.get_focused(kv)
		local now = os.time()
		local changed = false
		for key, entry in map do
			if type(entry) ~= "table" or type(entry.at) ~= "number" or now - (entry.at :: number) > 60 then
				map[key] = nil
				changed = true
			end
		end
		local focused = cx.session:focused()
		local window = cx:window_key()
		local previous = map[window]
		if focused ~= nil then
			if
				previous == nil
				or previous.pane ~= focused
				or now - (previous.at or 0) >= 5
			then
				map[window] = { pane = focused, at = now }
				changed = true
			end
		elseif previous ~= nil then
			map[window] = nil
			changed = true
		end
		if changed then
			state.set_focused(kv, map)
		end
	end

	local idle_seconds: number? = nil
	local idle_at_ms = 0
	local idle_probing = false
	local idle_warned = false

	local function warn_idle()
		if not idle_warned then
			idle_warned = true
			tern.log.warn("Carillon: OS idle time unavailable; route=active falls back to all")
		end
	end

	local function refresh_idle()
		if effective_route() ~= "active" or idle_probing then
			return
		end
		local argv = idle_mod.argv(tern.runtime.os, plugin_dir, sep, idle_out)
		if argv == nil then
			return
		end
		idle_probing = true
		local ok, err = pcall(function()
			tern.process.run(argv, { timeout_ms = 8000 }, function(result: any)
				idle_probing = false
				local output = result.stdout or ""
				if tern.runtime.os == "windows" then
					output = read_file(idle_out) or ""
				end
				local seconds = idle_mod.parse(tern.runtime.os, output, result.status or 0)
				if seconds ~= nil then
					idle_seconds = seconds
					idle_at_ms = tern.now()
				else
					idle_seconds = nil
					idle_at_ms = tern.now()
					warn_idle()
				end
			end)
		end)
		if not ok then
			idle_probing = false
			idle_seconds = nil
			idle_at_ms = tern.now()
			warn_idle()
			tern.log.warn("Carillon: couldn't start the idle probe: " .. tostring(err))
		end
	end

	local function decide(pane: any): (boolean, string)
		local idle = nil
		if effective_route() == "active" and idle_seconds ~= nil and tern.now() - idle_at_ms <= 30000 then
			idle = idle_seconds
		end
		return policy.decide({
			config = cfg,
			route = effective_route(),
			muted = effective_muted(),
			snooze_until = state.get_snooze(kv),
			only_unfocused = effective_only_unfocused(),
			quiet_hours = effective_quiet_hours(),
			pane_focused = pane ~= nil and pane.focused == true,
			focused_anywhere = pane ~= nil and focused_anywhere(pane.pane),
			idle_seconds = idle,
			minute_of_day = minute_of_day(),
			now_s = os.time(),
		})
	end

	-- Playback ---------------------------------------------------------------------------------

	local last_chime_at = -math.huge
	local warned_missing: { [string]: boolean } = {}
	local warned_no_player = false
	local linux_backend: string? = nil
	local linux_probing = false
	local linux_failed = false
	local linux_pending: any = nil

	local function spawn(argv: { string }, sound_path: string, on_done: () -> ())
		local done = false
		local function finish()
			if done then
				return
			end
			done = true
			on_done()
		end
		local timeout_ms = math.max(1000, math.floor((cfg.max_sound_seconds or 20) * 1000))
		local ok, err = pcall(function()
			tern.process.run(argv, { timeout_ms = timeout_ms }, function(result: any)
				if result.timed_out then
					tern.log.warn("Carillon: playing " .. sound_path .. " timed out")
				elseif result.status ~= 0 then
					local detail = if result.stderr ~= "" then result.stderr else ("exit " .. tostring(result.status))
					tern.log.warn("Carillon: couldn't play " .. sound_path .. ": " .. detail)
				end
				finish()
			end)
		end)
		if not ok then
			tern.log.warn("Carillon: couldn't start the player: " .. tostring(err))
			finish()
		end
	end

	local function play_linux(sound_path: string, volume: number, on_done: () -> ())
		if linux_backend ~= nil then
			local argv = players.argv("linux", linux_backend, sound_path, volume)
			if argv == nil then
				on_done()
				return
			end
			spawn(argv, sound_path, on_done)
			return
		end
		if linux_failed then
			if not warned_no_player then
				warned_no_player = true
				tern.log.warn("Carillon: no Linux sound player found (pw-play, paplay, aplay, ffplay or play)")
			end
			on_done()
			return
		end
		linux_pending = { path = sound_path, volume = volume, on_done = on_done }
		if linux_probing then
			return
		end
		linux_probing = true
		local ok, err = pcall(function()
			tern.process.run(players.probe_argv(), { timeout_ms = 5000 }, function(result: any)
				linux_probing = false
				local backend = players.from_probe(result.stdout or "")
				if result.status == 0 and backend ~= nil then
					linux_backend = backend
					local pending = linux_pending
					linux_pending = nil
					if pending ~= nil then
						local argv = players.argv("linux", backend :: string, pending.path, pending.volume)
						if argv == nil then
							pending.on_done()
						else
							spawn(argv, pending.path, pending.on_done)
						end
					end
				else
					linux_failed = true
					if not warned_no_player then
						warned_no_player = true
						tern.log.warn("Carillon: no Linux sound player found (pw-play, paplay, aplay, ffplay or play)")
					end
					local pending = linux_pending
					linux_pending = nil
					if pending ~= nil then
						pending.on_done()
					end
				end
			end)
		end)
		if not ok then
			linux_probing = false
			linux_failed = true
			tern.log.warn("Carillon: couldn't probe for a sound player: " .. tostring(err))
			local pending = linux_pending
			linux_pending = nil
			if pending ~= nil then
				pending.on_done()
			end
		end
	end

	local function play_file(sound_path: string, volume: number, on_done: () -> ())
		local os_name = tern.runtime.os
		if os_name == "ios" then
			on_done()
			return
		end
		if os_name == "windows" then
			local argv = players.argv("windows", "wscript", sound_path, volume, script_path)
			if argv == nil then
				on_done()
			else
				spawn(argv, sound_path, on_done)
			end
			return
		end
		if os_name == "macos" then
			local argv = players.argv("macos", "afplay", sound_path, volume)
			if argv == nil then
				on_done()
			else
				spawn(argv, sound_path, on_done)
			end
			return
		end
		if os_name == "linux" then
			play_linux(sound_path, volume, on_done)
			return
		end
		tern.log.warn("Carillon: no player for " .. tostring(os_name))
		on_done()
	end

	local function start(entry: any)
		play_file(entry.path, entry.volume, function()
			local next_entry = queue:finish()
			if next_entry ~= nil then
				start(next_entry)
			end
		end)
	end

	local function chime(kind: string, pane: any, opts: any?): boolean
		opts = opts or {}
		local sound_path = opts.path or sound_for(kind)
		if sound_path == "" and (kind == "waiting" or kind == "exit") then
			sound_path = sound_for("alert")
		end
		if sound_path == "" then
			note(kind, "skipped", "sound-off")
			return false
		end
		local volume = opts.volume or trigger_volume(kind)
		if volume <= 0 then
			note(kind, "skipped", "volume-zero")
			return false
		end
		if opts.force ~= true then
			local allow, reason = decide(pane)
			if not allow then
				note(kind, "skipped", reason)
				return false
			end
		end
		if not file_exists(sound_path) then
			if not warned_missing[sound_path] then
				warned_missing[sound_path] = true
				tern.log.warn("Carillon: " .. kind .. " sound not found: " .. sound_path)
			end
			note(kind, "skipped", "missing-file", sound_path)
			return false
		end
		local now = tern.now()
		if opts.force ~= true then
			if now - last_chime_at < MIN_GAP_MS then
				note(kind, "skipped", "debounce")
				return false
			end
			if not state.claim(kv, now, CLAIM_WINDOW_MS) then
				note(kind, "skipped", "claimed")
				return false
			end
			last_chime_at = now
		end
		local entry = {
			kind = kind,
			path = sound_path,
			volume = volume,
			priority = triggers.priority(kind),
			wait = opts.wait == true,
		}
		local decision = queue:push(entry)
		note(kind, decision, "queued", sound_path)
		if decision == "play" then
			start(entry)
		end
		return true
	end

	local function play_test(kind: string): (boolean, string)
		local sound_path = sound_for(kind)
		if sound_path == "" then
			return false, i18n.t("toast.noSound")
		end
		local volume = trigger_volume(kind)
		if volume <= 0 then
			return false, i18n.t("toast.volumeZero")
		end
		if not file_exists(sound_path) then
			return false, i18n.t("toast.missing", { path = sound_path })
		end
		chime(kind, nil, { force = true, wait = true, path = sound_path, volume = volume })
		return true, "ok"
	end

	-- Triggers and polling --------------------------------------------------------------------

	local alerts: { [number]: boolean } = {}
	local agent_states: { [number]: string } = {}
	local exited_seen: { [number]: boolean } = {}
	local long_run_seen: { [number]: boolean } = {}
	local host_issues: { [number]: boolean } = {}
	local seeded = false
	local tick_count = 0

	local function maybe_reload()
		local text = read_file(data_config)
		if text ~= config_text then
			load_config()
			tern.log.info("Carillon: reloaded " .. config_source)
		end
	end

	local refresh_owned_panels: (any) -> ()

	local function tick_body(cx: any)
		tick_count += 1
		if tick_count % CONFIG_EVERY_TICKS == 0 then
			maybe_reload()
			refresh_owned_panels(cx)
		end
		if effective_route() == "active" and tern.now() - idle_at_ms > 15000 then
			refresh_idle()
		end
		update_focus(cx)

		local now_agents: { [number]: any } = {}
		for _, agent in cx.agents:list() do
			now_agents[agent.pane] = agent
			agent_states[agent.pane] = agent.state
		end

		local now_alerts: { [number]: boolean } = {}
		for _, pane in cx.session:panes() do
			local id = pane.pane
			now_alerts[id] = pane.alert == true
			if seeded and pane.alert == true and not alerts[id] then
				local kind = triggers.alert_kind(pane, now_agents[id])
				if kind == "exit" and sound_for("exit") == "" then
					kind = "alert"
				end
				if kind == "waiting" and sound_for("waiting") == "" then
					kind = "alert"
				end
				chime(kind, pane)
			end
			if pane.exited ~= nil and exited_seen[id] == nil then
				exited_seen[id] = true
				if sound_for("exit") ~= "" then
					chime("exit", pane)
				end
			elseif pane.exited == nil then
				exited_seen[id] = nil
			end
			if cfg.long_run_minutes > 0 and pane.running ~= nil and type(pane.running.ms) == "number" then
				if pane.running.ms >= cfg.long_run_minutes * 60000 then
					if long_run_seen[id] == nil then
						long_run_seen[id] = true
						-- A reload must not replay a reminder for a command that
						-- was already long before this VM started.
						if seeded then
							chime("long_run", pane)
						end
					end
				else
					long_run_seen[id] = nil
				end
			else
				long_run_seen[id] = nil
			end
		end
		alerts = now_alerts

		for _, host in cx.hosts:list() do
			local issue = host.state == "stalled" or host.state == "failed"
			if issue and not host_issues[host.id] then
				host_issues[host.id] = true
				chime("disconnect", nil)
			elseif not issue then
				host_issues[host.id] = nil
			end
		end

		seeded = true
	end

	local function tick(cx: any?)
		tern.timer(TICK_MS, tick)
		if cx == nil then
			return
		end
		local ok, err = pcall(tick_body, cx)
		if not ok then
			tern.log.warn("Carillon tick failed: " .. tostring(err))
		end
	end

	-- UI helpers ------------------------------------------------------------------------------

	local function toast(cx: any, level: string, text: string, sub: string?)
		if cx ~= nil then
			pcall(cx.toast, cx, level, text, sub)
		end
	end

	local function pick(cx: any, options: any, fn: (any, any) -> ())
		local ok, awaitable = pcall(function()
			return cx:pick(options)
		end)
		if not ok or awaitable == nil then
			fn(nil, nil)
			return
		end
		local ok2 = pcall(function()
			awaitable:next(function(item: any, _err: any, fresh_cx: any)
				fn(item, fresh_cx)
			end)
		end)
		if not ok2 then
			fn(nil, nil)
		end
	end

	local function prompt(cx: any, options: any, fn: (string?, any) -> ())
		local ok, awaitable = pcall(function()
			return cx:prompt(options)
		end)
		if not ok or awaitable == nil then
			fn(nil, nil)
			return
		end
		local ok2 = pcall(function()
			awaitable:next(function(text: string?, _err: any, fresh_cx: any)
				fn(text, fresh_cx)
			end)
		end)
		if not ok2 then
			fn(nil, nil)
		end
	end

	local panel_panes: { [string]: number } = {}

	local function player_label(): string
		if tern.runtime.os == "linux" then
			return linux_backend or (if linux_failed then "missing" else "probing")
		elseif tern.runtime.os == "windows" then
			return "wscript"
		elseif tern.runtime.os == "macos" then
			return "afplay"
		end
		return "none"
	end

	local function snoozed_minutes(): number?
		local until_ts = state.get_snooze(kv)
		if until_ts == nil or until_ts <= os.time() then
			return nil
		end
		return math.max(1, math.floor((until_ts - os.time()) / 60))
	end

	local function panel_ctx(): any
		local sounds = {}
		local volumes = {}
		for _, kind in config_mod.kinds() do
			sounds[kind] = sound_for(kind)
			volumes[kind] = trigger_volume(kind)
		end
		local device_name = cfg.device_name
		if device_name == "" then
			device_name = state.get_device_id(kv, tern.sha256, tern.plugin.id)
		end
		return {
			route = effective_route(),
			muted = effective_muted(),
			quiet_hours = effective_quiet_hours(),
			snoozed_minutes = snoozed_minutes(),
			device_name = device_name,
			player = player_label(),
			kinds = config_mod.kinds(),
			sounds = sounds,
			volumes = volumes,
			decisions = diag:snapshot(),
			problems = problems,
		}
	end

	local function panel_view(): any
		return panel.view(tern.ui, panel_ctx())
	end

	local function refresh_panel(cx: any, pane: number)
		local ok = pcall(function()
			cx.canvas:set(pane, { view = panel_view() })
		end)
		if not ok then
			panel_panes[cx:window_key()] = nil
		end
	end

	local function refresh_open_panels(cx: any)
		if cx == nil then
			return
		end
		local pane = panel_panes[cx:window_key()]
		if pane ~= nil then
			refresh_panel(cx, pane)
		end
	end

	refresh_owned_panels = function(cx: any)
		if cx == nil or cx.canvas == nil then
			return
		end
		local ok, list = pcall(function()
			return cx.canvas:list()
		end)
		if not ok or type(list) ~= "table" then
			return
		end
		for _, info in list do
			if info.owner == "carillon" and info.pane ~= nil then
				local shown = pcall(function()
					cx.canvas:set(info.pane, { view = panel_view() })
				end)
				if shown then
					panel_panes[cx:window_key()] = info.pane
				end
			end
		end
	end

	local function pick_route(cx: any)
		pick(cx, {
			placeholder = i18n.t("route.title"),
			icon = "bell",
			items = {
				{ label = i18n.t("route.primary.label"), detail = i18n.t("route.primary.detail"), route = "primary" },
				{ label = i18n.t("route.silent.label"), detail = i18n.t("route.silent.detail"), route = "silent" },
				{ label = i18n.t("route.all.label"), detail = i18n.t("route.all.detail"), route = "all" },
				{ label = i18n.t("route.active.label"), detail = i18n.t("route.active.detail", { seconds = cfg.active_within_seconds }), route = "active" },
				{ label = i18n.t("route.reset.label"), detail = i18n.t("route.reset.detail", { route = cfg.route }), route = "reset" },
			},
		}, function(item: any, fresh: any)
			if item == nil then
				return
			end
			if item.route == "reset" then
				state.set_route(kv, nil)
			else
				state.set_route(kv, item.route)
			end
			toast(fresh, "info", "Carillon", i18n.t("toast.device", { route = effective_route() }))
			if effective_route() == "active" then
				idle_at_ms = 0
				refresh_idle()
			end
			refresh_open_panels(fresh)
			tern.chrome.refresh()
		end)
	end

	local function pick_kind(cx: any, title: string, fn: (any) -> ())
		local items = {}
		for _, kind in config_mod.kinds() do
			local sound_path = sound_for(kind)
			table.insert(items, {
				label = kind,
				detail = if sound_path == "" then i18n.t("panel.off") else sound_path,
				kind = kind,
				current = sound_path ~= "",
			})
		end
		pick(cx, { placeholder = title, icon = "bell", items = items }, fn)
	end

	local function bundled_sound(kind: string): string
		return plugin_dir .. sep .. "sounds" .. sep .. kind .. ".wav"
	end

	local function sound_files(): { { label: string, path: string, detail: string } }
		local out = {}
		local seen = {}
		local function add(dir: string, source: string)
			local ok, names = pcall(tern.fs.list, dir)
			if not ok or type(names) ~= "table" then
				return
			end
			for _, name in names do
				local path = dir .. sep .. name
				if string.match(name, "%.wav$") ~= nil and seen[path] == nil then
					seen[path] = true
					table.insert(out, { label = name, path = path, detail = source })
				end
			end
		end
		add(plugin_dir .. sep .. "sounds", i18n.t("sound.bundled"))
		add(data_dir .. sep .. "sounds", i18n.t("sound.customFolder"))
		return out
	end

	local function pick_file(cx: any, on_done: (string?, any) -> ())
		local title = i18n.t("sound.pickFile")
		local os_name = tern.runtime.os
		local out_path = data_dir .. sep .. "pick.txt"
		local function finish(path: string?, fresh: any)
			pcall(tern.fs.remove, out_path)
			on_done(path, fresh)
		end
		if os_name == "windows" then
			local argv = filepicker.argv(os_name, plugin_dir, sep, out_path, title)
			if argv == nil then
				finish(nil, cx)
				return
			end
			local ok, err = pcall(function()
				tern.process.run(argv, { timeout_ms = 300000 }, function(result: any, fresh: any)
					local path = filepicker.parse(read_file(out_path), result.status or 0)
					finish(path, fresh)
				end)
			end)
			if not ok then
				tern.log.warn("Carillon: couldn't open the file picker: " .. tostring(err))
				finish(nil, cx)
			end
			return
		end
		if os_name == "macos" then
			local argv = filepicker.argv(os_name, plugin_dir, sep, out_path, title)
			if argv == nil then
				finish(nil, cx)
				return
			end
			local ok, err = pcall(function()
				tern.process.run(argv, { timeout_ms = 300000 }, function(result: any, fresh: any)
					finish(filepicker.parse(result.stdout or "", result.status or 0), fresh)
				end)
			end)
			if not ok then
				tern.log.warn("Carillon: couldn't open the file picker: " .. tostring(err))
				finish(nil, cx)
			end
			return
		end
		if os_name == "linux" then
			local backends = filepicker.linux_backends()
			local function attempt(index: number)
				local backend = backends[index]
				if backend == nil then
					finish(nil, cx)
					return
				end
				local argv = filepicker.linux_argv(backend, title)
				if argv == nil then
					attempt(index + 1)
					return
				end
				local ok, err = pcall(function()
					tern.process.run(argv, { timeout_ms = 300000 }, function(result: any, fresh: any)
						if result.status == 0 then
							finish(filepicker.parse(result.stdout or "", 0), fresh)
						else
							finish(nil, fresh)
						end
					end)
				end)
				if not ok then
					attempt(index + 1)
				end
			end
			attempt(1)
			return
		end
		finish(nil, cx)
	end

	local function settings_sound(cx: any, preset_kind: string?)
		local function after_kind(kind: string, fresh_kind: any)
			if fresh_kind == nil then
				return
			end
			local config_path = cfg.sounds[kind] or ""
			local items = {
				{
					label = i18n.t("sound.default.label"),
					detail = i18n.t("sound.default.detail", { kind = kind }),
					act = "default",
					kind = kind,
				},
				{ label = i18n.t("sound.custom.label"), detail = i18n.t("sound.custom.detail"), act = "custom", kind = kind },
				{ label = i18n.t("sound.off.label"), act = "off", kind = kind },
				{
					label = i18n.t("sound.reset.label"),
					detail = if config_path == "" then i18n.t("panel.off") else config_path,
					act = "reset",
					kind = kind,
				},
			}
			pick(fresh_kind, { placeholder = i18n.t("sound.titleFor", { kind = kind }), icon = "bell", items = items }, function(choice: any, fresh_choice: any)
				if choice == nil or fresh_choice == nil then
					return
				end
				if choice.act == "default" then
					local path = bundled_sound(kind)
					if not file_exists(path) then
						toast(fresh_choice, "error", "Carillon", i18n.t("toast.soundNoDefault", { path = path }))
						return
					end
					settings.apply(kv, "sound:" .. kind, path, os.time())
					toast(fresh_choice, "info", "Carillon", i18n.t("toast.soundDefault", { kind = kind }))
				elseif choice.act == "off" then
					settings.apply(kv, "sound:" .. kind, "", os.time())
					toast(fresh_choice, "info", "Carillon", i18n.t("toast.soundOff", { kind = kind }))
				elseif choice.act == "reset" then
					settings.apply(kv, "reset:sound:" .. kind, nil, os.time())
					toast(fresh_choice, "info", "Carillon", i18n.t("toast.soundReset", { kind = kind }))
				elseif choice.act == "custom" then
					local file_items = {
						{ label = i18n.t("sound.osPicker"), detail = i18n.t("sound.osPickerDetail"), act = "os", kind = kind },
					}
					for _, file in sound_files() do
						table.insert(file_items, { label = file.label, detail = file.detail, path = file.path, kind = kind })
					end
					table.insert(file_items, { label = i18n.t("sound.path"), act = "path", kind = kind })
					pick(fresh_choice, { placeholder = i18n.t("sound.files.title"), icon = "bell", items = file_items }, function(file: any, fresh_file: any)
						if file == nil or fresh_file == nil then
							return
						end
						if file.act == "os" then
							pick_file(fresh_file, function(path: string?, after: any)
								if path == nil or path == "" then
									return
								end
								local ok, err = settings.apply(kv, "sound:" .. kind, path, os.time())
								toast(after, if ok then "info" else "error", "Carillon", if ok then i18n.t("toast.soundSet", { kind = kind }) else err)
								refresh_open_panels(after)
								tern.chrome.refresh()
							end)
							return
						elseif file.act == "path" then
							prompt(fresh_file, {
								placeholder = i18n.t("sound.pathPlaceholder"),
								value = sound_for(kind),
							}, function(text: string?, fresh_text: any)
								if text == nil or text == "" then
									return
								end
								local ok, err = settings.apply(kv, "sound:" .. kind, text, os.time())
								toast(fresh_text, if ok then "info" else "error", "Carillon", if ok then i18n.t("toast.soundSet", { kind = kind }) else err)
								refresh_open_panels(fresh_text)
								tern.chrome.refresh()
							end)
						else
							settings.apply(kv, "sound:" .. kind, file.path, os.time())
							toast(fresh_file, "info", "Carillon", i18n.t("toast.soundValue", { kind = kind, path = file.path }))
							refresh_open_panels(fresh_file)
							tern.chrome.refresh()
						end
					end)
					return
				end
				refresh_open_panels(fresh_choice)
				tern.chrome.refresh()
			end)
		end

		if preset_kind ~= nil then
			after_kind(preset_kind, cx)
		else
			pick_kind(cx, i18n.t("sound.title"), function(item: any, fresh: any)
				if item == nil or fresh == nil then
					return
				end
				after_kind(item.kind, fresh)
			end)
		end
	end

	local function settings_volume(cx: any)
		pick_kind(cx, i18n.t("volume.title"), function(item: any, fresh_item: any)
			if item == nil or fresh_item == nil then
				return
			end
			local kind = item.kind
			local current = override("volume:" .. kind)
			if type(current) ~= "number" then
				current = cfg.volumes[kind] or 1
			end
			prompt(fresh_item, {
				placeholder = i18n.t("volume.prompt", { kind = kind }),
				value = string.format("%.2f", current),
			}, function(text: string?, fresh_text: any)
				if text == nil then
					return
				end
				local n = tonumber(text)
				if n == nil then
					toast(fresh_text, "error", "Carillon", i18n.t("toast.volumeNumber"))
					return
				end
				local ok, err = settings.apply(kv, "volume:" .. kind, n, os.time())
				toast(fresh_text, if ok then "info" else "error", "Carillon", if ok then i18n.t("toast.volumeSet", { kind = kind }) else err)
				refresh_open_panels(fresh_text)
				tern.chrome.refresh()
			end)
		end)
	end

	local function settings_snooze(cx: any)
		pick(cx, {
			placeholder = i18n.t("snooze.title"),
			icon = "bell",
			items = {
				{ label = i18n.t("snooze.15"), minutes = 15 },
				{ label = i18n.t("snooze.60"), minutes = 60 },
				{ label = i18n.t("snooze.off"), minutes = 0 },
			},
		}, function(item: any, fresh: any)
			if item == nil then
				return
			end
			settings.apply(kv, "snooze", item.minutes, os.time())
			toast(fresh, "info", "Carillon", if item.minutes == 0 then i18n.t("toast.snoozeOff") else i18n.t("toast.snoozeOn", { label = item.label }))
			refresh_open_panels(fresh)
			tern.chrome.refresh()
		end)
	end

	local function settings_quiet(cx: any)
		prompt(cx, {
			placeholder = i18n.t("quiet.placeholder"),
			value = effective_quiet_hours(),
		}, function(text: string?, fresh: any)
			if text == nil then
				return
			end
			local ok, err = settings.apply(kv, "quiet_hours", text, os.time())
			toast(fresh, if ok then "info" else "error", "Carillon", if ok then i18n.t("toast.quietSet") else err)
			refresh_open_panels(fresh)
			tern.chrome.refresh()
		end)
	end

	local function settings_done(cx: any)
		prompt(cx, {
			placeholder = i18n.t("done.placeholder"),
			value = tostring(effective_done_min()),
		}, function(text: string?, fresh: any)
			if text == nil then
				return
			end
			local n = tonumber(text)
			if n == nil then
				toast(fresh, "error", "Carillon", i18n.t("toast.badNumber"))
				return
			end
			local ok, err = settings.apply(kv, "done_min_seconds", n, os.time())
			toast(fresh, if ok then "info" else "error", "Carillon", if ok then i18n.t("toast.thresholdSet") else err)
			refresh_open_panels(fresh)
			tern.chrome.refresh()
		end)
	end

	local function language_name(language: string): string
		return if language == "ja" then i18n.t("language.ja") else i18n.t("language.en")
	end

	local function settings_language(cx: any)
		local resolved = i18n.lang()
		pick(cx, {
			placeholder = i18n.t("language.title"),
			icon = "bell",
			items = {
				{
					label = i18n.t("language.auto", { language = language_name(resolved) }),
					detail = i18n.t("language.autoDetail"),
					language = "auto",
				},
				{ label = i18n.t("language.ja"), language = "ja" },
				{ label = i18n.t("language.en"), language = "en" },
			},
		}, function(item: any, fresh: any)
			if item == nil then
				return
			end
			settings.apply(kv, "language", item.language, os.time())
			local language = apply_language()
			toast(fresh, "info", "Carillon", i18n.t("toast.language", { language = language_name(language) }))
			refresh_open_panels(fresh)
			tern.chrome.refresh()
		end)
	end

	local function diagnose(cx: any)
		local lines = {}
		table.insert(lines, "Carillon " .. VERSION)
		table.insert(lines, "config: " .. config_source)
		table.insert(lines, "problems: " .. tostring(#problems))
		for _, problem in problems do
			table.insert(lines, "  " .. problem)
		end
		table.insert(lines, "route: " .. effective_route())
		table.insert(lines, "route_override: " .. tostring(state.get_route(kv)))
		table.insert(lines, "muted: " .. tostring(effective_muted()))
		table.insert(lines, "snooze: " .. tostring(state.get_snooze(kv)))
		table.insert(lines, "quiet_hours: " .. effective_quiet_hours())
		table.insert(lines, "only_unfocused: " .. tostring(effective_only_unfocused()))
		table.insert(lines, "device_id: " .. state.get_device_id(kv, tern.sha256, tern.plugin.id))
		table.insert(lines, "os: " .. tostring(tern.runtime.os))
		table.insert(lines, "player: " .. player_label())
		local idle_text = "unknown"
		if idle_seconds ~= nil then
			idle_text = string.format("%.1fs (age %.1fs)", idle_seconds, (tern.now() - idle_at_ms) / 1000)
		end
		table.insert(lines, "idle: " .. idle_text)
		table.insert(lines, "active_within_seconds: " .. tostring(cfg.active_within_seconds))
		table.insert(lines, "queue: " .. tostring(queue:depth()) .. " (" .. cfg.queue .. ")")
		table.insert(lines, "last decisions:")
		for _, entry in diag:snapshot() do
			table.insert(lines, string.format(
				"  %s %s %s %s %s",
				tostring(entry.at),
				tostring(entry.kind),
				tostring(entry.decision),
				tostring(entry.reason),
				tostring(entry.detail or "")
			))
		end
		local text = table.concat(lines, "\n") .. "\n"
		local json = tern.json.encode({
			version = VERSION,
			config = config_source,
			problems = problems,
			route = effective_route(),
			route_override = state.get_route(kv),
			muted = effective_muted(),
			snooze = state.get_snooze(kv),
			quiet_hours = effective_quiet_hours(),
			only_unfocused = effective_only_unfocused(),
			device_id = state.get_device_id(kv, tern.sha256, tern.plugin.id),
			os = tern.runtime.os,
			idle_seconds = idle_seconds,
			idle_age_ms = tern.now() - idle_at_ms,
			active_within_seconds = cfg.active_within_seconds,
			queue = { depth = queue:depth(), mode = cfg.queue },
			decisions = diag:snapshot(),
		}, true)
		local txt_path = data_dir .. sep .. "diagnose.txt"
		local json_path = data_dir .. sep .. "diagnose.json"
		write_file(txt_path, text)
		write_file(json_path, json)
		toast(cx, "info", "Carillon", i18n.t("toast.wrote", { path = txt_path }))
	end

	local function settings_menu(cx: any)
		pick(cx, {
			placeholder = "Carillon settings",
			icon = "bell",
			items = {
				{ label = i18n.t("settings.device.label", { route = effective_route() }), detail = i18n.t("settings.device.detail"), act = "route" },
				{ label = i18n.t("settings.sound.label"), detail = i18n.t("settings.sound.detail"), act = "sound" },
				{ label = i18n.t("settings.volume.label"), detail = i18n.t("settings.volume.detail"), act = "volume" },
				{ label = i18n.t("settings.snooze.label"), detail = i18n.t("settings.snooze.detail"), act = "snooze" },
				{ label = i18n.t("settings.quiet.label"), detail = effective_quiet_hours(), act = "quiet" },
				{ label = i18n.t("settings.threshold.label"), detail = tostring(effective_done_min()) .. "s", act = "done" },
				{ label = i18n.t("settings.language.label"), detail = i18n.t("settings.language.detail"), act = "language" },
				{ label = i18n.t("settings.open.label"), detail = data_config, act = "open" },
				{ label = i18n.t("settings.diagnose.label"), detail = i18n.t("settings.diagnose.detail"), act = "diagnose" },
			},
		}, function(item: any, fresh: any)
			if item == nil or fresh == nil then
				return
			end
			if item.act == "route" then
				pick_route(fresh)
			elseif item.act == "sound" then
				settings_sound(fresh)
			elseif item.act == "volume" then
				settings_volume(fresh)
			elseif item.act == "snooze" then
				settings_snooze(fresh)
			elseif item.act == "quiet" then
				settings_quiet(fresh)
			elseif item.act == "done" then
				settings_done(fresh)
			elseif item.act == "language" then
				settings_language(fresh)
			elseif item.act == "open" then
				pcall(fresh.open, fresh, data_config)
			elseif item.act == "diagnose" then
				diagnose(fresh)
			end
		end)
	end

	local function open_panel(cx: any)
		if cx == nil then
			return
		end
		if cx.canvas == nil then
			toast(cx, "error", "Carillon", i18n.t("toast.canvasUnavailable"))
			settings_menu(cx)
			return
		end
		local pane, err
		local ok = pcall(function()
			pane, err = cx.canvas:open({
				title = "Carillon",
				about = i18n.t("panel.about"),
				view = panel_view(),
				how = "beside",
				ratio = 0.36,
				focus = false,
			})
		end)
		if not ok or pane == nil then
			toast(cx, "error", "Carillon", i18n.t("toast.canvasUnavailable"))
			settings_menu(cx)
			return
		end
		panel_panes[cx:window_key()] = pane
	end

	tern.on("canvas_action", function(ev: any, cx: any)
		if ev == nil or (ev.owner ~= nil and ev.owner ~= "carillon") then
			return false
		end
		local act = ev.act or ""
		local route = string.match(act, "^route:(%w+)$")
		if route ~= nil then
			settings.apply(kv, "route", route, os.time())
			if route == "active" then
				idle_at_ms = 0
				refresh_idle()
			end
		elseif act == "mute" then
			settings.apply(kv, "mute", not effective_muted(), os.time())
		elseif act == "snooze:15" then
			settings.apply(kv, "snooze", 15, os.time())
		elseif act == "snooze:60" then
			settings.apply(kv, "snooze", 60, os.time())
		elseif act == "snooze:0" then
			settings.apply(kv, "snooze", 0, os.time())
		elseif act == "sound" then
			settings_sound(cx)
			return true
		elseif act == "quiet" then
			settings_quiet(cx)
			return true
		elseif act == "done" then
			settings_done(cx)
			return true
		elseif act == "language" then
			settings_language(cx)
			return true
		elseif act == "picker" then
			settings_menu(cx)
			return true
		elseif act == "diagnose" then
			diagnose(cx)
		elseif act ~= "refresh" then
			local sound_kind = string.match(act, "^sound:([%w_]+)$")
			if sound_kind ~= nil then
				settings_sound(cx, sound_kind)
				return true
			end
			local kind = string.match(act, "^test:([%w_]+)$")
			if kind ~= nil then
				play_test(kind)
			else
				local volume_kind, direction = string.match(act, "^volume:([%w_]+):([%+%-])$")
				if volume_kind ~= nil then
					local current = override("volume:" .. volume_kind)
					if type(current) ~= "number" then
						current = cfg.volumes[volume_kind] or 1
					end
					local next_value = clamp01((current :: number) + (if direction == "+" then 0.1 else -0.1))
					settings.apply(kv, "volume:" .. volume_kind, next_value, os.time())
				end
			end
		end
		local ok = pcall(function()
			cx.canvas:set(ev.pane, { view = panel_view() })
		end)
		if not ok then
			panel_panes[cx:window_key()] = nil
		end
		return true
	end)

	-- Commands -------------------------------------------------------------------------------

	tern.command({
		id = "settings",
		title = i18n.t("cmd.settings"),
		icon = "bell",
		run = function(cx: any)
			settings_menu(cx)
		end,
	})

	tern.command({
		id = "panel",
		title = i18n.t("cmd.panel"),
		icon = "bell",
		run = function(cx: any)
			open_panel(cx)
		end,
	})

	tern.command({
		id = "test",
		title = i18n.t("cmd.test"),
		icon = "bell",
		run = function(cx: any)
			pick_kind(cx, i18n.t("test.title"), function(item: any, fresh: any)
				if item == nil then
					return
				end
				local ok, reason = play_test(item.kind)
				if ok then
					toast(fresh, "info", "Carillon", i18n.t("toast.playing", { kind = item.kind }))
				else
					toast(fresh, "error", "Carillon", reason)
				end
			end)
		end,
	})

	tern.command({
		id = "this-device",
		title = i18n.t("cmd.device"),
		icon = "bell",
		run = function(cx: any)
			pick_route(cx)
		end,
	})

	tern.command({
		id = "language",
		title = i18n.t("cmd.language"),
		icon = "bell",
		run = function(cx: any)
			settings_language(cx)
		end,
	})

	tern.command({
		id = "mute",
		title = i18n.t("cmd.mute"),
		icon = "bell",
		run = function(cx: any)
			local muted = not state.get_muted(kv)
			state.set_muted(kv, muted)
			refresh_open_panels(cx)
			tern.chrome.refresh()
			toast(cx, "info", "Carillon", if muted then i18n.t("toast.muted") else i18n.t("toast.unmuted"))
		end,
	})

	tern.command({
		id = "reload",
		title = i18n.t("cmd.reload"),
		icon = "bell",
		run = function(cx: any)
			load_config()
			refresh_open_panels(cx)
			tern.chrome.refresh()
			if #problems == 0 then
				toast(cx, "info", "Carillon", i18n.t("toast.reloaded", { source = config_source }))
			else
				toast(cx, "error", "Carillon", table.concat(problems, "\n"))
			end
		end,
	})

	tern.command({
		id = "diagnose",
		title = i18n.t("cmd.diagnose"),
		icon = "bell",
		run = function(cx: any)
			diagnose(cx)
		end,
	})

	tern.command({
		id = "import",
		title = i18n.t("cmd.import"),
		icon = "bell",
		run = function(cx: any)
			local parent = string.match(data_dir, "^(.*)[/\\][^/\\]+$")
			local old_dir = if parent ~= nil then parent .. sep .. "chime" else nil
			local old_path = if old_dir ~= nil then old_dir .. sep .. "sounds.toml" else nil
			local text = if old_path ~= nil then read_file(old_path) else nil
			if text == nil then
				toast(cx, "error", "Carillon", i18n.t("toast.importMissing"))
				return
			end
			local old_cfg = config_mod.parse(
				text,
				old_dir :: string,
				home,
				config_mod.defaults(plugin_dir, sep),
				sep,
				plugin_dir
			)
			local count = 0
			for _, kind in { "alert", "yield", "done" } do
				local sound_path = old_cfg.sounds[kind]
				if sound_path ~= nil and sound_path ~= "" then
					settings.apply(kv, "sound:" .. kind, sound_path, os.time())
					count += 1
				end
			end
			settings.apply(kv, "done_min_seconds", old_cfg.done_min_seconds, os.time())
			settings.apply(kv, "only_unfocused", old_cfg.only_unfocused, os.time())
			toast(cx, "info", "Carillon", i18n.t("toast.imported", { count = count }))
			refresh_open_panels(cx)
			tern.chrome.refresh()
		end,
	})

	-- Events ---------------------------------------------------------------------------------

	tern.on("agent_state", function(ev: any, cx: any)
		agent_states[ev.pane] = ev.new
		local kind = triggers.agent_state(ev.old, ev.new)
		if kind ~= nil then
			chime(kind, cx.session:pane(ev.pane))
		end
	end)

	tern.on("agent_finished", function(ev: any, cx: any)
		local kind = triggers.agent_finished(ev.result)
		if kind ~= nil then
			chime(kind, cx.session:pane(ev.pane))
		end
	end)

	tern.on("focus", function(_ev: any, _cx: any)
		if effective_route() == "active" then
			idle_at_ms = 0
		end
	end)

	tern.on("command_started", function(ev: any)
		long_run_seen[ev.pane] = nil
		if effective_route() == "active" then
			idle_at_ms = 0
		end
	end)

	tern.on("command_finished", function(ev: any, cx: any)
		local kind = triggers.command(ev.status, ev.took_ms, effective_done_min())
		if kind == "failed" and sound_for("failed") == "" then
			if ev.took_ms >= effective_done_min() * 1000 and sound_for("done") ~= "" then
				kind = "done"
			else
				kind = nil
			end
		end
		if kind ~= nil then
			chime(kind, cx.session:pane(ev.pane))
		end
	end)

	tern.on("pane_created", function(ev: any)
		alerts[ev.pane] = nil
		agent_states[ev.pane] = nil
		exited_seen[ev.pane] = nil
		long_run_seen[ev.pane] = nil
	end)

	tern.on("pane_closed", function(ev: any)
		alerts[ev.pane] = nil
		agent_states[ev.pane] = nil
		exited_seen[ev.pane] = nil
		long_run_seen[ev.pane] = nil
	end)

	-- Status ----------------------------------------------------------------------------------

	local function current_status()
		local command = "plugin.carillon.settings"
		if effective_muted() then
			return { { text = i18n.t("status.muted"), icon = "bell", tone = "muted", command = command } }
		end
		if effective_route() == "silent" then
			return { { text = i18n.t("status.silent"), icon = "bell", tone = "muted", command = command } }
		end
		if effective_route() == "active" and (idle_seconds == nil or tern.now() - idle_at_ms > 30000) then
			return { { text = i18n.t("status.idleUnknown"), icon = "bell", tone = "muted", command = command } }
		end
		if policy.is_quiet(effective_quiet_hours(), minute_of_day()) then
			return { { text = i18n.t("status.quiet"), icon = "bell", tone = "muted", command = command } }
		end
		local snooze = state.get_snooze(kv)
		if snooze ~= nil and snooze > os.time() then
			local minutes = math.max(1, math.floor((snooze - os.time()) / 60))
			return {
				{ text = i18n.t("status.snoozed", { minutes = minutes }), icon = "bell", tone = "muted", command = command },
			}
		end
		if #problems > 0 then
			return { { text = i18n.t("status.error"), icon = "bell", tone = "error", command = command } }
		end
		return nil
	end

	tern.chrome.status(function(_pane: any)
		return current_status()
	end)

	-- First run -------------------------------------------------------------------------------

	tern.on("window_start", function(cx: any)
		refresh_owned_panels(cx)
		if state.get_onboarded(kv) then
			return
		end
		local function attempt(cx2: any, tries: number)
			if cx2 == nil or state.get_onboarded(kv) then
				return
			end
			local busy = false
			for _, pane in cx2.session:panes() do
				if pane.busy == true then
					busy = true
				end
			end
			if busy and tries < 3 then
				tern.timer(5000, function(next_cx: any)
					attempt(next_cx, tries + 1)
				end)
				return
			end
			pick(cx2, {
				placeholder = i18n.t("route.title"),
				icon = "bell",
				items = {
					{ label = i18n.t("route.primary.label"), detail = i18n.t("route.primary.detail"), route = "primary" },
					{ label = i18n.t("route.silent.label"), detail = i18n.t("route.silent.detail"), route = "silent" },
					{ label = i18n.t("route.all.label"), detail = i18n.t("route.all.detail"), route = "all" },
					{ label = i18n.t("route.active.label"), detail = i18n.t("onboarding.active.detail"), route = "active" },
					{ label = i18n.t("onboarding.later.label"), detail = i18n.t("onboarding.later.detail"), route = "all" },
				},
			}, function(item: any, fresh: any)
				if state.get_onboarded(kv) then
					return
				end
				local route = if item ~= nil and item.route ~= nil then item.route else "all"
				state.set_route(kv, route)
				state.set_onboarded(kv, true)
				if route == "active" then
					idle_at_ms = 0
					refresh_idle()
				end
				if route ~= "silent" then
					play_test("done")
				end
				toast(fresh, "info", "Carillon", i18n.t("toast.device", { route = route }))
				tern.chrome.refresh()
			end)
		end
		tern.timer(1500, function(cx2: any)
			attempt(cx2, 0)
		end)
	end)

	-- Startup ---------------------------------------------------------------------------------

	tern.timer(TICK_MS, tick)

	return {
		config = cfg,
		problems = problems,
		diag = diag,
		queue = queue,
		reload = load_config,
		diagnose = diagnose,
		version = VERSION,
	}
end

return M
