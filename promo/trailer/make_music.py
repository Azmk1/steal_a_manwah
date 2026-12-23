#!/usr/bin/env python3
"""Synthesize the 30 s royalty-free music bed for the trailer (no samples, pure numpy).

  python3 promo/trailer/make_music.py promo/trailer/music/trailer_bed.wav

Sections match the picture cut (seconds):
  0-4 hook (low drone, pulse, riser into the cut)      4-9 alarm + tension (RUN!)
  9-12.2 chase (driving beat)  12.2-15 safe zone (bright pad)  15-22 hatch (build, burst at 17.2)
  22-27 montage (fast beat)    27-30 end card (resolve + tail)
"""
import sys
import wave
from pathlib import Path

import numpy as np

SR = 48000
DUR = 30.0
N = int(SR * DUR)
t = np.arange(N) / SR
L = np.zeros(N)
R = np.zeros(N)


def add(sig, start, gain=1.0, pan=0.0):
    i0 = int(start * SR)
    if i0 >= N:
        return
    n = min(len(sig), N - i0)
    gl = gain * np.sqrt((1.0 - pan) / 2.0) * 1.4142
    gr = gain * np.sqrt((1.0 + pan) / 2.0) * 1.4142
    L[i0:i0 + n] += sig[:n] * gl
    R[i0:i0 + n] += sig[:n] * gr


def env(n, a=0.005, r=0.05):
    e = np.ones(n)
    na, nr = max(1, int(a * SR)), max(1, int(r * SR))
    na, nr = min(na, n), min(nr, n)
    e[:na] *= np.linspace(0, 1, na)
    e[-nr:] *= np.linspace(1, 0, nr)
    return e


def midi(m):
    return 440.0 * 2.0 ** ((m - 69) / 12.0)


def note(freq, dur, kind="saw", vib=0.0, detune=0.0, cutoff=None):
    n = int(dur * SR)
    tt = np.arange(n) / SR
    f = freq * (1.0 + detune)
    ph = 2 * np.pi * (f * tt + (vib * f / 5.0) * np.sin(2 * np.pi * 5.0 * tt) / (2 * np.pi))
    if kind == "sine":
        s = np.sin(ph)
    elif kind == "tri":
        s = 2 / np.pi * np.arcsin(np.sin(ph))
    elif kind == "square":
        s = np.tanh(4.0 * np.sin(ph))
    else:
        s = 2.0 * ((ph / (2 * np.pi)) % 1.0) - 1.0
        s = 0.6 * s + 0.4 * np.sign(np.sin(ph))
    if cutoff is not None:
        # one-pole low-pass
        a = np.exp(-2 * np.pi * cutoff / SR)
        y = np.empty_like(s)
        acc = 0.0
        for i in range(n):
            acc = (1 - a) * s[i] + a * acc
            y[i] = acc
        s = y
    return s


def kick(dur=0.28, f0=130.0, f1=44.0):
    n = int(dur * SR)
    tt = np.arange(n) / SR
    f = f1 + (f0 - f1) * np.exp(-tt / 0.035)
    ph = 2 * np.pi * np.cumsum(f) / SR
    s = np.sin(ph) * np.exp(-tt / 0.10)
    return s * env(n, 0.001, 0.02)


def snare(dur=0.16):
    n = int(dur * SR)
    tt = np.arange(n) / SR
    noise = np.random.default_rng(7).uniform(-1, 1, n)
    return (noise * np.exp(-tt / 0.045) * 0.6 + np.sin(2 * np.pi * 190 * tt) * np.exp(-tt / 0.03) * 0.5) * env(n, 0.001, 0.02)


def hat(dur=0.06):
    n = int(dur * SR)
    tt = np.arange(n) / SR
    noise = np.random.default_rng(11).uniform(-1, 1, n)
    noise = np.diff(noise, prepend=0.0)
    return noise * np.exp(-tt / 0.02) * 0.35


def riser(dur, f0=180.0, f1=1400.0):
    n = int(dur * SR)
    tt = np.arange(n) / SR
    f = f0 * (f1 / f0) ** (tt / dur)
    ph = 2 * np.pi * np.cumsum(f) / SR
    s = np.sin(ph) * 0.5 + 0.2 * np.sin(2 * ph)
    nz = np.random.default_rng(3).uniform(-1, 1, n)
    nz = np.diff(nz, prepend=0.0) * 0.25
    return (s + nz) * (tt / dur) ** 1.6 * env(n, 0.05, 0.03)


def impact(dur=1.6):
    n = int(dur * SR)
    tt = np.arange(n) / SR
    f = 40.0 + 55.0 * np.exp(-tt / 0.12)
    s = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-tt / 0.45)
    nz = np.random.default_rng(5).uniform(-1, 1, n) * np.exp(-tt / 0.16)
    return (s * 1.0 + nz * 0.22) * env(n, 0.002, 0.3)


