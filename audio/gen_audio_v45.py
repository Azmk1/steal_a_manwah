#!/usr/bin/env python3
"""Steal a Manhwa Pack audio v45 (0.45.0, Roblox v45) build script.

Builds the replacement audio for the 0.45.0 audio pass:
  * base_loop and zone_loop: new seamless 33.0 s loops (under the 3 MB cap, about -16 LUFS).
  * pack_open_loop: new seamless 30.0 s loop at the same music loudness.
  * the 13 v1 one-shots and 6 hatch sounds: rebuilt and matched to the same effect
    loudness (RMS -20 dBFS, peak never above -1 dBFS) so no effect is much louder
    than the rest.

All files are 44.1 kHz, 16-bit PCM, mono WAV, built with synth_v2. Loops render
circularly so the last sample flows into the first. Output goes to audio/v45/.
Run from audio/:  python3 gen_audio_v45.py [--only slot ...]
"""

from __future__ import annotations

import json
import math
import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)

import synth_v2 as sy  # noqa: E402

OUT_DIR = os.path.join(HERE, "v45")
MAX_SECONDS = 33.5
MAX_BYTES = 3_000_000  # 3 MB cap from the brief
MUSIC_LUFS = -16.0
MUSIC_PEAK = -5.91
EFFECT_RMS = -20.0
EFFECT_PEAK_CEIL = -1.0
EFFECT_PEAK_TARGET = -3.0

LOOP_33 = 33.0
LOOP_30 = 30.0


def finish_shot(loop: list[float], peak: float = EFFECT_PEAK_TARGET, rms_target: float = EFFECT_RMS) -> tuple[list[float], dict]:
    """Fade edges, set the sample peak, then match RMS loudness without clipping."""
    n = len(loop)
    mean = sum(loop) / n
    out = [v - mean for v in loop] if abs(mean) > 1e-7 else loop[:]
    nh = max(1, min(n, int(0.0015 * sy.SR)))
    nt = max(1, min(n, int(0.03 * sy.SR)))
    for i in range(nh):
        out[i] *= i / nh
    for i in range(nt):
        out[n - 1 - i] *= i / nt
    p = 10.0 ** (peak / 20.0)
    cur = sy.peak_db(out)
    g = 10.0 ** ((p if False else peak - cur) / 20.0)
    out = [v * g for v in out]
    # Match RMS to the common effect loudness; back off if the peak would pass the ceiling.
    rms = sy.rms_db(out)
    boost = rms_target - rms
    peak_now = sy.peak_db(out)
    boost = min(boost, EFFECT_PEAK_CEIL - peak_now)
    g2 = 10.0 ** (boost / 20.0)
    out = [v * g2 for v in out]
    return out, {"lufs": round(sy.integrated_lufs(out), 2), "peakDb": round(sy.peak_db(out), 2), "rmsDb": round(sy.rms_db(out), 2)}


def finish_loop(loop: list[float], peak: float = MUSIC_PEAK, lufs: float = MUSIC_LUFS) -> tuple[list[float], dict]:
    out, m = sy.master_loop(loop, target_peak_db=peak, target_lufs=lufs)
    return out, {"lufs": round(m["lufs"], 2), "peakDb": round(m["peakDb"], 2), "rmsDb": round(m["rmsDb"], 2)}


# ===== Music loops =====


