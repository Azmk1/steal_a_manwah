#!/usr/bin/env python3
"""Build the three 1080x1920, 30 fps, H.264 vertical shorts for Steal a Manhwa Pack.

  python3 promo/shorts/make_shorts.py                  # all 3 clips + posters into promo/shorts/
  python3 promo/shorts/make_shorts.py --clip 2         # only clip 2
  python3 promo/shorts/make_shorts.py --preview "1:0,60,126;3:180,600"   # PNG stills in promo/shorts/_preview/

Inputs (all already in the repo):
  - real-model stills: promo/trailer/stills/ plus promo/shorts/stills/ (extra guardians / heroes)
  - fonts: promo/trailer/fonts/ ; game icon: promo/trailer/assets/game_icon_512.png ;
    logo lockup: promo/set2/logo_steal_a_manhwa_pack_1024.png
  - music and SFX: the uploaded audio pack v2, rebuilt from audio/gen_audio_v2.py into a temp
    folder (audio/v2/ is build output and is not committed; audio/ itself is not touched)
  - ffmpeg from imageio-ffmpeg
"""
import argparse
import math
import shutil
import subprocess
import sys
import time
import wave
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
if str(HERE) not in sys.path:
    sys.path.insert(0, str(HERE))

from shorts_kit import FPS, ROOT, SAFE_BOTTOM, SAFE_RIGHT, VH, VW, reset_safe_stats, _SAFE  # noqa: E402
from shorts_scenes import (  # noqa: E402
    DUR1, DUR2, DUR3, ZONE_DUR, draw_clip1, draw_clip2, draw_clip3,
)

CLIPS = {
    1: dict(name="short_1_pull_and_run", title="Steal a Manhwa Pack - Short 1: Pull and Run",
            dur=DUR1, draw=draw_clip1, audio=None, poster_t=17.4),
    2: dict(name="short_2_they_hatch", title="Steal a Manhwa Pack - Short 2: They Hatch",
            dur=DUR2, draw=draw_clip2, audio=None, poster_t=17.4),
    3: dict(name="short_3_six_zones", title="Steal a Manhwa Pack - Short 3: One Minute, Six Zones",
            dur=DUR3, draw=draw_clip3, audio=None, poster_t=19.4),
}

# ---------------------------------------------------------------- audio: uploaded pack v2 only
SR = 44100
AUDIO_SLOTS = [
    "music/zone_p1_loop.wav", "music/zone_p2_loop.wav", "music/zone_p3_loop.wav",
    "music/zone_p4_loop.wav", "music/zone_p5_loop.wav", "music/zone_p6_loop.wav",
    "stingers/hatch_rare.wav", "stingers/hatch_epic.wav", "stingers/hatch_legendary.wav",
    "stingers/rebirth.wav", "stingers/level_up.wav",
    "gameplay/zone_gate_open.wav", "gameplay/pack_land.wav", "gameplay/struggle_tick.wav",
    "gameplay/guardian_growl.wav", "gameplay/ui_toggle.wav",
    "jingles/mythic_victory.wav",
]


def ensure_audio(audio_dir):
    audio_dir = Path(audio_dir)
    missing = [s for s in AUDIO_SLOTS if not (audio_dir / s).exists()]
    if missing:
        print(f"[audio] building {len(missing)} uploaded-pack v2 WAVs into {audio_dir} "
              f"(audio/gen_audio_v2.py, ~3 min)...", flush=True)
        audio_dir.mkdir(parents=True, exist_ok=True)
        subprocess.run([sys.executable, str(ROOT / "audio" / "gen_audio_v2.py"), "--out", str(audio_dir),
                        "--no-report-file"], check=True)
    return audio_dir


def read_wav_mono(path):
    with wave.open(str(path), "rb") as w:
        ch, sw, sr, n = w.getnchannels(), w.getsampwidth(), w.getframerate(), w.getnframes()
        raw = w.readframes(n)
    if sw != 2:
        raise ValueError(f"expected 16-bit PCM: {path}")
    a = np.frombuffer(raw, dtype="<i2").astype(np.float32) / 32768.0
    if ch > 1:
        a = a.reshape(-1, ch).mean(axis=1)
    if sr != SR:
        t_old = np.arange(len(a), dtype=np.float64) / sr
        t_new = np.arange(int(len(a) * SR / sr), dtype=np.float64) / SR
        a = np.interp(t_new, t_old, a).astype(np.float32)
    return a


