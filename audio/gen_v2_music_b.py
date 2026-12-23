"""Zone music loops p3 and p4 (v2)."""

from __future__ import annotations

import synth_v2 as sy
from gen_v2_common import MASTER_LUFS, MASTER_PEAK_DB, apply_pump

# --------------------------------------------------------------------------
# p3 - Wind Breaker: fast bike courier city energy (174 BPM, G minor, 21 bars)
# --------------------------------------------------------------------------

_P3_CHORDS = {
    "Gm": {"bass": "G1", "stab": ["G3", "Bb3", "D4", "G4"], "arp": ["G4", "Bb4", "D5", "G5", "Bb5"], "pad": ["G2", "D3", "Bb3", "D4"]},
    "Eb": {"bass": "Eb2", "stab": ["Eb3", "G3", "Bb3", "Eb4"], "arp": ["Eb4", "G4", "Bb4", "Eb5", "G5"], "pad": ["Eb2", "Bb2", "G3", "Bb3"]},
    "Bb": {"bass": "Bb1", "stab": ["F3", "Bb3", "D4", "F4"], "arp": ["F4", "Bb4", "D5", "F5", "Bb5"], "pad": ["Bb2", "F3", "Bb3", "D4"]},
    "F": {"bass": "F2", "stab": ["F3", "A3", "C4", "F4"], "arp": ["F4", "A4", "C5", "F5", "A5"], "pad": ["F2", "C3", "A3", "C4"]},
}
_P3_PROG = ["Gm", "Eb", "Bb", "F"]