def build_base_loop() -> tuple[list[float], dict]:
    """Calm base and plot loop, 33.0 s: soft pad, gentle arpeggio, light pulse."""
    total = LOOP_33
    loop = sy.buf(total)
    chords = [("D3", "F#3", "A3"), ("B2", "D3", "F#3"), ("G2", "B2", "D3"), ("A2", "C#3", "E3")]
    seg = total / 8.0
    for k in range(8):
        root, third, fifth = chords[k % len(chords)]
        t0 = k * seg
        for note, g in ((root, 0.12), (third, 0.09), (fifth, 0.09)):
            sy.add_wave(loop, t0, seg + 0.5, sy.f(note), "tri", gain=g, attack=0.6, decay=3.0, sustain=0.7, release=0.9, loop=True)
            sy.add_wave(loop, t0, seg + 0.5, sy.f(note) * 2.0, "sine", gain=g * 0.35, attack=0.8, decay=3.0, sustain=0.6, release=0.9, loop=True)
    scale = [sy.f(n) for n in ("D4", "E4", "F#4", "A4", "B4", "A4", "F#4", "E4")]
    step = total / 64.0
    for k in range(64):
        if k % 8 in (3, 7):
            continue
        sy.add_bell(loop, k * step, scale[k % len(scale)], 0.6, gain=0.075, partials=sy.PLUCK_PARTIALS, decay=2.2, loop=True)
    for k in range(33):
        sy.add_wave(loop, k * 1.0, 0.22, sy.f("D2"), "sine", gain=0.10, attack=0.01, decay=0.09, sustain=0.2, release=0.08, loop=True)
        if k % 2 == 1:
            sy.add_noise(loop, k * 1.0 + 0.0, 0.05, gain=0.025, attack=0.001, decay=0.018, hp=4500.0, loop=True, seed=40 + k)
    return finish_loop(loop)


def build_zone_loop() -> tuple[list[float], dict]:
    """Zone lane tension loop, 33.0 s: fast pulse, low bass, metallic tick, dark pad."""
    total = LOOP_33
    loop = sy.buf(total)
    # dark pad, E minor moving to C and D
    chords = [("E2", "G2", "B2"), ("C2", "E2", "G2"), ("D2", "F#2", "A2"), ("E2", "G2", "B2")]
    seg = total / 8.0
    for k in range(8):
        a, b, c = chords[k % len(chords)]
        for note, g in ((a, 0.13), (b, 0.07), (c, 0.07)):
            sy.add_wave(loop, k * seg, seg + 0.4, sy.f(note), "saw", gain=g, attack=0.15, decay=2.5, sustain=0.75, release=0.6, loop=True)
    # fast pulse every 0.25 s, low bass every 0.5 s
    pulses = int(total / 0.25)
    for k in range(pulses):
        t = k * 0.25
        sy.add_wave(loop, t, 0.11, 76.0, "square", gain=0.10 if k % 2 == 0 else 0.05, attack=0.004, decay=0.035, sustain=0.25, release=0.04, freq_end=58.0, loop=True)
        sy.add_bell(loop, t, 1240.0 + 90.0 * (k % 3), 0.12, gain=0.035, partials=[(1.0, 1.0, 1.0), (2.3, 0.35, 1.8)], decay=5.0, loop=True)
    for k in range(int(total / 0.5)):
        t = k * 0.5
        sy.add_wave(loop, t, 0.32, sy.f("E1") * 2.0, "sine", gain=0.16, attack=0.008, decay=0.14, sustain=0.4, release=0.12, loop=True)
    arp = [sy.f(n) for n in ("E4", "B4", "E5", "D5", "B4", "G4", "A4", "B4")]
    for k in range(int(total / 0.5)):
        sy.add_bell(loop, k * 0.5 + 0.125, arp[k % len(arp)], 0.32, gain=0.055, partials=sy.PLUCK_PARTIALS, decay=3.2, loop=True)
    return finish_loop(loop)


def build_pack_open_loop() -> tuple[list[float], dict]:
    """Bright 30.0 s build for pack open and rebirth moments (seamless loop)."""
    total = LOOP_30
    loop = sy.buf(total)
    chords = [("D3", "F#3", "A3"), ("E3", "G3", "B3"), ("F#3", "A3", "C#4"), ("G3", "B3", "D4")]
    seg = total / 10.0
    for k in range(10):
        a, b, c = chords[k % len(chords)]
        for note, g in ((a, 0.10), (b, 0.07), (c, 0.07)):
            sy.add_wave(loop, k * seg, seg + 0.4, sy.f(note), "tri", gain=g, attack=0.35, decay=2.0, sustain=0.75, release=0.6, loop=True)
    arp = [sy.f(n) for n in ("D4", "F#4", "A4", "D5", "A4", "F#4", "B4", "D5")]
    for k in range(int(total / 0.375)):
        sy.add_bell(loop, k * 0.375, arp[k % len(arp)] * (1.0 + 0.004 * (k % 6)), 0.4, gain=0.07, partials=sy.PLUCK_PARTIALS, decay=2.4, loop=True)
    for k in range(60):
        t = k * 0.5
        sy.add_noise(loop, t, 0.05, gain=0.03 if k % 4 == 2 else 0.012, attack=0.001, decay=0.02, hp=5000.0, loop=True, seed=70 + k)
    return finish_loop(loop)


