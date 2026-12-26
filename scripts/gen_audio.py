#!/usr/bin/env python3
"""
Generates realistic seamlessly-looping WAV audio assets (engine, horn, tire skid)
for Godot 4 native C++ AudioStreamPlayer (zero GDScript CPU overhead!).
"""
import math
import random
import struct
import wave
from pathlib import Path

OUT_DIR = Path("/home/ubuntu/sanaa-gta-godot/assets/audio")
OUT_DIR.mkdir(parents=True, exist_ok=True)
SR = 22050


def write_wav(path: Path, samples):
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        buf = bytearray()
        for s in samples:
            v = max(-32767, min(32767, int(s * 32767.0)))
            buf.extend(struct.pack("<h", v))
        wf.writeframes(bytes(buf))


def gen_engine_loop():
    # Rich multi-harmonic Toyota V6 / 4.5L inline-6 engine idle/rev loop (exactly 1.0s seamless cycle)
    dur = 1.0
    n = int(SR * dur)
    f0 = 56.0  # integer Hz => exact seamless loop at 1.0s!
    samples = []
    rng = random.Random(42)
    lp = 0.0
    for i in range(n):
        t = i / SR
        # Fundamental firing frequency + rich engine harmonics (2x, 3x, 4x, 6x) + gentle 0.5x rumble
        w = (
            0.38 * math.sin(2 * math.pi * f0 * t)
            + 0.28 * math.sin(2 * math.pi * (f0 * 2.0) * t + 0.4)
            + 0.18 * math.sin(2 * math.pi * (f0 * 3.0) * t + 0.9)
            + 0.12 * math.sin(2 * math.pi * (f0 * 4.0) * t + 1.3)
            + 0.07 * math.sin(2 * math.pi * (f0 * 6.0) * t)
            + 0.22 * math.sin(2 * math.pi * (f0 * 0.5) * t)
        )
        # Soft exhaust saturation + subtle mechanical air texture
        noise = rng.uniform(-1.0, 1.0)
        lp = lp * 0.86 + noise * 0.14
        val = math.tanh((w + lp * 0.18) * 1.35) * 0.62
        samples.append(val)
    write_wav(OUT_DIR / "engine.wav", samples)


def gen_horn_loop():
    # Authentic Yemeni dual-tone car horn (390 Hz + 490 Hz, 0.5s exact seamless cycle)
    dur = 0.5
    n = int(SR * dur)
    samples = []
    for i in range(n):
        t = i / SR
        s1 = math.sin(2 * math.pi * 390.0 * t) + 0.35 * math.sin(2 * math.pi * 780.0 * t) + 0.15 * math.sin(2 * math.pi * 1170.0 * t)
        s2 = math.sin(2 * math.pi * 490.0 * t) + 0.35 * math.sin(2 * math.pi * 980.0 * t) + 0.15 * math.sin(2 * math.pi * 1470.0 * t)
        val = math.tanh((s1 + s2) * 0.45) * 0.58
        samples.append(val)
    write_wav(OUT_DIR / "horn.wav", samples)


def gen_skid_loop():
    # Band-limited realistic tire screech loop (1.0s crossfaded)
    dur = 1.0
    n = int(SR * dur)
    rng = random.Random(99)
    raw = []
    bp1, bp2 = 0.0, 0.0
    for i in range(n):
        t = i / SR
        nz = rng.uniform(-1.0, 1.0)
        # Resonant tire squeal harmonic modulated slightly by noise
        squeal = math.sin(2 * math.pi * 1180.0 * t + bp1 * 2.2) * 0.35 + math.sin(2 * math.pi * 1640.0 * t) * 0.22
        bp1 = bp1 * 0.72 + nz * 0.28
        bp2 = bp2 * 0.90 + bp1 * 0.10
        val = (squeal * (0.55 + abs(bp2) * 1.4) + (bp1 - bp2) * 0.55) * 0.48
        raw.append(max(-0.9, min(0.9, val)))
    # Smooth crossfade last 600 samples into start for click-free loop
    cf = 600
    for i in range(cf):
        a = i / float(cf)
        raw[i] = raw[i] * a + raw[n - cf + i] * (1.0 - a)
    write_wav(OUT_DIR / "skid.wav", raw)


def main():
    gen_engine_loop()
    gen_horn_loop()
    gen_skid_loop()
    for p in sorted(OUT_DIR.glob("*.wav")):
        print(f"Generated {p} ({p.stat().st_size / 1024:.1f} KB)")


if __name__ == "__main__":
    main()