def build_zone_p3():
    bars = 21
    bpm = 174.0
    beat = 60.0 / bpm
    step = beat / 4.0
    total = bars * 4 * beat
    loop = sy.buf(total)
    bass, drums, stabs, arp, pad, air, siren = (sy.buf(total) for _ in range(7))
    kick_times: list[float] = []

    for bar in range(bars):
        chord = _P3_CHORDS[_P3_PROG[0 if bar == 20 else bar % 4]]
        t0 = bar * 4 * beat
        root = sy.f(chord["bass"])
        fill = bar == 20
        if not fill:
            # reese-style bass: detuned saws plus sub sine
            for st, semi, dur_steps, vel in ((0, 0, 2.6, 1.0), (3, 0, 1.0, 0.8), (6, 12, 1.3, 0.85),
                                             (8, 0, 2.4, 1.0), (11, 0, 1.0, 0.8), (14, 12 if bar % 2 else 7, 1.4, 0.85)):
                fr = root * (2.0 ** (semi / 12.0))
                d = dur_steps * step
                sy.add_wave(bass, t0 + st * step, d, fr, "saw", gain=0.22 * vel, attack=0.004, decay=0.7, sustain=0.8, release=0.05, detune_cents=13, loop=True)
                sy.add_wave(bass, t0 + st * step, d, fr, "saw", gain=0.22 * vel, attack=0.004, decay=0.7, sustain=0.8, release=0.05, detune_cents=-13, loop=True)
                sy.add_wave(bass, t0 + st * step, d, fr, "sine", gain=0.26 * vel, attack=0.006, decay=0.7, sustain=0.85, release=0.05, loop=True)
            kicks = [0, 10] + ([14] if bar % 4 == 3 else [])
            for st in kicks:
                kick_times.append(t0 + st * step)
                sy.add_kick(drums, t0 + st * step, gain=0.62 if st != 14 else 0.46, f_hi=128.0, f_lo=52.0, pitch_tau=0.024, amp_tau=0.115, click=0.3, drive=1.85, loop=True)
            for st in (4, 12):
                sy.add_snare(drums, t0 + st * step, gain=0.40, tone=205.0, tone_tau=0.045, noise_tau=0.085, noise_hp=1400.0, noise_lp=8500.0, seed=5 + bar, loop=True)
            sy.add_snare(drums, t0 + 7 * step, gain=0.10, tone=205.0, tone_tau=0.03, noise_tau=0.045, seed=33 + bar, loop=True)
            for k in range(8):
                sy.add_hat(drums, t0 + k * 2 * step, gain=0.085 if k % 2 == 0 else 0.05, tau=0.018, hp=8000.0, seed=3 + k, loop=True)
            sy.add_hat(drums, t0 + 14 * step, gain=0.07, tau=0.07, hp=7000.0, seed=19 + bar, loop=True)
            for st in range(16):
                g = 0.040 if st % 4 == 0 else (0.026 if st % 2 == 0 else 0.015)
                sy.add_shaker(drums, t0 + st * step, gain=g, attack=0.006, tau=0.022, center=6200.0, seed=50 + st + bar, loop=True)
            stab_steps = (2, 7, 13)
        else:
            # fill bar: sustained root, snare roll, descending toms
            sy.add_wave(bass, t0, 4 * beat * 0.97, root, "saw", gain=0.25, attack=0.004, decay=0.8, sustain=0.8, release=0.06, detune_cents=13, loop=True)
            sy.add_wave(bass, t0, 4 * beat * 0.97, root, "saw", gain=0.25, attack=0.004, decay=0.8, sustain=0.8, release=0.06, detune_cents=-13, loop=True)
            sy.add_wave(bass, t0, 4 * beat * 0.97, root, "sine", gain=0.30, attack=0.006, decay=0.8, sustain=0.85, release=0.06, loop=True)
            for st in (0, 8):
                kick_times.append(t0 + st * step)
                sy.add_kick(drums, t0 + st * step, gain=0.60 if st == 0 else 0.50, f_hi=128.0, f_lo=52.0, pitch_tau=0.024, amp_tau=0.115, click=0.3, drive=1.85, loop=True)
            for k, st in enumerate((0, 2, 4, 6)):
                sy.add_snare(drums, t0 + st * step, gain=0.18 + 0.07 * k, tone=205.0, tone_tau=0.045, noise_tau=0.06, noise_hp=1400.0, noise_lp=8500.0, seed=71 + k, loop=True)
            for st, fr, g in ((8, 150.0, 0.28), (10, 118.0, 0.30), (12, 95.0, 0.32), (14, 76.0, 0.34)):
                sy.add_tom(drums, t0 + st * step, gain=g, freq=fr, drop=0.72, amp_tau=0.2, pitch_tau=0.06, loop=True)
            sy.add_hat(drums, t0 + 14 * step, gain=0.07, tau=0.09, hp=7000.0, seed=90, loop=True)
            stab_steps = (2, 7, 10)
        # supersaw chord stabs
        for st in stab_steps:
            t_st = t0 + st * step
            for name in chord["stab"]:
                fr = sy.f(name)
                for dt in (-9, 0, 9):
                    sy.add_wave(stabs, t_st, 0.24, fr, "bright", gain=0.070, attack=0.004, decay=0.085, sustain=0.28, release=0.06, detune_cents=dt, loop=True)
        # bright 16th arpeggio (enters after the first bar)
        if bar >= 1:
            tones = [sy.f(n) for n in chord["arp"]]
            pat = (0, 1, 2, 3, 4, 3, 2, 3, 2, 1, 2, 3, 2, 1, 2, 1)
            for k in range(16):
                g = 0.100 if k % 4 == 0 else 0.075
                sy.add_bell(arp, t0 + k * step, tones[pat[k]], 0.26, gain=g, partials=sy.PLUCK_PARTIALS, decay=10.0, loop=True)
        # airy pad
        for name in chord["pad"]:
            for dt in (-8, 8):
                sy.add_wave(pad, t0, 4 * beat * 1.0, sy.f(name), "saw", gain=0.062, attack=0.18, decay=0.6, sustain=0.8, release=0.3, detune_cents=dt, loop=True)
        # city wind swells at each 4-bar turn
        if bar % 4 == 0:
            sy.add_whoosh(air, t0, 1.4, 700.0, 2600.0, q=1.2, gain=0.17, shape="swell", seed=13 + bar, loop=True, curve=1.6)
            sy.add_noise(air, t0, 1.6, gain=0.07, attack=0.6, decay=0.45, color="pink", hp=900.0, fade_out=0.5, seed=29 + bar, loop=True)
    # distant siren-like reed glide on the third and fifth phrase turns
    for bar0, b, d, n0, n1 in ((8, 0.0, 2.6, "D5", "C5"), (16, 2.0, 2.2, "C5", "Bb4")):
        sy.add_wave(siren, (bar0 * 4 + b) * beat, d * beat, sy.f(n0), "reed", gain=0.10, attack=0.12, decay=0.6, sustain=0.82, release=0.3,
                    freq_end=sy.f(n1), vib_cents=18.0, vib_rate=5.4, vib_delay=0.15, loop=True)

    bass = sy.lowpass(bass, 640.0, 0.9, loop=True)
    bass = sy.soft_sat(bass, 1.6)
    bass = sy.lowpass(bass, 760.0, 0.7, loop=True)
    apply_pump(bass, kick_times, depth=0.34, tau=0.065, loop=True)
    pad = sy.lowpass(pad, 1500.0, 0.7, loop=True)
    apply_pump(pad, kick_times, depth=0.30, tau=0.075, loop=True)
    sy.add_reverb(pad, 0.16, 0.78, 4200.0, 1.0, loop=True)
    drums = sy.soft_sat(drums, 1.2)
    stabs = sy.lowpass(stabs, 3600.0, 0.7, loop=True)
    sy.add_reverb(stabs, 0.16, 0.78, 4500.0, 1.0, loop=True)
    sy.add_delay(arp, 1.5 * beat, 0.35, 0.22, 5, loop=True)
    sy.add_reverb(arp, 0.16, 0.78, 4600.0, 1.0, loop=True)
    air = sy.lowpass(air, 5000.0, 0.7, loop=True)
    sy.add_reverb(air, 0.24, 0.80, 4500.0, 1.1, loop=True)
    siren = sy.lowpass(siren, 1900.0, 0.7, loop=True)
    sy.add_delay(siren, 1.5 * beat, 0.35, 0.25, 4, loop=True)
    sy.add_reverb(siren, 0.30, 0.82, 3800.0, 1.2, loop=True)
    for bus in (bass, drums, stabs, arp, pad, air, siren):
        sy.mix_into(loop, bus, 1.0)
    return sy.master_loop(loop, MASTER_PEAK_DB, MASTER_LUFS)