rng = np.random.default_rng(2026)
# ---------- 0-4 s: hook ----------
add(note(midi(33), 4.2, "saw", cutoff=180) * 0.5 * env(int(4.2 * SR), 0.4, 0.3), 0.0, 0.55, 0.0)
add(note(midi(45), 4.2, "tri", cutoff=600) * 0.35 * env(int(4.2 * SR), 0.8, 0.3), 0.0, 0.35, 0.0)
for i, st in enumerate([0.85, 1.35, 1.85, 2.35, 2.85, 3.35]):
    add(note(midi(57 if i % 2 == 0 else 60), 0.32, "tri") * env(int(0.32 * SR), 0.005, 0.25), st, 0.28, (-1) ** i * 0.35)
add(riser(0.9, 240, 1500), 3.1, 0.45, 0.0)
add(impact(1.4), 0.8, 0.55, 0.0)
add(impact(1.8), 3.95, 0.6, 0.0)

# ---------- 4-9 s: alarm + tension ----------
beat = 60.0 / 132.0
amb = (note(midi(31), 5.2, "saw", cutoff=200) * 0.5 + note(midi(43), 5.2, "saw", cutoff=260) * 0.3) * env(int(5.2 * SR), 0.15, 0.3)
add(amb, 4.0, 0.42, 0.0)
add(note(midi(38), 5.2, "saw", cutoff=230) * 0.28 * env(int(5.2 * SR), 0.3, 0.3), 4.0, 0.35, 0.15)
# two-tone alarm
for i in range(10):
    f = midi(69) if i % 2 == 0 else midi(64)
    s = note(f, 0.24, "square", cutoff=1800) * env(int(0.24 * SR), 0.01, 0.06)
    add(s, 4.5 + i * 0.46, 0.13, 0.55 if i % 2 == 0 else -0.55)
# bass pulse
for i in range(int(5.0 / beat) + 1):
    st = 4.0 + i * beat
    if st > 8.9:
        break
    add(kick(0.24, 120, 46), st, 0.55, 0.0)
    for h in (0.0, beat / 2):
        add(note(midi(31), beat * 0.42, "saw", cutoff=320) * env(int(beat * 0.42 * SR), 0.005, 0.05), st + h, 0.25, 0.0)
for i in range(8):
    add(snare(0.12), 4.5 + i * beat, 0.22, 0.1)
add(impact(1.6), 6.25, 0.65, 0.0)
add(riser(0.8, 300, 1800), 8.2, 0.4, 0.0)

# ---------- 9-12.2 s: chase ----------
chase_beat = 60.0 / 156.0
ch = 9.0
i = 0
while ch < 12.3:
    add(kick(0.24, 150, 44), ch, 0.72, 0.0)
    add(hat(0.05), ch + chase_beat / 2, 0.7, 0.25)
    add(snare(0.13), ch + chase_beat, 0.38 if i % 2 else 0.24, -0.1)
    # bass riff (E minor arpeggio)
    for j, m in enumerate([40, 40, 43, 40, 45, 40, 47, 45]):
        st = ch + j * chase_beat / 2
        add(note(midi(m), chase_beat / 2 * 0.9, "saw", cutoff=700) * env(int(chase_beat / 2 * 0.9 * SR), 0.004, 0.04), st, 0.30, 0.0)
    for j, m in enumerate([64, 67, 71, 74, 71, 67]):
        st = ch + j * chase_beat / 2
        add(note(midi(m), chase_beat / 2 * 0.8, "square", cutoff=2400) * env(int(chase_beat / 2 * 0.8 * SR), 0.004, 0.06), st, 0.085, 0.45 if j % 2 else -0.45)
    ch += chase_beat * 2
    i += 1

# ---------- 12.2-15 s: safe zone (bright) ----------
safe = 12.2
for j, m in enumerate([52, 56, 59, 64, 68, 71]):
    add(note(midi(m), 3.0, "tri", detune=0.003 * (j - 2.5)) * env(int(3.0 * SR), 0.25, 0.5), safe, 0.17, (j - 2.5) * 0.25)
add(note(midi(40), 2.9, "sine") * env(int(2.9 * SR), 0.05, 0.5), safe, 0.32, 0.0)
for j, m in enumerate([76, 80, 83, 88, 83, 80]):
    add(note(midi(m), 0.3, "tri") * env(int(0.3 * SR), 0.004, 0.2), safe + 0.1 + j * 0.18, 0.16, (-1) ** j * 0.4)
add(impact(1.1), safe + 0.02, 0.35, 0.0)

# ---------- 15-22 s: hatch ----------
ht = 15.0
hold = (note(midi(36), 2.2, "saw", cutoff=260) * 0.6 + note(midi(43), 2.2, "saw", cutoff=300) * 0.4) * env(int(2.2 * SR), 0.2, 0.2)
add(hold, ht, 0.4, 0.0)
for k in range(8):
    add(kick(0.1, 90, 60), ht + k * 0.26, 0.16 + k * 0.04, 0.0)
