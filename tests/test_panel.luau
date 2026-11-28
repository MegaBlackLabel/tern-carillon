--!nonstrict
local H = require("./harness")
local panel = require("../src/panel")

local function ui()
	local function span(text, style)
		return { text = text, style = style }
	end
	return {
		span = span,
		text = function(spans)
			return { kind = "text", spans = spans }
		end,
		row = function(children)
			return { kind = "row", children = children }
		end,
		col = function(children)
			return { kind = "col", children = children }
		end,
		lines = function(children)
			return { kind = "lines", children = children }
		end,
		section = function(head, children)
			return { kind = "section", head = head, children = children }
		end,
		kv = function(items)
			return { kind = "kv", items = items }
		end,
		button = function(text, props)
			return { kind = "button", text = text, props = props }
		end,
		path = function(path)
			return { text = path, style = "path" }
		end,
	}
end

local function context()
	return {
		route = "silent",
		muted = false,
		quiet_hours = "22:00-08:00",
		device_name = "MBL-K12",
		player = "pw-play",
		kinds = { "alert", "done" },
		sounds = { alert = "C:/sounds/alert.wav", done = "" },
		volumes = { alert = 0.8, done = 0.5 },
		decisions = {
			{ kind = "done", decision = "skipped", reason = "route-silent" },
		},
		problems = {},
	}
end

H.test("panel exposes every action the app handles", function()
	local view = panel.view(ui(), context())
	for _, action in {
		"route:primary",
		"route:silent",
		"route:all",
		"route:active",
		"test:alert",
		"sound:alert",
		"volume:alert:-",
		"volume:alert:+",
		"mute",
		"snooze:15",
		"snooze:60",
		"snooze:0",
		"sound",
		"quiet",
		"done",
		"refresh",
		"picker",
		"language",
		"diagnose",
	} do
		H.ok(panel.has_action(view, action), "missing action " .. action)
	end
end)

return true
