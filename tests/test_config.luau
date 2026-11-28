--!nonstrict
local H = require("./harness")
local config = require("../src/config")

local function defaults()
	return config.defaults("C:/plugin", "/")
end

H.test("config defaults include all eight sounds", function()
	local cfg = defaults()
	H.eq(cfg.sounds.alert, "C:/plugin/sounds/alert.wav")
	H.eq(cfg.sounds.waiting, "C:/plugin/sounds/waiting.wav")
	H.eq(cfg.sounds.yield, "C:/plugin/sounds/yield.wav")
	H.eq(cfg.sounds.done, "C:/plugin/sounds/done.wav")
	H.eq(cfg.sounds.failed, "C:/plugin/sounds/failed.wav")
	H.eq(cfg.sounds.exit, "C:/plugin/sounds/exit.wav")
	H.eq(cfg.sounds.long_run, "C:/plugin/sounds/long_run.wav")
	H.eq(cfg.sounds.disconnect, "C:/plugin/sounds/disconnect.wav")
	H.eq(cfg.route, "all")
	H.eq(cfg.language, "auto")
	H.eq(cfg.language, "auto")
	H.eq(cfg.queue, "priority")
	H.eq(cfg.done_min_seconds, 30)
end)

H.test("config parses values, paths and aliases", function()
	local cfg, problems = config.parse([[
# a comment
route = "silent"
language = "ja"
device_name = "MBL-K12"
enabled = false
master_volume = 0.5
alert = "~/sounds/a.wav"
waiting = "sounds/waiting.wav"
done = ""
alert_volume = 0.25
queue = "fifo"
queue_size = 3
min_seconds = 12
long_run_minutes = 5
quiet_hours = "22:00-08:00"
active_within_seconds = 60
max_sound_seconds = 9
only_unfocused = false
]], "C:/data", "C:/Users/me", defaults(), "/")
	H.eq(problems, {})
	H.eq(cfg.route, "silent")
	H.eq(cfg.language, "ja")
	H.eq(cfg.device_name, "MBL-K12")
	H.eq(cfg.enabled, false)
	H.eq(cfg.master_volume, 0.5)
	H.eq(cfg.sounds.alert, "C:/Users/me/sounds/a.wav")
	H.eq(cfg.sounds.waiting, "C:/data/sounds/waiting.wav")
	H.eq(cfg.sounds.done, "")
	H.eq(cfg.volumes.alert, 0.25)
	H.eq(cfg.queue, "fifo")
	H.eq(cfg.queue_size, 3)
	H.eq(cfg.done_min_seconds, 12)
	H.eq(cfg.long_run_minutes, 5)
	H.eq(cfg.quiet_hours, "22:00-08:00")
	H.eq(cfg.active_within_seconds, 60)
	H.eq(cfg.max_sound_seconds, 9)
	H.eq(cfg.only_unfocused, false)
end)

H.test("config reports invalid values without throwing", function()
	local cfg, problems = config.parse([[
route = "nope"
language = "nope"
queue = "nope"
alert = 42
alert_volume = 2
master_volume = -1
queue_size = 0
done_min_seconds = -5
quiet_hours = "25:00-08:00"
mystery = 1
]], "C:/data", "C:/Users/me", defaults(), "/")
	H.ok(#problems >= 9, "expected problems, got " .. tostring(#problems))
	H.eq(cfg.route, "all")
	H.eq(cfg.queue, "priority")
	H.eq(cfg.sounds.alert, "C:/plugin/sounds/alert.wav")
	H.eq(cfg.volumes.alert, 0.8)
	H.eq(cfg.master_volume, 1)
	H.eq(cfg.queue_size, 1)
	H.eq(cfg.done_min_seconds, 30)
	H.eq(cfg.quiet_hours, "")
	for _, problem in problems do
		H.ok(string.match(problem, "^line %d+:") ~= nil, "missing line number: " .. problem)
	end
end)

H.test("config supports single quotes and hashed strings", function()
	local cfg, problems = config.parse([[
alert = 'sounds/a#b.wav'   # trailing comment
yield = "sounds/y#c.wav"
]], "C:/data", "", defaults(), "/")
	H.eq(problems, {})
	H.eq(cfg.sounds.alert, "C:/data/sounds/a#b.wav")
	H.eq(cfg.sounds.yield, "C:/data/sounds/y#c.wav")
end)

H.test("config keeps absolute paths", function()
	local cfg = config.parse([[
alert = "D:\\sounds\\a.wav"
waiting = "/opt/sounds/w.wav"
]], "C:/data", "", defaults(), "/")
	H.eq(cfg.sounds.alert, "D:\\sounds\\a.wav")
	H.eq(cfg.sounds.waiting, "/opt/sounds/w.wav")
end)

H.test("config resolves @plugin paths", function()
	local cfg, problems = config.parse([[
alert = "@plugin/sounds/a.wav"
]], "C:/data", "", defaults(), "/", "C:/plugin")
	H.eq(problems, {})
	H.eq(cfg.sounds.alert, "C:/plugin/sounds/a.wav")
end)

H.test("config accepts the active route", function()
	local cfg, problems = config.parse('route = "active"', "C:/data", "", defaults(), "/")
	H.eq(problems, {})
	H.eq(cfg.route, "active")
end)

return true
