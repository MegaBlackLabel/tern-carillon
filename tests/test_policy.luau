--!nonstrict
local H = require("./harness")
local config = require("../src/config")
local policy = require("../src/policy")

local function cfg(over)
	local c = config.defaults("C:/plugin", "/")
	for k, v in over or {} do
		c[k] = v
	end
	return c
end

local function decide(over)
	local input = {
		config = over.config or cfg(),
		route = over.route,
		muted = over.muted,
		snooze_until = over.snooze_until,
		only_unfocused = over.only_unfocused,
		quiet_hours = over.quiet_hours,
		pane_focused = over.pane_focused,
		focused_anywhere = over.focused_anywhere,
		idle_seconds = over.idle_seconds,
		minute_of_day = over.minute_of_day or 720,
		now_s = over.now_s or 1000,
	}
	return policy.decide(input)
end

H.test("policy allows a plain chime", function()
	local allow, reason = decide({})
	H.eq(allow, true)
	H.eq(reason, "allowed")
end)

H.test("policy honors disabled, mute and route", function()
	H.eq(select(2, decide({ config = cfg({ enabled = false }) })), "disabled")
	H.eq(select(2, decide({ muted = true })), "muted")
	H.eq(select(2, decide({ route = "silent" })), "route-silent")
	H.eq(select(2, decide({ route = "primary" })), "allowed")
	H.eq(select(2, decide({ config = cfg({ route = "silent" }) })), "route-silent")
end)

H.test("policy active route fails open without idle and filters idle devices", function()
	H.eq(select(2, decide({ route = "active", idle_seconds = nil })), "active-unknown")
	H.eq(select(2, decide({ route = "active", idle_seconds = 5 })), "allowed")
	H.eq(select(2, decide({ route = "active", idle_seconds = 1800 })), "active-idle")
end)

H.test("policy quiet hours wrap midnight", function()
	local quiet = "22:00-08:00"
	H.eq(select(2, decide({ quiet_hours = quiet, minute_of_day = 23 * 60 })), "quiet")
	H.eq(select(2, decide({ quiet_hours = quiet, minute_of_day = 2 * 60 })), "quiet")
	H.eq(select(2, decide({ quiet_hours = quiet, minute_of_day = 12 * 60 })), "allowed")
	H.eq(select(2, decide({ quiet_hours = "09:00-17:00", minute_of_day = 10 * 60 })), "quiet")
	H.eq(select(2, decide({ quiet_hours = "09:00-17:00", minute_of_day = 18 * 60 })), "allowed")
end)

H.test("policy snooze uses epoch seconds", function()
	H.eq(select(2, decide({ snooze_until = 2000, now_s = 1000 })), "snoozed")
	H.eq(select(2, decide({ snooze_until = 500, now_s = 1000 })), "allowed")
end)

H.test("policy suppresses focused panes and focused-anywhere panes", function()
	H.eq(select(2, decide({ pane_focused = true })), "focused")
	H.eq(select(2, decide({ focused_anywhere = true })), "focused")
	H.eq(select(2, decide({ pane_focused = true, only_unfocused = false })), "allowed")
	H.eq(select(2, decide({ focused_anywhere = true, only_unfocused = false })), "allowed")
end)

return true