# ===== v1 one-shots, rebuilt =====


def build_ui_click():
    loop = sy.buf(0.148)
    sy.add_noise(loop, 0.0, 0.018, gain=0.5, attack=0.0004, decay=0.004, hp=1800.0, lp=7000.0, seed=11)
    sy.add_bell(loop, 0.004, 1650.0, 0.13, gain=0.32, partials=[(1.0, 1.0, 1.0), (2.0, 0.25, 1.7)], decay=6.0)
    sy.add_wave(loop, 0.0, 0.12, 900.0, "sine", gain=0.12, attack=0.001, decay=0.03, sustain=0.1, release=0.05, freq_end=760.0)
    return finish_shot(loop)


def build_ui_open():
    loop = sy.buf(0.47)
    sy.add_bell(loop, 0.0, 660.0, 0.25, gain=0.28, partials=sy.GLASS_PARTIALS, decay=6.0, attack=0.003)
    sy.add_bell(loop, 0.10, 880.0, 0.30, gain=0.24, partials=sy.GLASS_PARTIALS, decay=5.5)
    sy.add_bell(loop, 0.20, 1320.0, 0.26, gain=0.20, partials=sy.GLASS_PARTIALS, decay=5.0)
    sy.add_noise(loop, 0.0, 0.25, gain=0.06, attack=0.02, decay=0.12, hp=3000.0, seed=21)
    sy.add_reverb(loop, mix=0.12, decay=0.5, size=0.8, loop=False)
    return finish_shot(loop)


def build_ui_close():
    loop = sy.buf(0.37)
    sy.add_bell(loop, 0.0, 1320.0, 0.18, gain=0.24, partials=sy.GLASS_PARTIALS, decay=6.0, attack=0.003)
    sy.add_bell(loop, 0.08, 990.0, 0.20, gain=0.22, partials=sy.GLASS_PARTIALS, decay=6.0)
    sy.add_bell(loop, 0.16, 660.0, 0.20, gain=0.20, partials=sy.GLASS_PARTIALS, decay=5.5)
    sy.add_noise(loop, 0.0, 0.2, gain=0.05, attack=0.02, decay=0.1, hp=2500.0, seed=23)
    return finish_shot(loop)


def build_ui_buy():
    loop = sy.buf(0.81)
    for i, note in enumerate(("C6", "E6", "G6")):
        sy.add_bell(loop, i * 0.075, sy.f(note), 0.55, gain=0.25, partials=sy.GLASS_PARTIALS, decay=4.2)
    sy.add_bell(loop, 0.22, sy.f("C7"), 0.55, gain=0.12, partials=sy.GLASS_PARTIALS, decay=4.5)
    sy.add_wave(loop, 0.0, 0.5, sy.f("C5"), "sine", gain=0.08, attack=0.01, decay=0.2, sustain=0.3, release=0.25)
    sy.add_reverb(loop, mix=0.14, decay=0.6, size=0.9, loop=False)
    return finish_shot(loop)


def build_ui_error():
    loop = sy.buf(0.46)
    for t, f0 in ((0.0, 150.0), (0.2, 130.0)):
        sy.add_wave(loop, t, 0.16, f0, "square", gain=0.34, attack=0.004, decay=0.05, sustain=0.7, release=0.04)
        sy.add_wave(loop, t, 0.16, f0 * 1.5, "saw", gain=0.12, attack=0.004, decay=0.05, sustain=0.5, release=0.04)
    sy.add_noise(loop, 0.0, 0.03, gain=0.10, attack=0.001, decay=0.01, lp=900.0, seed=31)
    return finish_shot(loop)


def build_coin():
    loop = sy.buf(0.56)
    sy.add_bell(loop, 0.0, sy.f("B5"), 0.22, gain=0.26, partials=sy.GLASS_PARTIALS, decay=5.0, attack=0.002)
    sy.add_bell(loop, 0.085, sy.f("E6"), 0.36, gain=0.28, partials=sy.GLASS_PARTIALS, decay=4.2, attack=0.002)
    sy.add_bell(loop, 0.085, sy.f("B6"), 0.3, gain=0.10, partials=sy.GLASS_PARTIALS, decay=4.5)
    sy.add_noise(loop, 0.0, 0.03, gain=0.06, attack=0.001, decay=0.008, hp=4000.0, seed=33)
    return finish_shot(loop)


