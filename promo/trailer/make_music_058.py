#!/usr/bin/env python3
"""Build the 30.00 s audio bed for the 0.58.0 "Trailer v3" (Steal a Manhwa Pack).

  python3 promo/trailer/make_music_058.py

1. Renders the real game sound effects into promo/trailer/music/pack58/:
   - audio/gen_audio_v45.py: hatch_Rip, hatch_Burst, hatch_Appear, guardian_alarm,
     ui_toggle, ui_open, ui_buy, coin, whoosh, treadmill_loop, ui_click.
   - audio/gen_audio_v2.py: zone_gate_open, rebirth, hatch_rare, guardian_growl,
     struggle_tick, pack_land, uv_toggle, level_up, mythic_victory.
   (The summon call cue is the real HUD cue ui_toggle; see HudClient summonActionFlow.)
2. Synthesizes an original 120 BPM stereo bed with numpy (no samples, no third-party music).
3. Places an accent and a real game cue on every picture cut:
   0.0, 4.0, 7.0, 10.0, 13.0, 16.0, 19.0, 22.0, 25.0, end 30.0.
4. Masters the mix to a -2.0 dBFS sample peak (about 2 dB under a full-scale hit, and
   under the -1.0 dBFS ceiling), writes promo/trailer/music/trailer_bed_v3_058.wav.
"""
import shutil
import subprocess
import sys
import wave
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
PACK = HERE / "music" / "pack58"
PACK_V45 = PACK / "v45"
PACK_V2 = PACK / "v2"
OUT = HERE / "music" / "trailer_bed_v3_058.wav"
SR = 48000
DUR = 30.0
N = int(SR * DUR)
BEAT = 0.5  # 120 BPM
rng = np.random.default_rng(20261224)

V45_FILES = {
    "guardian_alarm": "v1/guardian_alarm.wav",
    "ui_click": "v1/ui_click.wav",
    "ui_open": "v1/ui_open.wav",
    "ui_buy": "v1/ui_buy.wav",
    "coin": "v1/coin.wav",
    "whoosh": "v1/whoosh.wav",
    "treadmill_loop": "v1/treadmill_loop.wav",
    "hatch_Rip": "hatch/rip_tear.wav",
    "hatch_Burst": "hatch/burst.wav",
    "hatch_Appear": "hatch/character_appear.wav",
}
V2_FILES = {
    "zone_gate_open": "gameplay/zone_gate_open.wav",
    "pack_land": "gameplay/pack_land.wav",
    "struggle_tick": "gameplay/struggle_tick.wav",
    "guardian_growl": "gameplay/guardian_growl.wav",
    "ui_toggle": "gameplay/ui_toggle.wav",
    "hatch_rare": "stingers/hatch_rare.wav",
    "hatch_epic": "stingers/hatch_epic.wav",
    "rebirth": "stingers/rebirth.wav",
    "level_up": "stingers/level_up.wav",
    "mythic_victory": "jingles/mythic_victory.wav",
}


