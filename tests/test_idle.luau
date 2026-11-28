--!nonstrict
local H = require("./harness")
local idle = require("../src/idle")

H.test("idle parses milliseconds and seconds per platform", function()
	H.eq(idle.parse("windows", "12345\n", 0), 12.345)
	H.eq(idle.parse("linux", "5000\n", 0), 5)
	H.eq(idle.parse("macos", "42\n", 0), 42)
	H.eq(idle.parse("windows", "", 1), nil)
	H.eq(idle.parse("linux", "nonsense", 0), nil)
	H.eq(idle.parse("ios", "1", 0), nil)
end)

H.test("idle has a probe for the desktop platforms", function()
	H.eq(idle.argv("windows", "C:/plugin", "/", "C:/data/idle.txt")[1], "wscript.exe")
	H.eq(idle.argv("windows", "C:/plugin", "/", "C:/data/idle.txt")[3], "C:/plugin/scripts/idle.vbs")
	H.eq(idle.argv("macos")[1], "sh")
	H.eq(idle.argv("linux")[1], "xprintidle")
	H.eq(idle.argv("ios"), nil)
	H.eq(idle.supported("ios"), false)
end)

return true
