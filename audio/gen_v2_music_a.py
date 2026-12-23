"""Zone music loops p1 and p2 (v2)."""

from __future__ import annotations

import random

import synth_v2 as sy
from gen_v2_common import MASTER_LUFS, MASTER_PEAK_DB, apply_pump, swing_beat

# --------------------------------------------------------------------------
# p1 - The Sound of Your Heart: bright, playful pop (132 BPM, D major, 16 bars)
# --------------------------------------------------------------------------

_P1_CHORDS = {
    "D": {"bass": "D2", "stab": ["D4", "F#4", "A4"], "pad": ["D3", "A3", "F#4"], "arp": ["D5", "A5", "D6", "F#6"]},
    "A": {"bass": "A1", "stab": ["C#4", "E4", "A4"], "pad": ["A2", "E3", "C#4"], "arp": ["C#5", "A5", "C#6", "E6"]},
    "Bm": {"bass": "B1", "stab": ["B3", "D4", "F#4"], "pad": ["B2", "F#3", "D4"], "arp": ["B4", "F#5", "B5", "D6"]},
    "G": {"bass": "G1", "stab": ["B3", "D4", "G4"], "pad": ["G2", "D3", "B3"], "arp": ["B4", "G5", "B5", "D6"]},
}
_P1_PROG = ["D", "A", "Bm", "G"]

_P1_PHRASE_A = [
    (0, .5, "F#5"), (.5, .5, "A5"), (1, .5, "B5"), (1.5, .5, "A5"), (2, 1, "F#5"), (3, .5, "D5"), (3.5, .5, "E5"),
    (4, .5, "E5"), (4.5, .5, "C#5"), (5, .5, "E5"), (5.5, 1, "A5"), (6.5, .5, "E5"), (7, .5, "C#5"), (7.5, .5, "E5"),
    (8, .5, "D5"), (8.5, .5, "F#5"), (9, 1, "B5"), (10, .5, "A5"), (10.5, .5, "F#5"), (11, .5, "D5"), (11.5, .5, "F#5"),
    (12, 1, "G5"), (13, .5, "F#5"), (13.5, .5, "E5"), (14, .5, "D5"), (14.5, .5, "E5"), (15, 1, "F#5"),
]
_P1_PHRASE_B = [
    (0, .5, "A5"), (.5, .5, "F#5"), (1, .5, "A5"), (1.5, .5, "B5"), (2, 1, "D6"), (3, .5, "B5"), (3.5, .5, "A5"),
    (4, .5, "A5"), (4.5, .5, "E5"), (5, .5, "C#5"), (5.5, .5, "E5"), (6, 1, "F#5"), (7, .5, "E5"), (7.5, .5, "C#5"),
    (8, 1, "B5"), (9, .5, "A5"), (9.5, .5, "F#5"), (10, .5, "D5"), (10.5, .5, "F#5"), (11, 1, "A5"),
    (12, .5, "B5"), (12.5, .5, "A5"), (13, 1, "G5"), (14, .5, "E5"), (14.5, .5, "F#5"), (15, .25, "G5"), (15.25, .25, "A5"), (15.5, .5, "B5"),
]