def render_pack():
    if not all((PACK_V45 / f).exists() for f in V45_FILES.values()):
        v45_tmp = ROOT / "audio" / "v45"
        subprocess.run(
            [sys.executable, str(ROOT / "audio" / "gen_audio_v45.py"), "--only", *V45_FILES.keys()],
            check=True,
        )
        for slot, rel in V45_FILES.items():
            dst = PACK_V45 / rel
            dst.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(v45_tmp / rel, dst)
        # Clean only the generated sound folders; audio/v45/build_report_v45.json is tracked.
        for sub in ("v1", "hatch"):
            shutil.rmtree(v45_tmp / sub, ignore_errors=True)
    if not all((PACK_V2 / f).exists() for f in V2_FILES.values()):
        subprocess.run(
            [sys.executable, str(ROOT / "audio" / "gen_audio_v2.py"), "--only", *V2_FILES.keys(), "--out", str(PACK_V2), "--no-report-file"],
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


def load_sfx(name, loop=False, need=0.0):
    rel = V45_FILES.get(name) or V2_FILES.get(name)
    assert rel, name
    path = (PACK_V45 if name in V45_FILES else PACK_V2) / rel
    a = read_wav(path)
    if loop and len(a) < int(need * SR):
        reps = int(np.ceil(need * SR / len(a)))
        a = np.tile(a, reps)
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
    else:
        s = 2.0 * ((ph / (2 * np.pi)) % 1.0) - 1.0
        s = 0.65 * s + 0.35 * np.sign(np.sin(ph))
    if cutoff is not None:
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


def sfx(name, start, gain=0.5, pan=0.0, loop=False, need=0.0, trim=None, fout=0.03, fin=0.003):
    a = load_sfx(name, loop=loop, need=need)
    if trim is not None:
        a = a[:int(trim * SR)]
    a = fade(a, fin, fout)
    add(a, start, gain, pan)


render_pack()

# ---------------------------------------------------------------- harmony map (2 s bars)
CHORDS = {
    "Am": [45, 48, 52, 57],   # A2 C3 E3 A3
    "F": [41, 45, 48, 53],    # F2 A2 C3 F3
    "C": [48, 52, 55, 60],    # C3 E3 G3 C4
    "G": [43, 47, 50, 55],    # G2 B2 D3 G3
}
BASS = {"Am": 33, "F": 29, "C": 36, "G": 31}
ARP = {
    "Am": [69, 72, 76, 81, 76, 72, 69, 72],
    "F": [65, 69, 72, 77, 72, 69, 65, 69],
    "C": [67, 72, 76, 79, 76, 72, 67, 72],
    "G": [67, 71, 74, 79, 74, 71, 67, 71],
}
BARS = ["Am", "F", "C", "G", "Am", "F", "C", "G", "Am", "F", "C", "G", "Am", "F", "C"]
BIG_CUTS = [4.0, 7.0, 10.0, 13.0, 16.0, 19.0, 22.0, 25.0]

# ---------------------------------------------------------------- pads
for b, ch in enumerate(BARS):
    t0 = b * 2.0
    if b < 2:
        add(pad_chord(CHORDS[ch], 2.05, gain=0.13, cutoff=850, attack=0.35, release=0.45), t0)
    elif b == 14:
        add(pad_chord([48, 52, 55, 60, 62, 67], 2.15, gain=0.20, cutoff=2300, attack=0.04, release=0.55), t0)
    else:
        add(pad_chord(CHORDS[ch], 2.05, gain=0.115, cutoff=1500, attack=0.06, release=0.28), t0)

# intro shimmer and heartbeat (0-4)
for i, m in enumerate([69, 72, 76, 81]):
    add(pluck(m, 0.5, "tri", 0.20), 0.5 + i * 0.5, pan=-0.25 + 0.16 * i)
add(pad_chord([57, 64, 69], 1.8, gain=0.06, cutoff=1800, attack=0.5, release=0.4), 2.2)
for i in range(8):
    add(kick(0.3, 95, 42, 0.09), i * BEAT, 0.46 if i % 2 == 0 else 0.30)
for i in range(16):
    add(hat(0.05), 2.0 + i * 0.125, 0.13 if i % 2 else 0.09, pan=0.25 if i % 2 else -0.25)
add(riser(1.0, 200, 1400), 3.0, 0.30)
# hook hatch burst accent at 2.0 (beat 4)
add(boom(1.0, 100, 40), 2.0, 0.42)
add(crash(1.1), 2.0, 0.20)

# ---------------------------------------------------------------- groove 4.0 -> 29.0
for b in range(2, 15):
    t0 = b * 2.0
    ch = BARS[b]
    # bass: eighth notes (0.25 s), root with an octave pop on the last eighth
    if b < 14:
        for i in range(8):
            m = BASS[ch] + (12 if i == 7 else 0)
            g = 0.34 if i % 2 == 0 else 0.27
            add(tone(midi(m), 0.22, "saw", cutoff=480 if b < 8 else 620) * env(int(0.22 * SR), 0.003, 0.05) * g, t0 + i * 0.25)
        # arp plucks on 8ths (start bar 2, brighter from 10.0)
        arp_gain = 0.11 if t0 < 10.0 else (0.13 if t0 < 19.0 else 0.15)
        for i, m in enumerate(ARP[ch]):
            add(pluck(m, 0.30, "tri", arp_gain), t0 + i * 0.25, pan=0.35 if i % 2 else -0.35)
    else:
        add(tone(midi(36), 1.9, "saw", cutoff=460) * env(int(1.9 * SR), 0.01, 0.6) * 0.30, t0)
        for i, m in enumerate([72, 76, 79, 84, 88]):
            add(pluck(m, 0.9, "tri", 0.22), t0 + i * 0.36, pan=-0.3 + 0.15 * i)

    # drums
    for i in range(4):
        beat_t = t0 + i * BEAT
        if beat_t >= 29.0:
            continue
        add(kick(0.28, 120, 44, 0.10), beat_t, 0.48 if i % 2 == 0 else 0.40)
    if t0 < 28.0:
        for st in (0.5, 1.5):
            st_t = t0 + st
            if st_t < 28.9:
                add(snare(), st_t, 0.33)
                add(clap(), st_t, 0.24, pan=0.1)
        if t0 < 7.0:
            for i in range(8):
                add(hat(0.05), t0 + i * 0.25, 0.17, pan=0.2 if i % 2 else -0.2)
        elif t0 < 28.0:
            for i in range(16):
                if i % 4 == 2:
                    add(hat(0.08, open_=True), t0 + i * 0.125, 0.15, pan=0.25)
                else:
                    add(hat(0.045), t0 + i * 0.125, 0.11 if i % 2 else 0.08, pan=-0.25 if i % 2 else 0.25)

# snare roll + risers into the big cuts
for cut in BIG_CUTS:
    lead = 0.75 if cut == 25.0 else 0.5
    add(riser(lead, 220, 1700), cut - lead, 0.36 if cut == 25.0 else 0.27)
    add(boom(1.3 if cut != 25.0 else 1.8, 68, 32), cut, 0.50 if cut != 25.0 else 0.98)
    add(crash(1.5 if cut != 25.0 else 2.2), cut, 0.27 if cut != 25.0 else 0.40)
    if cut >= 7.0:
        # bright stab on the downbeat
        ch = BARS[int(cut // 2) % len(BARS)]
        for m in CHORDS[ch][1:]:
            add(pluck(m + 12, 0.42, "tri", 0.17), cut, pan=-0.2)
    # short snare build in the last half-beat before each cut
    for k in range(2 if cut != 25.0 else 3):
        add(snare(0.12), cut - 0.25 + k * 0.125, 0.20 + 0.05 * k)

# sparkle on the final chord
for i, m in enumerate([84, 88, 91, 96]):
    add(pluck(m, 1.1, "sine", 0.16), 28.0 + i * 0.25, pan=-0.3 + 0.2 * i)

# ---------------------------------------------------------------- real game cues
# (a) 0.0-4.0 hook: hatch rip at 0.75, burst + appear on the 2.0 beat
sfx("hatch_Rip", 0.72, 0.58, 0.0, trim=1.25)
sfx("hatch_Burst", 2.0, 0.72, 0.0)
sfx("hatch_Appear", 2.03, 0.58, 0.0)
sfx("hatch_rare", 2.0, 0.20, 0.0)

# (b) 4.0-7.0 steal: slip in, hold PULL ticks, grab
sfx("whoosh", 4.0, 0.36, -0.2)
for k, t in enumerate([5.0, 5.25, 5.5, 5.75, 6.0]):
    sfx("struggle_tick", t, 0.40, -0.25 + 0.12 * k)
sfx("pack_land", 6.28, 0.42, 0.15)
sfx("coin", 6.5, 0.30, 0.25)

# (c) 7.0-10.0 chase: guardian alarm + growl, run home
sfx("whoosh", 7.0, 0.40, 0.0)
sfx("guardian_alarm", 7.0, 0.62, 0.0)
sfx("guardian_growl", 7.0, 0.34, 0.1)
sfx("guardian_alarm", 8.0, 0.42, 0.15)
sfx("guardian_alarm", 9.0, 0.34, -0.15)

# (d) 10.0-13.0 summon: real HUD summon-call cue (ui_toggle), call whoosh, GOSU stinger
sfx("whoosh", 10.0, 0.36, 0.0)
sfx("ui_toggle", 10.0, 0.70, 0.0)
sfx("hatch_epic", 10.0, 0.24, 0.0)
sfx("guardian_growl", 10.35, 0.26, 0.2)

# (e) 13.0-16.0 trails: both Speed gates open
sfx("zone_gate_open", 13.0, 0.55, -0.3)
sfx("zone_gate_open", 14.0, 0.44, 0.3)
sfx("whoosh", 13.1, 0.28, 0.0)

# (f) 16.0-19.0 treadmill: real treadmill loop under the beat + ring step
tread = fade(load_sfx("treadmill_loop", loop=True, need=3.1)[:int(3.0 * SR)], 0.05, 0.12)
add(tread, 16.0, 0.40, 0.0)
sfx("whoosh", 16.0, 0.26, 0.0)
sfx("ui_buy", 16.25, 0.34, -0.1)
for t in (17.0, 17.5, 18.0, 18.5):
    sfx("coin", t, 0.22, 0.25)

# (g) 19.0-22.0 DAILY panel, 22.0-25.0 LEADERBOARD board
sfx("ui_open", 19.0, 0.50, -0.2)
for t in (19.5, 20.0, 20.5, 21.0, 21.5):
    sfx("coin", t, 0.32, 0.15)
for t in (20.25, 21.25):
    sfx("ui_toggle", t, 0.38, -0.1)
sfx("ui_open", 22.0, 0.50, 0.2)
sfx("ui_toggle", 22.25, 0.38, 0.1)
for t in (22.5, 23.0, 23.5, 24.0, 24.5):
    sfx("coin", t, 0.27, 0.25)

# (h) 25.0-30.0 end card: rebirth stinger on the biggest hit, light button cue
sfx("rebirth", 25.0, 0.90, 0.0)
sfx("ui_toggle", 25.0, 0.30, 0.0)

# ---------------------------------------------------------------- master
mix = np.stack([L, R], axis=1).astype(np.float32)
# gentle high-pass at 28 Hz (removes subsonic build-up while keeping the boom)
for c in range(2):
    sp = np.fft.rfft(mix[:, c])
    fr = np.fft.rfftfreq(N, 1.0 / SR)
    sp[fr < 28.0] *= np.linspace(0.0, 1.0, int((fr < 28.0).sum()), dtype=np.float32)
    mix[:, c] = np.fft.irfft(sp, N).astype(np.float32)
# fade edges
fade_n_in = int(0.02 * SR)
fade_n_out = int(0.8 * SR)
mix[:fade_n_in] *= np.linspace(0, 1, fade_n_in, dtype=np.float32)[:, None]
mix[-fade_n_out:] *= np.linspace(1, 0, fade_n_out, dtype=np.float32)[:, None]

TARGET_PEAK_DB = -2.0
cur_peak = float(np.max(np.abs(mix)))
target = 10.0 ** (TARGET_PEAK_DB / 20.0)
mix *= target / cur_peak
# hard safety just in case
mix = np.clip(mix, -0.95, 0.95)

SECTIONS = [
    ("hook 0-4", 0.0, 4.0), ("steal 4-7", 4.0, 7.0), ("chase 7-10", 7.0, 10.0),
    ("summon 10-13", 10.0, 13.0), ("trails 13-16", 13.0, 16.0), ("treadmill 16-19", 16.0, 19.0),
    ("daily 19-22", 19.0, 22.0), ("leaderboard 22-25", 22.0, 25.0), ("end card 25-30", 25.0, 30.0),
]
print("section peaks (dBFS):")
for name, a, b in SECTIONS:
    seg = mix[int(a * SR):int(b * SR)]
    print("  %-20s %6.2f" % (name, 20.0 * np.log10(max(1e-9, float(np.max(np.abs(seg)))))))
peak_db = 20.0 * np.log10(max(1e-9, float(np.max(np.abs(mix)))))
rms_db = 20.0 * np.log10(max(1e-9, float(np.sqrt(np.mean(mix ** 2)))))
print("master peak %.2f dBFS, rms %.2f dBFS, %.2f s, %d Hz stereo" % (peak_db, rms_db, len(mix) / SR, SR))

pcm = np.clip(np.round(mix * 32767.0), -32768, 32767).astype("<i2")
OUT.parent.mkdir(parents=True, exist_ok=True)
with wave.open(str(OUT), "wb") as w:
    w.setnchannels(2)
    w.setsampwidth(2)
    w.setframerate(SR)
    w.writeframes(pcm.tobytes())
print("wrote", OUT, OUT.stat().st_size, "bytes")