add(riser(1.9, 200, 2200), ht + 0.25, 0.55, 0.0)
add(impact(2.0), 17.2, 0.75, 0.0)
# burst shimmer
for j in range(24):
    m = [76, 79, 83, 86, 88, 91, 95][j % 7] + 12 * (j // 7 % 2)
    add(note(midi(m), 0.35, "tri") * env(int(0.35 * SR), 0.002, 0.3), 17.22 + j * 0.045, 0.10, rng.uniform(-0.7, 0.7))
for j, m in enumerate([48, 52, 55, 60, 64, 67, 72]):
    add(note(midi(m), 4.6, "tri", detune=0.003 * (j - 3)) * env(int(4.6 * SR), 0.15, 1.2), 17.25, 0.13, (j - 3) * 0.22)
for j, m in enumerate([36, 36, 43, 48, 43, 48, 52, 48]):
    st = 17.6 + j * 0.3
    add(kick(0.2, 130, 46), st, 0.42, 0.0)
    add(note(midi(m), 0.26, "saw", cutoff=600) * env(int(0.26 * SR), 0.004, 0.04), st, 0.28, 0.0)
for j in range(10):
    add(snare(0.1), 17.6 + j * 0.3 + 0.15, 0.12, 0.2)

# ---------- 22-27 s: montage ----------
mb = 60.0 / 168.0
cuts = [22.0 + i * 4.0 / 12.0 for i in range(12)] + [26.0, 26.4, 26.8]
i = 0
mt = 22.0
while mt < 26.95:
    add(kick(0.22, 150, 44), mt, 0.70, 0.0)
    add(hat(0.04), mt + mb / 2, 0.6, 0.3)
    add(snare(0.11), mt + mb, 0.36, -0.2)
    for j, m in enumerate([43, 43, 46, 48, 43, 48, 50, 48]):
        add(note(midi(m), mb / 2 * 0.88, "saw", cutoff=900) * env(int(mb / 2 * 0.88 * SR), 0.004, 0.035), mt + j * mb / 2, 0.28, 0.0)
    mt += mb * 2
    i += 1
for c in cuts:
    add(snare(0.09), c, 0.2, 0.0)
    add(riser(0.3, 500, 2000), max(22.0, c - 0.3), 0.16, 0.0)
for j, m in enumerate([55, 59, 62, 67]):
    add(note(midi(m), 4.6, "square", cutoff=1600) * env(int(4.6 * SR), 0.02, 0.4), 22.0, 0.075, (j - 1.5) * 0.3)
add(riser(0.95, 240, 2400), 26.0, 0.5, 0.0)

# ---------- 27-30 s: end card ----------
add(impact(2.8), 27.0, 0.8, 0.0)
for j, m in enumerate([36, 48, 55, 60, 64, 67, 72, 76]):
    add(note(midi(m), 2.95, "tri", detune=0.004 * (j - 3)) * env(int(2.95 * SR), 0.02, 1.6), 27.0, 0.16, (j - 3) * 0.2)
for j, m in enumerate([72, 76, 79, 84]):
    add(note(midi(m), 2.4, "square", cutoff=2000) * env(int(2.4 * SR), 0.02, 1.4), 27.05 + j * 0.12, 0.075, (j - 1.5) * 0.35)
for st in (27.0, 27.5, 28.0):
    add(kick(0.3, 120, 42), st, 0.35, 0.0)

# ---------- master: gentle fade in/out, soft clip, normalize ----------
fade_in = np.minimum(1.0, t / 0.35)
fade_out = np.minimum(1.0, (DUR - t) / 1.1)
master = fade_in * fade_out
L *= master
R *= master
peak = max(np.max(np.abs(L)), np.max(np.abs(R)))
target_peak = 10 ** (-4.0 / 20.0)
L = np.tanh(L / peak * 1.35) / np.tanh(1.35) * target_peak
R = np.tanh(R / peak * 1.35) / np.tanh(1.35) * target_peak
rms = np.sqrt(np.mean(((L + R) / 2.0) ** 2))
print(f"peak {20 * np.log10(target_peak):.1f} dBFS, rms {20 * np.log10(rms):.1f} dBFS")

out = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).with_name("trailer_bed.wav")
out.parent.mkdir(parents=True, exist_ok=True)
stereo = np.empty(2 * N, dtype=np.int16)
stereo[0::2] = np.clip(L * 32767, -32768, 32767).astype(np.int16)
stereo[1::2] = np.clip(R * 32767, -32768, 32767).astype(np.int16)
with wave.open(str(out), "wb") as w:
    w.setnchannels(2)
    w.setsampwidth(2)
    w.setframerate(SR)
    w.writeframes(stereo.tobytes())
print("WROTE", out)
