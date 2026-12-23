"""Zone music loops p5 and p6 (v2)."""

from __future__ import annotations

import synth_v2 as sy
from gen_v2_common import MASTER_LUFS, MASTER_PEAK_DB, apply_pump

# --------------------------------------------------------------------------
# p5 - Tower of God: mystic, climbing tension (100 BPM, E minor, 12 bars)
# --------------------------------------------------------------------------

_P5_CHORDS = {
    "Em": {"root": "E2", "pad": ["E3", "G3", "B3", "D4", "F#4"], "bells": ["E5", "B5", "E6", "D6", "B5", "G5", "B5", "D6"]},
    "C": {"root": "C2", "pad": ["C3", "G3", "B3", "E4"], "bells": ["C5", "G5", "C6", "B5", "G5", "E5", "G5", "B5"]},
    "D": {"root": "D2", "pad": ["D3", "A3", "B3", "E4", "F#4"], "bells": ["D5", "A5", "D6", "E6", "A5", "F#5", "A5", "B5"]},
    "Bsus": {"root": "B1", "pad": ["B2", "F#3", "B3", "E4"], "bells": ["B4", "F#5", "B5", "E6", "F#5", "B4", "E5", "F#5"]},
    "B": {"root": "B1", "pad": ["B2", "F#3", "B3", "D#4"], "bells": ["B4", "F#5", "B5", "D#6", "F#5", "B4", "D#5", "F#5"]},
}
_P5_PROG = ["Em", "C", "D", "Bsus"]
_P5_LEAD = [
    (0, 2.0, "E4"), (2, 1.0, "F#4"), (3, 1.0, "G4"),
    (4, 1.5, "A4"), (5.5, 1.5, "B4"),
    (8, 2.0, "D5"), (10, 1.0, "B4"), (11, 1.0, "A4"),
    (12, 3.0, "B4"),
    (16, 1.5, "B4"), (17.5, 1.5, "E5"), (19, 1.0, "D5"),
    (20, 2.0, "E5"), (22, 1.0, "D5"), (23, 1.0, "C5"),
    (24, 1.5, "D5"), (25.5, 1.5, "F#5"), (27, 1.0, "A5"),
    (28, 2.0, "F#5"), (30, 2.0, "E5"),
    (32, 1.0, "G5"), (33, 1.0, "B5"), (34, 1.0, "A5"), (35, 1.0, "G5"),
    (36, 2.0, "E5"), (38, 1.0, "G5"), (39, 1.0, "B5"),
    (40, 1.5, "A5"), (41.5, 1.0, "F#5"), (42.5, 1.0, "A5"), (43.5, 0.5, "B5"),
    (44, 2.0, "A5"), (46, 1.0, "F#5"), (47, 1.0, "E5"),
]


