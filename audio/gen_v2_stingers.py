"""Stinger sounds (v2): hatch_rare, hatch_epic, hatch_legendary, rebirth, level_up."""

from __future__ import annotations

import synth_v2 as sy


def build_hatch_rare():
    """Rare (blue): clean crystalline three-note rise with a glassy bed, 2.2 s."""
    total = 2.2
    loop = sy.buf(total)
    sy.add_whoosh(loop, 0.0, 0.42, 900.0, 5200.0, q=1.2, gain=0.16, shape="swell", seed=3)
    sy.add_bell(loop, 0.04, sy.f("E5"), 1.9, gain=0.30, partials=sy.GLASS_PARTIALS, decay=2.2)
    sy.add_bell(loop, 0.17, sy.f("B5"), 1.8, gain=0.26, partials=sy.GLASS_PARTIALS, decay=2.4)
    sy.add_bell(loop, 0.31, sy.f("F#6"), 1.7, gain=0.22, partials=sy.GLASS_PARTIALS, decay=2.8)
    sy.add_bell(loop, 0.50, sy.f("B5"), 1.5, gain=0.14, partials=sy.BELL_PARTIALS, decay=2.8)
    sy.add_bell(loop, 0.68, sy.f("E6"), 1.3, gain=0.11, partials=sy.BELL_PARTIALS, decay=3.0)
    bed = sy.buf(total)
    for name, g in (("E3", 0.11), ("B3", 0.08), ("E4", 0.12), ("B4", 0.10), ("E5", 0.10), ("F#5", 0.08), ("B5", 0.06)):
        sy.add_wave(bed, 0.05, 1.75, sy.f(name), "glass", gain=g, attack=0.12, decay=0.9, sustain=0.45, release=0.7)
    bed = sy.lowpass(bed, 3800.0)
    sy.mix_into(loop, bed, 1.0)
    sy.add_noise(loop, 0.55, 1.4, gain=0.035, attack=0.3, decay=0.5, hp=6000.0, fade_out=0.6, seed=9)
    sy.add_delay(loop, 0.16, feedback=0.34, mix=0.20, taps=4, loop=False)
    sy.add_reverb(loop, mix=0.22, decay=0.80, size=1.0, loop=False)
    return sy.master_shot(loop, peak=-2.0, tail_fade=0.12)


def build_hatch_epic():
    """Epic (purple): low boom, rising pluck arpeggio, C minor to C major swell, 3.0 s."""
    total = 3.0
    loop = sy.buf(total)
    sy.add_impact(loop, 0.0, gain=0.42, f_hi=95.0, f_lo=38.0, amp_tau=0.35, noise_gain=0.25, noise_lp=500.0)
    sy.add_whoosh(loop, 0.0, 0.9, 500.0, 4200.0, q=1.3, gain=0.16, shape="rise", seed=5, curve=1.8)
    arp = (("C4", 0.06, 0.24), ("G4", 0.16, 0.24), ("C5", 0.26, 0.24), ("Eb5", 0.36, 0.24),
           ("G5", 0.46, 0.26), ("Bb5", 0.57, 0.28), ("C6", 0.70, 0.32), ("Eb6", 0.82, 0.26))
    for name, t, g in arp:
        sy.add_bell(loop, t, sy.f(name), 1.2, gain=g, partials=sy.PLUCK_PARTIALS, decay=3.4)
        sy.add_bell(loop, t, sy.f(name), 1.2, gain=g * 0.35, partials=sy.GLASS_PARTIALS, decay=2.6)
    bed = sy.buf(total)
    chords = ((0.0, 0.72, ["C3", "G3", "C4", "Eb4"]), (0.72, 0.70, ["Ab2", "Eb3", "Ab3", "C4"]),
              (1.42, 0.68, ["Eb3", "Bb3", "Eb4", "G4"]), (2.10, 0.80, ["C3", "G3", "C4", "E4", "G4"]))
    for t, d, notes in chords:
        for name in notes:
            for dt in (7, -7):
                sy.add_wave(bed, t, d + 0.14, sy.f(name), "saw", gain=0.105, attack=0.06, decay=0.8, sustain=0.6, release=0.20, detune_cents=dt)
    bed = sy.lowpass(bed, 2400.0)
    sy.mix_into(loop, bed, 1.0)
    sy.add_noise(loop, 1.0, 1.8, gain=0.04, attack=0.4, decay=0.6, hp=5000.0, fade_out=0.8, seed=13)
    sy.add_bell(loop, 2.15, sy.f("C7"), 0.8, gain=0.06, partials=sy.GLASS_PARTIALS, decay=5.0)
    sy.add_delay(loop, 0.19, feedback=0.36, mix=0.20, taps=4, loop=False)
    sy.add_reverb(loop, mix=0.26, decay=0.82, size=1.15, loop=False)
    return sy.master_shot(loop, peak=-1.8, tail_fade=0.15)