def build_whoosh():
    loop = sy.buf(0.63)
    sy.add_whoosh(loop, 0.0, 0.58, 380.0, 2400.0, q=1.3, gain=0.55, shape="rise", seed=35, curve=1.6)
    sy.add_whoosh(loop, 0.08, 0.42, 1600.0, 600.0, q=1.1, gain=0.25, shape="fall", seed=36, curve=1.3)
    sy.add_noise(loop, 0.0, 0.55, gain=0.10, attack=0.12, decay=0.25, hp=600.0, seed=37)
    return finish_shot(loop)


def build_footstep():
    loop = sy.buf(0.18)
    sy.add_wave(loop, 0.0, 0.12, 105.0, "sine", gain=0.5, attack=0.002, decay=0.035, sustain=0.1, release=0.05, freq_end=62.0)
    sy.add_noise(loop, 0.005, 0.07, gain=0.32, attack=0.002, decay=0.02, hp=350.0, lp=2200.0, color="pink", seed=39)
    sy.add_noise(loop, 0.03, 0.06, gain=0.12, attack=0.004, decay=0.02, hp=1200.0, lp=4500.0, seed=40)
    return finish_shot(loop, peak=-4.0)


def build_guardian_alarm():
    loop = sy.buf(1.93)
    sy.add_wave(loop, 0.0, 1.85, 62.0, "saw", gain=0.26, attack=0.08, decay=0.7, sustain=0.8, release=0.6, freq_end=48.0)
    sy.add_wave(loop, 0.0, 1.85, 47.0, "sine", gain=0.22, attack=0.12, decay=0.8, sustain=0.8, release=0.6)
    sy.add_noise(loop, 0.0, 1.7, gain=0.10, attack=0.1, decay=0.6, color="pink", lp=260.0, seed=41)
    for k in range(4):
        t = 0.18 + k * 0.38
        for ratio, g in ((1.0, 0.26), (1.5, 0.14), (2.0, 0.10)):
            sy.add_wave(loop, t, 0.26, 620.0 * ratio, "saw", gain=g, attack=0.012, decay=0.08, sustain=0.55, release=0.1, freq_end=760.0 * ratio, vib_cents=18.0, vib_rate=7.0)
    for k in range(3):
        sy.add_bell(loop, 0.3 + k * 0.52, 1480.0, 0.35, gain=0.10, partials=[(1.0, 1.0, 1.0), (2.4, 0.3, 2.0)], decay=5.0)
    sy.add_reverb(loop, mix=0.14, decay=0.9, size=1.1, loop=False)
    return finish_shot(loop, peak=-3.0)


def build_land():
    loop = sy.buf(0.43)
    sy.add_wave(loop, 0.0, 0.3, 92.0, "sine", gain=0.55, attack=0.002, decay=0.07, sustain=0.15, release=0.12, freq_end=48.0)
    sy.add_wave(loop, 0.0, 0.2, 64.0, "tri", gain=0.25, attack=0.002, decay=0.06, sustain=0.2, release=0.09)
    sy.add_noise(loop, 0.0, 0.16, gain=0.30, attack=0.001, decay=0.045, color="pink", lp=700.0, seed=43)
    sy.add_noise(loop, 0.05, 0.2, gain=0.10, attack=0.01, decay=0.08, hp=1200.0, lp=4200.0, seed=44)
    return finish_shot(loop, peak=-3.0)


