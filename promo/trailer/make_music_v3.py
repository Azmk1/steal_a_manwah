#!/usr/bin/env python3
"""Build the 30.0 s stereo audio bed for the v3 trailer (Steal a Manhwa Pack).

  python3 promo/trailer/make_music_v3.py

1. Calls audio/gen_audio_v2.py to render the game's own sound effects into
   promo/trailer/music/pack/ (guardian_growl, struggle_tick, ui_toggle, pack_land,
   hatch_epic, level_up, mythic_victory).
2. Synthesizes a 120 BPM bed with numpy (no samples, no third-party music) so every
   cut and the hatch burst at 14.6 s land on a beat.
3. Mixes the game effects on top and writes promo/trailer/music/trailer_bed_v3.wav.

Picture cut points (seconds): 0.0, 4.0, 8.0, 11.0, 14.0, burst 14.6, 17.5, 22.0, 27.0, end 30.0.
"""
import subprocess
import sys
import wave
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
PACK = HERE / "music" / "pack"
OUT = HERE / "music" / "trailer_bed_v3.wav"
SR = 48000
DUR = 30.0
N = int(SR * DUR)
BEAT = 0.5  # 120 BPM
rng = np.random.default_rng(20261224)


def render_pack():
    names = ["guardian_growl", "struggle_tick", "ui_toggle", "pack_land", "hatch_epic", "level_up", "mythic_victory"]
    need = [PACK / "gameplay" / "guardian_growl.wav", PACK / "stingers" / "hatch_epic.wav", PACK / "jingles" / "mythic_victory.wav"]
    if all(p.exists() for p in need):
        return
    subprocess.run(
        [sys.executable, str(ROOT / "audio" / "gen_audio_v2.py"), "--only", *names, "--out", str(PACK)],
        check=True,
    )


def read_wav(path):
    with wave.open(str(path), "rb") as w:
        ch = w.getnchannels()
        sw = w.getsampwidth()
        sr = w.getframerate()
        raw = w.readframes(w.getnframes())
    assert sw == 2, "expect 16-bit wav"
    a = np.frombuffer(raw, dtype="<i2").astype(np.float32) / 32768.0
    if ch > 1:
        a = a.reshape(-1, ch).mean(axis=1)
    if sr != SR:
        n = int(round(len(a) * SR / sr))
        a = np.interp(np.linspace(0, len(a) - 1, n), np.arange(len(a)), a).astype(np.float32)
    return a


def bus():
    return np.zeros(N, dtype=np.float32), np.zeros(N, dtype=np.float32)


L, R = bus()


def add(sig, start, gain=1.0, pan=0.0):
    i0 = int(round(start * SR))
    if i0 < 0:
        sig = sig[-i0:]
        i0 = 0
    if i0 >= N:
        return
    n = min(len(sig), N - i0)
    gl = gain * np.sqrt((1.0 - pan) / 2.0) * 1.4142
    gr = gain * np.sqrt((1.0 + pan) / 2.0) * 1.4142
    L[i0:i0 + n] += sig[:n] * gl
    R[i0:i0 + n] += sig[:n] * gr


def env(n, a=0.004, r=0.06):
    e = np.ones(n, dtype=np.float32)
    na = min(max(1, int(a * SR)), n)
    nr = min(max(1, int(r * SR)), n)
    e[:na] *= np.linspace(0, 1, na, dtype=np.float32)
    e[-nr:] *= np.linspace(1, 0, nr, dtype=np.float32)
    return e


def midi(m):
    return 440.0 * 2.0 ** ((m - 69) / 12.0)


def tone(freq, dur, kind="sine", detune=0.0, cutoff=None):
    n = int(dur * SR)
    t = np.arange(n, dtype=np.float32) / SR
    f = freq * (1.0 + detune)
    ph = 2 * np.pi * f * t
    if kind == "sine":
        s = np.sin(ph)
    elif kind == "tri":
        s = (2 / np.pi) * np.arcsin(np.sin(ph))
    elif kind == "square":
        s = np.tanh(4.0 * np.sin(ph))
    else:  # saw
        s = 2.0 * ((ph / (2 * np.pi)) % 1.0) - 1.0
        s = 0.65 * s + 0.35 * np.sign(np.sin(ph))
    if cutoff is not None:
        # FFT brick-ish low-pass: zero the bins above cutoff (fast, no per-sample loop)
        sp = np.fft.rfft(s)
        freqs = np.fft.rfftfreq(n, 1.0 / SR)
        sp[freqs > cutoff] *= np.exp(-(freqs[freqs > cutoff] - cutoff) / (cutoff * 0.35))
        s = np.fft.irfft(sp, n).astype(np.float32)
    return s.astype(np.float32)