def build_hatch_legendary():
    """Legendary (gold): impact, brass fanfare, wide D major chord, bell cascade, 3.6 s."""
    total = 3.6
    loop = sy.buf(total)
    sy.add_impact(loop, 0.0, gain=0.50, f_hi=100.0, f_lo=36.0, amp_tau=0.5, noise_gain=0.35, noise_lp=650.0)
    sy.add_whoosh(loop, 0.0, 0.6, 800.0, 6000.0, q=1.2, gain=0.16, shape="rise", seed=7, curve=1.6)
    fan = (("D4", 0.08, 0.30), ("A4", 0.20, 0.34), ("D5", 0.32, 0.38), ("F#5", 0.46, 0.42), ("A5", 0.60, 0.46), ("D6", 0.76, 0.50))
    for name, t, g in fan:
        fr = sy.f(name)
        sy.add_bell(loop, t, fr, 1.0, gain=g * 0.5, partials=sy.PLUCK_PARTIALS, decay=2.8)
        sy.add_wave(loop, t, 0.45, fr, "brass", gain=g * 0.34, attack=0.02, decay=0.3, sustain=0.7, release=0.12)
        sy.add_wave(loop, t, 0.45, fr, "saw", gain=g * 0.22, attack=0.02, decay=0.3, sustain=0.65, release=0.12, detune_cents=6)
    chord = sy.buf(total)
    for name, g in (("D3", 0.16), ("A3", 0.15), ("D4", 0.15), ("F#4", 0.13), ("A4", 0.12), ("D5", 0.10), ("F#5", 0.07)):
        for dt in (-7, 0, 7):
            sy.add_wave(chord, 0.62, 2.1, sy.f(name), "saw", gain=g * 0.42, attack=0.16, decay=1.2, sustain=0.55, release=1.0, detune_cents=dt)
    chord = sy.lowpass(chord, 2700.0)
    sy.mix_into(loop, chord, 1.0)
    for k, name in enumerate(("D6", "F#6", "A6", "D7", "A6", "F#6", "A6", "D7")):
        sy.add_bell(loop, 0.9 + 0.11 * k, sy.f(name), 1.6, gain=0.085 - 0.005 * k, partials=sy.GLASS_PARTIALS, decay=2.2)
    sy.add_noise(loop, 0.9, 2.2, gain=0.045, attack=0.5, decay=0.6, hp=5500.0, fade_out=1.0, seed=11)
    sy.add_delay(loop, 0.21, feedback=0.34, mix=0.18, taps=4, loop=False)
    sy.add_reverb(loop, mix=0.30, decay=0.84, size=1.25, loop=False)
    return sy.master_shot(loop, peak=-1.5, tail_fade=0.2)


