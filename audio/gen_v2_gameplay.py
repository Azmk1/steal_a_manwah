"""Gameplay sounds and the Mythic victory jingle (v2)."""

from __future__ import annotations

import math

import synth_v2 as sy
from gen_v2_common import rough


def build_zone_gate_open():
    """Zone gate opens: low rumble, metal clunk, grinding slide, air rise, open chime, 1.6 s."""
    total = 1.6
    loop = sy.buf(total)
    sy.add_wave(loop, 0.0, 1.3, 52.0, "sine", gain=0.30, attack=0.05, decay=0.5, sustain=0.35, release=0.5)
    sy.add_wave(loop, 0.0, 1.2, 45.0, "tri", gain=0.12, attack=0.06, decay=0.6, sustain=0.3, release=0.5)
    sy.add_noise(loop, 0.0, 1.2, gain=0.22, attack=0.04, decay=0.45, color="pink", lp=140.0, fade_out=0.4, seed=3)
    # inharmonic metallic clunk
    for ratio, g, d in ((1.0, 0.22, 9.0), (1.74, 0.16, 12.0), (2.63, 0.12, 15.0), (4.1, 0.08, 20.0), (5.9, 0.05, 26.0)):
        sy.add_bell(loop, 0.03, 185.0 * ratio, 0.5, gain=g, partials=[(1.0, 1.0, 1.0)], decay=d)
    sy.add_noise(loop, 0.03, 0.09, gain=0.30, attack=0.001, decay=0.025, hp=700.0, lp=5000.0, seed=11)
    # grinding slide and rising air
    sy.add_whoosh(loop, 0.12, 0.85, 280.0, 950.0, q=1.4, gain=0.30, shape="swell", seed=17, curve=1.2)
    sy.add_whoosh(loop, 0.20, 1.10, 600.0, 4200.0, q=1.3, gain=0.20, shape="rise", seed=23, curve=2.2)
    # chain rattle ticks
    for k in range(8):
        t = 0.25 + 0.07 * k + 0.012 * ((k * 7) % 3)
        sy.add_noise(loop, t, 0.03, gain=0.10 + 0.012 * (k % 3), attack=0.0005, decay=0.007, hp=2500.0, seed=30 + k)
    # open confirm chime
    sy.add_bell(loop, 1.05, sy.f("A5"), 0.5, gain=0.13, partials=sy.GLASS_PARTIALS, decay=5.0)
    sy.add_bell(loop, 1.13, sy.f("E6"), 0.45, gain=0.11, partials=sy.GLASS_PARTIALS, decay=5.5)
    sy.add_reverb(loop, mix=0.16, decay=0.78, size=1.0, loop=False)
    return sy.master_shot(loop, peak=-2.2, tail_fade=0.06)


def build_pack_land():
    """Card pack tossed onto plot ground: soft whoosh, paper slap, flutter bounces, 0.52 s."""
    total = 0.52
    loop = sy.buf(total)
    sy.add_whoosh(loop, 0.0, 0.13, 1900.0, 520.0, q=1.1, gain=0.35, shape="fall", seed=5, curve=1.3)
    sy.add_noise(loop, 0.10, 0.09, gain=0.55, attack=0.001, decay=0.022, hp=1200.0, lp=6000.0, seed=9)
    sy.add_wave(loop, 0.10, 0.16, 120.0, "sine", gain=0.42, attack=0.002, decay=0.045, release=0.06, freq_end=70.0)
    sy.add_noise(loop, 0.21, 0.07, gain=0.22, attack=0.001, decay=0.018, hp=1500.0, lp=5500.0, seed=13)
    sy.add_noise(loop, 0.30, 0.08, gain=0.13, attack=0.001, decay=0.02, hp=1800.0, lp=6000.0, seed=17)
    sy.add_noise(loop, 0.37, 0.05, gain=0.06, attack=0.001, decay=0.015, hp=2000.0, lp=6000.0, seed=19)
    return sy.master_shot(loop, peak=-2.4, tail_fade=0.04)


