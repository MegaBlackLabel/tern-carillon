--!strict
-- Pure canvas view for Carillon's settings panel.
local i18n = require("./i18n")

local M = {}
local t = i18n.t

local function spans(ui: any, text: string, style: string?): { any }
	return { ui.span(text, style) }
end

local function button(ui: any, label: string, click: string, opts: any?): any
	local props = { size = "sm", actions = { click = click } }
	if opts ~= nil then
		for key, value in opts do
			props[key] = value
		end
	end
	return ui.button(label, props)
end

function M.view(ui: any, ctx: any): any
	local children = {}
	local route = ctx.route
	local route_row = ui.row({
		button(ui, t("panel.route.primary"), "route:primary", { on = route == "primary" }),
		button(ui, t("panel.route.silent"), "route:silent", { on = route == "silent" }),
		button(ui, t("panel.route.all"), "route:all", { on = route == "all" }),
		button(ui, t("panel.route.active"), "route:active", { on = route == "active" }),
	})

	table.insert(children, ui.section(spans(ui, t("panel.section.device"), "muted"), {
		route_row,
		ui.kv({
			{ spans(ui, t("panel.label.device")), spans(ui, ctx.device_name or "unknown") },
			{ spans(ui, t("panel.label.route")), spans(ui, route) },
			{ spans(ui, t("panel.label.mute")), spans(ui, if ctx.muted then t("panel.on") else t("panel.off")) },
			{ spans(ui, t("panel.label.quiet")), spans(ui, if ctx.quiet_hours == "" then t("panel.off") else ctx.quiet_hours) },
			{ spans(ui, t("panel.label.player")), spans(ui, ctx.player or "unknown") },
		}),
	}))

	local sound_rows = {}
	for _, kind in ctx.kinds do
		local sound_path = ctx.sounds[kind] or ""
		local volume = ctx.volumes[kind] or 0
		local path_node = if sound_path == ""
			then ui.text(spans(ui, t("panel.off"), "muted"))
			else ui.text({ ui.path(sound_path) })
		table.insert(sound_rows, ui.row({
			ui.text(spans(ui, kind, "mono")),
			path_node,
			button(ui, t("panel.test"), "test:" .. kind, { disabled = sound_path == "" }),
			button(ui, t("panel.sound"), "sound:" .. kind, { title = t("sound.custom.label") }),
			button(ui, "−", "volume:" .. kind .. ":-", { title = t("panel.volumeDown") }),
			ui.text(spans(ui, string.format("%.0f%%", volume * 100), "num")),
			button(ui, "＋", "volume:" .. kind .. ":+", { title = t("panel.volumeUp") }),
		}))
	end
	table.insert(children, ui.section(spans(ui, t("panel.section.sound"), "muted"), sound_rows))

	table.insert(children, ui.section(spans(ui, t("panel.section.stop"), "muted"), {
		ui.row({
			button(ui, if ctx.muted then t("panel.unmute") else t("panel.mute"), "mute", {
				variant = if ctx.muted then "primary" else "default",
			}),
			button(ui, t("panel.snooze15"), "snooze:15"),
			button(ui, t("panel.snooze60"), "snooze:60"),
			button(ui, t("panel.snoozeOff"), "snooze:0"),
			button(ui, t("panel.chooseSound"), "sound"),
			button(ui, t("panel.quietHours"), "quiet"),
			button(ui, t("panel.threshold"), "done"),
		}),
	}))

	local decision_nodes = {}
	local decisions = ctx.decisions or {}
	local from = math.max(1, #decisions - 4)
	for i = from, #decisions do
		local entry = decisions[i]
		table.insert(decision_nodes, ui.text(spans(ui, string.format(
			"%s  %s  %s",
			tostring(entry.kind),
			tostring(entry.decision),
			tostring(entry.reason)
		), "muted")))
	end
	if #decision_nodes == 0 then
		table.insert(decision_nodes, ui.text(spans(ui, t("panel.noDecisions"), "muted")))
	end
	table.insert(children, ui.section(spans(ui, t("panel.section.decisions"), "muted"), {
		ui.lines(decision_nodes),
	}))

	if ctx.problems ~= nil and #ctx.problems > 0 then
		local problem_nodes = {}
		for _, problem in ctx.problems do
			table.insert(problem_nodes, ui.text(spans(ui, problem, "error")))
		end
		table.insert(children, ui.section(spans(ui, t("panel.section.problems"), "error"), {
			ui.lines(problem_nodes),
		}))
	end

	table.insert(children, ui.row({
		button(ui, t("panel.update"), "refresh"),
		button(ui, t("panel.picker"), "picker"),
		button(ui, t("panel.language"), "language"),
		button(ui, t("panel.diagnose"), "diagnose"),
	}))

	return ui.col(children)
end

function M.has_action(node: any, click: string): boolean
	if type(node) ~= "table" then
		return false
	end
	local props = node.props
	if type(props) == "table" and type(props.actions) == "table" and props.actions.click == click then
		return true
	end
	for key, value in node do
		if key ~= "props" and type(value) == "table" then
			if M.has_action(value, click) then
				return true
			end
		end
	end
	return false
end

return M
