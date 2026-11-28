--!nonstrict
local H = require("./harness")
local settings = require("../src/settings")
local state = require("../src/state")

local function new_kv()
	local store = {}
	return {
		store = store,
		get = function(key)
			return store[key]
		end,
		set = function(key, value)
			store[key] = value
		end,
	}
end

local function apply(kv, key, value)
	return settings.apply(kv, key, value, 1000)
end

H.test("settings applies route, mute and onboarding-adjacent flags", function()
	local kv = new_kv()
	H.eq(apply(kv, "route", "silent"), true)
	H.eq(state.get_route(kv), "silent")
	H.eq(apply(kv, "route", "nope"), false)
	H.eq(state.get_route(kv), "silent")
	H.eq(apply(kv, "mute", true), true)
	H.eq(state.get_muted(kv), true)
	H.eq(apply(kv, "mute", false), true)
	H.eq(state.get_muted(kv), false)
	H.eq(apply(kv, "only_unfocused", false), true)
	H.eq(state.get_override(kv, "only_unfocused"), false)
end)

H.test("settings snooze writes an epoch and clears at zero", function()
	local kv = new_kv()
	H.eq(apply(kv, "snooze", 15), true)
	H.eq(state.get_snooze(kv), 1000 + 15 * 60)
	H.eq(apply(kv, "snooze", 0), true)
	H.eq(state.get_snooze(kv), nil)
	H.eq(apply(kv, "snooze", -1), false)
end)

H.test("settings per-trigger sounds and volumes", function()
	local kv = new_kv()
	H.eq(apply(kv, "sound:done", "C:/sounds/x.wav"), true)
	H.eq(state.get_override(kv, "sound:done"), "C:/sounds/x.wav")
	H.eq(apply(kv, "sound:done", ""), true)
	H.eq(state.get_override(kv, "sound:done"), "")
	H.eq(apply(kv, "volume:done", 0.3), true)
	H.eq(state.get_override(kv, "volume:done"), 0.3)
	H.eq(apply(kv, "volume:done", 1.5), false)
	H.eq(apply(kv, "sound:nope", "x"), false)
	H.eq(apply(kv, "volume:nope", 0.5), false)
end)

H.test("settings numeric and text preferences", function()
	local kv = new_kv()
	H.eq(apply(kv, "master_volume", 0.4), true)
	H.eq(state.get_override(kv, "master_volume"), 0.4)
	H.eq(apply(kv, "done_min_seconds", 12), true)
	H.eq(state.get_override(kv, "done_min_seconds"), 12)
	H.eq(apply(kv, "done_min_seconds", -1), false)
	H.eq(apply(kv, "quiet_hours", "22:00-08:00"), true)
	H.eq(state.get_override(kv, "quiet_hours"), "22:00-08:00")
	H.eq(apply(kv, "quiet_hours", "25:00-08:00"), false)
	H.eq(apply(kv, "quiet_hours", ""), true)
end)

H.test("settings reset clears one override", function()
	local kv = new_kv()
	apply(kv, "route", "silent")
	H.eq(apply(kv, "reset:route", nil), true)
	H.eq(state.get_route(kv), nil)
end)

H.test("settings accepts the active route", function()
	local kv = new_kv()
	H.eq(apply(kv, "route", "active"), true)
	H.eq(state.get_route(kv), "active")
end)

H.test("settings accepts the language override", function()
	local kv = new_kv()
	H.eq(apply(kv, "language", "en"), true)
	H.eq(state.get_override(kv, "language"), "en")
	H.eq(apply(kv, "language", "nope"), false)
end)

return true