class Mixer:
    def __init__(self, dur):
        self.n = int(round(dur * SR))
        self.L = np.zeros(self.n, dtype=np.float32)
        self.R = np.zeros(self.n, dtype=np.float32)
        self.cache = {}

    def _load(self, path):
        if path not in self.cache:
            self.cache[path] = read_wav_mono(path)
        return self.cache[path]

    def add(self, path, start, dur=None, gain=1.0, pan=0.0, fade_in=0.01, fade_out=0.03):
        x = self._load(path)
        i0 = max(0, int(round(start * SR)))
        want = self.n - i0 if dur is None else int(round(dur * SR))
        if want <= 0 or i0 >= self.n:
            return
        seg = x[:want].astype(np.float32).copy()
        if len(seg) == 0:
            return
        n = len(seg)
        fi = min(n, int(round(max(0.0, fade_in) * SR)))
        fo = min(n, int(round(max(0.0, fade_out) * SR)))
        if fi > 1:
            seg[:fi] *= np.linspace(0.0, 1.0, fi, dtype=np.float32)
        if fo > 1:
            seg[-fo:] *= np.linspace(1.0, 0.0, fo, dtype=np.float32)
        gl = gain * math.sqrt((1.0 - pan) / 2.0) * math.sqrt(2.0)
        gr = gain * math.sqrt((1.0 + pan) / 2.0) * math.sqrt(2.0)
        m = min(n, self.n - i0)
        self.L[i0:i0 + m] += seg[:m] * gl
        self.R[i0:i0 + m] += seg[:m] * gr

    def write(self, path, master_fade_in=0.03, master_fade_out=0.5, peak_dbfs=-1.0):
        L, R = self.L.copy(), self.R.copy()
        n = self.n
        fi = min(n, int(master_fade_in * SR))
        fo = min(n, int(master_fade_out * SR))
        if fi > 1:
            L[:fi] *= np.linspace(0, 1, fi, dtype=np.float32)
            R[:fi] *= np.linspace(0, 1, fi, dtype=np.float32)
        if fo > 1:
            ramp = (0.5 + 0.5 * np.cos(np.linspace(0, math.pi, fo, dtype=np.float32)))
            L[-fo:] *= ramp
            R[-fo:] *= ramp
        peak = max(float(np.max(np.abs(L))), float(np.max(np.abs(R))), 1e-6)
        target = 10 ** (peak_dbfs / 20.0)
        final_peak = peak
        if peak > target:
            L *= target / peak
            R *= target / peak
            final_peak = target
        rms = float(np.sqrt(np.mean(((L + R) / 2.0) ** 2)))
        stereo = np.empty(2 * n, dtype="<i2")
        stereo[0::2] = np.clip(L * 32767.0, -32768, 32767).astype("<i2")
        stereo[1::2] = np.clip(R * 32767.0, -32768, 32767).astype("<i2")
        with wave.open(str(path), "wb") as w:
            w.setnchannels(2)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes(stereo.tobytes())
        print(f"[audio] {Path(path).name}: {n / SR:.2f} s, peak {20 * math.log10(final_peak):.1f} dBFS, "
              f"rms {20 * math.log10(max(rms, 1e-6)):.1f} dBFS", flush=True)


def build_audio_clip1(adir, wav_out):
    """zone_p6_loop (Solo Leveling, 140 BPM) under the pull and run; hatch_legendary on the end card."""
    m = Mixer(DUR1)
    P = lambda rel: Path(adir) / rel  # noqa: E731
    m.add(P("music/zone_p6_loop.wav"), 0.0, 12.75, gain=0.80, fade_in=0.015, fade_out=0.55)
    for i, st in enumerate([0.30 + 0.33 * k for k in range(11)]):
        m.add(P("gameplay/struggle_tick.wav"), st, gain=0.52, pan=0.22 if i % 2 else -0.22, fade_in=0.004, fade_out=0.02)
    m.add(P("gameplay/guardian_growl.wav"), 1.35, 3.0, gain=0.85, fade_in=0.02, fade_out=0.15)
    m.add(P("gameplay/zone_gate_open.wav"), 8.95, 1.6, gain=0.62, fade_in=0.01, fade_out=0.25)
    m.add(P("stingers/hatch_legendary.wav"), 12.62, 3.6, gain=0.92, fade_in=0.005, fade_out=0.3)
    m.write(wav_out, master_fade_out=0.5)