def pad_chord(notes, dur, gain=0.12, cutoff=1200, attack=0.25, release=0.6):
    n = int(dur * SR)
    out = np.zeros(n, dtype=np.float32)
    for m in notes:
        for d in (-0.006, 0.0, 0.007):
            out += tone(midi(m), dur, "saw", detune=d, cutoff=cutoff) * (gain / 3.0)
    e = np.ones(n, dtype=np.float32)
    na = min(int(attack * SR), n)
    nr = min(int(release * SR), n)
    e[:na] *= np.linspace(0, 1, na, dtype=np.float32) ** 1.5
    e[-nr:] *= np.linspace(1, 0, nr, dtype=np.float32) ** 1.5
    return out * e


def kick(dur=0.32, f0=140.0, f1=46.0, decay=0.11):
    n = int(dur * SR)
    t = np.arange(n, dtype=np.float32) / SR
    f = f1 + (f0 - f1) * np.exp(-t / 0.045)
    ph = 2 * np.pi * np.cumsum(f) / SR
    s = np.tanh(1.6 * np.sin(ph)) * np.exp(-t / decay)
    click = rng.uniform(-1, 1, n).astype(np.float32) * np.exp(-t / 0.003) * 0.25
    return (s + click) * env(n, 0.001, 0.03)


def snare(dur=0.22):
    n = int(dur * SR)
    t = np.arange(n, dtype=np.float32) / SR
    nz = rng.uniform(-1, 1, n).astype(np.float32)
    nz = np.diff(nz, prepend=0.0)
    body = np.sin(2 * np.pi * 185 * t) * np.exp(-t / 0.045)
    return (nz * np.exp(-t / 0.06) * 0.55 + body * 0.55) * env(n, 0.001, 0.02)


def clap(dur=0.2):
    n = int(dur * SR)
    t = np.arange(n, dtype=np.float32) / SR
    nz = rng.uniform(-1, 1, n).astype(np.float32)
    e = np.exp(-t / 0.05) + 0.4 * np.exp(-np.abs(t - 0.02) / 0.012)
    return np.tanh(2.0 * nz * e) * 0.5 * env(n, 0.001, 0.02)


def hat(dur=0.07, open_=False):
    n = int(dur * SR)
    t = np.arange(n, dtype=np.float32) / SR
    nz = np.diff(rng.uniform(-1, 1, n).astype(np.float32), prepend=0.0)
    return nz * np.exp(-t / (0.06 if open_ else 0.018)) * (0.32 if open_ else 0.25) * env(n, 0.0005, 0.01)


def crash(dur=1.8):
    n = int(dur * SR)
    t = np.arange(n, dtype=np.float32) / SR
    nz = np.diff(rng.uniform(-1, 1, n).astype(np.float32), prepend=0.0)
    nz2 = np.diff(nz, prepend=0.0)
    return np.tanh(1.4 * nz2) * np.exp(-t / 0.55) * 0.4 * env(n, 0.001, 0.05)


def boom(dur=1.6, f0=62.0, f1=30.0):
    n = int(dur * SR)
    t = np.arange(n, dtype=np.float32) / SR
    f = f1 + (f0 - f1) * np.exp(-t / 0.18)
    ph = 2 * np.pi * np.cumsum(f) / SR
    return np.tanh(1.3 * np.sin(ph)) * np.exp(-t / 0.55) * env(n, 0.002, 0.08)


def riser(dur, f0=160.0, f1=1500.0):
    n = int(dur * SR)
    t = np.arange(n, dtype=np.float32) / SR
    f = f0 * (f1 / f0) ** (t / dur)
    ph = 2 * np.pi * np.cumsum(f) / SR
    s = np.sin(ph) * 0.45 + 0.2 * np.sin(2 * ph)
    nz = np.diff(rng.uniform(-1, 1, n).astype(np.float32), prepend=0.0) * 0.3
    sweep = np.linspace(0, 1, n, dtype=np.float32) ** 2
    return (s + nz) * sweep


