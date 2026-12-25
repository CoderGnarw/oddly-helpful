"""Generate placeholder foley and music loops for the prototype.

Every sound here is synthesized in pure Python (sines, shaped noise,
exponential decays) and written as a 16-bit PCM wav. They are honest
placeholders with the right roles and lengths: a pickup knock is not a
putdown thud, wood is not metal, tape rips, spray hisses. The M8 audio
pass replaces them with recorded or CC0 library foley, one ASSETS.md row
at a time.

Run: python scripts/make_placeholder_audio.py
Output: game/assets/audio/*.wav
"""
import math
import random
import struct
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "game" / "assets" / "audio"
SR = 22050
rng = random.Random(20261225)


def write_wav(name, samples):
    OUT.mkdir(parents=True, exist_ok=True)
    path = OUT / name
    frames = b"".join(
        struct.pack("<h", int(max(-1.0, min(1.0, s)) * 32767)) for s in samples
    )
    with wave.open(str(path), "wb") as wav:
        wav.setnchannels(1)
        wav.setsampwidth(2)
        wav.setframerate(SR)
        wav.writeframes(frames)
    print(f"wrote {name} ({len(samples) / SR:.2f}s)")


def blank(seconds):
    return [0.0] * int(seconds * SR)


def add_tone(buf, start, freq, seconds, amp, decay=6.0, harmonics=(1.0,)):
    i0 = int(start * SR)
    n = int(seconds * SR)
    for i in range(n):
        idx = i0 + i
        if idx >= len(buf):
            break
        t = i / SR
        env = math.exp(-decay * t)
        value = 0.0
        for h_idx, h_amp in enumerate(harmonics, start=1):
            value += h_amp * math.sin(2 * math.pi * freq * h_idx * t)
        buf[idx] += amp * env * value


def add_noise(buf, start, seconds, amp, smoothness=1, env_kind="decay"):
    i0 = int(start * SR)
    n = int(seconds * SR)
    last = 0.0
    for i in range(n):
        idx = i0 + i
        if idx >= len(buf):
            break
        frac = i / max(1, n)
        if env_kind == "decay":
            env = math.exp(-5.0 * frac)
        elif env_kind == "sustain":
            env = min(1.0, frac / 0.15) * min(1.0, (1.0 - frac) / 0.2)
        else:  # swell
            env = math.sin(math.pi * frac)
        raw = rng.uniform(-1.0, 1.0)
        # Cheap low-pass: averaging steps tames the harshest hiss.
        last = last + (raw - last) / float(smoothness)
        buf[idx] += amp * env * last * (2.0 if smoothness == 1 else 1.4)


def add_sweep(buf, start, f0, f1, seconds, amp):
    i0 = int(start * SR)
    n = int(seconds * SR)
    phase = 0.0
    for i in range(n):
        idx = i0 + i
        if idx >= len(buf):
            break
        frac = i / max(1, n)
        freq = f0 + (f1 - f0) * frac
        phase += 2 * math.pi * freq / SR
        env = math.sin(math.pi * min(1.0, frac * 1.15))
        buf[idx] += amp * env * math.sin(phase)


def knock(name, freq, seconds, noise_amp):
    buf = blank(seconds)
    add_tone(buf, 0.0, freq, seconds, 0.7, decay=14.0, harmonics=(1.0, 0.35))
    add_noise(buf, 0.0, 0.05, noise_amp, smoothness=1)
    write_wav(name, buf)