def build_audio_clip2(adir, wav_out):
    """zone_p5_loop tension, hatch_legendary on the burst, zone_p3_loop under 12 heroes, zone_p6_loop + growl
    under 3 guardians, mythic_victory on the end card."""
    m = Mixer(DUR2)
    P = lambda rel: Path(adir) / rel  # noqa: E731
    m.add(P("music/zone_p5_loop.wav"), 0.0, 2.50, gain=0.55, fade_in=0.02, fade_out=0.22)
    m.add(P("gameplay/pack_land.wav"), 0.06, 0.52, gain=0.70, fade_in=0.005, fade_out=0.05)
    for i, st in enumerate([0.42, 0.74, 1.06, 1.38, 1.70, 2.02]):
        m.add(P("gameplay/struggle_tick.wav"), st, gain=0.55, pan=0.22 if i % 2 else -0.22, fade_in=0.004, fade_out=0.02)
    m.add(P("stingers/hatch_legendary.wav"), 2.40, 3.6, gain=0.95, fade_in=0.005, fade_out=0.35)
    m.add(P("stingers/level_up.wav"), 5.42, 2.1, gain=0.45, fade_in=0.005, fade_out=0.2)
    m.add(P("music/zone_p3_loop.wav"), 5.40, 6.05, gain=0.78, fade_in=0.06, fade_out=0.10)
    m.add(P("music/zone_p6_loop.wav"), 11.40, 1.95, gain=0.82, fade_in=0.05, fade_out=0.28)
    m.add(P("gameplay/guardian_growl.wav"), 11.42, 3.0, gain=0.68, fade_in=0.03, fade_out=0.3)
    m.add(P("jingles/mythic_victory.wav"), 13.28, 4.72, gain=0.92, fade_in=0.01, fade_out=0.5)
    m.write(wav_out, master_fade_out=0.8)


def build_audio_clip3(adir, wav_out):
    """One zone loop per zone card (p1..p6), hatch_legendary on the hatch, level_up + p3 on the plot,
    mythic_victory on the end card."""
    m = Mixer(DUR3)
    P = lambda rel: Path(adir) / rel  # noqa: E731
    for i in range(6):
        m.add(P(f"music/zone_p{i + 1}_loop.wav"), i * ZONE_DUR, ZONE_DUR, gain=0.80, fade_in=0.03, fade_out=0.06)
    m.add(P("music/zone_p6_loop.wav"), 12.0, 1.02, gain=0.62, fade_in=0.03, fade_out=0.18)
    m.add(P("gameplay/pack_land.wav"), 12.04, 0.52, gain=0.66, fade_in=0.005, fade_out=0.05)
    for i, st in enumerate([12.28, 12.52, 12.76]):
        m.add(P("gameplay/struggle_tick.wav"), st, gain=0.55, pan=0.2 if i % 2 else -0.2, fade_in=0.004, fade_out=0.02)
    m.add(P("stingers/hatch_legendary.wav"), 12.95, 3.6, gain=0.95, fade_in=0.005, fade_out=0.4)
    m.add(P("music/zone_p3_loop.wav"), 14.70, 1.52, gain=0.72, fade_in=0.05, fade_out=0.12)
    m.add(P("stingers/level_up.wav"), 14.72, 2.1, gain=0.58, fade_in=0.005, fade_out=0.25)
    m.add(P("jingles/mythic_victory.wav"), 16.30, 3.70, gain=0.95, fade_in=0.01, fade_out=0.6)
    m.write(wav_out, master_fade_out=1.2)


CLIPS[1]["audio"] = build_audio_clip1
CLIPS[2]["audio"] = build_audio_clip2
CLIPS[3]["audio"] = build_audio_clip3


# ---------------------------------------------------------------- frame render + encode
def render_frame(clip_id, frame):
    c = CLIPS[clip_id]
    return c["draw"](frame / FPS, frame)


