#!/usr/bin/env python3
"""Steal a Manhwa Pack zone music v73 (0.73.0, Roblox v65) build script.

Builds six seamless stereo zone music loops, one per zone, matched to each zone's
accent colour and mood:
  p1 The Sound of Your Heart  #FF8A2B  warm and bouncy
  p2 Lookism                  #00D4FF  cool and sleek
  p3 Wind Breaker             #C8F53A  fast and bright
  p4 Noblesse                 #5B33D6  regal and dark
  p5 Tower of God             #14C7B0  deep and mysterious
  p6 Solo Leveling            #F0384B  hard and tense

Every loop is 60 to 90 s, 44.1 kHz stereo, encoded to OGG Vorbis (libvorbis, quality 5)
with ffmpeg, mastered to -18.0 LUFS integrated and kept under -1.5 dBFS peak.
Each loop renders circularly: note tails, echoes and drones that pass the end fold
back over the start, so the last decoded sample joins the first without a click or
a gap. The script measures the seam on the decoded OGG and writes the numbers to
audio/v73/build_report_v73.json.

Requires: python3 with numpy, and ffmpeg/ffprobe on PATH (libvorbis). The source is
this script (the synth and the per-zone score); the outputs are audio/v73/*.ogg.

Run from audio/:
  PYTHONPATH=/tmp/pylib72 python3 gen_music_v73.py            # all six loops
  PYTHONPATH=/tmp/pylib72 python3 gen_music_v73.py --only p1  # one loop
"""

from __future__ import annotations

import json
import math
import os
import subprocess
import sys
import time

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
OUT_DIR = os.path.join(HERE, "v73")
SR = 44100
TARGET_LUFS = -18.0
PEAK_CEIL_DB = -1.5
PEAK_TARGET_DB = -2.0
VORBIS_Q = "5"


