--!nonstrict
local H = require("./harness")
local i18n = require("../src/i18n")

H.test("i18n detects Japanese and English locales", function()
	H.eq(i18n.detect({ LANG = "ja_JP.UTF-8" }), "ja")
	H.eq(i18n.detect({ LC_ALL = "ja_JP.UTF-8" }), "ja")
	H.eq(i18n.detect({ LANG = "en_US.UTF-8" }), "en")
	H.eq(i18n.detect({ LANG = "C.UTF-8" }), nil)
	H.eq(i18n.detect({}), nil)
end)

H.test("i18n resolve prefers explicit settings and falls back to English", function()
	H.eq(i18n.resolve("auto", { LANG = "ja_JP.UTF-8" }), "ja")
	H.eq(i18n.resolve("auto", { LANG = "C.UTF-8" }), "en")
	H.eq(i18n.resolve("ja", {}), "ja")
	H.eq(i18n.resolve("en", { LANG = "ja_JP.UTF-8" }), "en")
end)

H.test("i18n translates and interpolates", function()
	i18n.set("ja")
	H.eq(i18n.t("cmd.settings"), "Carillon: 設定")
	H.eq(i18n.t("toast.device", { route = "primary" }), "この端末: primary")
	i18n.set("en")
	H.eq(i18n.t("cmd.settings"), "Carillon: Settings")
	H.eq(i18n.t("toast.device", { route = "primary" }), "This device: primary")
end)

i18n.set("en")
return true
