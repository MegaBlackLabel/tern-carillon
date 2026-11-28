--!nonstrict
local H = require("./harness")
local diagnostics = require("../src/diagnostics")

H.test("diagnostics keeps the newest entries under the limit", function()
	local d = diagnostics.new(2)
	d:add({ kind = "a" })
	d:add({ kind = "b" })
	d:add({ kind = "c" })
	local items = d:snapshot()
	H.eq(#items, 2)
	H.eq(items[1].kind, "b")
	H.eq(items[2].kind, "c")
	d:clear()
	H.eq(#d:snapshot(), 0)
end)

return true