def main():
    # Layered foley per material: transient attack plus a decaying body.
    knock("wood_pickup.wav", 230, 0.18, 0.5)
    knock("wood_putdown.wav", 150, 0.24, 0.4)

    buf = blank(0.32)
    add_tone(buf, 0.0, 1560, 0.3, 0.35, decay=10.0, harmonics=(1.0, 0.4, 0.18))
    add_noise(buf, 0.0, 0.03, 0.5)
    write_wav("metal_pickup.wav", buf)

    buf = blank(0.28)
    add_tone(buf, 0.0, 430, 0.24, 0.55, decay=9.0, harmonics=(1.0, 0.5, 0.2))
    add_tone(buf, 0.0, 990, 0.16, 0.25, decay=16.0, harmonics=(1.0,))
    write_wav("metal_putdown.wav", buf)

    buf = blank(0.28)
    add_noise(buf, 0.0, 0.26, 0.4, smoothness=6, env_kind="swell")
    add_tone(buf, 0.02, 310, 0.18, 0.10, decay=8.0)
    write_wav("fabric_pickup.wav", buf)

    buf = blank(0.22)
    add_noise(buf, 0.0, 0.2, 0.35, smoothness=8, env_kind="decay")
    write_wav("fabric_putdown.wav", buf)

    buf = blank(0.22)
    add_sweep(buf, 0.0, 520, 980, 0.18, 0.5)
    write_wav("plush_pickup.wav", buf)

    buf = blank(0.2)
    add_sweep(buf, 0.0, 720, 380, 0.16, 0.35)
    write_wav("plush_putdown.wav", buf)

    # Tool voices.
    buf = blank(0.22)
    add_tone(buf, 0.0, 175, 0.2, 0.8, decay=12.0, harmonics=(1.0, 0.3))
    add_noise(buf, 0.0, 0.04, 0.6)
    write_wav("tool_mallet.wav", buf)

    buf = blank(0.45)
    for t in (0.0, 0.09, 0.18, 0.29):
        add_tone(buf, t, 1900, 0.05, 0.30, decay=22.0, harmonics=(1.0, 0.3))
        add_noise(buf, t, 0.02, 0.4)
    write_wav("tool_wrench.wav", buf)

    buf = blank(0.4)
    add_noise(buf, 0.0, 0.36, 0.7, smoothness=2, env_kind="sustain")
    write_wav("tool_tape.wav", buf)

    buf = blank(0.55)
    add_noise(buf, 0.0, 0.5, 0.5, smoothness=2, env_kind="sustain")
    write_wav("tool_spray.wav", buf)

    buf = blank(0.45)
    add_noise(buf, 0.0, 0.42, 0.45, smoothness=5, env_kind="swell")
    write_wav("tool_wipe.wav", buf)

    buf = blank(0.08)
    add_tone(buf, 0.0, 2100, 0.07, 0.3, decay=26.0)
    write_wav("repair_tick.wav", buf)

    buf = blank(0.6)
    for i, freq in enumerate((329.63, 392.0, 493.88)):
        add_tone(buf, i * 0.12, freq, 0.35, 0.4, decay=6.0, harmonics=(1.0, 0.25))
    write_wav("repair_done.wav", buf)

    buf = blank(0.9)
    for i, freq in enumerate((261.63, 329.63, 392.0, 523.25)):
        add_tone(buf, i * 0.13, freq, 0.4, 0.4, decay=5.0, harmonics=(1.0, 0.25))
    write_wav("success_sting.wav", buf)

    buf = blank(0.08)
    add_tone(buf, 0.0, 880, 0.07, 0.35, decay=18.0)
    write_wav("ui_click.wav", buf)

    buf = blank(0.2)
    add_sweep(buf, 0.0, 420, 700, 0.18, 0.3)
    write_wav("ui_open.wav", buf)

    # Calm loop: C - Am - F - G, soft plucked chord tones, 8 seconds.
    buf = blank(8.0)
    chords = [
        (261.63, [261.63, 329.63, 392.0, 523.25]),
        (220.0, [220.0, 261.63, 329.63, 440.0]),
        (174.61, [174.61, 220.0, 261.63, 349.23]),
        (196.0, [196.0, 246.94, 293.66, 392.0]),
    ]
    for c_idx, (root, tones) in enumerate(chords):
        base = c_idx * 2.0
        add_tone(buf, base, root, 1.6, 0.16, decay=1.6, harmonics=(1.0, 0.2))
        steps = [0.0, 0.5, 1.0, 1.5]
        for s_idx, step in enumerate(steps):
            freq = tones[(s_idx + c_idx) % len(tones)]
            add_tone(buf, base + step, freq, 0.7, 0.22, decay=3.2, harmonics=(1.0, 0.18))
    write_wav("music_loop.wav", buf)
    print("placeholder audio done")


if __name__ == "__main__":
    main()