def build_struggle_tick():
    """Pulling a card: short creaky stick-slip squeak with a paper tick, 0.17 s."""
    total = 0.17
    creak = sy.buf(total)
    sy.add_wave(creak, 0.005, 0.14, 92.0, "pulse", gain=0.5, attack=0.004, decay=0.07, sustain=0.5, release=0.03, freq_end=134.0)
    sy.add_wave(creak, 0.005, 0.14, 184.0, "tri", gain=0.2, attack=0.004, decay=0.06, sustain=0.4, release=0.03, freq_end=262.0)
    b1 = sy.bandpass(creak, 640.0, 2.2)
    b2 = sy.bandpass(creak, 1650.0, 2.6)
    loop = sy.buf(total)
    for i in range(len(loop)):
        t = i / sy.SR
        am = 0.62 + 0.38 * math.sin(sy.TWO_PI * 46.0 * t)
        loop[i] = (0.9 * b1[i] + 0.6 * b2[i] + 0.12 * creak[i]) * am
    sy.add_noise(loop, 0.0, 0.025, gain=0.22, attack=0.0005, decay=0.006, hp=1800.0, lp=6000.0, seed=7)
    return sy.master_shot(loop, peak=-3.2, head_fade=0.002, tail_fade=0.02)


def build_guardian_growl():
    """Guardian wakes: 3.0 s low growl with sub rumble, rough saw, breath and a short snarl."""
    total = 3.0
    loop = sy.buf(total)
    # sub rumble
    sy.add_wave(loop, 0.0, 2.92, 50.0, "sine", gain=0.26, attack=0.40, decay=1.2, sustain=0.85, release=1.0, freq_end=43.0)
    # rough saw core with amplitude roughness
    core = sy.buf(total)
    sy.add_wave(core, 0.0, 2.9, 68.0, "saw", gain=0.34, attack=0.42, decay=1.2, sustain=0.85, release=0.95, freq_end=56.0, detune_cents=6)
    sy.add_wave(core, 0.0, 2.9, 68.0, "saw", gain=0.32, attack=0.45, decay=1.2, sustain=0.85, release=0.95, freq_end=56.0, detune_cents=-8)
    sy.add_wave(core, 0.0, 2.9, 34.0, "square", gain=0.20, attack=0.42, decay=1.0, sustain=0.8, release=0.95, freq_end=29.0)
    rough(core, rate=29.0, depth=0.62)
    core_lp = sy.lowpass(core, 430.0, 0.9)
    core_bp = sy.bandpass(core, 330.0, 1.2)
    sy.mix_into(loop, core_lp, 1.0)
    sy.mix_into(loop, core_bp, 0.95)
    # breath noise
    breath = sy.buf(total)
    sy.add_noise(breath, 0.05, 2.75, gain=0.30, attack=0.40, decay=0.9, hold=0.8, color="pink", lp=900.0, hp=120.0, fade_out=0.95, seed=5)
    rough(breath, rate=29.0, depth=0.55, phase=0.6)
    sy.mix_into(loop, sy.lowpass(breath, 1400.0, 0.7), 0.90)
    # snarl peak around 1.2-2.0 s
    snarl = sy.buf(total)
    sy.add_wave(snarl, 0.55, 1.0, 88.0, "saw", gain=0.16, attack=0.35, decay=0.5, sustain=0.8, release=0.3, freq_end=122.0)
    sy.add_wave(snarl, 1.50, 1.05, 122.0, "saw", gain=0.16, attack=0.04, decay=0.5, sustain=0.75, release=0.55, freq_end=84.0)
    rough(snarl, rate=41.0, depth=0.45, phase=0.3)
    snarl = sy.bandpass(snarl, 760.0, 1.4)
    sy.mix_into(loop, snarl, 1.05)
    loop = sy.soft_sat(loop, 1.4)
    loop = sy.lowpass(loop, 3200.0, 0.7)
    return sy.master_shot(loop, peak=-2.6, head_fade=0.005, tail_fade=0.08)