def build_card_lost():
    loop = sy.buf(1.06)
    sy.add_wave(loop, 0.0, 0.45, 88.0, "sine", gain=0.5, attack=0.002, decay=0.1, sustain=0.2, release=0.2, freq_end=42.0)
    sy.add_noise(loop, 0.0, 0.12, gain=0.3, attack=0.001, decay=0.03, lp=900.0, seed=45)
    for k in range(5):
        t = 0.22 + k * 0.13
        f0 = 520.0 * (0.82 ** k)
        sy.add_wave(loop, t, 0.12, f0, "square", gain=0.14, attack=0.003, decay=0.04, sustain=0.35, release=0.04, freq_end=f0 * 0.68)
        sy.add_bell(loop, t, f0 * 2.0, 0.16, gain=0.08, partials=[(1.0, 1.0, 1.0), (2.0, 0.2, 1.8)], decay=6.0)
    sy.add_reverb(loop, mix=0.10, decay=0.6, size=0.9, loop=False)
    return finish_shot(loop, peak=-3.0)


def build_gate_locked():
    loop = sy.buf(0.61)
    for ratio, g, d in ((1.0, 0.3, 9.0), (1.73, 0.2, 12.0), (2.6, 0.14, 16.0), (4.2, 0.08, 22.0)):
        sy.add_bell(loop, 0.0, 190.0 * ratio, 0.35, gain=g, partials=[(1.0, 1.0, 1.0)], decay=d)
    sy.add_noise(loop, 0.0, 0.06, gain=0.3, attack=0.0008, decay=0.015, hp=900.0, lp=4500.0, seed=47)
    sy.add_wave(loop, 0.16, 0.16, 135.0, "square", gain=0.24, attack=0.004, decay=0.05, sustain=0.6, release=0.04)
    sy.add_wave(loop, 0.34, 0.14, 118.0, "square", gain=0.20, attack=0.004, decay=0.05, sustain=0.55, release=0.04)
    return finish_shot(loop, peak=-3.0)


def build_treadmill_loop():
    """Seamless 2.0 s belt loop: motor hum plus slat ticks every 0.25 s."""
    total = 2.0
    loop = sy.buf(total)
    for k in range(8):
        t = k * 0.25
        sy.add_wave(loop, t, 0.07, 130.0, "sine", gain=0.14, attack=0.006, decay=0.025, sustain=0.2, release=0.03, freq_end=95.0, loop=True)
        sy.add_noise(loop, t, 0.04, gain=0.06, attack=0.001, decay=0.012, hp=900.0, lp=3200.0, loop=True, seed=50 + k)
    for f0, g in ((55.0, 0.16), (82.5, 0.07), (110.0, 0.05), (165.0, 0.03)):
        sy.add_wave(loop, 0.0, total, f0, "tri", gain=g, attack=0.02, decay=0.0, sustain=1.0, release=0.02, loop=True)
    sy.add_noise(loop, 0.0, total, gain=0.05, attack=0.02, decay=0.0, hold=total - 0.02, color="pink", lp=900.0, loop=True, seed=55)
    return finish_shot(loop, peak=-3.0)


# ===== Hatch kit sounds, rebuilt =====


def build_hatch_hum():
    """2.0 s card hum loop: 55 Hz hum, 110/165/220 buzz, light crackle (whole cycles)."""
    total = 2.0
    loop = sy.buf(total)
    for f0, g in ((55.0, 0.22), (110.0, 0.10), (165.0, 0.07), (220.0, 0.05)):
        sy.add_wave(loop, 0.0, total, f0, "sine" if f0 == 55.0 else "saw", gain=g, attack=0.02, decay=0.0, sustain=1.0, release=0.02, loop=True)
    sy.add_noise(loop, 0.0, total, gain=0.03, attack=0.02, decay=0.0, hold=total - 0.02, hp=3000.0, loop=True, seed=61)
    for k in range(16):
        sy.add_noise(loop, k * 0.125 + 0.02, 0.025, gain=0.05, attack=0.001, decay=0.008, hp=2500.0, lp=6500.0, loop=True, seed=62 + k)
    return finish_shot(loop, peak=-3.0)


def build_hatch_tick():
    loop = sy.buf(0.24)
    sy.add_noise(loop, 0.0, 0.022, gain=0.45, attack=0.0004, decay=0.005, hp=2200.0, lp=8000.0, seed=71)
    sy.add_bell(loop, 0.002, 2600.0, 0.2, gain=0.34, partials=[(1.0, 1.0, 1.0), (2.1, 0.28, 1.8)], decay=7.0)
    sy.add_wave(loop, 0.0, 0.16, 1300.0, "sine", gain=0.10, attack=0.001, decay=0.03, sustain=0.1, release=0.06)
    return finish_shot(loop, peak=-3.0)


