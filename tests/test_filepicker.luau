--!nonstrict
local H = require("./harness")
local filepicker = require("../src/filepicker")

H.test("filepicker builds a native picker per platform", function()
	local windows = filepicker.argv("windows", "C:/plugin", "/", "C:/data/pick.txt", "Choose")
	H.eq(windows[1], "wscript.exe")
	H.eq(windows[3], "C:/plugin/scripts/pick.vbs")
	local mac = filepicker.argv("macos", "C:/plugin", "/", "C:/data/pick.txt", "Choose")
	H.eq(mac[1], "osascript")
	local zenity = filepicker.linux_argv("zenity", "Choose")
	H.eq(zenity[1], "zenity")
	H.eq(filepicker.linux_argv("nope", "Choose"), nil)
	H.eq(filepicker.argv("ios", "C:/plugin", "/", "C:/data/pick.txt", "Choose"), nil)
end)

H.test("filepicker cleans picker output", function()
	H.eq(filepicker.clean("  C:/sounds/a.wav\r\n"), "C:/sounds/a.wav")
	H.eq(filepicker.clean("\239\187\191C:/sounds/a.wav"), "C:/sounds/a.wav")
	H.eq(filepicker.clean(""), "")
	H.eq(filepicker.parse("C:/sounds/a.wav\n", 0), "C:/sounds/a.wav")
	H.eq(filepicker.parse("", 0), nil)
	H.eq(filepicker.parse("C:/sounds/a.wav", 1), nil)
end)

return true
