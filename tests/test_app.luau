--!nonstrict
local H = require("./harness")
local fake = require("./fake_tern")
local app = require("../src/app")
local i18n = require("../src/i18n")

local EXAMPLE = [[
route = "all"
alert = "@plugin/sounds/alert.wav"
waiting = "@plugin/sounds/waiting.wav"
yield = "@plugin/sounds/yield.wav"
done = "@plugin/sounds/done.wav"
failed = ""
done_min_seconds = 30
only_unfocused = true
]]

local function base_files(extra)
	local files = {
		["C:/plugin/config.example.toml"] = EXAMPLE,
		["C:/plugin/sounds/alert.wav"] = "wav",
		["C:/plugin/sounds/waiting.wav"] = "wav",
		["C:/plugin/sounds/yield.wav"] = "wav",
		["C:/plugin/sounds/done.wav"] = "wav",
		["C:/plugin/sounds/failed.wav"] = "wav",
		["C:/plugin/sounds/exit.wav"] = "wav",
		["C:/plugin/sounds/long_run.wav"] = "wav",
		["C:/plugin/sounds/disconnect.wav"] = "wav",
	}
	for key, value in extra or {} do
		files[key] = value
	end
	return files
end

local function setup(over)
	over = over or {}
	local t = fake.new({
		os = over.os or "linux",
		files = base_files(over.files),
		kv = over.kv,
		panes = over.panes or {},
		agents = over.agents or {},
		hosts = over.hosts or {},
		auto = over.auto,
		now = over.now,
		window_key = over.window_key,
		process_handler = over.process_handler,
		canvas_unavailable = over.canvas_unavailable,
		canvas_list = over.canvas_list,
	})
	local rt = app.wire(t)
	return t, rt
end

local function find_run(t, needle)
	for _, run in t.process.runs do
		for _, arg in run.argv do
			if type(arg) == "string" and string.find(arg, needle, 1, true) ~= nil then
				return run
			end
		end
	end
	return nil
end

local function count_runs(t, needle)
	local n = 0
	for _, run in t.process.runs do
		for _, arg in run.argv do
			if type(arg) == "string" and string.find(arg, needle, 1, true) ~= nil then
				n += 1
				break
			end
		end
	end
	return n
end

H.test("app wires commands, status and seeds the data config", function()
	local t, rt = setup()
	H.ok(t.files["C:/data/config.toml"] ~= nil, "data config seeded")
	H.ok(t.commands.settings ~= nil)
	H.ok(t.commands.test ~= nil)
	H.ok(t.commands["this-device"] ~= nil)
	H.ok(t.commands.mute ~= nil)
	H.ok(t.commands.reload ~= nil)
	H.ok(t.commands.diagnose ~= nil)
	H.ok(t.status_fn ~= nil)
	H.eq(rt.problems, {})
end)

H.test("app chimes for an unseen alert", function()
	local t = setup({ panes = { { pane = 1, alert = false, focused = false } } })
	t.run_timer() -- seed
	t._panes[1].alert = true
	t.run_timer()
	H.ok(find_run(t, "alert.wav") ~= nil, "expected an alert chime")
end)

H.test("app stays silent when muted or on a silent device", function()
	local t = setup({ panes = { { pane = 1, alert = false, focused = false } } })
	t.run_timer()
	t.commands.mute.run(t.cx)
	t._panes[1].alert = true
	t.run_timer()
	H.eq(find_run(t, "alert.wav"), nil)

	local silent = setup({
		kv = { device_route = "silent" },
		panes = { { pane = 1, alert = false, focused = false } },
	})
	silent.run_timer()
	silent._panes[1].alert = true
	silent.run_timer()
	H.eq(find_run(silent, "alert.wav"), nil)
end)

H.test("app claims a moment across two windows", function()
	local kv = {}
	local panes1 = { { pane = 1, alert = false, focused = false } }
	local panes2 = { { pane = 1, alert = false, focused = false } }
	local first = setup({ kv = kv, panes = panes1 })
	local second = setup({ kv = kv, panes = panes2 })
	first.run_timer()
	second.run_timer()
	first._panes[1].alert = true
	second._panes[1].alert = true
	first.run_timer()
	second.run_timer()
	H.eq(count_runs(first, "alert.wav") + count_runs(second, "alert.wav"), 1)
end)