def build_hatch_rattle():
    loop = sy.buf(0.55)
    for k in range(15):
        t = 0.01 + k * 0.033
        sy.add_noise(loop, t, 0.035, gain=0.30 + 0.06 * (k % 3), attack=0.0008, decay=0.009, hp=1700.0 + 250.0 * (k % 4), lp=7000.0, seed=80 + k)
        if k % 4 == 0:
            sy.add_wave(loop, t, 0.05, 180.0, "sine", gain=0.12, attack=0.002, decay=0.015, sustain=0.2, release=0.02, freq_end=130.0)
    return finish_shot(loop, peak=-3.0)


def build_hatch_rip():
    loop = sy.buf(1.2)
    sy.add_whoosh(loop, 0.0, 0.95, 900.0, 3200.0, q=0.9, gain=0.45, shape="rise", seed=91, curve=1.8)
    for k in range(18):
        t = 0.05 + k * 0.05
        sy.add_noise(loop, t, 0.06, gain=0.12 + 0.008 * k, attack=0.002, decay=0.02, hp=1100.0 + 90.0 * k, lp=6500.0, seed=92 + k)
    sy.add_noise(loop, 0.98, 0.08, gain=0.55, attack=0.0008, decay=0.018, hp=1500.0, lp=7500.0, seed=93)
    sy.add_wave(loop, 0.98, 0.13, 240.0, "square", gain=0.18, attack=0.002, decay=0.04, sustain=0.2, release=0.05, freq_end=120.0)
    return finish_shot(loop, peak=-3.0)


def build_hatch_burst():
    loop = sy.buf(2.2)
    sy.add_wave(loop, 0.0, 0.9, 72.0, "sine", gain=0.5, attack=0.003, decay=0.16, sustain=0.2, release=0.4, freq_end=38.0)
    sy.add_noise(loop, 0.0, 0.5, gain=0.38, attack=0.001, decay=0.11, color="pink", lp=1100.0, seed=101)
    sy.add_noise(loop, 0.0, 0.12, gain=0.32, attack=0.0006, decay=0.02, hp=2000.0, lp=8000.0, seed=102)
    for i, note in enumerate(("D5", "F#5", "A5", "D6", "F#6")):
        sy.add_bell(loop, 0.16 + i * 0.075, sy.f(note), 1.2, gain=0.18, partials=sy.GLASS_PARTIALS, decay=3.0)
    sy.add_reverb(loop, mix=0.18, decay=1.2, size=1.2, loop=False)
    return finish_shot(loop, peak=-3.0)


def build_hatch_appear():
    loop = sy.buf(1.5)
    sy.add_whoosh(loop, 0.0, 0.35, 500.0, 2600.0, q=1.2, gain=0.35, shape="rise", seed=111, curve=1.6)
    sy.add_wave(loop, 0.32, 0.4, 96.0, "sine", gain=0.42, attack=0.003, decay=0.09, sustain=0.2, release=0.18, freq_end=52.0)
    sy.add_noise(loop, 0.32, 0.1, gain=0.28, attack=0.001, decay=0.025, lp=1400.0, seed=112)
    for note, g in (("D5", 0.18), ("F#5", 0.16), ("A5", 0.16), ("D6", 0.12)):
        sy.add_bell(loop, 0.36, sy.f(note), 0.9, gain=g, partials=sy.GLASS_PARTIALS, decay=3.2)
    sy.add_reverb(loop, mix=0.16, decay=1.0, size=1.1, loop=False)
    return finish_shot(loop, peak=-3.0)