# --------------------------------------------------------------------------
# p4 - Noblesse: dark noble, strings, slow (68 BPM, D minor, 8 bars)
# --------------------------------------------------------------------------

_P4_CHORDS = {
    "Dm": {"root": "D2", "ost": ["D3", "A3", "D4", "F4", "A4", "F4", "D4", "A3"], "choir": ["D3", "A3", "D4", "F4"],
           "harp": ["D5", "A5", "D6", "F6", "A6", "F6", "D6", "A5"]},
    "Bb": {"root": "Bb1", "ost": ["Bb2", "F3", "Bb3", "D4", "F4", "D4", "Bb3", "F3"], "choir": ["Bb2", "F3", "Bb3", "D4"],
           "harp": ["Bb4", "F5", "Bb5", "D6", "F6", "D6", "Bb5", "F5"]},
    "Gm": {"root": "G1", "ost": ["G2", "D3", "G3", "Bb3", "D4", "Bb3", "G3", "D3"], "choir": ["G2", "D3", "G3", "Bb3"],
           "harp": ["G4", "D5", "G5", "Bb5", "D6", "Bb5", "G5", "D5"]},
    "A": {"root": "A1", "ost": ["A2", "E3", "A3", "C#4", "E4", "C#4", "A3", "E3"], "choir": ["A2", "E3", "A3", "C#4"],
          "harp": ["A4", "E5", "A5", "C#6", "E6", "C#6", "A5", "E5"]},
}
_P4_PROG = ["Dm", "Bb", "Gm", "A"]
_P4_MELODY = [
    (0.0, 2.0, "A4"), (2.0, 2.0, "D5"),
    (4.0, 1.5, "F5"), (5.5, 0.5, "E5"), (6.0, 2.0, "D5"),
    (8.0, 2.0, "Bb4"), (10.0, 1.0, "D5"), (11.0, 1.0, "G5"),
    (12.0, 2.0, "E5"), (14.0, 1.0, "C#5"), (15.0, 1.0, "E5"),
    (16.0, 2.0, "F5"), (18.0, 2.0, "A5"),
    (20.0, 1.5, "G5"), (21.5, 0.5, "F5"), (22.0, 2.0, "D5"),
    (24.0, 1.0, "Bb5"), (25.0, 1.0, "A5"), (26.0, 1.0, "G5"), (27.0, 1.0, "F5"),
    (28.0, 2.0, "E5"), (30.0, 1.0, "A4"), (31.0, 1.0, "C#5"),
]