def build_zone_p1():
    bars = 16
    bpm = 132.0
    beat = 60.0 / bpm
    step = beat / 4.0
    total = bars * 4 * beat
    loop = sy.buf(total)
    bass, drums, stabs, pad, lead, bells = (sy.buf(total) for _ in range(6))

    for bar in range(bars):
        chord = _P1_CHORDS[_P1_PROG[bar % 4]]
        t0 = bar * 4 * beat
        root = sy.f(chord["bass"])
        # bouncy bass: root, octave pop, fifth, octave
        groove = ((0, 0, 1.7, 1.0), (3, 0, 1.3, 0.8), (4, 12, 1.4, 0.9), (6, 7, 1.4, 0.85),
                  (8, 0, 1.7, 1.0), (10, 12, 1.4, 0.9), (12, 7, 1.4, 0.85), (14, 12, 1.3, 0.8))
        for st, semi, dur_steps, vel in groove:
            fr = root * (2.0 ** (semi / 12.0))
            d = dur_steps * step
            sy.add_wave(bass, t0 + st * step, d, fr, "saw", gain=0.30 * vel, attack=0.004, decay=0.10, sustain=0.55, release=0.05, loop=True)
            sy.add_wave(bass, t0 + st * step, d, fr, "tri", gain=0.30 * vel, attack=0.004, decay=0.12, sustain=0.65, release=0.05, loop=True)
        # pop drums: soft four-on-the-floor, clap backbeat, offbeat hats, shaker
        for b, g in ((0, 0.58), (1, 0.42), (2, 0.52), (3, 0.44)):
            sy.add_kick(drums, t0 + b * beat, gain=g, f_hi=118.0, f_lo=48.0, pitch_tau=0.026, amp_tau=0.125, click=0.18, drive=1.4, loop=True)
        for b in (1, 3):
            sy.add_clap(drums, t0 + b * beat, gain=0.25, center=1500.0, q=1.0, tail_tau=0.09, seed=31 + bar, loop=True)
            sy.add_snare(drums, t0 + b * beat, gain=0.12, tone=210.0, tone_tau=0.04, noise_tau=0.07, seed=5 + bar, loop=True)
        for k in range(8):
            sy.add_hat(drums, t0 + k * 2 * step, gain=0.10 if k % 2 == 0 else 0.07, tau=0.022, hp=7500.0, seed=3 + k, loop=True)
        for k in range(4):
            sy.add_hat(drums, t0 + (2 * k + 1) * 2 * step, gain=0.07, tau=0.08, hp=6500.0, seed=17 + k + bar, loop=True)
        for k in range(16):
            sy.add_shaker(drums, t0 + k * step, gain=0.046 if k % 2 == 0 else 0.028, attack=0.006, tau=0.02, center=6000.0, seed=50 + k + bar, loop=True)
        # bright offbeat chord plucks
        for st, vel in ((2, 0.85), (6, 1.0), (10, 0.8), (14, 0.9)):
            t_st = t0 + st * step
            notes = chord["stab"]
            for k, name in enumerate(notes):
                fr = sy.f(name)
                sy.add_bell(stabs, t_st + 0.006 * k, fr, 0.30, gain=0.115 * vel, partials=sy.PLUCK_PARTIALS, decay=7.5, loop=True)
                if k == len(notes) - 1:
                    sy.add_wave(stabs, t_st + 0.006 * k, 0.11, fr, "pulse", gain=0.06 * vel, attack=0.003, decay=0.04, sustain=0.25, release=0.03, loop=True)
        # warm pad bed
        for name in chord["pad"]:
            for dt in (-8, 8):
                sy.add_wave(pad, t0, 4 * beat * 1.01, sy.f(name), "saw", gain=0.058, attack=0.28, decay=0.0, sustain=1.0, release=0.5, detune_cents=dt, loop=True)

    def lead_phrase(bar0, phrase, double):
        for b, d, name in phrase:
            t = (bar0 * 4 + b) * beat
            dur = d * beat * 0.95
            fr = sy.f(name)
            sy.add_wave(lead, t, dur, fr, "reed", gain=0.185, attack=0.008, decay=0.28, sustain=0.62, release=0.07, loop=True)
            sy.add_wave(lead, t, dur, fr, "tri", gain=0.165, attack=0.010, decay=0.24, sustain=0.66, release=0.07, detune_cents=5, loop=True)
            if double:
                sy.add_bell(lead, t, fr * 2.0, min(dur * 1.5 + 0.25, 1.2), gain=0.05, partials=sy.GLASS_PARTIALS, decay=3.4, loop=True)

    lead_phrase(0, _P1_PHRASE_A, False)
    lead_phrase(4, _P1_PHRASE_B, False)
    lead_phrase(8, _P1_PHRASE_A, True)
    lead_phrase(12, _P1_PHRASE_B, True)

    # high music-box arpeggio in the second half
    arp_idx = (0, 1, 2, 3, 2, 1, 2, 1)
    for bar in range(8, 16):
        chord = _P1_CHORDS[_P1_PROG[bar % 4]]
        tones = [sy.f(n) for n in chord["arp"]]
        for k in range(16):
            fr = tones[arp_idx[k % 8]]
            g = 0.085 if k % 4 == 0 else 0.06
            sy.add_bell(bells, bar * 4 * beat + k * step, fr, 0.5, gain=g, partials=sy.GLASS_PARTIALS, decay=5.0, loop=True)

    bass = sy.lowpass(bass, 720.0, 0.9, loop=True)
    drums = sy.soft_sat(drums, 1.25)
    pad = sy.lowpass(pad, 1500.0, 0.7, loop=True)
    sy.add_reverb(pad, 0.15, 0.78, 4200.0, 1.0, loop=True)
    stabs = sy.lowpass(stabs, 7000.0, 0.7, loop=True)
    sy.add_reverb(stabs, 0.14, 0.76, 4500.0, 1.0, loop=True)
    lead = sy.lowpass(lead, 6500.0, 0.7, loop=True)
    sy.add_delay(lead, 0.75 * beat, 0.32, 0.20, 5, loop=True)
    sy.add_reverb(lead, 0.16, 0.78, 4400.0, 1.0, loop=True)
    sy.add_delay(bells, 0.75 * beat, 0.35, 0.22, 5, loop=True)
    sy.add_reverb(bells, 0.20, 0.80, 4800.0, 1.0, loop=True)
    for bus in (bass, drums, stabs, pad, lead, bells):
        sy.mix_into(loop, bus, 1.0)
    return sy.master_loop(loop, MASTER_PEAK_DB, MASTER_LUFS)