def build_zone_p5():
    bars = 12
    bpm = 100.0
    beat = 60.0 / bpm
    eighth = beat / 2.0
    step = beat / 4.0
    total = bars * 4 * beat
    loop = sy.buf(total)
    pad, drone, bass, bells, lead, perc, fx = (sy.buf(total) for _ in range(7))
    kick_times: list[float] = []

    for bar in range(bars):
        chord = _P5_CHORDS[_P5_PROG[bar % 4]]
        t0 = bar * 4 * beat
        root = sy.f(chord["root"])
        lift = 0.40 if bar < 4 else 1.0  # the loop opens up in the second and third cycle
        # pad
        for name in chord["pad"]:
            for dt in (-7, 7):
                sy.add_wave(pad, t0, 4 * beat * 1.01, sy.f(name), "saw", gain=0.058 * lift, attack=0.30, decay=0.0, sustain=1.0, release=0.5,
                            detune_cents=dt, loop=True)
        # the last bar of each cycle resolves Bsus4 -> B major on beat 3
        if bar % 4 == 3:
            tb3 = t0 + 3 * beat
            for name, g in (("D#4", 0.065), ("F#4", 0.05), ("B3", 0.05)):
                for dt in (-7, 7):
                    sy.add_wave(pad, tb3, 1.05 * beat, sy.f(name), "saw", gain=g * lift, attack=0.06, decay=0.5, sustain=0.8, release=0.22,
                                detune_cents=dt, loop=True)
        # drone
        sy.add_wave(drone, t0, 4 * beat, root, "saw", gain=0.115, attack=0.05, decay=0.0, sustain=1.0, release=0.2, loop=True)
        sy.add_wave(drone, t0, 4 * beat, root * 0.5 if root > 60.0 else root, "sine", gain=0.19, attack=0.05, decay=0.0, sustain=1.0, release=0.2, loop=True)
        # pulsing 8th-note bass
        for k in range(8):
            semi = (0, 0, 12, 0, 7, 0, 12, 7)[k]
            vel = 1.0 if k in (0, 4) else (0.72 if k % 2 else 0.84)
            fr = root * (2.0 ** (semi / 12.0))
            sy.add_wave(bass, t0 + k * eighth, eighth * 0.86, fr, "saw", gain=0.30 * vel, attack=0.005, decay=0.12, sustain=0.36, release=0.05, loop=True)
            sy.add_wave(bass, t0 + k * eighth, eighth * 0.86, fr, "tri", gain=0.25 * vel, attack=0.005, decay=0.12, sustain=0.45, release=0.05, loop=True)
        # glass music-box ostinato in swung-free straight 8ths
        tones = [sy.f(n) for n in chord["bells"]]
        for k in range(8):
            g = 0.13 if k in (0, 4) else 0.092
            sy.add_bell(bells, t0 + k * eighth, tones[k], 1.0, gain=g, partials=sy.GLASS_PARTIALS, decay=2.7, loop=True)
            if bar >= 8:
                sy.add_bell(bells, t0 + k * eighth + step, tones[k], 0.45, gain=0.042, partials=sy.GLASS_PARTIALS, decay=5.5, loop=True)
        # drums: enter after the first cycle, grow in the last cycle
        if bar >= 4:
            for b in (0.0, 2.5):
                kick_times.append(t0 + b * beat)
                sy.add_kick(perc, t0 + b * beat, gain=0.44 if b == 0.0 else 0.36, f_hi=104.0, f_lo=44.0, pitch_tau=0.035, amp_tau=0.2, click=0.14, drive=1.4, loop=True)
            for k in range(16):
                g = 0.042 if k % 4 == 0 else (0.030 if k % 2 == 0 else 0.018)
                sy.add_shaker(perc, t0 + k * step, gain=g, attack=0.006, tau=0.022, center=6000.0, seed=50 + k + bar, loop=True)
            for b in (0.5, 1.5, 2.5, 3.5):
                sy.add_hat(perc, t0 + b * beat, gain=0.05, tau=0.02, hp=7000.0, seed=13 + bar, loop=True)
            if bar >= 8:
                for b in (1.0, 3.0):
                    sy.add_clap(perc, t0 + b * beat, gain=0.13, center=1400.0, q=0.9, tail_tau=0.1, seed=61 + bar, loop=True)
        if bar % 2 == 0:
            fr = sy.f("E2") if (bar // 2) % 2 == 0 else sy.f("G2")
            sy.add_tom(perc, t0, gain=0.30, freq=fr, drop=0.8, amp_tau=0.36, pitch_tau=0.1, drive=1.3, loop=True)

    # ethereal lead line
    for b, d, name in _P5_LEAD:
        t = b * beat
        dur = d * beat * 0.96
        fr = sy.f(name)
        sy.add_wave(lead, t, dur, fr, "tri", gain=0.225, attack=0.045, decay=0.7, sustain=0.74, release=0.14, vib_cents=13.0, vib_rate=5.0, vib_delay=0.18, loop=True)
        sy.add_wave(lead, t, dur, fr, "sine", gain=0.22, attack=0.05, decay=0.7, sustain=0.76, release=0.14, vib_cents=13.0, vib_rate=5.0, vib_delay=0.18, loop=True)

    # risers and air swells into the second and third cycle
    sy.add_whoosh(fx, 3 * 4 * beat, 4 * beat, 380.0, 3200.0, q=1.6, gain=0.16, shape="rise", seed=5, loop=True, curve=2.2)
    sy.add_whoosh(fx, 7 * 4 * beat, 4 * beat, 420.0, 4200.0, q=1.6, gain=0.17, shape="rise", seed=6, loop=True, curve=2.2)
    sy.add_noise(fx, 0.0, total, gain=0.028, attack=0.5, decay=0.0, color="pink", hp=4500.0, seed=71, loop=True)
    for bar0 in (0, 4, 8):
        sy.add_noise(fx, bar0 * 4 * beat, 1.3, gain=0.055, attack=0.5, decay=0.5, color="pink", hp=3000.0, fade_out=0.5, seed=41 + bar0, loop=True)
        sy.add_impact(fx, bar0 * 4 * beat, gain=0.26, f_hi=76.0, f_lo=36.0, amp_tau=0.42, noise_gain=0.2, seed=51 + bar0, loop=True)

    # pad: dark low-passed bed plus a brighter copy that fades in over the loop
    dark = sy.lowpass(pad, 950.0, 0.7, loop=True)
    bright = sy.lowpass(pad, 2700.0, 0.7, loop=True)
    bar_len = 4 * beat
    for i in range(len(loop)):
        bar_f = i / (bar_len * sy.SR)
        bi = int(bar_f)
        u = bar_f - bi
        if bi < 4:
            fade = 0.15 + 0.20 * (bar_f / 4.0)
        elif bi < 8:
            fade = 0.45 + 0.25 * ((bar_f - 4.0) / 4.0)
        else:
            fade = 0.75 + 0.25 * min(1.0, (bar_f - 8.0) / 4.0)
        pad[i] = dark[i] + bright[i] * (0.5 + 0.9 * fade)
    apply_pump(pad, kick_times, depth=0.18, tau=0.09, loop=True)
    sy.add_reverb(pad, 0.22, 0.82, 4200.0, 1.15, loop=True)
    drone = sy.lowpass(drone, 330.0, 0.7, loop=True)
    bass = sy.lowpass(bass, 620.0, 0.9, loop=True)
    apply_pump(bass, kick_times, depth=0.24, tau=0.08, loop=True)
    sy.add_delay(bells, 0.75 * beat, 0.38, 0.24, 5, loop=True)
    sy.add_reverb(bells, 0.25, 0.82, 5000.0, 1.15, loop=True)
    lead = sy.lowpass(lead, 3900.0, 0.7, loop=True)
    sy.add_delay(lead, 1.5 * beat, 0.30, 0.20, 4, loop=True)
    sy.add_reverb(lead, 0.25, 0.82, 4200.0, 1.15, loop=True)
    sy.add_reverb(perc, 0.16, 0.80, 4000.0, 1.1, loop=True)
    fx = sy.lowpass(fx, 5200.0, 0.7, loop=True)
    sy.add_reverb(fx, 0.20, 0.80, 4500.0, 1.1, loop=True)
    for bus in (pad, drone, bass, bells, lead, perc, fx):
        sy.mix_into(loop, bus, 1.0)
    return sy.master_loop(loop, MASTER_PEAK_DB, MASTER_LUFS)


# --------------------------------------------------------------------------
# p6 - Solo Leveling: shadow gate, heavy, epic (140 BPM, D minor, 16 bars)
# --------------------------------------------------------------------------

_P6_CHORDS = {
    "Dm": {"root": "D2", "epic": ["D3", "A3", "D4", "F4"], "arp": ["D4", "A4", "D5", "F5", "A5"]},
    "Bb": {"root": "Bb1", "epic": ["Bb2", "F3", "Bb3", "D4"], "arp": ["F4", "Bb4", "D5", "F5", "Bb5"]},
    "Gm": {"root": "G1", "epic": ["G2", "D3", "G3", "Bb3"], "arp": ["G4", "Bb4", "D5", "G5", "Bb5"]},
    "A": {"root": "A1", "epic": ["A2", "E3", "A3", "C#4"], "arp": ["E4", "A4", "C#5", "E5", "A5"]},
}
_P6_PROG = ["Dm", "Bb", "Gm", "A"]
_P6_MOTIF = [
    (0, 1.5, "D5"), (1.5, 0.5, "F5"), (2, 1.0, "E5"), (3, 1.0, "D5"),
    (4, 1.5, "F5"), (5.5, 0.5, "G5"), (6, 1.0, "F5"), (7, 1.0, "D5"),
    (8, 1.5, "G5"), (9.5, 0.5, "A5"), (10, 1.0, "Bb5"), (11, 1.0, "A5"),
    (12, 2.0, "A5"), (14, 1.0, "E5"), (15, 1.0, "C#5"),
]


def build_zone_p6():
    bars = 16
    bpm = 140.0
    beat = 60.0 / bpm
    step = beat / 4.0
    total = bars * 4 * beat
    loop = sy.buf(total)
    drums, bass, epic, choir, arp, lead, fx = (sy.buf(total) for _ in range(7))
    kick_times: list[float] = []

    for bar in range(bars):
        chord = _P6_CHORDS[_P6_PROG[bar % 4]]
        t0 = bar * 4 * beat
        root = sy.f(chord["root"])
        cycle4 = bar % 4 == 3
        # --- heavy drums ---
        kicks = (0, 6, 8, 11) + ((14,) if cycle4 else ())
        for st in kicks:
            kick_times.append(t0 + st * step)
            sy.add_kick(drums, t0 + st * step, gain=0.60 if st in (0, 8) else 0.48, f_hi=122.0, f_lo=44.0, pitch_tau=0.03, amp_tau=0.16, click=0.3, drive=1.9, loop=True)
        for st in (4, 12):
            sy.add_snare(drums, t0 + st * step, gain=0.34, tone=176.0, tone_tau=0.07, noise_tau=0.13, noise_hp=700.0, noise_lp=6500.0, seed=5 + bar, loop=True)
            sy.add_clap(drums, t0 + st * step, gain=0.12, center=1200.0, q=0.8, tail_tau=0.12, seed=81 + bar, loop=True)
        if bar % 2 == 1:
            sy.add_tom(drums, t0 + 7 * step, gain=0.20, freq=120.0, drop=0.72, amp_tau=0.2, loop=True)
            sy.add_tom(drums, t0 + 13 * step, gain=0.22, freq=98.0, drop=0.72, amp_tau=0.22, loop=True)
        else:
            sy.add_tom(drums, t0 + 15 * step, gain=0.20, freq=88.0, drop=0.72, amp_tau=0.22, loop=True)
        for k in range(8):
            sy.add_hat(drums, t0 + k * 2 * step, gain=0.07 if k % 2 == 0 else 0.045, tau=0.02, hp=7500.0, seed=3 + k, loop=True)
        for st in range(16):
            g = 0.034 if st % 4 == 0 else (0.022 if st % 2 == 0 else 0.013)
            sy.add_shaker(drums, t0 + st * step, gain=g, attack=0.006, tau=0.022, center=6000.0, seed=50 + st + bar, loop=True)
        if cycle4:
            sy.add_hat(drums, t0 + 14 * step, gain=0.075, tau=0.09, hp=6800.0, seed=91 + bar, loop=True)
        # --- distorted bass chug (8ths) plus sub ---
        chug = (0, 0, 0, 12, 0, 0, 7, 12)
        for k in range(8):
            vel = 1.0 if k in (0, 4) else 0.82
            fr = root * (2.0 ** (chug[k] / 12.0))
            d = 2 * step * 0.86
            sy.add_wave(bass, t0 + k * 2 * step, d, fr, "saw", gain=0.27 * vel, attack=0.004, decay=0.10, sustain=0.42, release=0.035, loop=True)
            sy.add_wave(bass, t0 + k * 2 * step, d, fr, "pulse", gain=0.16 * vel, attack=0.004, decay=0.10, sustain=0.36, release=0.035, loop=True)
        sy.add_wave(bass, t0, 4 * beat * 0.98, root * 0.5, "sine", gain=0.16, attack=0.012, decay=0.5, sustain=0.85, release=0.08, loop=True)
        # --- epic brass / saw chords ---
        for name in chord["epic"]:
            fr = sy.f(name)
            for dt, kind, g in ((0, "brass", 0.108), (7, "saw", 0.068), (-7, "saw", 0.068)):
                sy.add_wave(epic, t0, 4 * beat * 0.96, fr, kind, gain=g, attack=0.03, decay=1.2, sustain=0.72, release=0.25, detune_cents=dt, loop=True)
            # choir layer an octave up
            sy.add_wave(choir, t0, 4 * beat * 1.0, fr * 2.0, "reed", gain=0.072, attack=0.25, decay=0.0, sustain=1.0, release=0.45, lfo_rate=4.8, lfo_depth=0.14, loop=True)
        # pickup stab at the end of each 4-bar cycle
        if cycle4:
            for name in chord["epic"]:
                for dt in (-7, 7):
                    sy.add_wave(epic, t0 + 3.5 * beat, 0.75 * beat, sy.f(name), "brass", gain=0.09, attack=0.02, decay=0.3, sustain=0.6, release=0.12, detune_cents=dt, loop=True)
        # --- shadow arp from bar 5 ---
        if bar >= 4:
            tones = [sy.f(n) for n in chord["arp"]]
            pat = (0, 1, 2, 3, 4, 3, 2, 1, 0, 1, 2, 3, 4, 3, 2, 1)
            for k in range(16):
                g = 0.100 if k % 8 == 0 else (0.076 if k % 4 == 0 else 0.062)
                sy.add_bell(arp, t0 + k * step, tones[pat[k]], 0.22, gain=g, partials=sy.PLUCK_PARTIALS, decay=10.0, loop=True)
        # --- impacts / crashes at cycle starts ---
        if bar % 4 == 0:
            sy.add_impact(fx, t0, gain=0.42, f_hi=86.0, f_lo=34.0, amp_tau=0.5, noise_gain=0.35, noise_lp=750.0, seed=31 + bar, loop=True)
            sy.add_noise(fx, t0, 1.6, gain=0.10, attack=0.004, decay=0.45, color="pink", hp=3800.0, fade_out=0.6, seed=61 + bar, loop=True)

    # monarch motif: bars 5-8, then bars 13-16 with an octave double
    for pass_idx, bar0 in enumerate((4, 12)):
        for b, d, name in _P6_MOTIF:
            t = (bar0 * 4 + b) * beat
            dur = d * beat * 0.96
            fr = sy.f(name)
            sy.add_wave(lead, t, dur, fr, "brass", gain=0.24, attack=0.03, decay=0.8, sustain=0.78, release=0.12, vib_cents=9.0, vib_rate=5.2, vib_delay=0.18, loop=True)
            sy.add_wave(lead, t, dur, fr, "saw", gain=0.17, attack=0.035, decay=0.8, sustain=0.74, release=0.12, detune_cents=6, vib_cents=9.0, vib_rate=5.2, vib_delay=0.18, loop=True)
            if pass_idx == 1:
                sy.add_wave(lead, t, dur, fr * 2.0, "brass", gain=0.075, attack=0.03, decay=0.8, sustain=0.7, release=0.12, detune_cents=-5, loop=True)

    # shadow-gate risers into each cycle
    for bar0 in (3, 7, 11, 15):
        sy.add_whoosh(fx, (bar0 * 4 + 2) * beat, 2 * beat, 700.0, 5200.0, q=1.5, gain=0.14, shape="rise", seed=11 + bar0, loop=True, curve=2.0)

    bass = sy.soft_sat(bass, 2.1)
    bass = sy.lowpass(bass, 850.0, 0.95, loop=True)
    apply_pump(bass, kick_times, depth=0.22, tau=0.07, loop=True)
    drums = sy.soft_sat(drums, 1.3)
    sy.add_reverb(drums, 0.10, 0.78, 4200.0, 1.15, loop=True)
    epic = sy.lowpass(epic, 2800.0, 0.75, loop=True)
    sy.add_reverb(epic, 0.28, 0.84, 4000.0, 1.3, loop=True)
    choir = sy.lowpass(choir, 1400.0, 0.7, loop=True)
    sy.add_reverb(choir, 0.26, 0.84, 3600.0, 1.3, loop=True)
    apply_pump(epic, kick_times, depth=0.16, tau=0.08, loop=True)
    sy.add_delay(arp, 0.75 * beat, 0.30, 0.20, 4, loop=True)
    sy.add_reverb(arp, 0.18, 0.80, 4500.0, 1.15, loop=True)
    lead = sy.lowpass(lead, 3600.0, 0.75, loop=True)
    sy.add_delay(lead, 0.75 * beat, 0.30, 0.16, 4, loop=True)
    sy.add_reverb(lead, 0.26, 0.84, 4200.0, 1.25, loop=True)
    fx = sy.lowpass(fx, 5500.0, 0.7, loop=True)
    sy.add_reverb(fx, 0.22, 0.82, 4500.0, 1.2, loop=True)
    for bus in (drums, bass, epic, choir, arp, lead, fx):
        sy.mix_into(loop, bus, 1.0)
    return sy.master_loop(loop, MASTER_PEAK_DB, MASTER_LUFS)