# slot, file, builder, loop, displayName, description, group
SOUNDS = [
    {"slot": "base_loop", "file": "music/base_loop.wav", "loop": True, "build": build_base_loop, "group": "v1_music",
     "displayName": "SAM Base Loop 33s", "description": "Steal a Manhwa Pack music v45: calm base and plot loop with soft synth pad, gentle arpeggio and light pulse. Seamless 33.0 s loop, -16 LUFS."},
    {"slot": "zone_loop", "file": "music/zone_loop.wav", "loop": True, "build": build_zone_loop, "group": "v1_music",
     "displayName": "SAM Zone Loop 33s", "description": "Steal a Manhwa Pack music v45: stealer zone tension loop with fast pulse, low bass and metallic tick. Seamless 33.0 s loop, -16 LUFS."},
    {"slot": "pack_open_loop", "file": "music/pack_open_loop.wav", "loop": True, "build": build_pack_open_loop, "group": "v1_music",
     "displayName": "SAM Pack Open Loop 30s", "description": "Steal a Manhwa Pack music v45: bright rising 30.0 s build for pack open and rebirth moments. Seamless loop, -16 LUFS."},
    {"slot": "ui_click", "file": "v1/ui_click.wav", "loop": False, "build": build_ui_click, "group": "v1_sfx",
     "displayName": "SAM UI Click v45", "description": "Steal a Manhwa Pack UI v45: crisp system window click, loudness matched."},
    {"slot": "ui_open", "file": "v1/ui_open.wav", "loop": False, "build": build_ui_open, "group": "v1_sfx",
     "displayName": "SAM UI Open v45", "description": "Steal a Manhwa Pack UI v45: window opens with a rising glass blip, loudness matched."},
    {"slot": "ui_close", "file": "v1/ui_close.wav", "loop": False, "build": build_ui_close, "group": "v1_sfx",
     "displayName": "SAM UI Close v45", "description": "Steal a Manhwa Pack UI v45: window closes with a falling glass blip, loudness matched."},
    {"slot": "ui_buy", "file": "v1/ui_buy.wav", "loop": False, "build": build_ui_buy, "group": "v1_sfx",
     "displayName": "SAM UI Buy v45", "description": "Steal a Manhwa Pack UI v45: bright rising purchase confirm chime, loudness matched."},
    {"slot": "ui_error", "file": "v1/ui_error.wav", "loop": False, "build": build_ui_error, "group": "v1_sfx",
     "displayName": "SAM UI Error v45", "description": "Steal a Manhwa Pack UI v45: short low double buzz for denied actions, loudness matched."},
    {"slot": "coin", "file": "v1/coin.wav", "loop": False, "build": build_coin, "group": "v1_sfx",
     "displayName": "SAM Coin v45", "description": "Steal a Manhwa Pack SFX v45: bright two-note coin pickup, loudness matched."},
    {"slot": "whoosh", "file": "v1/whoosh.wav", "loop": False, "build": build_whoosh, "group": "v1_sfx",
     "displayName": "SAM Whoosh v45", "description": "Steal a Manhwa Pack SFX v45: air whoosh for sprint start, loudness matched."},
    {"slot": "footstep", "file": "v1/footstep.wav", "loop": False, "build": build_footstep, "group": "v1_sfx",
     "displayName": "SAM Footstep v45", "description": "Steal a Manhwa Pack SFX v45: short soft footstep thump and scuff, loudness matched."},
    {"slot": "guardian_alarm", "file": "v1/guardian_alarm.wav", "loop": False, "build": build_guardian_alarm, "group": "v1_sfx",
     "displayName": "SAM Guardian Alarm v45", "description": "Steal a Manhwa Pack SFX v45: guardian wakes and chases. Low growl, rising alarm stabs and pulsing siren, loudness matched."},
    {"slot": "land", "file": "v1/land.wav", "loop": False, "build": build_land, "group": "v1_sfx",
     "displayName": "SAM Land v45", "description": "Steal a Manhwa Pack SFX v45: heavier landing thump for jump and fall landing, loudness matched."},
    {"slot": "card_lost", "file": "v1/card_lost.wav", "loop": False, "build": build_card_lost, "group": "v1_sfx",
     "displayName": "SAM Card Lost v45", "description": "Steal a Manhwa Pack SFX v45: guardian caught you. Impact thud and falling power-down glitch, loudness matched."},
    {"slot": "gate_locked", "file": "v1/gate_locked.wav", "loop": False, "build": build_gate_locked, "group": "v1_sfx",
     "displayName": "SAM Gate Locked v45", "description": "Steal a Manhwa Pack SFX v45: locked gate metallic clunk with a short denied buzz, loudness matched."},
    {"slot": "treadmill_loop", "file": "v1/treadmill_loop.wav", "loop": True, "build": build_treadmill_loop, "group": "v1_sfx",
     "displayName": "SAM Treadmill Loop v45", "description": "Steal a Manhwa Pack SFX v45: smooth belt loop with motor hum and slat ticks. Seamless 2.0 s loop, loudness matched."},
    {"slot": "hatch_Hum", "file": "hatch/card_hum_loop.wav", "loop": True, "build": build_hatch_hum, "group": "hatch",
     "displayName": "Hatch SFX v45 - Card Hum Loop", "description": "Steal a Manhwa Pack hatch v45: low buzzing energy bed loop, loudness matched."},
    {"slot": "hatch_Tick", "file": "hatch/tick.wav", "loop": False, "build": build_hatch_tick, "group": "hatch",
     "displayName": "Hatch SFX v45 - Tick", "description": "Steal a Manhwa Pack hatch v45: crisp system-window tick for each second, loudness matched."},
    {"slot": "hatch_Rattle", "file": "hatch/shake_rattle.wav", "loop": False, "build": build_hatch_rattle, "group": "hatch",
     "displayName": "Hatch SFX v45 - Shake Rattle", "description": "Steal a Manhwa Pack hatch v45: card shaking rattle with foil slaps, loudness matched."},
    {"slot": "hatch_Rip", "file": "hatch/rip_tear.wav", "loop": False, "build": build_hatch_rip, "group": "hatch",
     "displayName": "Hatch SFX v45 - Rip Tear", "description": "Steal a Manhwa Pack hatch v45: paper tearing build-up with a sharp snap, loudness matched."},
    {"slot": "hatch_Burst", "file": "hatch/burst.wav", "loop": False, "build": build_hatch_burst, "group": "hatch",
     "displayName": "Hatch SFX v45 - Burst", "description": "Steal a Manhwa Pack hatch v45: sub impact, explosion crack and a rising D-major bell chime, loudness matched."},
    {"slot": "hatch_Appear", "file": "hatch/character_appear.wav", "loop": False, "build": build_hatch_appear, "group": "hatch",
     "displayName": "Hatch SFX v45 - Character Appear", "description": "Steal a Manhwa Pack hatch v45: short heroic sting with whoosh, impact and glassy bells, loudness matched."},
]