# ===== Note helpers =====
NOTE_OFFSETS = {"C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "G#": 8, "A": 9, "A#": 10, "B": 11}


def freq(note: str) -> float:
    """'A3' -> 220.0 Hz."""
    name = note[:-1]
    octave = int(note[-1])
    midi = 12 * (octave + 1) + NOTE_OFFSETS[name]
    return 440.0 * (2.0 ** ((midi - 69) / 12.0))


def _wave(phase: np.ndarray, shape: str) -> np.ndarray:
    if shape == "sine":
        return np.sin(phase)
    if shape == "tri":
        return (2.0 / math.pi) * np.arcsin(np.sin(phase))
    if shape == "soft":  # rounded saw: first 6 harmonics, 1/h^1.4
        out = np.zeros_like(phase)
        for h in range(1, 7):
            out += np.sin(phase * h) / (h ** 1.4)
        return out * 0.62
    if shape == "saw":  # bright saw: 10 harmonics
        out = np.zeros_like(phase)
        for h in range(1, 11):
            out += np.sin(phase * h) / h
        return out * 0.62
    if shape == "organ":  # drawbar mix
        out = np.zeros_like(phase)
        for h, a in ((1, 1.0), (2, 0.55), (3, 0.35), (4, 0.22), (6, 0.12), (8, 0.08)):
            out += a * np.sin(phase * h)
        return out * 0.48
    if shape == "bell":
        out = np.sin(phase) + 0.42 * np.sin(phase * 2.76) + 0.22 * np.sin(phase * 5.4) + 0.1 * np.sin(phase * 8.9)
        return out * 0.55
    if shape == "pluck":
        out = np.zeros_like(phase)
        for h, a in ((1, 1.0), (2, 0.5), (3, 0.28), (4, 0.16), (5, 0.08)):
            out += a * np.sin(phase * h)
        return out * 0.6
    raise ValueError("unknown shape " + shape)


def add_note(buf, t0, dur, f0, shape="sine", gain=0.2, pan=0.0, attack=0.01, decay=0.12,
             sustain=0.65, release=0.25, detune=0.0, vib=0.0, freq_end=None):
    """Add one stereo note to buf at t0 seconds (buf is long enough for the tail)."""
    n = int((dur + release) * SR)
    start = int(round(t0 * SR))
    if n <= 0 or start >= len(buf):
        return
    n = min(n, len(buf) - start)
    t = np.arange(n, dtype=np.float64) / SR
    bend = np.ones(n)
    if freq_end is not None:
        bend = (freq_end / f0) ** np.clip(t / max(dur, 1e-6), 0.0, 1.0)
    fm = 1.0 + (0.003 * np.sin(2 * math.pi * 5.2 * t) if vib > 0 else 0.0)
    f = f0 * bend * fm
    phase = 2 * math.pi * np.cumsum(f) / SR
    sig = _wave(phase, shape)
    if detune > 0:
        phase2 = 2 * math.pi * np.cumsum(f * (1.0 + detune)) / SR
        sig = 0.62 * sig + 0.38 * _wave(phase2, shape)
    # AR envelope: attack, decay to sustain, release at the end
    env = np.ones(n)
    na = max(1, int(attack * SR))
    nd = max(1, int(decay * SR))
    nr = max(1, int(release * SR))
    na = min(na, n)
    env[:na] = np.linspace(0.0, 1.0, na) ** 0.8
    d_end = min(n, na + nd)
    if d_end > na:
        env[na:d_end] = sustain + (1.0 - sustain) * np.exp(-np.linspace(0.0, 3.5, d_end - na))
    env[d_end:] = sustain
    r_start = max(0, n - nr)
    env[r_start:] *= np.linspace(1.0, 0.0, n - r_start) ** 1.2
    sig = sig * env * gain
    left = math.cos((pan + 1.0) * math.pi / 4.0)
    right = math.sin((pan + 1.0) * math.pi / 4.0)
    buf[start:start + n, 0] += sig * left
    buf[start:start + n, 1] += sig * right


def add_drone(buf, f0, gain=0.1, shape="sine", pan=0.0, lfo_hz=0.25, depth=0.25, harmonics=0):
    """Whole-loop periodic drone: frequency is rounded to whole cycles per loop."""
    n = len(buf)
    cycles = max(1, round(f0 * n / SR))
    f = cycles * SR / n
    t = np.arange(n, dtype=np.float64) / SR
    phase = 2 * math.pi * f * t
    sig = _wave(phase, shape)
    for h in range(2, harmonics + 1):
        sig = sig + _wave(phase * h, shape) * (0.5 ** (h - 1)) * 0.6
    lfo_cycles = max(1, round(lfo_hz * n / SR))
    lfo = 1.0 - depth * 0.5 + depth * 0.5 * np.sin(2 * math.pi * lfo_cycles * t / (n / SR))
    sig = sig * lfo * gain
    left = math.cos((pan + 1.0) * math.pi / 4.0)
    right = math.sin((pan + 1.0) * math.pi / 4.0)
    buf[:, 0] += sig * left
    buf[:, 1] += sig * right


def add_noise(buf, t0, dur, gain=0.1, pan=0.0, hp=0.0, lp=0.0, attack=0.002, decay=0.08, seed=1):
    """Short filtered noise tick or shaker. Decays to silence, so no seam noise."""
    rng = np.random.default_rng(seed)
    n = int(dur * SR)
    start = int(round(t0 * SR))
    if n <= 0 or start >= len(buf):
        return
    n = min(n, len(buf) - start)
    sig = rng.standard_normal(n)
    if hp > 0:
        # simple first-difference high pass, mixed to taste
        sig = sig - np.concatenate(([0.0], sig[:-1])) * min(0.98, hp / (hp + SR * 0.25))
    if lp > 0:
        a = min(0.99, lp / (lp + SR * 0.25))
        out = np.empty(n)
        acc = 0.0
        for i in range(n):
            acc += a * (sig[i] - acc)
            out[i] = acc
        sig = out
    t = np.arange(n, dtype=np.float64) / SR
    env = np.exp(-t / max(decay, 1e-4))
    na = max(1, min(n, int(attack * SR)))
    env[:na] *= np.linspace(0.0, 1.0, na)
    nr = max(1, min(n, int(0.02 * SR)))
    env[-nr:] *= np.linspace(1.0, 0.0, nr)
    sig = sig * env * gain
    left = math.cos((pan + 1.0) * math.pi / 4.0)
    right = math.sin((pan + 1.0) * math.pi / 4.0)
    buf[start:start + n, 0] += sig * left
    buf[start:start + n, 1] += sig * right


def add_kick(buf, t0, gain=0.3, f_start=105.0, f_end=44.0, dur=0.24, pan=0.0):
    n = int(dur * SR)
    start = int(round(t0 * SR))
    if start >= len(buf):
        return
    n = min(n, len(buf) - start)
    t = np.arange(n, dtype=np.float64) / SR
    f = f_end + (f_start - f_end) * np.exp(-t / 0.045)
    phase = 2 * math.pi * np.cumsum(f) / SR
    env = np.exp(-t / 0.09) * np.clip(t / 0.004, 0.0, 1.0)
    sig = np.sin(phase) * env * gain
    nr = max(1, min(n, int(0.03 * SR)))
    sig[-nr:] *= np.linspace(1.0, 0.0, nr)
    left = math.cos((pan + 1.0) * math.pi / 4.0)
    right = math.sin((pan + 1.0) * math.pi / 4.0)
    buf[start:start + n, 0] += sig * left
    buf[start:start + n, 1] += sig * right


def add_echo(buf, delay_s, feedback=0.32, mixes=(0.26, 0.16, 0.09, 0.05)):
    """Circular echo: np.roll wraps around the end, so the tail continues after the seam."""
    d = int(round(delay_s * SR))
    acc = np.zeros_like(buf)
    for k, mix in enumerate(mixes, start=1):
        acc += np.roll(buf, d * k, axis=0) * (mix * (feedback ** (k - 1)))
    buf += acc


def fold(buf, n):
    """Fold the tail past n back over the start: the result is exactly n samples and periodic."""
    out = buf[:n].copy()
    tail = buf[n:]
    while len(tail) > 0:
        take = min(n, len(tail))
        out[:take] += tail[:take]
        tail = tail[take:]
    return out


# ===== The six zone scores =====
# Each returns (stereo buffer of N samples, meta dict).

CHORD_MAJOR = (0, 4, 7)
CHORD_MINOR = (0, 3, 7)
CHORD_MAJ7 = (0, 4, 7, 11)
CHORD_MIN7 = (0, 3, 7, 10)
CHORD_DOM7 = (0, 4, 7, 10)
CHORD_SUS2 = (0, 2, 7)
CHORD_ADD9 = (0, 4, 7, 14)


def chord_notes(root: str, shape: tuple[int, ...]) -> list[float]:
    base = NOTE_OFFSETS[root[:-1]] + 12 * (int(root[-1]) + 1)
    out = []
    for step in shape:
        midi = base + step
        out.append(440.0 * (2.0 ** ((midi - 69) / 12.0)))
    return out


def score_p1(reps: int) -> tuple[np.ndarray, dict]:
    """p1 The Sound of Your Heart #FF8A2B: warm and bouncy, D major, 100 BPM."""
    bpm = 100.0
    beats = 4
    bar = 60.0 / bpm * beats
    bars = reps * 4
    n = int(round(bar * bars * SR))
    buf = np.zeros((n + int(6.0 * SR), 2))
    step = bar / 8.0  # 8th notes
    chords = [("D3", CHORD_ADD9), ("B2", CHORD_MIN7), ("G2", CHORD_MAJ7), ("A2", CHORD_ADD9)]
    arp_notes = ["D4", "F#4", "A4", "D5", "F#5", "D5", "A4", "F#4"]
    for r in range(reps):
        for c in range(4):
            idx = r * 4 + c
            t_bar = idx * bar
            root, shape = chords[c]
            notes = chord_notes(root, shape)
            # warm pad, slow swell
            for i, f0 in enumerate(notes):
                add_note(buf, t_bar, bar * 0.96, f0 * 2.0, "tri", gain=0.045, pan=-0.35 + 0.35 * i,
                         attack=0.25, decay=0.6, sustain=0.8, release=0.5, detune=0.004)
            # bouncy pluck bass on the beat and the "and" of 2
            for b, g, octave in ((0, 0.21, 1), (1.5, 0.15, 1), (2, 0.19, 2), (3.5, 0.13, 1)):
                add_note(buf, t_bar + b * (bar / 4.0), bar * 0.17, freq("D2") * (freq(root) / freq("D2")) * octave,
                         "sine", gain=g, pan=0.0, attack=0.006, decay=0.09, sustain=0.35, release=0.09)
                add_note(buf, t_bar + b * (bar / 4.0), bar * 0.14,
                         freq("D2") * (freq(root) / freq("D2")) * octave * 2.0, "tri", gain=g * 0.35,
                         pan=0.0, attack=0.005, decay=0.07, sustain=0.3, release=0.07)
            # bright pluck arpeggio on 8ths
            pattern = ((0, 2, 4, 6, 3, 5, 1, 7) if r % 2 == 0 else (0, 4, 2, 5, 7, 4, 6, 3))
            for s in range(8):
                f0 = freq(arp_notes[pattern[s]])
                add_note(buf, t_bar + s * step, step * 0.85, f0, "pluck", gain=0.085 if s % 2 == 0 else 0.07,
                         pan=-0.28 if s % 2 == 0 else 0.28, attack=0.004, decay=0.14, sustain=0.18, release=0.16)
            # soft kick and shaker
            add_kick(buf, t_bar + 0.0, gain=0.26)
            add_kick(buf, t_bar + bar * 0.5, gain=0.2)
            for s in range(8):
                add_noise(buf, t_bar + s * step, 0.06, gain=0.05 if s % 2 == 0 else 0.032,
                          pan=0.2, hp=4200.0, lp=9000.0, attack=0.001, decay=0.018, seed=1100 + idx * 8 + s)
    out = fold(buf, n)
    add_echo(out, 60.0 / bpm * 0.75, feedback=0.3, mixes=(0.16, 0.09, 0.05))
    out = fold(np.vstack([out, np.zeros((int(0.1 * SR), 2))]), n)
    return out, {"bpm": bpm, "bars": bars, "key": "D major", "mood": "warm and bouncy"}


def score_p2(reps: int) -> tuple[np.ndarray, dict]:
    """p2 Lookism #00D4FF: cool and sleek, E minor, 108 BPM."""
    bpm = 108.0
    bar = 60.0 / bpm * 4.0
    bars = reps * 4
    n = int(round(bar * bars * SR))
    buf = np.zeros((n + int(6.0 * SR), 2))
    step = bar / 8.0
    chords = [("E2", CHORD_MIN7), ("C2", CHORD_MAJ7), ("G2", CHORD_MAJ7), ("D2", CHORD_DOM7)]
    melody = ["B4", "G4", "F#4", "E4", "D4", "E4", "G4", "B4"]
    for r in range(reps):
        for c in range(4):
            idx = r * 4 + c
            t_bar = idx * bar
            root, shape = chords[c]
            notes = chord_notes(root, shape)
            # sleek glassy pad
            for i, f0 in enumerate(notes):
                add_note(buf, t_bar, bar * 0.98, f0 * 2.0, "soft", gain=0.038, pan=0.4 if i % 2 else -0.4,
                         attack=0.35, decay=0.8, sustain=0.85, release=0.6, detune=0.006)
            # smooth sub bass
            add_note(buf, t_bar, bar * 0.46, notes[0], "sine", gain=0.23, pan=0.0,
                     attack=0.03, decay=0.3, sustain=0.85, release=0.2)
            add_note(buf, t_bar + bar * 0.5, bar * 0.38, notes[0], "sine", gain=0.17, pan=0.0,
                     attack=0.03, decay=0.25, sustain=0.8, release=0.22)
            add_note(buf, t_bar + bar * 0.75, bar * 0.2, notes[0] * 2.0, "tri", gain=0.07, pan=0.0,
                     attack=0.02, decay=0.12, sustain=0.5, release=0.12)
            # glassy electric-piano melody on 8ths, laid back
            for s in range(8):
                f0 = freq(melody[(s + (idx % 4)) % len(melody)]) * (1.0 if c != 3 else 0.943)
                add_note(buf, t_bar + s * step, step * 0.9, f0, "bell", gain=0.07 if s % 2 == 0 else 0.055,
                         pan=0.3 if s % 3 == 0 else -0.3, attack=0.005, decay=0.22, sustain=0.12, release=0.24)
            # rim / tick groove and sparse soft kick
            add_kick(buf, t_bar, gain=0.22)
            add_kick(buf, t_bar + bar * 0.625, gain=0.15)
            for s in (1, 3, 5, 7):
                add_noise(buf, t_bar + s * step, 0.05, gain=0.055, pan=-0.25, hp=3000.0, lp=7500.0,
                          attack=0.001, decay=0.02, seed=2200 + idx * 8 + s)
            add_noise(buf, t_bar + bar * 0.5, 0.09, gain=0.08, pan=0.1, hp=1400.0, lp=5200.0,
                      attack=0.001, decay=0.035, seed=2800 + idx)
    out = fold(buf, n)
    add_echo(out, 60.0 / bpm * 0.5, feedback=0.34, mixes=(0.18, 0.1, 0.05, 0.03))
    out = fold(np.vstack([out, np.zeros((int(0.1 * SR), 2))]), n)
    return out, {"bpm": bpm, "bars": bars, "key": "E minor", "mood": "cool and sleek"}


def score_p3(reps: int) -> tuple[np.ndarray, dict]:
    """p3 Wind Breaker #C8F53A: fast and bright, G major, 140 BPM."""
    bpm = 140.0
    bar = 60.0 / bpm * 4.0
    bars = reps * 4 + 2
    n = int(round(bar * bars * SR))
    buf = np.zeros((n + int(5.0 * SR), 2))
    step8 = bar / 8.0
    step16 = bar / 16.0
    chords = [("G2", CHORD_MAJOR), ("E2", CHORD_MINOR), ("C2", CHORD_MAJOR), ("D2", CHORD_MAJOR)]
    arp = ["G4", "B4", "D5", "G5", "D5", "B4", "D5", "G5"]
    for idx in range(bars):
        t_bar = idx * bar
        c = idx % 4
        root, shape = chords[c]
        notes = chord_notes(root, shape)
        # bright, light pad
        for i, f0 in enumerate(notes):
            add_note(buf, t_bar, bar * 0.9, f0 * 2.0, "tri", gain=0.036, pan=-0.45 + 0.45 * i,
                     attack=0.12, decay=0.4, sustain=0.75, release=0.35, detune=0.005)
        # driving 8th bass with a clipped attack
        for s in range(8):
            add_note(buf, t_bar + s * step8, step8 * 0.62, notes[0] * (2.0 if s in (3, 7) else 1.0), "soft",
                     gain=0.16 if s % 2 == 0 else 0.11, pan=0.0, attack=0.004, decay=0.08, sustain=0.45,
                     release=0.06)
        # fast 16th arpeggio, bright plucks
        shift = (idx // 4) % 3
        for s in range(16):
            note = arp[(s + shift * 2) % len(arp)]
            add_note(buf, t_bar + s * step16, step16 * 1.15, freq(note), "pluck",
                     gain=0.075 if s % 4 == 0 else 0.052, pan=-0.35 if s % 2 == 0 else 0.35,
                     attack=0.003, decay=0.07, sustain=0.1, release=0.09)
        # four-on-the-floor soft kick, clap on 2 and 4, open hat on the offbeat
        for b in range(4):
            add_kick(buf, t_bar + b * bar / 4.0, gain=0.24 if b % 2 == 0 else 0.19)
        for b in (1, 3):
            add_noise(buf, t_bar + b * bar / 4.0, 0.11, gain=0.11, pan=0.05, hp=1100.0, lp=5200.0,
                      attack=0.001, decay=0.04, seed=3300 + idx * 4 + b)
        for s in range(8):
            add_noise(buf, t_bar + s * step8 + step16, 0.045, gain=0.05, pan=-0.2,
                      hp=5000.0, lp=10000.0, attack=0.001, decay=0.014, seed=3800 + idx * 8 + s)
    out = fold(buf, n)
    add_echo(out, 60.0 / bpm * 0.25, feedback=0.25, mixes=(0.12, 0.06, 0.03))
    out = fold(np.vstack([out, np.zeros((int(0.1 * SR), 2))]), n)
    return out, {"bpm": bpm, "bars": bars, "key": "G major", "mood": "fast and bright"}


def score_p4(reps: int) -> tuple[np.ndarray, dict]:
    """p4 Noblesse #5B33D6: regal and dark, D minor, 90 BPM."""
    bpm = 90.0
    bar = 60.0 / bpm * 4.0
    bars = reps * 4
    n = int(round(bar * bars * SR))
    buf = np.zeros((n + int(8.0 * SR), 2))
    step8 = bar / 8.0
    chords = [("D2", CHORD_MINOR), ("A#1", CHORD_MAJOR), ("G1", CHORD_MINOR), ("A1", (0, 4, 7, 10))]
    # regal harmonic line: D minor with raised 7th over the A chord
    melody = ["D4", "F4", "A4", "F4", "D4", "E4", "F4", "A4"]
    for r in range(reps):
        for c in range(4):
            idx = r * 4 + c
            t_bar = idx * bar
            root, shape = chords[c]
            notes = chord_notes(root, shape)
            # dark organ pad, slow and wide
            for i, f0 in enumerate(notes):
                add_note(buf, t_bar, bar * 1.05, f0 * 2.0, "organ", gain=0.055, pan=-0.5 + 0.34 * i,
                         attack=0.5, decay=0.8, sustain=0.9, release=0.7, detune=0.008)
                add_note(buf, t_bar, bar * 0.98, f0 * 4.0, "soft", gain=0.018, pan=0.45 - 0.3 * i,
                         attack=0.6, decay=0.6, sustain=0.85, release=0.6)
            # deep bass with a low timpani-like thump on the downbeat
            add_note(buf, t_bar, bar * 0.6, notes[0], "tri", gain=0.22, pan=0.0, attack=0.03, decay=0.4,
                     sustain=0.8, release=0.3)
            add_note(buf, t_bar + bar * 0.5, bar * 0.45, notes[0] * 2.0, "tri", gain=0.11, pan=0.0,
                     attack=0.04, decay=0.3, sustain=0.7, release=0.25)
            add_kick(buf, t_bar, gain=0.24, f_start=78.0, f_end=38.0, dur=0.5)
            add_kick(buf, t_bar + bar * 0.75, gain=0.11, f_start=68.0, f_end=36.0, dur=0.45)
            # harpsichord-like plucked line
            for s in range(8):
                f0 = freq(melody[(s + idx) % len(melody)]) * (1.0 if c != 3 else 1.0)
                if c == 3 and melody[(s + idx) % len(melody)] == "F4":
                    f0 *= 1.059463  # F# over A: raised leading tone (harmonic minor colour)
                add_note(buf, t_bar + s * step8, step8 * 0.8, f0, "pluck", gain=0.065 if s % 2 == 0 else 0.05,
                         pan=0.25 if s % 2 == 0 else -0.25, attack=0.004, decay=0.16, sustain=0.15, release=0.2)
                if s % 4 == 0:
                    add_note(buf, t_bar + s * step8, step8 * 0.8, f0 * 0.5, "pluck", gain=0.04, pan=-0.1,
                             attack=0.004, decay=0.15, sustain=0.12, release=0.2)
    out = fold(buf, n)
    add_echo(out, 60.0 / bpm * 0.75, feedback=0.4, mixes=(0.2, 0.12, 0.07, 0.04))
    out = fold(np.vstack([out, np.zeros((int(0.1 * SR), 2))]), n)
    return out, {"bpm": bpm, "bars": bars, "key": "D minor (harmonic)", "mood": "regal and dark"}


def score_p5(reps: int) -> tuple[np.ndarray, dict]:
    """p5 Tower of God #14C7B0: deep and mysterious, E dorian, 84 BPM."""
    bpm = 84.0
    bar = 60.0 / bpm * 4.0
    bars = reps * 4 + 3
    n = int(round(bar * bars * SR))
    buf = np.zeros((n + int(10.0 * SR), 2))
    step8 = bar / 8.0
    chords = [("E2", CHORD_MIN7), ("B1", CHORD_MIN7), ("G2", CHORD_MAJOR), ("C2", CHORD_MAJ7)]
    bells = ["E5", "B4", "G4", "F#4", "D4", "G4", "B4", "E5"]
    # whole-loop drone: exact whole cycles, so the seam is continuous and there is no gap
    add_drone(buf, freq("E1"), gain=0.16, shape="sine", pan=0.0, lfo_hz=0.05, depth=0.5)
    add_drone(buf, freq("E2"), gain=0.07, shape="soft", pan=-0.2, lfo_hz=0.08, depth=0.4)
    add_drone(buf, freq("B2"), gain=0.035, shape="tri", pan=0.25, lfo_hz=0.06, depth=0.5)
    for idx in range(bars):
        t_bar = idx * bar
        c = idx % 4
        root, shape = chords[c]
        notes = chord_notes(root, shape)
        # deep, slow pad that breathes
        for i, f0 in enumerate(notes):
            add_note(buf, t_bar, bar * 1.1, f0 * 2.0, "soft", gain=0.045, pan=-0.45 + 0.3 * i,
                     attack=0.9, decay=1.2, sustain=0.9, release=1.0, detune=0.009)
        # soft deep pulse on 1 and 3
        add_note(buf, t_bar, bar * 0.45, notes[0], "sine", gain=0.2, pan=0.0, attack=0.05, decay=0.4,
                 sustain=0.7, release=0.3)
        add_note(buf, t_bar + bar * 0.5, bar * 0.35, notes[0], "sine", gain=0.14, pan=0.0, attack=0.05,
                 decay=0.3, sustain=0.6, release=0.3)
        # sparse, far bells with long tails and echoes (the "tower" motif)
        if c in (0, 2):
            for s in (0, 3, 5):
                note = bells[(idx + s) % len(bells)]
                add_note(buf, t_bar + s * step8, bar * 0.5, freq(note), "bell", gain=0.07,
                         pan=-0.4 if s % 2 == 0 else 0.4, attack=0.008, decay=0.9, sustain=0.08, release=0.9)
        else:
            for s in (2, 6):
                note = bells[(idx + s + 1) % len(bells)]
                add_note(buf, t_bar + s * step8, bar * 0.4, freq(note), "bell", gain=0.055,
                         pan=0.35 if s == 2 else -0.35, attack=0.01, decay=0.8, sustain=0.06, release=0.8)
        # low soft thump and a shaker whisper
        add_kick(buf, t_bar, gain=0.16, f_start=64.0, f_end=34.0, dur=0.42)
        for s in (2, 6):
            add_noise(buf, t_bar + s * step8, 0.16, gain=0.028, pan=0.15 if s == 2 else -0.15,
                      hp=2600.0, lp=6500.0, attack=0.02, decay=0.06, seed=5500 + idx * 8 + s)
    out = fold(buf, n)
    add_echo(out, 60.0 / bpm * 1.0, feedback=0.42, mixes=(0.24, 0.15, 0.09, 0.05, 0.03))
    out = fold(np.vstack([out, np.zeros((int(0.1 * SR), 2))]), n)
    return out, {"bpm": bpm, "bars": bars, "key": "E dorian", "mood": "deep and mysterious"}


def score_p6(reps: int) -> tuple[np.ndarray, dict]:
    """p6 Solo Leveling #F0384B: hard and tense, D minor, 130 BPM."""
    bpm = 130.0
    bar = 60.0 / bpm * 4.0
    bars = reps * 4
    n = int(round(bar * bars * SR))
    buf = np.zeros((n + int(5.0 * SR), 2))
    step8 = bar / 8.0
    step16 = bar / 16.0
    chords = [("D2", CHORD_MINOR), ("A#1", CHORD_MAJOR), ("C2", CHORD_MAJOR), ("D2", CHORD_MINOR)]
    riff = ["D5", "F5", "E5", "D5", "A4", "D5", "F5", "E5"]
    for idx in range(bars):
        t_bar = idx * bar
        c = idx % 4
        root, shape = chords[c]
        notes = chord_notes(root, shape)
        # tense, thin string pad
        for i, f0 in enumerate(notes):
            add_note(buf, t_bar, bar * 0.92, f0 * 2.0, "saw", gain=0.026, pan=-0.4 + 0.4 * i,
                     attack=0.06, decay=0.3, sustain=0.7, release=0.25, detune=0.007)
        # hard pulsing 8th saw bass
        for s in range(8):
            add_note(buf, t_bar + s * step8, step8 * 0.55, notes[0], "saw", gain=0.2 if s % 2 == 0 else 0.12,
                     pan=0.0, attack=0.004, decay=0.07, sustain=0.4, release=0.05)
            add_note(buf, t_bar + s * step8, step8 * 0.5, notes[0] * 0.5, "sine", gain=0.12, pan=0.0,
                     attack=0.004, decay=0.08, sustain=0.5, release=0.05)
        # staccato string stabs on the offbeat
        for s in (1, 3, 5, 7):
            for f0 in notes[1:]:
                add_note(buf, t_bar + s * step8, step8 * 0.32, f0 * 2.0, "saw", gain=0.05,
                         pan=0.3 if s in (1, 5) else -0.3, attack=0.005, decay=0.05, sustain=0.35, release=0.05)
        # urgent 16th riff with a minor-second bite
        for s in range(16):
            note = riff[(s * 3 + idx) % len(riff)]
            f0 = freq(note) * (1.0 if s % 8 != 7 else 1.059463)
            add_note(buf, t_bar + s * step16, step16 * 1.05, f0, "pluck", gain=0.06 if s % 4 == 0 else 0.042,
                     pan=-0.3 if s % 2 == 0 else 0.3, attack=0.003, decay=0.06, sustain=0.12, release=0.08)
        # heavy kick on 1 and the "and" of 2, snare on 2 and 4, ticking hats
        add_kick(buf, t_bar, gain=0.32, f_start=120.0, f_end=46.0, dur=0.26)
        add_kick(buf, t_bar + bar * 0.375, gain=0.2, f_start=110.0, f_end=46.0, dur=0.22)
        add_kick(buf, t_bar + bar * 0.5, gain=0.24, f_start=112.0, f_end=44.0, dur=0.24)
        for b in (1, 3):
            add_noise(buf, t_bar + b * bar / 4.0, 0.14, gain=0.13, pan=0.0, hp=900.0, lp=4600.0,
                      attack=0.001, decay=0.045, seed=6600 + idx * 4 + b)
        for s in range(8):
            add_noise(buf, t_bar + s * step8, 0.04, gain=0.045, pan=0.25 if s % 2 else -0.25,
                      hp=5200.0, lp=10500.0, attack=0.001, decay=0.012, seed=6800 + idx * 8 + s)
    out = fold(buf, n)
    add_echo(out, 60.0 / bpm * 0.375, feedback=0.24, mixes=(0.11, 0.05, 0.03))
    out = fold(np.vstack([out, np.zeros((int(0.1 * SR), 2))]), n)
    return out, {"bpm": bpm, "bars": bars, "key": "D minor", "mood": "hard and tense"}


ZONES = [
    {"slot": "zone_p1_music", "zone": "p1", "title": "The Sound of Your Heart", "accent": "#FF8A2B",
     "file": "zone_p1_music.ogg", "build": score_p1, "reps": 7,
     "displayName": "SAM Zone 1 Music - The Sound of Your Heart 0.73",
     "description": "Steal a Manhwa Pack zone music 0.73.0: p1 The Sound of Your Heart, warm and bouncy loop (D major, 100 BPM). Seamless OGG, -18 LUFS."},
    {"slot": "zone_p2_music", "zone": "p2", "title": "Lookism", "accent": "#00D4FF",
     "file": "zone_p2_music.ogg", "build": score_p2, "reps": 7, "displayName": "SAM Zone 2 Music - Lookism (0.73.0)",
     "description": "Steal a Manhwa Pack zone music 0.73.0: p2 Lookism, cool and sleek loop (E minor, 108 BPM). Seamless OGG, -18 LUFS."},
    {"slot": "zone_p3_music", "zone": "p3", "title": "Wind Breaker", "accent": "#C8F53A",
     "file": "zone_p3_music.ogg", "build": score_p3, "reps": 9,
     "displayName": "SAM Zone 3 Music - Wind Breaker (0.73.0)",
     "description": "Steal a Manhwa Pack zone music 0.73.0: p3 Wind Breaker, fast and bright loop (G major, 140 BPM). Seamless OGG, -18 LUFS."},
    {"slot": "zone_p4_music", "zone": "p4", "title": "Noblesse", "accent": "#5B33D6",
     "file": "zone_p4_music.ogg", "build": score_p4, "reps": 7,
     "displayName": "SAM Zone 4 Music - Noblesse (0.73.0)",
     "description": "Steal a Manhwa Pack zone music 0.73.0: p4 Noblesse, regal and dark loop (D minor, 90 BPM). Seamless OGG, -18 LUFS."},
    {"slot": "zone_p5_music", "zone": "p5", "title": "Tower of God", "accent": "#14C7B0",
     "file": "zone_p5_music.ogg", "build": score_p5, "reps": 6,
     "displayName": "SAM Zone 5 Music - Tower of God (0.73.0)",
     "description": "Steal a Manhwa Pack zone music 0.73.0: p5 Tower of God, deep and mysterious loop (E dorian, 84 BPM). Seamless OGG, -18 LUFS."},
    {"slot": "zone_p6_music", "zone": "p6", "title": "Solo Leveling", "accent": "#F0384B",
     "file": "zone_p6_music.ogg", "build": score_p6, "reps": 9,
     "displayName": "SAM Zone 6 Music - Solo Leveling (0.73.0)",
     "description": "Steal a Manhwa Pack zone music 0.73.0: p6 Solo Leveling, hard and tense loop (D minor, 130 BPM). Seamless OGG, -18 LUFS."},
]


# ===== Measuring (ffmpeg on the decoded OGG) =====
def run(cmd: list[str], stdin=None) -> subprocess.CompletedProcess:
    return subprocess.run(cmd, input=stdin, stdout=subprocess.PIPE, stderr=subprocess.PIPE, check=False)


def measure_loudness(path: str) -> dict:
    r = run(["ffmpeg", "-hide_banner", "-nostats", "-i", path, "-filter_complex",
             "ebur128=peak=true", "-f", "null", "-"])
    text = r.stderr.decode("utf-8", "replace")
    lufs = None
    peak = None
    in_summary = False
    for line in text.splitlines():
        if "Summary:" in line:
            in_summary = True
        s = line.strip()
        if in_summary and s.startswith("I:"):
            lufs = float(s.split()[1])
        if in_summary and s.startswith("Peak:"):
            peak = float(s.split()[1])
    if lufs is None or peak is None:
        raise RuntimeError("could not read ebur128 summary for " + path)
    return {"lufs": lufs, "truePeakDb": peak}


def decode_float(path: str) -> tuple[np.ndarray, int, int]:
    info = run(["ffprobe", "-v", "error", "-select_streams", "a:0", "-show_entries",
                "stream=channels,sample_rate,codec_name", "-of", "default=nw=1", path])
    meta = {}
    for line in info.stdout.decode().splitlines():
        if "=" in line:
            k, v = line.split("=", 1)
            meta[k] = v
    r = run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-i", path, "-f", "f32le", "-acodec", "pcm_f32le", "-"])
    data = np.frombuffer(r.stdout, dtype=np.float32).astype(np.float64)
    ch = int(meta.get("channels", "2"))
    data = data.reshape(-1, ch)
    return data, int(meta.get("sample_rate", "0")), ch


def seam_metrics(x: np.ndarray) -> dict:
    """Seam = join of last decoded sample to first. Click test compares the seam step with the
    largest natural sample-to-sample step in the first and last 2 ms (no click if the seam step
    is not bigger than the signal's own steps). Gap test compares RMS of the 20 ms around the
    seam (half at each end) with the whole-track RMS (a gap would be far quieter; a loud downbeat
    at the seam is fine and reported as a positive dB number)."""
    n = x.shape[0]
    seam_jump = float(np.max(np.abs(x[0] - x[n - 1])))
    k = int(0.002 * SR)
    local_steps = np.concatenate([np.abs(np.diff(x[:k], axis=0)).ravel(), np.abs(np.diff(x[n - k:], axis=0)).ravel()])
    local_max = float(np.max(local_steps)) if local_steps.size else 0.0
    p999 = float(np.percentile(np.abs(np.diff(x, axis=0)).ravel(), 99.9))
    w = int(0.010 * SR)
    seam_rms = float(np.sqrt(np.mean(np.concatenate([x[n - w:], x[:w]], axis=0) ** 2)))
    track_rms = float(np.sqrt(np.mean(x ** 2)))
    db = lambda v: round(20.0 * math.log10(max(v, 1e-12)), 2)
    return {
        "seamJumpDb": db(seam_jump),
        "seamLocalMaxStepDb": db(local_max),
        "seamStepRatio": round(seam_jump / max(local_max, 1e-12), 3),
        "seamP999StepDb": db(p999),
        "seamWindowRmsDb": db(seam_rms),
        "trackRmsDb": db(track_rms),
        "gapDb": round(db(seam_rms) - db(track_rms), 2),
        "click": bool(seam_jump > local_max * 1.02 and seam_jump > p999 * 1.02),
        "samples": int(n),
    }


def encode_ogg(x: np.ndarray, out_path: str) -> None:
    pcm = x.astype(np.float32).tobytes()
    r = run(["ffmpeg", "-y", "-hide_banner", "-loglevel", "error", "-f", "f32le", "-ar", str(SR), "-ac", "2",
             "-i", "pipe:0", "-c:a", "libvorbis", "-q:a", VORBIS_Q, "-ar", str(SR), "-ac", "2", out_path], stdin=pcm)
    if r.returncode != 0:
        raise RuntimeError("ffmpeg encode failed: " + r.stderr.decode("utf-8", "replace")[:400])


def master(x: np.ndarray) -> np.ndarray:
    """Remove DC, set the peak to PEAK_TARGET_DB as a starting point, and add headroom."""
    x = x - np.mean(x, axis=0)
    peak = float(np.max(np.abs(x)))
    if peak <= 0:
        raise RuntimeError("silent render")
    return x * ((10.0 ** (PEAK_TARGET_DB / 20.0)) / peak)


def build_zone(spec: dict) -> dict:
    t0 = time.time()
    x, meta = spec["build"](spec["reps"])
    x = master(x)
    # Fold after mastering: the master gain is linear, so periodicity is kept.
    n = x.shape[0]
    x = fold(np.vstack([x, np.zeros((int(0.05 * SR), 2))]), n)
    # Two-pass loudness: measure the encoded OGG, scale the source, encode again.
    out_path = os.path.join(OUT_DIR, spec["file"])
    gain = 1.0
    metrics = None
    seam = None
    decoded_n = 0
    for _attempt in range(5):
        encode_ogg(x * gain, out_path)
        loud = measure_loudness(out_path)
        decoded, sr, ch = decode_float(out_path)
        metrics = loud
        seam = seam_metrics(decoded)
        decoded_n = decoded.shape[0]
        peak_db = seam["seamJumpDb"]  # not the peak; compute separately below
        sample_peak = round(20.0 * math.log10(max(float(np.max(np.abs(decoded))), 1e-12)), 2)
        metrics["samplePeakDb"] = sample_peak
        delta = TARGET_LUFS - loud["lufs"]
        peak_ok = sample_peak <= PEAK_CEIL_DB and loud["truePeakDb"] <= PEAK_CEIL_DB
        if abs(delta) <= 0.15 and peak_ok and not seam["click"]:
            break
        if delta > 0 and sample_peak + delta > PEAK_CEIL_DB - 0.1:
            # cannot add gain without crossing the ceiling: soft-limit instead
            x = np.tanh(x * gain * 1.05) / 1.05
            gain = 10.0 ** (delta / 20.0) * (1.0 / gain)
            # renormalise x peak to leave the ceiling safe
            p = float(np.max(np.abs(x)))
            x = x * ((10.0 ** ((PEAK_CEIL_DB - 0.4) / 20.0)) / p)
            gain = 1.0
        else:
            gain = gain * (10.0 ** (delta / 20.0))
    duration = decoded_n / float(sr)
    size = os.path.getsize(out_path)
    result = {
        "slot": spec["slot"], "zone": spec["zone"], "zoneTitle": spec["title"], "accent": spec["accent"],
        "file": spec["file"], "displayName": spec["displayName"], "description": spec["description"],
        "format": "OGG Vorbis (libvorbis q5), 44.1 kHz stereo",
        "sampleRate": sr, "channels": ch, "durationSeconds": round(duration, 3),
        "fileSizeBytes": size, "loudnessLufs": round(metrics["lufs"], 2),
        "truePeakDb": round(metrics["truePeakDb"], 2), "samplePeakDb": metrics["samplePeakDb"],
        "seam": seam, "meta": {**meta, "reps": spec["reps"]},
        "targets": {"lufs": TARGET_LUFS, "peakCeilDb": PEAK_CEIL_DB},
        "buildSeconds": round(time.time() - t0, 1),
    }
    ok = (60.0 <= duration <= 90.0 and 0.0 <= sr == 44100 and ch == 2 and abs(metrics["lufs"] - TARGET_LUFS) <= 0.3
          and metrics["samplePeakDb"] <= PEAK_CEIL_DB and metrics["truePeakDb"] <= PEAK_CEIL_DB
          and not seam["click"] and seam["gapDb"] >= -3.0)
    result["withinTargets"] = bool(ok)
    print("%-14s %7.3f s %8d B  LUFS %6.2f  peak %6.2f  seam jump %6.2f dBFS (local max %6.2f, ratio %.2f)  gap %+5.2f dB  %s  (%.1fs)" % (
        spec["slot"], duration, size, metrics["lufs"], metrics["samplePeakDb"], seam["seamJumpDb"],
        seam["seamLocalMaxStepDb"], seam["seamStepRatio"], seam["gapDb"], "OK" if ok else "FAIL",
        time.time() - t0), flush=True)
    return result


def main() -> int:
    only = None
    args = sys.argv[1:]
    for i, a in enumerate(args):
        if a == "--only":
            only = set(args[i + 1:])
    os.makedirs(OUT_DIR, exist_ok=True)
    report_path = os.path.join(OUT_DIR, "build_report_v73.json")
    old = {}
    if os.path.exists(report_path):
        try:
            with open(report_path, "r", encoding="utf-8") as fh:
                for row in json.load(fh).get("tracks", []):
                    old[row["slot"]] = row
        except Exception:
            old = {}
    results = []
    failures = 0
    for spec in ZONES:
        if only and spec["zone"] not in only and spec["slot"] not in only:
            if spec["slot"] in old:
                results.append(old[spec["slot"]])
            continue
        row = build_zone(spec)
        if not row["withinTargets"]:
            failures += 1
        results.append(row)
    if not only:
        order = {z["slot"]: i for i, z in enumerate(ZONES)}
        results.sort(key=lambda r: order.get(r["slot"], 99))
        doc = {
            "pack": "v73", "game": "Steal a Manhwa Pack", "release": "0.73.0 (Roblox v65)",
            "purpose": "Zone Music Loop Pass: six seamless stereo zone music loops, one per zone.",
            "format": "OGG Vorbis (libvorbis q5), 44.1 kHz stereo",
            "targets": {"integratedLufs": TARGET_LUFS, "peakCeilDb": PEAK_CEIL_DB,
                        "minSeconds": 60.0, "maxSeconds": 90.0,
                        "seam": "decoded OGG: seam step is not bigger than the largest natural step in the last/first 2 ms (no click), and the 20 ms window around the seam is no more than 3 dB quieter than track RMS (no gap)"},
            "measureTool": "ffmpeg 7.0.2 (ebur128=peak=true, f32le decode) via audio/gen_music_v73.py",
            "rebuildCommand": "cd audio && PYTHONPATH=/tmp/pylib72 python3 gen_music_v73.py",
            "tracks": results,
        }
        with open(report_path, "w", encoding="utf-8") as fh:
            json.dump(doc, fh, indent=2)
            fh.write("\n")
    print("built %d loop(s) -> %s" % (len(results), OUT_DIR))
    return 1 if failures else 0


if __name__ == "__main__":
    raise SystemExit(main())