def build_rebirth():
    """Rebirth: big swelling sus4 chord that opens into C major add9 at 2.05 s, 3.8 s."""
    total = 3.8
    loop = sy.buf(total)
    peak_t = 2.05
    n_pk = int(peak_t * sy.SR)
    pre = sy.buf(total)
    for name, g in (("C3", 0.16), ("G3", 0.15), ("C4", 0.15), ("F4", 0.13), ("G4", 0.12), ("C5", 0.09), ("F5", 0.07)):
        for dt in (-8, 0, 8):
            sy.add_wave(pre, 0.0, peak_t, sy.f(name), "saw", gain=g * 0.5, attack=peak_t, decay=0.0, sustain=1.0, release=0.03, detune_cents=dt)
    dark = sy.lowpass(pre, 1800.0)
    bright = sy.lowpass(pre, 5200.0)
    for i in range(n_pk):
        u = i / n_pk
        gg = u ** 2.4
        loop[i] += dark[i] * gg * (1.0 - 0.75 * u) + bright[i] * 0.45 * gg * u
    res = sy.buf(total)
    for name, g in (("C3", 0.17), ("G3", 0.16), ("C4", 0.16), ("E4", 0.15), ("G4", 0.13), ("D5", 0.10), ("E5", 0.08), ("G5", 0.06)):
        fr = sy.f(name)
        for dt in (-7, 0, 7):
            sy.add_wave(res, peak_t, 1.55, fr, "saw", gain=g * 0.42, attack=0.025, decay=1.1, sustain=0.42, release=1.0, detune_cents=dt)
        for dt in (-5, 5):
            sy.add_wave(res, peak_t, 1.55, fr, "brass", gain=g * 0.20, attack=0.03, decay=1.0, sustain=0.40, release=0.9, detune_cents=dt)
    res = sy.lowpass(res, 3400.0)
    sy.mix_into(loop, res, 1.0)
    ch = sy.buf(total)
    for name, g in (("C5", 0.12), ("E5", 0.10), ("G5", 0.09), ("C6", 0.06)):
        sy.add_wave(ch, peak_t, 1.5, sy.f(name), "glass", gain=g, attack=0.12, decay=0.9, sustain=0.40, release=1.0)
    ch = sy.lowpass(ch, 4200.0)
    sy.mix_into(loop, ch, 1.0)
    sy.add_whoosh(loop, 0.0, peak_t, 260.0, 6500.0, q=1.4, gain=0.30, shape="rise", seed=9, curve=2.6)
    sy.add_noise(loop, 0.0, peak_t, gain=0.12, attack=peak_t, decay=0.0, color="pink", hp=200.0, lp=5000.0, seed=15)
    sy.add_impact(loop, peak_t, gain=0.55, f_hi=95.0, f_lo=36.0, amp_tau=0.55, noise_gain=0.40, noise_lp=900.0)
    for k, name in enumerate(("C6", "E6", "G6", "C7", "G6", "E6", "G6", "C7")):
        sy.add_bell(loop, peak_t + 0.05 + 0.09 * k, sy.f(name), 1.2, gain=0.075 - 0.004 * k, partials=sy.GLASS_PARTIALS, decay=3.0)
    sy.add_delay(loop, 0.22, feedback=0.32, mix=0.16, taps=4, loop=False)
    sy.add_reverb(loop, mix=0.28, decay=0.84, size=1.2, loop=False)
    return sy.master_shot(loop, peak=-1.6, tail_fade=0.2)


def build_level_up():
    """Level up: quick bright C major arpeggio with a warm pad, 2.1 s."""
    total = 2.1
    loop = sy.buf(total)
    for k, (name, t) in enumerate((("C5", 0.0), ("E5", 0.085), ("G5", 0.17), ("C6", 0.255), ("E6", 0.35))):
        fr = sy.f(name)
        g = 0.26 + 0.02 * k
        sy.add_bell(loop, t, fr, 1.3, gain=g, partials=sy.PLUCK_PARTIALS, decay=2.6)
        sy.add_bell(loop, t, fr, 1.3, gain=g * 0.5, partials=sy.GLASS_PARTIALS, decay=2.2)
    pad = sy.buf(total)
    for name, g in (("C4", 0.14), ("G4", 0.12), ("E5", 0.10), ("G5", 0.07)):
        fr = sy.f(name)
        sy.add_wave(pad, 0.12, 1.1, fr, "tri", gain=g, attack=0.14, decay=0.8, sustain=0.5, release=0.7)
        sy.add_wave(pad, 0.12, 1.1, fr, "saw", gain=g * 0.4, attack=0.14, decay=0.8, sustain=0.45, release=0.7, detune_cents=6)
    pad = sy.lowpass(pad, 3000.0)
    sy.mix_into(loop, pad, 1.0)
    sy.add_bell(loop, 0.62, sy.f("G6"), 0.9, gain=0.07, partials=sy.GLASS_PARTIALS, decay=4.0)
    sy.add_bell(loop, 0.74, sy.f("C7"), 0.8, gain=0.05, partials=sy.GLASS_PARTIALS, decay=4.5)
    sy.add_delay(loop, 0.14, feedback=0.30, mix=0.18, taps=4, loop=False)
    sy.add_reverb(loop, mix=0.20, decay=0.80, size=1.0, loop=False)
    return sy.master_shot(loop, peak=-2.0, tail_fade=0.15)
