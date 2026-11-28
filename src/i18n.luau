--!strict
-- Small, dependency-free UI strings. Tern 0.9.37 has no plugin i18n API, so
-- the plugin resolves its own language from config or the environment.
local M = {}

local current = "en"

local DICT = {
	en = {
		["cmd.settings"] = "Carillon: Settings",
		["cmd.panel"] = "Carillon: Settings panel",
		["cmd.test"] = "Carillon: Test sound",
		["cmd.device"] = "Carillon: This device",
		["cmd.mute"] = "Carillon: Mute / unmute",
		["cmd.reload"] = "Carillon: Reload config",
		["cmd.diagnose"] = "Carillon: Diagnose",
		["cmd.import"] = "Carillon: Import from tern-chime",
		["cmd.language"] = "Carillon: Language",

		["route.title"] = "Sound role for this device",
		["route.primary.label"] = "Play on this device (main)",
		["route.primary.detail"] = "The device that makes sound. One is enough.",
		["route.silent.label"] = "Do not play on this device (sub)",
		["route.silent.detail"] = "Another device plays the sounds.",
		["route.all.label"] = "Play on every device",
		["route.all.detail"] = "For a single-device setup; multiple devices will overlap.",
		["route.active.label"] = "Auto (this device is active)",
		["route.active.detail"] = "Only after OS input within {seconds}s.",
		["route.reset.label"] = "Use the config file value",
		["route.reset.detail"] = "route = {route}",

		["onboarding.later.label"] = "Later",
		["onboarding.later.detail"] = "Change it later from Settings.",
		["onboarding.active.detail"] = "Judged by OS input.",
		["toast.device"] = "This device: {route}",

		["settings.device.label"] = "This device: {route}",
		["settings.device.detail"] = "Main / Sub / All / Auto",
		["settings.sound.label"] = "Sounds…",
		["settings.sound.detail"] = "Per-trigger sounds and preview",
		["settings.volume.label"] = "Volume…",
		["settings.volume.detail"] = "Per-trigger volume",
		["settings.snooze.label"] = "Snooze…",
		["settings.snooze.detail"] = "15 min / 1 hour / off",
		["settings.quiet.label"] = "Quiet hours…",
		["settings.threshold.label"] = "Command threshold…",
		["settings.open.label"] = "Open config file",
		["settings.diagnose.label"] = "Diagnose",
		["settings.diagnose.detail"] = "Recent decisions and settings",
		["settings.language.label"] = "Language…",
		["settings.language.detail"] = "Auto / 日本語 / English",

		["sound.title"] = "Choose a sound",
		["sound.bundled"] = "Bundled",
		["sound.path"] = "Enter a path…",
		["sound.off"] = "Off",
		["sound.titleFor"] = "{kind} sound",
		["sound.pathPlaceholder"] = "Absolute WAV path",
		["sound.default.label"] = "Default sound",
		["sound.default.detail"] = "Bundled {kind}.wav",
		["sound.custom.label"] = "Change…",
		["sound.custom.detail"] = "Choose a custom sound",
		["sound.off.label"] = "Unset (off)",
		["sound.reset.label"] = "Use config value",
		["sound.files.title"] = "Choose a sound file",
		["sound.customFolder"] = "Custom folder",
		["sound.osPicker"] = "OS file picker…",
		["sound.osPickerDetail"] = "Open a native file dialog",
		["sound.pickFile"] = "Choose a sound file",
		["toast.soundOff"] = "{kind} is off",
		["toast.soundSet"] = "{kind} set",
		["toast.soundValue"] = "{kind} = {path}",
		["toast.soundDefault"] = "{kind} をデフォルトにした",
		["toast.soundReset"] = "{kind} を設定ファイルの値に戻した",
		["toast.soundNoDefault"] = "デフォルト音がない: {path}",
		["toast.soundDefault"] = "{kind} set to the default",
		["toast.soundReset"] = "{kind} reset to the config value",
		["toast.soundNoDefault"] = "Default sound missing: {path}",

		["volume.title"] = "Choose a trigger volume",
		["volume.prompt"] = "{kind} volume (0.0 - 1.0)",
		["toast.volumeNumber"] = "Enter a number from 0.0 to 1.0",
		["toast.volumeSet"] = "{kind} volume",

		["snooze.title"] = "Snooze",
		["snooze.15"] = "15 minutes",
		["snooze.60"] = "1 hour",
		["snooze.off"] = "Off",
		["toast.snoozeOff"] = "Snooze off",
		["toast.snoozeOn"] = "{label} snooze",

		["quiet.placeholder"] = "Quiet hours (e.g. 22:00-08:00; empty clears)",
		["toast.quietSet"] = "Quiet hours updated",

		["done.placeholder"] = "Command threshold (seconds)",
		["toast.badNumber"] = "Enter a number",
		["toast.thresholdSet"] = "Threshold updated",

		["test.title"] = "Sound to test",
		["toast.playing"] = "Playing {kind}",
		["toast.noSound"] = "No sound configured",
		["toast.volumeZero"] = "Volume is zero",
		["toast.missing"] = "Missing: {path}",

		["language.title"] = "Language",
		["language.auto"] = "Auto ({language})",
		["language.autoDetail"] = "Follow the OS locale; fallback is English.",
		["language.ja"] = "日本語",
		["language.en"] = "English",
		["toast.language"] = "Language: {language} (reload to update command names)",

		["status.muted"] = "carillon muted",
		["status.silent"] = "carillon silent",
		["status.quiet"] = "carillon quiet",
		["status.idleUnknown"] = "carillon idle unknown",
		["status.snoozed"] = "carillon snoozed {minutes}m",
		["status.error"] = "carillon error",

		["panel.section.device"] = "This device",
		["panel.section.sound"] = "Sounds",
		["panel.section.stop"] = "Silence",
		["panel.section.decisions"] = "Recent decisions",
		["panel.section.problems"] = "Config problems",
		["panel.route.primary"] = "Main",
		["panel.route.silent"] = "Sub",
		["panel.route.all"] = "All",
		["panel.route.active"] = "Auto",
		["panel.label.device"] = "device",
		["panel.label.route"] = "route",
		["panel.label.mute"] = "mute",
		["panel.label.quiet"] = "quiet",
		["panel.label.player"] = "player",
		["panel.on"] = "on",
		["panel.off"] = "off",
		["panel.test"] = "Test",
		["panel.volumeDown"] = "volume down",
		["panel.volumeUp"] = "volume up",
		["panel.mute"] = "Mute",
		["panel.unmute"] = "Unmute",
		["panel.snooze15"] = "15 min",
		["panel.snooze60"] = "1 hour",
		["panel.snoozeOff"] = "Off",
		["panel.chooseSound"] = "Choose sound…",
		["panel.sound"] = "Change",
		["panel.quietHours"] = "Quiet hours…",
		["panel.threshold"] = "Threshold…",
		["panel.update"] = "Update",
		["panel.picker"] = "Use picker",
		["panel.diagnose"] = "Diagnose",
		["panel.language"] = "Language…",
		["panel.noDecisions"] = "No decisions yet",
		["panel.about"] = "Carillon settings: device role, sounds, volumes, snooze, quiet hours and recent decisions.",

		["toast.muted"] = "Muted",
		["toast.unmuted"] = "Unmuted",
		["toast.reloaded"] = "Reloaded {source}",
		["toast.wrote"] = "Wrote {path}",
		["toast.canvasUnavailable"] = "Canvas unavailable; using the picker",
		["toast.importMissing"] = "tern-chime config not found",
		["toast.imported"] = "Imported {count} sounds",
	},
	ja = {
		["cmd.settings"] = "Carillon: 設定",
		["cmd.panel"] = "Carillon: 設定パネル",
		["cmd.test"] = "Carillon: 音を試す",
		["cmd.device"] = "Carillon: この端末",
		["cmd.mute"] = "Carillon: ミュート切替",
		["cmd.reload"] = "Carillon: 設定を再読込",
		["cmd.diagnose"] = "Carillon: 診断",
		["cmd.import"] = "Carillon: tern-chime から移行",
		["cmd.language"] = "Carillon: 言語",

		["route.title"] = "この端末の音の役割",
		["route.primary.label"] = "この端末で鳴らす（メイン）",
		["route.primary.detail"] = "音を出す端末。1台だけ推奨",
		["route.silent.label"] = "この端末は鳴らさない（サブ）",
		["route.silent.detail"] = "他の端末が音を担当",
		["route.all.label"] = "全端末で鳴らす",
		["route.all.detail"] = "1台運用向け。複数端末では重なる",
		["route.active.label"] = "自動（この端末がアクティブなとき）",
		["route.active.detail"] = "OS入力が {seconds}秒以内だけ",
		["route.reset.label"] = "設定ファイルの値に戻す",
		["route.reset.detail"] = "route = {route}",

		["onboarding.later.label"] = "あとで",
		["onboarding.later.detail"] = "後から Settings で変更",
		["onboarding.active.detail"] = "OS入力で判定",
		["toast.device"] = "この端末: {route}",

		["settings.device.label"] = "この端末: {route}",
		["settings.device.detail"] = "メイン / サブ / 全端末 / 自動",
		["settings.sound.label"] = "音…",
		["settings.sound.detail"] = "トリガーごとの音と試聴",
		["settings.volume.label"] = "音量…",
		["settings.volume.detail"] = "トリガーごとの音量",
		["settings.snooze.label"] = "スヌーズ…",
		["settings.snooze.detail"] = "15分 / 1時間 / 解除",
		["settings.quiet.label"] = "静音時間帯…",
		["settings.threshold.label"] = "コマンド完了の閾値…",
		["settings.open.label"] = "設定ファイルを開く",
		["settings.diagnose.label"] = "診断",
		["settings.diagnose.detail"] = "直近の判定と設定",
		["settings.language.label"] = "言語…",
		["settings.language.detail"] = "自動 / 日本語 / English",

		["sound.title"] = "音を選ぶ",
		["sound.bundled"] = "同梱",
		["sound.path"] = "パスを入力…",
		["sound.off"] = "オフ",
		["sound.titleFor"] = "{kind} の音",
		["sound.pathPlaceholder"] = "WAV の絶対パス",
		["sound.default.label"] = "デフォルト音",
		["sound.default.detail"] = "同梱の {kind}.wav",
		["sound.custom.label"] = "変更",
		["sound.custom.detail"] = "カスタム音を選ぶ",
		["sound.off.label"] = "未設定（オフ）",
		["sound.reset.label"] = "設定ファイルの値に戻す",
		["sound.files.title"] = "音声ファイルを選ぶ",
		["sound.customFolder"] = "カスタムフォルダ",
		["sound.osPicker"] = "OSのファイル選択…",
		["sound.osPickerDetail"] = "OSのファイル選択ダイアログを開く",
		["sound.pickFile"] = "音声ファイルを選ぶ",
		["toast.soundOff"] = "{kind} をオフにした",
		["toast.soundSet"] = "{kind} を設定",
		["toast.soundValue"] = "{kind} = {path}",

		["volume.title"] = "音量を変える音",
		["volume.prompt"] = "{kind} の音量 (0.0 - 1.0)",
		["toast.volumeNumber"] = "0.0 から 1.0 の数値を入力して",
		["toast.volumeSet"] = "{kind} の音量",

		["snooze.title"] = "スヌーズ",
		["snooze.15"] = "15分",
		["snooze.60"] = "1時間",
		["snooze.off"] = "解除",
		["toast.snoozeOff"] = "スヌーズ解除",
		["toast.snoozeOn"] = "{label} スヌーズ",

		["quiet.placeholder"] = "静音時間帯 (例 22:00-08:00、空で解除)",
		["toast.quietSet"] = "静音時間帯を更新",

		["done.placeholder"] = "コマンド完了の閾値（秒）",
		["toast.badNumber"] = "秒数を入力して",
		["toast.thresholdSet"] = "閾値を更新",

		["test.title"] = "試す音",
		["toast.playing"] = "{kind} を再生",
		["toast.noSound"] = "音が設定されていない",
		["toast.volumeZero"] = "音量が0",
		["toast.missing"] = "見つからない: {path}",

		["language.title"] = "言語",
		["language.auto"] = "自動（{language}）",
		["language.autoDetail"] = "OSの言語に合わせる。判定不能時は英語",
		["language.ja"] = "日本語",
		["language.en"] = "English",
		["toast.language"] = "言語: {language}（コマンド名は再読込で更新）",

		["status.muted"] = "carillon ミュート",
		["status.silent"] = "carillon サイレント",
		["status.quiet"] = "carillon 静音中",
		["status.idleUnknown"] = "carillon アイドル不明",
		["status.snoozed"] = "carillon スヌーズ {minutes}分",
		["status.error"] = "carillon エラー",

		["panel.section.device"] = "この端末",
		["panel.section.sound"] = "音",
		["panel.section.stop"] = "通知を止める",
		["panel.section.decisions"] = "直近の判定",
		["panel.section.problems"] = "設定の問題",
		["panel.route.primary"] = "メイン",
		["panel.route.silent"] = "サブ",
		["panel.route.all"] = "全端末",
		["panel.route.active"] = "自動",
		["panel.label.device"] = "端末",
		["panel.label.route"] = "役割",
		["panel.label.mute"] = "ミュート",
		["panel.label.quiet"] = "静音",
		["panel.label.player"] = "プレイヤー",
		["panel.on"] = "オン",
		["panel.off"] = "オフ",
		["panel.test"] = "試す",
		["panel.volumeDown"] = "音量を下げる",
		["panel.volumeUp"] = "音量を上げる",
		["panel.mute"] = "ミュート",
		["panel.unmute"] = "ミュート解除",
		["panel.snooze15"] = "15分",
		["panel.snooze60"] = "1時間",
		["panel.snoozeOff"] = "解除",
		["panel.chooseSound"] = "音を選ぶ…",
		["panel.sound"] = "変更",
		["panel.quietHours"] = "静音時間帯…",
		["panel.threshold"] = "閾値…",
		["panel.update"] = "更新",
		["panel.picker"] = "ピッカーで設定",
		["panel.diagnose"] = "診断",
		["panel.language"] = "言語…",
		["panel.noDecisions"] = "まだ判定はありません",
		["panel.about"] = "Carillon の設定: 端末の役割、音、音量、スヌーズ、静音時間帯、直近の判定。",

		["toast.muted"] = "ミュートした",
		["toast.unmuted"] = "ミュート解除",
		["toast.reloaded"] = "再読込: {source}",
		["toast.wrote"] = "書き出した: {path}",
		["toast.canvasUnavailable"] = "キャンバスが使えないためピッカーで開く",
		["toast.importMissing"] = "tern-chime の設定が見つからない",
		["toast.imported"] = "{count}個の音を移行",
	},
}

function M.set(language: string): ()
	current = if language == "ja" then "ja" else "en"
end

function M.lang(): string
	return current
end

function M.detect(env: { [string]: string }?): string?
	if env == nil then
		return nil
	end
	for _, key in { "LC_ALL", "LC_MESSAGES", "LANG", "LANGUAGE" } do
		local value = env[key]
		if value ~= nil and value ~= "" and value ~= "C" and value ~= "POSIX" and string.match(value, "^C%.") == nil then
			if string.match(value, "^ja") ~= nil then
				return "ja"
			end
			if string.match(value, "^en") ~= nil then
				return "en"
			end
			return nil
		end
	end
	return nil
end

function M.resolve(setting: string, env: { [string]: string }?): string
	if setting == "ja" or setting == "en" then
		return setting
	end
	return M.detect(env) or "en"
end

function M.t(key: string, vars: { [string]: any }?): string
	local table = DICT[current] or DICT.en
	local text = table[key] or DICT.en[key] or key
	if vars ~= nil then
		for name, value in vars do
			text = string.gsub(text, "{" .. name .. "}", function()
				return tostring(value)
			end)
		end
	end
	return text
end

return M