def encode_clip(clip_id, audio_dir, out_dir, crf=20):
    import imageio_ffmpeg
    c = CLIPS[clip_id]
    total = int(round(c["dur"] * FPS))
    wav = Path(audio_dir) / f"short_{clip_id}_mix.wav"
    c["audio"](audio_dir, wav)
    ffmpeg = imageio_ffmpeg.get_ffmpeg_exe()
    out = Path(out_dir) / (c["name"] + ".mp4")
    cmd = [
        ffmpeg, "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{VW}x{VH}",
        "-r", str(FPS), "-i", "-", "-i", str(wav),
        "-c:v", "libx264", "-profile:v", "high", "-level", "4.2", "-pix_fmt", "yuv420p",
        "-preset", "medium", "-crf", str(crf), "-r", str(FPS), "-g", "60",
        "-c:a", "aac", "-b:a", "160k", "-ar", "48000", "-shortest", "-movflags", "+faststart",
        "-metadata", f"title={c['title']}", str(out),
    ]
    reset_safe_stats()
    proc = subprocess.Popen(cmd, stdin=subprocess.PIPE, stderr=subprocess.PIPE)
    t0 = time.time()
    try:
        for f in range(total):
            im = render_frame(clip_id, f).convert("RGB")
            proc.stdin.write(im.tobytes())
            if f % 60 == 0:
                print(f"[clip {clip_id}] frame {f}/{total} ({time.time() - t0:.1f}s)", flush=True)
    finally:
        proc.stdin.close()
    err = proc.stderr.read().decode("utf-8", "replace")
    rc = proc.wait()
    if rc != 0:
        raise RuntimeError(f"ffmpeg failed ({rc}): {err}")
    if err.strip():
        print(err.strip())
    size = out.stat().st_size
    print(f"[clip {clip_id}] WROTE {out.name}: {size / 1e6:.2f} MB, {total} frames, "
          f"safe-area max right x={_SAFE['right']:.0f} (limit {SAFE_RIGHT}), max bottom y={_SAFE['bottom']:.0f} "
          f"(limit {SAFE_BOTTOM}) in {time.time() - t0:.1f}s", flush=True)
    # poster frame: the full end card of this clip
    pf = int(round(c["poster_t"] * FPS))
    poster = Path(out_dir) / (c["name"] + "_poster.png")
    render_frame(clip_id, pf).convert("RGB").save(poster)
    print(f"[clip {clip_id}] WROTE {poster.name} (frame {pf}, t={c['poster_t']:.2f}s)", flush=True)
    return out, size


def main():
    ap = argparse.ArgumentParser(description="Build the Steal a Manhwa Pack vertical shorts.")
    ap.add_argument("--clip", default="all", help="1, 2, 3 or all (default all)")
    ap.add_argument("--crf", type=int, default=20)
    ap.add_argument("--audio-dir", default=str(HERE / "_audio"))
    ap.add_argument("--keep-audio", action="store_true")
    ap.add_argument("--out-dir", default=str(HERE))
    ap.add_argument("--preview", default="", help='e.g. "1:0,60,126;3:180,600" writes PNGs to promo/shorts/_preview/')
    args = ap.parse_args()

    if args.preview:
        pdir = HERE / "_preview"
        pdir.mkdir(exist_ok=True)
        for group in args.preview.split(";"):
            cid_s, frames_s = group.split(":")
            cid = int(cid_s)
            for f in [int(x) for x in frames_s.split(",")]:
                t0 = time.time()
                reset_safe_stats()
                im = render_frame(cid, f).convert("RGB")
                p = pdir / f"short{cid}_f{f:04d}.png"
                im.save(p)
                print(f"preview {p.name} in {time.time() - t0:.2f}s  safe right x={_SAFE['right']:.0f} "
                      f"bottom y={_SAFE['bottom']:.0f}", flush=True)
        return

    ids = [1, 2, 3] if args.clip == "all" else [int(x) for x in args.clip.split(",")]
    audio_dir = Path(args.audio_dir)
    existed = audio_dir.exists()
    audio_dir = ensure_audio(audio_dir)
    out_dir = Path(args.out_dir)
    out_dir.mkdir(parents=True, exist_ok=True)
    summary = []
    for cid in ids:
        out, size = encode_clip(cid, audio_dir, out_dir, crf=args.crf)
        summary.append((cid, out.name, size))
    if not args.keep_audio and not existed:
        shutil.rmtree(audio_dir, ignore_errors=True)
    print("\nSUMMARY")
    for cid, name, size in summary:
        print(f"  clip {cid}: {name}  {size / 1e6:.2f} MB  {CLIPS[cid]['dur']:.1f} s")


if __name__ == "__main__":
    main()
