# Carillon

Sounds for the moments Tern needs you: unseen pane alerts, agents waiting or
finishing, failed commands, long runs, host disconnects and program exits.

Carillon is a clean-room Tern plugin. It was inspired by
[tern-chime](https://github.com/H4vC/tern-chime), but contains no code, audio
assets or documentation from it.

## Install

```sh
tern plugin install https://github.com/MegaBlackLabel/tern-carillon
```

For development:

```sh
tern plugin link /path/to/tern-carillon
```

Carillon's plugin id is `carillon`, so it can live beside a `chime` install.
Remove the old one when you are ready to switch:

```sh
tern plugin remove chime
```

## First run

On the first window, Carillon asks what this device should do:

| Role | Meaning |
|---|---|
| Main | Play sounds on this device |
| Sub | Stay silent; another device plays |
| All | Every device plays (single-device setups) |
| Auto | Play only while this device has recent OS input (`active_within_seconds`) |
| Later | Keep `all`; change it from **Carillon: This device** |

The choice is stored per device. One main device is enough; a sub device never
claims a chime, so two attached Tern windows do not ring together.

## Commands

- **Carillon: Settings** — device role, sounds, volume, snooze, quiet hours,
  command threshold, config file, diagnostics.
- **Carillon: Settings panel** — the same controls in a canvas sidebar (falls
  back to the picker where canvas is unavailable).
- **Carillon: Test sound** — play one trigger's sound (ignores mute/role).
- **Carillon: This device** — main / sub / all / auto.
- **Carillon: Language** — auto / 日本語 / English.
- **Carillon: Mute / unmute**
- **Carillon: Reload config**
- **Carillon: Diagnose** — writes `diagnose.txt` and `diagnose.json` with the
  last 50 decisions and why each was skipped or played.

The status bar shows `carillon muted`, `carillon silent`, `carillon quiet`,
`carillon snoozed Nm` or `carillon error`; click it to open Settings.

## Configuration

The first run seeds `<plugin data>/config.toml` from `config.example.toml`.
`@plugin/` means this plugin's folder; other relative paths resolve next to the
config file.

```toml
# auto | ja | en
language = "auto"
route = "all"              # all | primary | silent | active
enabled = true
master_volume = 1.0

alert = "@plugin/sounds/alert.wav"
waiting = "@plugin/sounds/waiting.wav"
yield = "@plugin/sounds/yield.wav"
done = "@plugin/sounds/done.wav"
failed = "@plugin/sounds/failed.wav"                # empty turns the trigger off
exit = "@plugin/sounds/exit.wav"
long_run = "@plugin/sounds/long_run.wav"
disconnect = "@plugin/sounds/disconnect.wav"

alert_volume = 0.8
waiting_volume = 0.8
yield_volume = 0.6
done_volume = 0.5
long_run_volume = 0.45

only_unfocused = true
queue = "priority"         # priority | drop | fifo
queue_size = 1
done_min_seconds = 30
long_run_minutes = 30
quiet_hours = ""           # "22:00-08:00"
active_within_seconds = 600
max_sound_seconds = 20
```

`language = "auto"` follows `LANG` / `LC_ALL` (`ja*` is Japanese, otherwise
English). Set `ja` or `en` to force one. Tern 0.9.37 has no plugin locale API,
so Windows users who need Japanese should set `language = "ja"`. Command names
update after a plugin reload.

Settings changed from the palette are stored as overrides in Tern's plugin
`kv.json`; they win over the file. **Reset** in Settings clears an override.

### Triggers

| Sound | Fires when |
|---|---|
| `alert` | a pane raises an unseen alert (bell or other attention) |
| `waiting` | an agent enters `waiting_input` |
| `yield` | an agent returns to `idle` (uses the `done` sound by default) |
| `done` | a command ran at least `done_min_seconds` |
| `failed` | an agent failed or a command exited non-zero |
| `exit` | a pane's program exited |
| `long_run` | a command is still running after `long_run_minutes` |
| `disconnect` | an attached host stalls or fails |

One sound plays at a time. `priority` keeps one pending chime and replaces it
only with a higher-priority kind. `drop` is the conservative single-chime mode;
`fifo` keeps up to `queue_size`. Test sounds always wait their turn.

## Platforms

| OS | Player | Volume | Notes |
|---|---|---|---|
| Windows | hidden `wscript` + PowerShell `Media.SoundPlayer` | no | WAV only; idle probe also hidden |
| macOS | `afplay` | yes | plays what afplay reads |
| Linux | `pw-play` → `paplay` → `aplay` → `ffplay` → `play` | except `aplay` | first one found |
| iOS | — | — | silent |

On Linux without a player, Carillon logs one warning and stays silent.

## Troubleshooting

Run **Carillon: Diagnose** first. It records the effective route, mute, snooze,
quiet hours, player, queue depth and the last decisions with reasons such as
`route-silent`, `quiet`, `focused`, `debounced`, `claimed`, `missing-file` or
`volume-zero`.

- No sound on Linux: install `pipewire-bin`, `pulseaudio-utils`, `alsa-utils`,
  `ffmpeg` or `sox`.
- No sound on Windows: the bundled WAVs are required (`Media.SoundPlayer` does
  not read MP3/AIFF). Convert custom sounds to WAV.
- Two devices ring: set one to **Sub** (or remove the old `chime` plugin).
- A device is silent after moving: run **Carillon: This device**.
- `route = "active"` is silent while the device has been idle longer than
  `active_within_seconds`: that is the point (another device has your attention).
  It is also silent when the OS idle probe is unavailable; choose **Main** if
  you want that device to ring regardless.
- `done` needs Tern's shell integration (OSC 133). A shell launched with a
  profile that bypasses it will not report command completion.

## License

MIT. The bundled chimes are generated by `tools/make_sounds.py` in this
repository and are covered by the same license.