def pluck(m, dur=0.35, kind="tri", gain=0.3):
    n = int(dur * SR)
    t = np.arange(n, dtype=np.float32) / SR
    s = tone(midi(m), dur, kind)
    return s * np.exp(-t / (dur * 0.33)) * gain * env(n, 0.002, 0.02)


def fade(sig, a=0.0, r=0.0):
    n = len(sig)
    e = np.ones(n, dtype=np.float32)
    if a > 0:
        na = min(int(a * SR), n)
        e[:na] *= np.linspace(0, 1, na, dtype=np.float32)
    if r > 0:
        nr = min(int(r * SR), n)
        e[-nr:] *= np.linspace(1, 0, nr, dtype=np.float32)
    return sig * e


# ---------------------------------------------------------------- the bed
D2, F2, G2, A2, C3 = 38, 41, 43, 45, 48
# 1) 0-4 hook: drone + heartbeat
add(pad_chord([D2, D2 + 12, A2 + 12, 53], 4.2, gain=0.16, cutoff=520, attack=0.6, release=0.5), 0.0)
add(tone(midi(D2 + 12), 4.0, "sine") * np.linspace(0.6, 1.0, int(4.0 * SR)) * 0.10, 0.0)
for i in range(8):
    add(kick(0.3, 95, 42, 0.09), i * BEAT, 0.42 if i % 2 == 0 else 0.28)
for i in range(8, 16):
    add(hat(0.06), i * BEAT * 0.5, 0.22, pan=0.2 if i % 2 else -0.2)
# tense minor second shiver at the tail of the hook
add(pad_chord([73, 74], 1.2, gain=0.07, cutoff=900, attack=0.4, release=0.2), 2.8)
add(riser(1.0), 3.0, 0.32)
add(boom(1.2), 4.0, 0.6)
add(crash(1.4), 4.0, 0.28)

# 2) 4-8 pull + RUN: pulse, alarm, pressure
for i in range(8):
    add(kick(0.28, 120, 44, 0.10), 4.0 + i * BEAT, 0.42)
for i in range(8):
    add(hat(0.06), 4.0 + i * BEAT + 0.25, 0.2, pan=0.15)
# two-tone alarm (D5 / C#5) on the off-beats
for i in range(6):
    m = 74 if i % 2 == 0 else 73
    add(tone(midi(m), 0.22, "square", cutoff=1900) * env(int(0.22 * SR), 0.01, 0.08) * 0.11, 4.25 + i * 0.5, pan=-0.25 if i % 2 else 0.25)
add(pad_chord([D2 + 12, 53, 57, 58], 4.0, gain=0.10, cutoff=900, attack=0.2, release=0.3), 4.0)
# RUN hit at 6.5
add(boom(1.0, 90, 38), 6.5, 0.62)
add(crash(1.2), 6.5, 0.3)
add(pad_chord([D2 + 12, 57, 62, 65], 1.5, gain=0.14, cutoff=1500, attack=0.05, release=0.4), 6.5)
add(riser(1.0, 220, 1700), 7.0, 0.34)
add(boom(1.0), 8.0, 0.65)
add(crash(1.4), 8.0, 0.3)

# 3) 8-11 chase: driving 120 BPM groove
bass_notes = [(8.0, D2), (8.25, D2), (8.5, D2), (8.75, F2), (9.0, D2), (9.25, D2), (9.5, C3 - 12), (9.75, D2),
              (10.0, D2), (10.25, D2), (10.5, G2), (10.75, D2)]
for t0, m in bass_notes:
    add(tone(midi(m), 0.24, "saw", cutoff=420) * env(int(0.24 * SR), 0.003, 0.05) * 0.30, t0)
for i in range(6):
    add(kick(0.26), 8.0 + i * BEAT, 0.45 if i % 2 == 0 else 0.36)
for i in range(6):
    if i % 2 == 1:
        add(snare(), 8.0 + i * BEAT, 0.36)
    else:
        add(clap(), 8.0 + i * BEAT, 0.22)
for i in range(12):
    add(hat(0.05, open_=(i % 4 == 2)), 8.0 + i * 0.25, 0.2, pan=0.25 if i % 2 else -0.25)
add(pad_chord([D2 + 12, 57, 62, 65], 3.0, gain=0.11, cutoff=1300, attack=0.1, release=0.4), 8.0)
add(riser(0.5, 300, 1500), 10.5, 0.24)
add(boom(1.0), 11.0, 0.5)

