# /// script
# requires-python = ">=3.12"
# dependencies = []
# ///
"""Generate Carillon's original default chimes (MIT).

Each trigger gets a distinct register, rhythm and timbre so they are easy to
tell apart while staying low and soft. Run `uv run tools/make_sounds.py`.
"""

from __future__ import annotations

import math
import struct
import wave
from pathlib import Path

RATE = 44100
OUT = Path(__file__).resolve().parent.parent / "sounds"

# (frequency ratio, partial amplitude, decay multiplier)
BELL = (
    (0.50, 0.18, 1.30),
    (1.00, 0.52, 1.00),
    (1.003, 0.10, 1.05),
    (2.00, 0.20, 1.40),
    (3.01, 0.09, 1.90),
    (4.08, 0.04, 2.30),
    (5.40, 0.018, 2.80),
)
MALLET = (
    (0.50, 0.12, 1.40),
    (1.00, 0.55, 1.00),
    (2.00, 0.12, 1.70),
    (3.01, 0.04, 2.30),
)
GONG = (
    (0.50, 0.28, 1.40),
    (1.00, 0.50, 1.00),
    (1.50, 0.12, 1.50),
    (2.00, 0.18, 1.70),
    (3.01, 0.08, 2.20),
    (4.08, 0.03, 2.80),
)
SONAR = (
    (0.50, 0.15, 1.20),
    (1.00, 0.50, 1.00),
    (2.00, 0.08, 1.60),
    (3.01, 0.02, 2.10),
)
GLASS = (
    (0.50, 0.04, 1.20),
    (1.00, 0.58, 1.00),
    (2.00, 0.18, 1.70),
    (3.00, 0.08, 2.20),
    (4.20, 0.04, 2.80),
    (6.00, 0.014, 3.30),
)
FAIL_DARK = (
    (0.50, 0.14, 1.25),
    (1.00, 0.55, 1.00),
    (2.00, 0.16, 1.60),
    (3.00, 0.07, 2.10),
    (4.08, 0.03, 2.60),
)
def tone(
    freq: float,
    start: float,
    duration: float,
    amp: float = 0.5,
    decay: float = 5.0,
    partials: tuple[tuple[float, float, float], ...] = BELL,
    attack: float = 0.010,
) -> list[float]:
    begin = int(start * RATE)
    count = int(duration * RATE)
    out = [0.0] * (begin + count)
    for i in range(count):
        t = i / RATE
        attack_env = min(1.0, t / attack)
        value = 0.0
        for ratio, partial_amp, partial_decay in partials:
            value += partial_amp * math.exp(-decay * partial_decay * t) * math.sin(
                2 * math.pi * freq * ratio * t
            )
        out[begin + i] = amp * attack_env * value
    return out


def mix(parts: list[list[float]]) -> list[float]:
    length = max(len(part) for part in parts)
    out = [0.0] * length
    for part in parts:
        for i, value in enumerate(part):
            out[i] += value
    return out


def room(parts: list[float], wet: float = 1.0) -> list[float]:
    out = parts[:]
    for delay_ms, gain in ((31, 0.22), (47, 0.15), (67, 0.09), (97, 0.05)):
        delay = int(RATE * delay_ms / 1000)
        for i in range(len(parts) - delay):
            out[i + delay] += parts[i] * gain * wet
    return out


def soften(parts: list[float], alpha: float = 0.42) -> list[float]:
    value = 0.0
    out = []
    for sample in parts:
        value += alpha * (sample - value)
        out.append(value)
    return out


def finish(parts: list[float], peak: float = 0.72) -> list[float]:
    highest = max(1e-9, max(abs(value) for value in parts))
    scale = peak / highest
    out = [value * scale for value in parts]
    fade = min(len(out), int(RATE * 0.014))
    for i in range(fade):
        out[-1 - i] *= i / fade
    return out


def write(name: str, parts: list[float]) -> None:
    frames = b"".join(
        struct.pack("<h", int(max(-32767, min(32767, value * 32767)))) for value in parts
    )
    OUT.mkdir(parents=True, exist_ok=True)
    path = OUT / f"{name}.wav"
    with wave.open(str(path), "wb") as handle:
        handle.setnchannels(1)
        handle.setsampwidth(2)
        handle.setframerate(RATE)
        handle.writeframes(frames)
    print(f"wrote {path} ({len(parts) / RATE:.2f}s)")


def main() -> None:
    # alert: a glassy major third down. Two notes, soft attack, restrained
    # room. Clean and recognizable without a doorbell or a beep.
    alert = mix([
        tone(659.25, 0.00, 0.18, 0.42, 5.8, GLASS, attack=0.014),
        tone(523.25, 0.20, 0.44, 0.43, 4.6, GLASS, attack=0.014),
    ])
    write("alert", finish(soften(room(alert, 0.35), 0.62), 0.70))

    # waiting: two short mid pings, mallet timbre.
    waiting = mix([
        tone(493.88, 0.00, 0.13, 0.34, 7.0, MALLET),
        tone(493.88, 0.17, 0.13, 0.30, 7.0, MALLET),
    ])
    write("waiting", finish(soften(room(waiting))))

    # yield: one low-mid note. Nothing else is a single note in this register.
    yield_sound = tone(392.00, 0.00, 0.42, 0.46, 4.4, BELL)
    write("yield", finish(soften(room(yield_sound))))

    # done: a rising three-note arpeggio, clearly "finished".
    done = mix([
        tone(392.00, 0.00, 0.16, 0.42, 5.2, BELL),
        tone(493.88, 0.10, 0.16, 0.42, 5.0, BELL),
        tone(587.33, 0.20, 0.40, 0.46, 4.4, BELL),
    ])
    write("done", finish(soften(room(done))))

    # failed: a low descending minor triad (A3-F3-D3). Consonant, but the
    # falling shape and dark register say "did not work" without dissonance.
    failed = mix([
        tone(220.00, 0.00, 0.20, 0.42, 4.6, FAIL_DARK, attack=0.012),
        tone(174.61, 0.16, 0.22, 0.42, 4.2, FAIL_DARK, attack=0.012),
        tone(146.83, 0.34, 0.46, 0.45, 3.8, FAIL_DARK, attack=0.012),
        tone(110.00, 0.00, 0.22, 0.05, 5.5, GONG),
    ])
    write("failed", finish(soften(room(failed, 0.35), 0.50), 0.69))

    # exit: one very low gong with a long tail.
    exit_sound = tone(130.81, 0.00, 0.90, 0.48, 3.2, GONG)
    write("exit", finish(soften(room(exit_sound))))

    # long_run: two quiet lower pulses. A nudge, not an alarm.
    long_run = mix([
        tone(329.63, 0.00, 0.14, 0.22, 9.0, MALLET, attack=0.016),
        tone(329.63, 0.28, 0.16, 0.20, 9.0, MALLET, attack=0.016),
    ])
    write("long_run", finish(soften(room(long_run, 0.25), 0.40), 0.55))

    # disconnect: two slow, sonar-like low-mid notes.
    disconnect = mix([
        tone(329.63, 0.00, 0.28, 0.42, 4.6, SONAR),
        tone(246.94, 0.30, 0.55, 0.40, 4.0, SONAR),
    ])
    write("disconnect", finish(soften(room(disconnect))))


if __name__ == "__main__":
    main()
