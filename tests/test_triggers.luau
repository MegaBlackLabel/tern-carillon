--!nonstrict
local H = require("./harness")
local triggers = require("../src/triggers")

H.test("triggers priority orders kinds", function()
	local order = { "waiting", "failed", "alert", "yield", "done", "exit", "long_run", "disconnect" }
	for i = 2, #order do
		H.ok(triggers.priority(order[i - 1]) > triggers.priority(order[i]), order[i - 1] .. " should beat " .. order[i])
	end
	H.eq(triggers.best({ "done", "alert", "yield" }), "alert")
	H.eq(triggers.best({}), nil)
end)

H.test("triggers map agent transitions", function()
	H.eq(triggers.agent_state("working", "waiting_input"), "waiting")
	H.eq(triggers.agent_state("working", "idle"), "yield")
	H.eq(triggers.agent_state("idle", "working"), nil)
	H.eq(triggers.agent_finished("failed"), "failed")
	H.eq(triggers.agent_finished("exited"), "exit")
	H.eq(triggers.agent_finished("closed"), "exit")
	H.eq(triggers.agent_finished("done"), nil)
end)

H.test("triggers map commands by status and duration", function()
	H.eq(triggers.command(0, 30000, 30), "done")
	H.eq(triggers.command(0, 29999, 30), nil)
	H.eq(triggers.command(1, 10, 30), "failed")
	H.eq(triggers.command(-1, 10, 30), "failed")
end)

H.test("triggers classify alerts", function()
	H.eq(triggers.alert_kind({ exited = 0 }, nil), "exit")
	H.eq(triggers.alert_kind({}, { state = "waiting_input" }), "waiting")
	H.eq(triggers.alert_kind({}, { state = "idle" }), "alert")
	H.eq(triggers.alert_kind({}, nil), "alert")
end)

return true