# --------------------------------------------------------------------------
# p2 - Lookism: street, cool beat (98 BPM, E minor, 12 bars, swung 16ths)
# --------------------------------------------------------------------------

_P2_CHORDS = {
    "Em": {"bass": "E2", "ep": ["E3", "G3", "B3", "D4"], "pad": ["E3", "B3", "G4"]},
    "C": {"bass": "C2", "ep": ["C3", "E3", "G3", "B3"], "pad": ["C3", "G3", "E4"]},
    "G": {"bass": "G2", "ep": ["G3", "B3", "D4", "E4"], "pad": ["G3", "D4", "B4"]},
    "Bm": {"bass": "B1", "ep": ["B2", "D3", "F#3", "A3"], "pad": ["B2", "F#3", "D4"]},
}
_P2_PROG = ["Em", "C", "G", "Bm"]
_P2_HOOK = [
    (0.0, 1.0, "B4"), (1.0, 0.5, "D5"), (1.5, 1.0, "E5"), (2.5, 0.5, "D5"), (3.0, 1.0, "B4"),
    (4.0, 0.75, "G4"), (4.75, 0.25, "A4"), (5.0, 1.5, "B4"), (6.5, 0.5, "D5"), (7.0, 1.0, "B4"),
    (8.0, 0.5, "A4"), (8.5, 0.5, "B4"), (9.0, 1.0, "D5"), (10.0, 0.75, "E5"), (10.75, 0.25, "D5"), (11.0, 1.0, "B4"),
    (12.0, 1.0, "A4"), (13.0, 0.5, "F#4"), (13.5, 0.5, "A4"), (14.0, 1.5, "B4"),
]
_P2_ANSWER = [
    (0.0, 0.5, "B4"), (0.5, 0.5, "D5"), (1.0, 1.0, "E5"), (2.0, 0.5, "D5"), (2.5, 1.0, "B4"),
    (4.0, 1.0, "D5"), (5.0, 1.0, "A4"), (6.0, 1.5, "B4"),
]


