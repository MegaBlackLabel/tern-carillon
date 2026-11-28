--!nonstrict
local H = require("./harness")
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

H.test("state routes, mute, snooze and onboarding", function()
	local kv = new_kv()
	H.eq(state.get_route(kv), nil)
	state.set_route(kv, "silent")
	H.eq(state.get_route(kv), "silent")
	H.eq(state.get_muted(kv), false)
	state.set_muted(kv, true)
	H.eq(state.get_muted(kv), true)
	H.eq(state.get_snooze(kv), nil)
	state.set_snooze(kv, 1234)
	H.eq(state.get_snooze(kv), 1234)
	state.set_snooze(kv, nil)
	H.eq(state.get_snooze(kv), nil)
	H.eq(state.get_onboarded(kv), false)
	state.set_onboarded(kv, true)
	H.eq(state.get_onboarded(kv), true)
end)

H.test("state claim uses monotonic milliseconds and ignores stale seconds", function()
	local kv = new_kv()
	H.eq(state.claim(kv, 1000, 2000), true)
	H.eq(state.claim(kv, 1500, 2000), false)
	H.eq(state.claim(kv, 3000, 2000), true)
	kv.store.last_chime = 1795856463
	H.eq(state.claim(kv, 1000000, 2000), true)
end)

H.test("state overrides are explicit values", function()
	local kv = new_kv()
	H.eq(state.get_override(kv, "sound:done"), nil)
	state.set_override(kv, "sound:done", "")
	H.eq(state.get_override(kv, "sound:done"), "")
	H.eq(state.has_override(kv, "sound:done"), true)
	state.clear_override(kv, "sound:done")
	H.eq(state.get_override(kv, "sound:done"), nil)
	H.eq(state.has_override(kv, "sound:done"), false)
end)

H.test("state focused map survives reads", function()
	local kv = new_kv()
	H.eq(state.get_focused(kv), {})
	state.set_focused(kv, { w1 = { pane = 3, at = 100 } })
	local map = state.get_focused(kv)
	H.eq(map.w1.pane, 3)
	H.eq(map.w1.at, 100)
end)

H.test("state device id is generated once", function()
	local kv = new_kv()
	local id = state.get_device_id(kv, function(text)
		return "abcdef1234567890"
	end, "seed")
	H.eq(id, "abcdef123456")
	H.eq(state.get_device_id(kv, function()
		return "ffffffffffffffff"
	end, "seed"), "abcdef123456")
end)

H.test("state survives a broken kv store", function()
	local kv = {
		get = function()
			error("broken")
		end,
		set = function()
			error("broken")
		end,
	}
	H.eq(state.get_route(kv), nil)
	H.eq(state.claim(kv, 1000, 2000), true)
end)

return true
