--!nonstrict
local H = require("./harness")
local queue = require("../src/queue")

local function entry(kind, priority, wait)
	return { kind = kind, path = kind .. ".wav", volume = 1, priority = priority, wait = wait == true }
end

H.test("priority queue plays one, keeps one, replaces only with better", function()
	local q = queue.new("priority", 1)
	H.eq(q:push(entry("done", 50)), "play")
	H.eq(q:push(entry("alert", 70)), "pending")
	H.eq(q:push(entry("yield", 60)), "dropped")
	H.eq(q:push(entry("failed", 80)), "replaced")
	H.eq(q:depth(), 2)
	local next_entry = q:finish()
	H.eq(next_entry.kind, "failed")
	H.eq(q:is_playing(), true)
	H.eq(q:depth(), 1)
	H.eq(q:finish(), nil)
	H.eq(q:is_playing(), false)
end)

H.test("drop mode drops normal chimes while playing but queues tests", function()
	local q = queue.new("drop", 1)
	H.eq(q:push(entry("done", 50)), "play")
	H.eq(q:push(entry("alert", 70)), "dropped")
	H.eq(q:push(entry("yield", 60, true)), "pending")
	H.eq(q:push(entry("done", 50, true)), "queued")
	local next_entry = q:finish()
	H.eq(next_entry.kind, "yield")
	H.eq(q:finish().kind, "done")
end)

H.test("fifo mode keeps up to queue_size entries", function()
	local q = queue.new("fifo", 2)
	H.eq(q:push(entry("done", 50)), "play")
	H.eq(q:push(entry("alert", 70)), "queued")
	H.eq(q:push(entry("yield", 60)), "queued")
	H.eq(q:push(entry("failed", 80)), "dropped")
	H.eq(q:finish().kind, "alert")
	H.eq(q:finish().kind, "yield")
	H.eq(q:finish(), nil)
end)

H.test("a queued test sound is not replaced by a normal chime", function()
	local q = queue.new("priority", 1)
	H.eq(q:push(entry("done", 50)), "play")
	H.eq(q:push(entry("done", 50, true)), "pending")
	H.eq(q:push(entry("failed", 80)), "dropped")
	H.eq(q:finish().wait, true)
end)

return true
