--!nonstrict
local H = require("./harness")
local players = require("../src/players")

H.test("windows players go through wscript", function()
	H.eq(
		players.argv("windows", "wscript", "C:/sounds/a.wav", 0.5, "C:/plugin/scripts/play.vbs"),
		{ "wscript.exe", "//Nologo", "C:/plugin/scripts/play.vbs", "C:/sounds/a.wav" }
	)
	H.eq(players.capabilities("windows", "wscript").volume, false)
end)

H.test("macOS afplay takes a normalized volume", function()
	H.eq(players.argv("macos", "afplay", "a.wav", 0.5), { "afplay", "-v", "0.50", "a.wav" })
	H.eq(players.argv("macos", "afplay", "a.wav", 1), { "afplay", "a.wav" })
end)

H.test("linux players map volume per backend", function()
	H.eq(players.argv("linux", "pw-play", "a.wav", 0.5), { "pw-play", "--volume=0.50", "a.wav" })
	H.eq(players.argv("linux", "paplay", "a.wav", 0.5), { "paplay", "--volume=32768", "a.wav" })
	H.eq(
		players.argv("linux", "ffplay", "a.wav", 0.5),
		{ "ffplay", "-nodisp", "-autoexit", "-loglevel", "quiet", "-volume", "50", "a.wav" }
	)
	H.eq(players.argv("linux", "play", "a.wav", 0.5), { "play", "-q", "-v", "0.50", "a.wav" })
	H.eq(players.argv("linux", "aplay", "a.wav", 0.5), { "aplay", "-q", "a.wav" })
	H.eq(players.capabilities("linux", "aplay").volume, false)
end)

H.test("probe reads the first known player", function()
	H.eq(players.from_probe("pw-play\n"), "pw-play")
	H.eq(players.from_probe("paplay\n"), "paplay")
	H.eq(players.from_probe("nope\n"), nil)
	H.eq(players.from_probe(""), nil)
end)

H.test("ios has no player", function()
	H.eq(players.argv("ios", "none", "a.wav", 1), nil)
	H.eq(players.capabilities("ios", "none").volume, false)
end)

return true
