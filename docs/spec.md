# Carillon behaviour spec

This is the contract the tests and the implementation follow. It is written
from Tern's plugin API (0.9.37) and is independent of tern-chime's source.

## Triggers

| Kind | Source | Default |
|---|---|---|
| `alert` | `PaneInfo.alert` rising | on |
| `waiting` | `agent_state` → `waiting_input`, or an alert on a waiting agent | `alert` sound |
| `yield` | `agent_state` `working` → `idle` | on |
| `done` | `command_finished` with `took_ms >= done_min_seconds` | on |
| `failed` | `agent_finished(failed)` or `command_finished.status != 0` | on |
| `exit` | `PaneInfo.exited` rising or `agent_finished(exited/closed)` | on |
| `long_run` | `PaneInfo.running.ms >= long_run_minutes` (once per command) | on |
| `disconnect` | `HostsCx:list()` state becomes `stalled` or `failed` | on |

Priority, highest first: `waiting`, `failed`, `alert`, `yield`, `done`, `exit`,
`long_run`, `disconnect`. One pane produces at most one chime per second.

`alert` is the only polled trigger (500 ms tick). Agent and command triggers are
event-driven. `long_run` and `disconnect` are also polled.

## Decision order

A chime is only considered after the sound path and volume are non-empty.

1. `enabled = false` → skip.
2. `muted` (kv) → skip.
3. `route = silent` → skip.
4. `quiet_hours` covers the current local minute → skip.
5. `snooze_until > now` → skip.
6. `only_unfocused` and the pane is focused in this window, or another window
   on this machine reports it focused within 10 s → skip.
7. 500 ms debounce in this window.
8. `last_chime` claim in the shared plugin kv, 2 s window → skip if another
   window on this machine already claimed the moment.
9. Missing file → warn once, skip (never wedges the queue).
10. Push onto the queue.

`test` bypasses steps 1–8 and always waits its turn; it still requires a file
and a non-zero volume.

## Queue

- Exactly one sound plays at a time.
- `priority` keeps one pending entry; a higher-priority kind replaces it. A
  queued test sound is never displaced.
- `drop` drops normal chimes while playing; test sounds still queue.
- `fifo` keeps up to `queue_size` entries.
- `on_done` runs exactly once for every play attempt: success, non-zero exit,
  timeout, missing player, or iOS.

## Language

`language` is `auto`, `ja` or `en`, also overridable from Settings. `auto`
reads `LANG` / `LC_ALL` / `LANGUAGE`; `ja*` selects Japanese, anything else
falls back to English. Tern has no plugin locale API, so Windows users should
set `ja` explicitly when needed. Command titles are fixed at registration; a
language change updates the panel, pickers, toasts and status immediately, and
command names after a plugin reload.

## Config precedence

`code defaults` < bundled `config.example.toml` < `<plugin data>/config.toml` <
kv overrides written by Settings.

Sound paths support `@plugin/` (this plugin's folder), `~/`, absolute paths, and
paths relative to the config file. An empty path turns the trigger off.

Per-trigger UI overrides live in kv as `sound:<kind>`: the bundled default
path, a custom path, or `""` for off. Removing the override returns to the
config value. Custom files are listed from `<plugin data>/sounds/`, and a
native picker is offered through `wscript`/WinForms on Windows, `osascript` on
macOS, and `zenity`/`kdialog` on Linux.

## Device roles

`device_route` in the plugin kv overrides `route` in the config.

| Role | Behaviour |
|---|---|
| `all` | play on every device (default) |
| `primary` | play on this device |
| `silent` | never play on this device; never claim a chime |
| `active` | play only while this device's OS saw input within `active_within_seconds` |

Cross-device claim is impossible through Tern's plugin API: every machine has
its own plugin data and `kv.json`. Carillon therefore uses explicit roles and
`active`, which is the automatic best effort: only a device with recent OS input
plays. If the user is active on two devices at once, both may still play; a
true daemon-scoped claim needs a Tern API. The first window asks once; Settings
can change the role at any time.

## Platforms

| OS | Player | Volume |
|---|---|---|
| Windows | `wscript` + PowerShell `Media.SoundPlayer` | no (WAV only) |
| macOS | `afplay -v` | yes |
| Linux | `pw-play`, `paplay`, `ffplay`, `play`, `aplay` | all but `aplay` |
| iOS | silent | — |

Linux probes once with `sh -c` and caches the first player found.

## UI

- `Carillon: Settings` — pick tree over the same `settings.apply` calls.
- `Carillon: Settings panel` — `tern.canvas` sidebar over the same actions;
  falls back to the pick tree when canvas is unavailable.
- `Carillon: Test sound` — kind picker; bypasses mute and role.
- `Carillon: This device` — main / sub / all / reset.
- Status segment for mute, silent, quiet, snooze and config errors.
- First-run pick after 1.5 s, deferred while a pane is busy. Dismissal keeps
  `all` and marks onboarding done.

## Idle routing

`route = "active"` asks the OS for input idle time (Windows
`GetLastInputInfo` through a hidden VBS/PowerShell helper, macOS `ioreg`, Linux
`xprintidle`) every 15 s and caches it for 30 s. If the probe is unavailable, the decision fails open (plays). The
settings panel exposes the same route buttons.

## Deferred

True automatic cross-device *claim* still needs a daemon-scoped kv or a client
list from Tern itself. `active` is the plugin-only best effort: it routes to the
device with recent OS input, but two simultaneously active devices can both
ring.