def build_zone_p4():
    bars = 8
    bpm = 68.0
    beat = 60.0 / bpm
    eighth = beat / 2.0
    total = bars * 4 * beat
    loop = sy.buf(total)
    ost, lead, choir, drone, perc, harp = (sy.buf(total) for _ in range(6))

    for bar in range(bars):
        chord = _P4_CHORDS[_P4_PROG[bar % 4]]
        t0 = bar * 4 * beat
        # string ostinato in eighths
        for k, name in enumerate(chord["ost"]):
            t = t0 + k * eighth
            vel = 1.0 if k in (0, 4) else (0.76 if k in (1, 5) else 0.86)
            d = eighth * 0.92
            fr = sy.f(name)
            sy.add_wave(ost, t, d, fr, "saw", gain=0.092 * vel, attack=0.03, decay=0.5, sustain=0.88, release=0.12, detune_cents=8, loop=True)
            sy.add_wave(ost, t, d, fr, "saw", gain=0.092 * vel, attack=0.03, decay=0.5, sustain=0.88, release=0.12, detune_cents=-8, loop=True)
            if bar >= 4:
                sy.add_wave(ost, t, d, fr * 2.0, "saw", gain=0.048 * vel, attack=0.03, decay=0.5, sustain=0.85, release=0.12, detune_cents=4, loop=True)
        # choir pad
        for name in chord["choir"]:
            for dt in (-6, 6):
                sy.add_wave(choir, t0, 4 * beat * 1.01, sy.f(name), "reed", gain=0.070, attack=0.30, decay=0.0, sustain=1.0, release=0.5,
                            detune_cents=dt, lfo_rate=4.6, lfo_depth=0.12, loop=True)
        # deep drone: saw plus sub sine an octave below
        root = sy.f(chord["root"])
        sy.add_wave(drone, t0, 4 * beat * 1.0, root, "saw", gain=0.11, attack=0.25, decay=0.0, sustain=1.0, release=0.5, loop=True)
        sy.add_wave(drone, t0, 4 * beat * 1.0, root * 0.5, "sine", gain=0.14, attack=0.25, decay=0.0, sustain=1.0, release=0.5, loop=True)
        # harp sparkle in the second half
        if bar >= 4:
            for k, name in enumerate(chord["harp"]):
                g = 0.062 if k in (0, 4) else 0.048
                sy.add_bell(harp, t0 + k * eighth, sy.f(name), 0.9, gain=g, partials=sy.GLASS_PARTIALS, decay=4.2, loop=True)

    # noble violin melody
    for b, d, name in _P4_MELODY:
        t = b * beat
        dur = d * beat * 0.97
        fr = sy.f(name)
        for dt, g in ((0, 0.082), (9, 0.060), (-9, 0.060)):
            sy.add_wave(lead, t, dur, fr, "saw", gain=g, attack=0.11, decay=0.9, sustain=0.82, release=0.30,
                        detune_cents=dt, vib_cents=11.0, vib_rate=5.2, vib_delay=0.22, loop=True)

    # timpani / low hits
    def timp(t: float, name: str, gain: float) -> None:
        sy.add_tom(perc, t, gain=gain, freq=sy.f(name), drop=0.86, amp_tau=0.55, pitch_tau=0.12, drive=1.2, loop=True)

    timp(0.0, "D2", 0.36)
    timp(8 * beat, "G2", 0.22)
    timp(14 * beat, "A2", 0.20)
    timp(16 * beat, "D2", 0.36)
    timp(26 * beat, "A2", 0.14)
    timp(28 * beat, "A2", 0.18)
    timp(29 * beat, "A2", 0.22)
    timp(30 * beat, "A2", 0.26)
    timp(31 * beat, "A2", 0.30)

    ost = sy.lowpass(ost, 2000.0, 0.8, loop=True)
    ost = sy.soft_sat(ost, 1.15)
    sy.add_reverb(ost, 0.20, 0.82, 4000.0, 1.15, loop=True)
    lead = sy.lowpass(lead, 3400.0, 0.75, loop=True)
    sy.add_reverb(lead, 0.30, 0.84, 4200.0, 1.2, loop=True)
    choir = sy.lowpass(choir, 1300.0, 0.7, loop=True)
    sy.add_reverb(choir, 0.25, 0.82, 3600.0, 1.2, loop=True)
    drone = sy.lowpass(drone, 280.0, 0.7, loop=True)
    sy.add_reverb(perc, 0.25, 0.82, 3500.0, 1.25, loop=True)
    sy.add_delay(harp, 0.75 * beat, 0.30, 0.22, 4, loop=True)
    sy.add_reverb(harp, 0.30, 0.84, 5000.0, 1.2, loop=True)
    for bus in (ost, lead, choir, drone, perc, harp):
        sy.mix_into(loop, bus, 1.0)
    return sy.master_loop(loop, MASTER_PEAK_DB, MASTER_LUFS)
