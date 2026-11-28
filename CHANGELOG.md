# Changelog

## 0.1.0

- First clean-room release: alert, waiting, yield, done, failed, exit,
  long-run and host-disconnect triggers.
- Per-trigger sounds and volumes, priority queue, mute, snooze and quiet hours.
- Per-device routing (main / sub / all) with a first-run prompt.
- Settings, test, diagnose and import-from-tern-chime commands.
- Japanese/English UI with `language = auto | ja | en`.
- Per-trigger sound menu: default, custom file, unset, or reset to config;
  native OS file picker (Windows/macOS/Linux) plus typed paths.
- Canvas settings panel (pick tree fallback) and OS idle routing (`active`).
- Original generated WAVs, Windows hidden launcher, macOS afplay and Linux
  player detection.
- 71 Luau tests plus a fake Tern harness; no Tern required to run them.