def main() -> int:
    only = None
    args = sys.argv[1:]
    for i, a in enumerate(args):
        if a == "--only":
            only = set(args[i + 1:])
    os.makedirs(OUT_DIR, exist_ok=True)
    report = []
    failures = 0
    for spec in SOUNDS:
        if only and spec["slot"] not in only:
            continue
        t0 = time.time()
        samples, metrics = spec["build"]()
        path = os.path.join(OUT_DIR, spec["file"])
        os.makedirs(os.path.dirname(path), exist_ok=True)
        size = sy.write_wav(path, samples)
        dur = len(samples) / float(sy.SR)
        entry = {
            "slot": spec["slot"], "file": spec["file"], "loop": spec["loop"], "group": spec["group"],
            "displayName": spec["displayName"], "description": spec["description"],
            "durationSeconds": round(dur, 3), "fileSizeBytes": size, "metrics": metrics,
        }
        ok = dur <= MAX_SECONDS and size <= MAX_BYTES and metrics["peakDb"] <= -0.9
        entry["withinCaps"] = ok
        if not ok:
            failures += 1
        report.append(entry)
        print("%-16s %.3f s %8d B  peak %6.2f  rms %6.2f  LUFS %6.2f  %s  (%.1fs)" % (
            spec["slot"], dur, size, metrics["peakDb"], metrics["rmsDb"], metrics["lufs"],
            "OK" if ok else "FAIL", time.time() - t0), flush=True)
    if not only:
        with open(os.path.join(OUT_DIR, "build_report_v45.json"), "w", encoding="utf-8") as fh:
            json.dump({"sounds": report, "caps": {"maxSeconds": MAX_SECONDS, "maxBytes": MAX_BYTES},
                       "targets": {"musicLufs": MUSIC_LUFS, "effectRms": EFFECT_RMS}}, fh, indent=2)
            fh.write("\n")
    print("built %d sound(s) -> %s" % (len(report), OUT_DIR))
    return 1 if failures else 0


if __name__ == "__main__":
    raise SystemExit(main())
