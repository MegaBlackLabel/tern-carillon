--!strict
local M = {}

local PRIORITY = {
	waiting = 90,
	failed = 80,
	alert = 70,
	yield = 60,
	done = 50,
	exit = 40,
	long_run = 30,
	disconnect = 20,
	test = 100,
}

function M.priority(kind: string): number
	return PRIORITY[kind] or 0
end

function M.agent_state(old: string?, new: string): string?
	if new == "waiting_input" then
		return "waiting"
	end
	if old == "working" and new == "idle" then
		return "yield"
	end
	return nil
end

function M.agent_finished(result: string): string?
	if result == "failed" then
		return "failed"
	end
	if result == "exited" or result == "closed" then
		return "exit"
	end
	return nil
end

function M.command(status: number, took_ms: number, done_min_seconds: number): string?
	if status ~= 0 then
		return "failed"
	end
	if took_ms >= done_min_seconds * 1000 then
		return "done"
	end
	return nil
end

function M.alert_kind(pane: any, agent: any): string
	if pane ~= nil and pane.exited ~= nil then
		return "exit"
	end
	if agent ~= nil and agent.state == "waiting_input" then
		return "waiting"
	end
	return "alert"
end

function M.best(kinds: { string }): string?
	local best: string? = nil
	local best_priority = -1
	for _, kind in kinds do
		local p = M.priority(kind)
		if p > best_priority then
			best = kind
			best_priority = p
		end
	end
	return best
end

return M