# 4) 11-14 tap plot: lighter arps and clicks
add(pad_chord([F2 + 12, 57, 60, 65], 3.0, gain=0.13, cutoff=1500, attack=0.2, release=0.4), 11.0)
arp = [65, 69, 72, 77, 72, 69, 65, 69, 72, 77, 74, 72]
for i, m in enumerate(arp):
    add(pluck(m, 0.3, "tri" if i % 2 else "square", 0.17), 11.0 + i * 0.25, pan=-0.3 if i % 2 else 0.3)
for i in range(3):
    add(kick(0.26, 110, 46, 0.1), 11.0 + i * BEAT, 0.34)
for i in range(4):
    add(clap(), 11.0 + i * BEAT + 0.25, 0.14)
add(pad_chord([F2 + 12, 60, 65, 72, 76], 1.6, gain=0.14, cutoff=2000, attack=0.1, release=0.3), 12.6)
add(riser(1.6, 180, 2200), 13.0, 0.42)
for i in range(10):
    add(snare(0.1), 13.6 + i * 0.1, 0.08 + 0.025 * i)

# 5) 14.0-17.5 hatch: 0.6 s drop, burst at 14.6, bright fanfare
add(boom(0.8, 70, 32), 14.6, 0.72)
add(crash(2.4), 14.6, 0.34)
add(pad_chord([57, 60, 64, 69, 72], 2.9, gain=0.18, cutoff=2400, attack=0.03, release=0.5), 14.6)
fan = [(14.6, 72), (14.75, 76), (14.9, 79), (15.05, 84), (15.3, 81), (15.55, 79), (15.8, 76), (16.05, 79), (16.3, 84), (16.6, 81), (16.9, 84), (17.2, 88)]
for t0, m in fan:
    add(pluck(m, 0.5, "tri", 0.28), t0, pan=0.0)
for i in range(6):
    add(kick(0.28), 14.6 + i * BEAT, 0.40 if i % 2 == 0 else 0.32)
for i in range(12):
    add(hat(0.05, open_=(i % 4 == 3)), 14.6 + i * 0.25, 0.18, pan=0.2 if i % 2 else -0.2)

# 6) 17.5-22 units earn coins: bouncy groove, coin pings on the beat
add(boom(0.8), 17.5, 0.5)
add(crash(1.2), 17.5, 0.24)
prog_f = [([53, 57, 60, 65], 17.5), ([55, 59, 62, 67], 19.0), ([57, 60, 64, 69], 20.5)]
for notes, t0 in prog_f:
    add(pad_chord(notes, 1.6, gain=0.14, cutoff=1600, attack=0.05, release=0.3), t0)
bass_f = [(17.5, 41), (17.75, 41), (18.0, 41), (18.25, 53 - 12 + 12), (18.5, 41), (18.75, 43), (19.0, 43), (19.25, 43), (19.5, 43), (19.75, 41),
          (20.0, 43), (20.25, 43), (20.5, 45), (20.75, 45), (21.0, 45), (21.25, 43), (21.5, 41), (21.75, 41)]
for t0, m in bass_f:
    add(tone(midi(m), 0.22, "saw", cutoff=480) * env(int(0.22 * SR), 0.003, 0.05) * 0.27, t0)
for i in range(9):
    add(kick(0.26), 17.5 + i * BEAT, 0.45 if i % 2 == 0 else 0.33)
    if i % 2 == 1:
        add(snare(), 17.5 + i * BEAT, 0.32)
    else:
        add(clap(), 17.5 + i * BEAT, 0.2)
for i in range(18):
    add(hat(0.05, open_=(i % 4 == 2)), 17.5 + i * 0.25, 0.17, pan=0.25 if i % 2 else -0.25)
for i in range(9):
    add(pluck(96 if i % 2 == 0 else 100, 0.16, "sine", 0.17), 17.5 + i * BEAT, pan=0.35 if i % 2 else -0.35)
add(riser(0.5), 21.5, 0.26)

# 7) 22-27 units panel: full band beat
add(boom(0.8), 22.0, 0.52)
add(crash(1.4), 22.0, 0.28)
prog_g = [([50, 53, 57, 62], 22.0), ([53, 57, 60, 65], 23.5), ([55, 59, 62, 67], 25.0), ([57, 60, 64, 69], 26.0)]
for notes, t0 in prog_g:
    add(pad_chord(notes, 1.6 if t0 < 26.0 else 1.0, gain=0.15, cutoff=1900, attack=0.04, release=0.3), t0)