def build_zone_p2():
    bars = 12
    bpm = 98.0
    beat = 60.0 / bpm
    swing = 0.085
    total = bars * 4 * beat
    loop = sy.buf(total)
    bass, drums, keys, hook, pad = (sy.buf(total) for _ in range(5))

    def sw(b: float) -> float:
        return swing_beat(b, swing)

    for bar in range(bars):
        chord = _P2_CHORDS[_P2_PROG[bar % 4]]
        nxt = _P2_CHORDS[_P2_PROG[(bar + 1) % 4]]

        def tb(b: float) -> float:
            return (bar * 4 + sw(b)) * beat

        # electric-piano chords (pedal-steered, re-struck mid-bar)
        for b, dur_b, vel in ((0.0, 2.9, 1.0), (2.5, 1.6, 0.62)):
            for k, name in enumerate(chord["ep"]):
                fr = sy.f(name)
                t = tb(b) + 0.012 * k
                d = dur_b * beat + 0.35
                sy.add_bell(keys, t, fr, d, gain=0.125 * vel, partials=sy.EP_PARTIALS, decay=1.15, attack=0.006, loop=True)
                sy.add_bell(keys, t, fr, d, gain=0.05 * vel, partials=sy.EP_PARTIALS, decay=1.3, attack=0.006, detune_cents=7, loop=True)
        # bass: root, octave, fifth, walk into the next root
        rb = sy.f(chord["bass"])
        rn = sy.f(nxt["bass"])
        appr = rn * (2.0 ** (-2.0 / 12.0))
        for b, d, fr, vel in ((0.0, 1.6, rb, 1.0), (1.75, 0.5, rb * 2.0, 0.85), (2.5, 1.0, rb * (2.0 ** (7.0 / 12.0)), 0.9), (3.5, 0.5, appr, 0.85)):
            t = tb(b)
            d_s = d * beat * 0.92
            sy.add_wave(bass, t, d_s, fr, "saw", gain=0.28 * vel, attack=0.006, decay=0.22, sustain=0.62, release=0.06, loop=True)
            sy.add_wave(bass, t, d_s, fr, "sine", gain=0.34 * vel, attack=0.006, decay=0.30, sustain=0.70, release=0.06, loop=True)
        # boom-bap drums
        kicks = (0.0, 1.5, 2.5) if bar % 2 == 0 else (0.0, 0.75, 2.5, 3.5)
        for b in kicks:
            sy.add_kick(drums, tb(b), gain=0.60 if b in (0.0, 2.5) else 0.50, f_hi=112.0, f_lo=46.0, pitch_tau=0.03, amp_tau=0.17, click=0.2, drive=1.45, loop=True)
        for b in (1.0, 3.0):
            sy.add_snare(drums, tb(b) + 0.008, gain=0.34, tone=185.0, tone_tau=0.06, noise_tau=0.12, noise_hp=900.0, noise_lp=6000.0, seed=5 + bar, loop=True)
            sy.add_clap(drums, tb(b) + 0.008, gain=0.10, center=1300.0, q=0.9, tail_tau=0.09, seed=41 + bar, loop=True)
        for k in range(8):
            sy.add_hat(drums, tb(k * 0.5), gain=0.105 if k % 2 == 0 else 0.07, tau=0.028, hp=7000.0, seed=3 + k, loop=True)
        for b, g in ((0.75, 0.04), (1.75, 0.034), (2.75, 0.04)):
            sy.add_hat(drums, tb(b), gain=g, tau=0.02, hp=8000.0, seed=60 + bar, loop=True)
        if bar % 4 == 3:
            sy.add_hat(drums, tb(3.5), gain=0.07, tau=0.11, hp=6500.0, seed=70 + bar, loop=True)
        # soft pad glue
        for name in chord["pad"]:
            for dt in (-7, 7):
                sy.add_wave(pad, bar * 4 * beat, 4 * beat * 1.02, sy.f(name), "saw", gain=0.05, attack=0.3, decay=0.0, sustain=1.0, release=0.45, detune_cents=dt, loop=True)

    def play_hook(bar0, notes):
        for b, d, name in notes:
            t = (bar0 * 4 + sw(b)) * beat
            dur = d * beat * 0.96
            fr = sy.f(name)
            sy.add_wave(hook, t, dur, fr, "tri", gain=0.235, attack=0.035, decay=0.5, sustain=0.78, release=0.09, vib_cents=15.0, vib_rate=5.1, vib_delay=0.14, loop=True)
            sy.add_wave(hook, t, dur, fr, "sine", gain=0.22, attack=0.04, decay=0.5, sustain=0.80, release=0.09, vib_cents=15.0, vib_rate=5.1, vib_delay=0.14, loop=True)

    play_hook(0, _P2_HOOK)
    play_hook(4, _P2_HOOK)
    play_hook(10, _P2_ANSWER)

    # vinyl crackle and hiss bed
    sy.add_noise(loop, 0.0, total, gain=0.024, attack=0.1, decay=0.0, color="pink", hp=600.0, lp=5000.0, seed=77, loop=True)
    rng = random.Random(1234)
    for _ in range(int(total * 13)):
        t = rng.uniform(0.0, total)
        g = rng.uniform(0.025, 0.10)
        sy.add_noise(loop, t, 0.008, gain=g, attack=0.0004, decay=0.0018, hp=1800.0, lp=6500.0, seed=rng.randint(1, 9999), loop=True)

    bass = sy.lowpass(bass, 460.0, 0.9, loop=True)
    drums = sy.soft_sat(drums, 1.4)
    drums = sy.lowpass(drums, 10500.0, 0.7, loop=True)
    keys = sy.lowpass(keys, 3600.0, 0.7, loop=True)
    sy.add_delay(keys, 0.75 * beat, 0.25, 0.10, 4, loop=True)
    sy.add_reverb(keys, 0.18, 0.80, 4000.0, 1.0, loop=True)
    pad = sy.lowpass(pad, 1000.0, 0.7, loop=True)
    sy.add_reverb(pad, 0.15, 0.78, 3500.0, 1.0, loop=True)
    hook = sy.lowpass(hook, 4200.0, 0.7, loop=True)
    sy.add_delay(hook, 0.75 * beat, 0.32, 0.22, 5, loop=True)
    sy.add_reverb(hook, 0.22, 0.80, 4200.0, 1.0, loop=True)
    pump_times = []
    for bar in range(bars):
        for b in ((0.0, 1.5, 2.5) if bar % 2 == 0 else (0.0, 0.75, 2.5, 3.5)):
            pump_times.append((bar * 4 + sw(b)) * beat)
    apply_pump(bass, pump_times, depth=0.16, tau=0.09, loop=True)
    for bus in (bass, drums, keys, hook, pad):
        sy.mix_into(loop, bus, 1.0)
    return sy.master_loop(loop, MASTER_PEAK_DB, MASTER_LUFS)