H.test("app queues a second chime while one is playing", function()
	local t = setup({
		auto = false,
		panes = {
			{ pane = 1, alert = false, focused = false },
			{ pane = 2, alert = false, focused = false },
		},
	})
	t.run_timer() -- seed
	t._panes[1].alert = true
	t.run_timer() -- starts the probe
	H.eq(#t.process.runs, 1)
	t.advance(2500)
	t._panes[2].alert = true
	t.run_timer() -- queue, no second player yet
	H.eq(#t.process.runs, 1)
	t.process.release(1, { status = 0, stdout = "pw-play\n", stderr = "", timed_out = false })
	H.eq(#t.process.runs, 2)
	t.process.release(2, { status = 0, stdout = "", stderr = "", timed_out = false })
	H.eq(#t.process.runs, 3)
end)

H.test("app test sound bypasses mute and device route", function()
	local t = setup({ panes = { { pane = 1, alert = false, focused = false } } })
	t.run_timer()
	t.commands.mute.run(t.cx)
	t.kv.store.device_route = "silent"
	t.commands.test.run(t.cx)
	t.resolve_pick({ kind = "done" })
	H.ok(find_run(t, "done.wav") ~= nil, "test sound should play")
end)

H.test("app survives a broken config and reports it", function()
	local t, rt = setup({
		files = {
			["C:/data/config.toml"] = "min_seconds = -1\nroute = \"nope\"\n",
		},
	})
	H.ok(#rt.problems >= 2, "expected problems")
	H.ok(t.commands.settings ~= nil)
end)

H.test("app onboarding stores the chosen device role", function()
	local t = setup({ panes = { { pane = 1, focused = true, busy = false } } })
	t.emit("window_start")
	t.run_timer() -- tick
	t.run_timer() -- onboarding
	H.ok(#t.picks > 0, "expected an onboarding pick")
	t.resolve_pick({ route = "silent" })
	H.eq(t.kv.store.device_route, "silent")
	H.eq(t.kv.store.onboarded, true)
	H.eq(t.toasts[#t.toasts].source, "fresh")
end)

H.test("app maps command and agent outcomes to sounds", function()
	local t = setup({ panes = { { pane = 1, alert = false, focused = false } } })
	t.emit("command_finished", { pane = 1, line = "build", status = 0, took_ms = 31000 })
	H.ok(find_run(t, "done.wav") ~= nil)

	local failed = setup({
		files = { ["C:/data/config.toml"] = EXAMPLE .. "failed = \"@plugin/sounds/failed.wav\"\n" },
		panes = { { pane = 1, alert = false, focused = false } },
	})
	failed.emit("command_finished", { pane = 1, line = "build", status = 1, took_ms = 1000 })
	H.ok(find_run(failed, "failed.wav") ~= nil)

	local agent = setup({ panes = { { pane = 1, alert = false, focused = false } } })
	agent.emit("agent_state", { pane = 1, old = "working", new = "waiting_input" })
	H.ok(find_run(agent, "waiting.wav") ~= nil)
	agent.advance(2500)
	agent.emit("agent_state", { pane = 1, old = "working", new = "idle" })
	H.ok(find_run(agent, "yield.wav") ~= nil)
end)

H.test("app diagnose writes text and json", function()
	local t = setup()
	t.commands.diagnose.run(t.cx)
	H.ok(t.files["C:/data/diagnose.txt"] ~= nil)
	H.ok(t.files["C:/data/diagnose.json"] ~= nil)
	H.ok(string.find(t.files["C:/data/diagnose.txt"], "route", 1, true) ~= nil)
	H.ok(#t.toasts > 0)
end)

H.test("app status reflects mute", function()
	local t = setup()
	t.commands.mute.run(t.cx)
	local segments = t.status_fn({ pane = 1, program = "pwsh", busy = false })
	H.ok(segments ~= nil)
	H.ok(string.find(segments[1].text, "muted", 1, true) ~= nil)
end)

H.test("app changes the device role from the command", function()
	local t = setup()
	t.commands["this-device"].run(t.cx)
	t.resolve_pick({ route = "primary" })
	H.eq(t.kv.store.device_route, "primary")
	H.eq(t.toasts[#t.toasts].source, "fresh")
end)

H.test("app imports tern-chime sounds", function()
	local t = setup({
		files = {
			["C:/chime/sounds.toml"] = 'alert = "sounds/a.wav"\nyield = "sounds/y.wav"\ndone = "sounds/d.wav"\nmin_seconds = 12\nonly_unfocused = false\n',
		},
	})
	t.commands.import.run(t.cx)
	H.eq(t.kv.store["override:sound:alert"], "C:/chime/sounds/a.wav")
	H.eq(t.kv.store["override:done_min_seconds"], 12)
	H.eq(t.kv.store["override:only_unfocused"], false)
end)

H.test("app settings callbacks use the fresh window context", function()
	local t = setup()
	t.commands.settings.run(t.cx)
	t.resolve_pick({ act = "snooze" })
	t.resolve_pick({ minutes = 15, label = "15分" })
	H.eq(t.toasts[#t.toasts].source, "fresh")
	H.ok(t.kv.store.snooze_until ~= nil)

	t.commands.settings.run(t.cx)
	t.resolve_pick({ act = "quiet" })
	t.resolve_prompt("22:00-08:00")
	H.eq(t.toasts[#t.toasts].source, "fresh")
	H.eq(t.kv.store["override:quiet_hours"], "22:00-08:00")
end)

H.test("app opens the settings panel and applies its actions", function()
	local t = setup()
	t.commands.panel.run(t.cx)
	H.eq(#t.canvas_panes, 1)
	H.ok(t.canvas_panes[1].view ~= nil)

	t.emit("canvas_action", { owner = "carillon", pane = 900, act = "route:silent" })
	H.eq(t.kv.store.device_route, "silent")
	H.ok(#t.canvas_sets >= 1)

	t.emit("canvas_action", { owner = "carillon", pane = 900, act = "volume:done:+" })
	H.eq(t.kv.store["override:volume:done"], 0.6)

	t.emit("canvas_action", { owner = "carillon", pane = 900, act = "test:done" })
	H.ok(find_run(t, "done.wav") ~= nil)
end)

H.test("app falls back to the picker when canvas is unavailable", function()
	local t = setup({ canvas_unavailable = true })
	t.commands.panel.run(t.cx)
	H.ok(#t.picks > 0)
	H.ok(#t.toasts > 0)
end)

H.test("app active route uses OS idle time", function()
	local function handler(record, t2)
		if record.argv[1] == "xprintidle" then
			record.cb({ status = 0, stdout = "5000\n", stderr = "", timed_out = false })
			return true
		end
		return false
	end
	local busy = setup({
		kv = { device_route = "active" },
		process_handler = handler,
		panes = { { pane = 1, alert = false, focused = false } },
	})
	busy.run_timer()
	busy._panes[1].alert = true
	busy.run_timer()
	H.ok(find_run(busy, "alert.wav") ~= nil)

	local slow_handler = function(record, t2)
		if record.argv[1] == "xprintidle" then
			record.cb({ status = 0, stdout = "1800000\n", stderr = "", timed_out = false })
			return true
		end
		return false
	end
	local idle = setup({
		kv = { device_route = "active" },
		process_handler = slow_handler,
		panes = { { pane = 1, alert = false, focused = false } },
	})
	idle.run_timer()
	idle._panes[1].alert = true
	idle.run_timer()
	H.eq(find_run(idle, "alert.wav"), nil)
end)

H.test("app refreshes an owned settings panel after a reload", function()
	local t = setup({
		canvas_list = { { pane = 900, owner = "carillon", title = "Carillon" } },
	})
	t.emit("window_start")
	H.ok(#t.canvas_sets > 0)
end)

H.test("app panel test action handles long_run", function()
	local t = setup()
	t.commands.panel.run(t.cx)
	t.emit("canvas_action", { owner = "carillon", pane = 900, act = "test:long_run" })
	H.ok(find_run(t, "long_run.wav") ~= nil)
end)

H.test("app language command stores and applies a language", function()
	local t = setup()
	t.commands.language.run(t.cx)
	t.resolve_pick({ language = "ja" })
	H.eq(t.kv.store["override:language"], "ja")
	H.eq(i18n.lang(), "ja")
	i18n.set("en")
end)

H.test("app tick refreshes owned panels without a hook failure", function()
	local t = setup({
		canvas_list = { { pane = 900, owner = "carillon", title = "Carillon" } },
	})
	t.run_timers(20)
	for _, message in t.logs.warn do
		H.ok(string.find(message, "tick failed", 1, true) == nil, "tick failed: " .. message)
	end
	H.ok(#t.canvas_sets > 0)
end)

H.test("app panel sound action supports default, unset and reset", function()
	local t = setup()
	t.commands.panel.run(t.cx)
	t.emit("canvas_action", { owner = "carillon", pane = 900, act = "sound:done" })
	t.resolve_pick({ act = "default", kind = "done" })
	H.eq(t.kv.store["override:sound:done"], "C:/plugin/sounds/done.wav")

	t.emit("canvas_action", { owner = "carillon", pane = 900, act = "sound:done" })
	t.resolve_pick({ act = "off", kind = "done" })
	H.eq(t.kv.store["override:sound:done"], "")

	t.emit("canvas_action", { owner = "carillon", pane = 900, act = "sound:done" })
	t.resolve_pick({ act = "reset", kind = "done" })
	H.eq(t.kv.store["override:sound:done"], nil)
end)

H.test("app OS file picker sets a custom sound", function()
	local function handler(record, fake)
		if record.argv[1] == "wscript.exe" then
			fake.files["C:/data\\pick.txt"] = "C:/sounds/custom.wav"
			record.cb({ status = 0, stdout = "", stderr = "", timed_out = false })
			return true
		end
		return false
	end

	local t = setup({ os = "windows", process_handler = handler })
	t.commands.panel.run(t.cx)
	t.emit("canvas_action", { owner = "carillon", pane = 900, act = "sound:done" })
	t.resolve_pick({ act = "custom", kind = "done" })
	t.resolve_pick({ act = "os", kind = "done" })
	H.eq(t.kv.store["override:sound:done"], "C:/sounds/custom.wav")
end)

H.test("app does not replay long_run after a reload", function()
	local t = setup({
		panes = { { pane = 1, focused = false, running = { ms = 31 * 60000 } } },
	})
	t.run_timer()
	H.eq(find_run(t, "long_run.wav"), nil)
	t._panes[1].running = nil
	t.run_timer()
	t._panes[1].running = { ms = 31 * 60000 }
	t.run_timer()
	H.ok(find_run(t, "long_run.wav") ~= nil)
end)

return true