for i in range(10):
    m = [50, 50, 53, 50, 53, 57, 55, 55, 57, 55][i]
    add(kick(0.26), 22.0 + i * BEAT, 0.46 if i % 2 == 0 else 0.34)
    add(tone(midi(m), 0.24, "saw", cutoff=520) * env(int(0.24 * SR), 0.003, 0.05) * 0.28, 22.0 + i * BEAT)
    add(tone(midi(m), 0.2, "saw", cutoff=520) * env(int(0.2 * SR), 0.003, 0.05) * 0.2, 22.0 + i * BEAT + 0.25)
    if i % 2 == 1:
        add(snare(), 22.0 + i * BEAT, 0.34)
    else:
        add(clap(), 22.0 + i * BEAT, 0.22)
for i in range(20):
    add(hat(0.05, open_=(i % 4 == 2)), 22.0 + i * 0.25, 0.19, pan=0.25 if i % 2 else -0.25)
arp_g = [74, 77, 81, 84, 81, 77, 74, 77]
for i in range(20):
    add(pluck(arp_g[i % len(arp_g)], 0.22, "tri", 0.15), 22.0 + i * 0.25, pan=-0.3 if i % 2 else 0.3)
add(riser(1.0, 200, 1900), 26.0, 0.34)

# 8) 27-30 end card: resolve, impact, tail
add(boom(2.0, 74, 30), 27.0, 0.74)
add(crash(2.8), 27.0, 0.32)
add(pad_chord([50, 57, 62, 66, 69, 74], 3.0, gain=0.2, cutoff=2600, attack=0.02, release=1.2), 27.0)
for t0, m in [(27.0, 74), (27.25, 78), (27.5, 81), (27.75, 86), (28.5, 81), (29.0, 86)]:
    add(pluck(m, 0.7, "tri", 0.3), t0)

# ---------------------------------------------------------------- layer the game effects from audio/
render_pack()
EFF = PACK
add(read_wav(EFF / "gameplay" / "guardian_growl.wav"), 0.8, 0.42)
for k in range(10):
    add(read_wav(EFF / "gameplay" / "struggle_tick.wav"), 4.35 + k * 0.25, 0.42, pan=-0.15)
add(read_wav(EFF / "gameplay" / "pack_land.wav"), 6.78, 0.5)
add(read_wav(EFF / "gameplay" / "pack_land.wav"), 11.05, 0.5)
add(read_wav(EFF / "gameplay" / "ui_toggle.wav"), 11.3, 0.55, pan=-0.2)
add(read_wav(EFF / "gameplay" / "ui_toggle.wav"), 11.9, 0.55, pan=0.2)
add(read_wav(EFF / "stingers" / "hatch_epic.wav"), 14.6, 0.7)
add(read_wav(EFF / "stingers" / "level_up.wav"), 15.6, 0.34, pan=0.15)
add(read_wav(EFF / "jingles" / "mythic_victory.wav"), 27.0, 0.5)

# ---------------------------------------------------------------- master
mix = np.stack([L, R], axis=1)
# gentle glue: soft clip, fade in/out, normalise to -1 dBFS peak and about -15 dBFS RMS
mix = np.tanh(mix * 1.15) / 1.15
mix[: int(0.02 * SR)] *= np.linspace(0, 1, int(0.02 * SR), dtype=np.float32)[:, None]
tail = int(0.5 * SR)
mix[-tail:] *= np.linspace(1, 0, tail, dtype=np.float32)[:, None]
peak = float(np.max(np.abs(mix)))
mix *= 0.89 / peak
rms = float(np.sqrt(np.mean(mix ** 2)))
target = 10 ** (-15.0 / 20.0)
if rms > 0:
    mix *= min(1.35, target / rms)
peak = float(np.max(np.abs(mix)))
if peak > 0.94:
    mix *= 0.94 / peak

OUT.parent.mkdir(parents=True, exist_ok=True)
with wave.open(str(OUT), "wb") as w:
    w.setnchannels(2)
    w.setsampwidth(2)
    w.setframerate(SR)
    w.writeframes((np.clip(mix, -1, 1) * 32767.0).astype("<i2").tobytes())
rms = float(np.sqrt(np.mean(mix ** 2)))
print(f"WROTE {OUT}  {DUR:.1f}s  peak {20 * np.log10(float(np.max(np.abs(mix)))):.2f} dBFS  rms {20 * np.log10(rms):.2f} dBFS  {OUT.stat().st_size} bytes")
