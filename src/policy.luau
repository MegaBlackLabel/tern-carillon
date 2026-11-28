--!strict
local M = {}

export type Input = {
	config: {
		enabled: boolean,
		route: string,
		only_unfocused: boolean,
		quiet_hours: string,
		active_within_seconds: number,
	},
	route: string?,
	muted: boolean?,
	snooze_until: number?,
	only_unfocused: boolean?,
	quiet_hours: string?,
	pane_focused: boolean?,
	focused_anywhere: boolean?,
	idle_seconds: number?,
	minute_of_day: number?,
	now_s: number?,
}

local function parse_range(range: string): (number?, number?)
	if range == "" then
		return nil, nil
	end
	local h1, m1, h2, m2 = string.match(range, "^(%d%d?):(%d%d)%-(%d%d?):(%d%d)$")
	if h1 == nil then
		return nil, nil
	end
	return tonumber(h1) :: number * 60 + (tonumber(m1) :: number), tonumber(h2) :: number * 60 + (tonumber(m2) :: number)
end

function M.is_quiet(range: string, minute: number): boolean
	local from, to = parse_range(range)
	if from == nil or to == nil then
		return false
	end
	if from == to then
		return false
	end
	if from < to then
		return minute >= from and minute < to
	end
	return minute >= from or minute < to
end

function M.decide(input: Input): (boolean, string)
	if input.config.enabled == false then
		return false, "disabled"
	end
	if input.muted == true then
		return false, "muted"
	end

	local route = input.route or input.config.route
	if route == "silent" then
		return false, "route-silent"
	end
	if route == "active" then
		if input.idle_seconds == nil then
			return false, "active-unknown"
		end
		if input.idle_seconds > input.config.active_within_seconds then
			return false, "active-idle"
		end
	end

	local quiet = if input.quiet_hours ~= nil then input.quiet_hours else input.config.quiet_hours
	if M.is_quiet(quiet, input.minute_of_day or 0) then
		return false, "quiet"
	end
	if input.snooze_until ~= nil and input.snooze_until > (input.now_s or 0) then
		return false, "snoozed"
	end

	local only = if input.only_unfocused ~= nil then input.only_unfocused else input.config.only_unfocused
	if only and (input.pane_focused == true or input.focused_anywhere == true) then
		return false, "focused"
	end

	return true, "allowed"
end

return M