def build_ui_toggle():
    """UI toggle: soft two-tone tick with a small click, 0.11 s."""
    total = 0.11
    loop = sy.buf(total)
    sy.add_noise(loop, 0.0, 0.012, gain=0.30, attack=0.0004, decay=0.003, hp=2500.0, lp=7000.0, seed=3)
    sy.add_wave(loop, 0.0, 0.085, 820.0, "sine", gain=0.55, attack=0.002, decay=0.022, release=0.035, freq_end=1180.0)
    sy.add_wave(loop, 0.0, 0.06, 410.0, "tri", gain=0.22, attack=0.002, decay=0.018, release=0.025, freq_end=590.0)
    return sy.master_shot(loop, peak=-4.0, tail_fade=0.02)


def build_mythic_victory():
    """Mythic hatch victory: soft 6.0 s harp/bell jingle in D major with warm pad and choir."""
    total = 6.0
    beat = 0.625  # 96 BPM
    loop = sy.buf(total)
    mel = ((0.0, 0.5, "A4"), (0.5, 0.5, "D5"), (1.0, 1.0, "F#5"), (2.0, 0.5, "E5"), (2.5, 0.5, "D5"), (3.0, 1.0, "B4"),
           (4.0, 0.5, "D5"), (4.5, 0.5, "G5"), (5.0, 1.0, "B5"), (6.0, 0.5, "A5"), (6.5, 0.5, "F#5"), (7.0, 0.5, "A5"), (7.5, 1.5, "D6"))
    for b, d, name in mel:
        t = 0.12 + b * beat
        dur = min(d * beat * 1.5, 2.0)
        fr = sy.f(name)
        sy.add_bell(loop, t, fr, dur + 0.6, gain=0.24, partials=sy.HARP_PARTIALS, decay=1.4, attack=0.008)
        sy.add_bell(loop, t, fr, dur + 0.6, gain=0.08, partials=sy.GLASS_PARTIALS, decay=1.9)
    chords = ((0.0, 2.0, ["D3", "A3", "D4", "F#4"]), (2.0, 2.0, ["B2", "F#3", "A3", "D4"]),
              (4.0, 2.0, ["G2", "D3", "B3", "D4"]), (6.0, 2.6, ["D3", "A3", "D4", "F#4", "A4"]))
    pad = sy.buf(total)
    for b, d, notes in chords:
        t = 0.12 + b * beat
        dur = d * beat + 0.10
        for name in notes:
            fr = sy.f(name)
            for dt in (-6, 6):
                sy.add_wave(pad, t, dur, fr, "saw", gain=0.045, attack=0.22, decay=0.9, sustain=0.60, release=0.45, detune_cents=dt)
            sy.add_wave(pad, t, dur, fr, "tri", gain=0.050, attack=0.20, decay=0.9, sustain=0.60, release=0.45)
    pad = sy.lowpass(pad, 1900.0)
    sy.mix_into(loop, pad, 1.0)
    ch = sy.buf(total)
    for name, g, b, d in (("D5", 0.070, 0.0, 8.0), ("A5", 0.055, 0.0, 8.0), ("F#5", 0.050, 6.0, 2.6)):
        sy.add_wave(ch, 0.12 + b * beat, min(d * beat + 0.4, total - 0.12 - b * beat), sy.f(name), "glass", gain=g, attack=0.6, decay=1.2, sustain=0.6, release=1.0, vib_cents=8.0, vib_rate=4.8)
    ch = sy.lowpass(ch, 2600.0)
    sy.mix_into(loop, ch, 1.0)
    sy.add_wave(loop, 0.12 + 6.0 * beat, 1.75, sy.f("D2"), "sine", gain=0.16, attack=0.25, decay=1.3, sustain=0.4, release=1.0)
    for k, name in enumerate(("D6", "F#6", "A6", "D7")):
        sy.add_bell(loop, 0.12 + (7.5 + 0.25 * (k + 1)) * beat, sy.f(name), 1.0, gain=0.05 - 0.006 * k, partials=sy.GLASS_PARTIALS, decay=3.2)
    sy.add_reverb(loop, mix=0.33, decay=0.84, size=1.25, loop=False, pre_ms=18.0)
    return sy.master_shot(loop, peak=-4.5, head_fade=0.004, tail_fade=0.6)
