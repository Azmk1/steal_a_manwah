#!/usr/bin/env python3
"""Build the 0.59.0 "Launch Clip Pack" for Steal a Manhwa Pack.

Six phone-first clips cut from the 0.58.0 Trailer v3 picture and audio:
  4 vertical 1080x1920 (9:16):  hook + hatch, steal + chase, summon, trails + treadmill
  2 square   1080x1080 (1:1):  hatch, chase
Each clip is 12-15.5 s, ends with a 3-3.5 s end card inside the safe area, and keeps
all caption text clear of the top 12% and bottom 20% of the frame.

Picture: clean text-free plates are rendered from the same 1920x1080 trailer scene
functions in promo/trailer/make_trailer_058.py (real renders, real HUD copy, 0.55.0
build). Every clip frame is a real crop of that 16:9 plate (no stretch, no squash):
  vertical: exact 607.5x1080 crop -> 1080x1920 with a smooth focal-point pan
  square:   exact 1080x1080 crop  -> 1080x1080 with a slow pan
Captions and the end card are drawn fresh inside the safe area.
Audio: slices of promo/trailer/music/trailer_bed_v3_058.wav (120 BPM bed + real game
cues), spliced on the 0.5 s beat grid, peak mastered to -2.8 dBFS in the WAV so the
AAC encode stays at -2.0 dBFS or lower.

Usage (needs Pillow, numpy, ffmpeg; run make_music_058.py first for the bed WAV):
  python3 promo/clips_v59/make_clips_v59.py --plates-start 0 --plates-end 150
  python3 promo/clips_v59/make_clips_v59.py --clip v59_01_hook_hatch_1080x1920
  python3 promo/clips_v59/make_clips_v59.py --preview v59_01_hook_hatch_1080x1920:1.5,5.0,11.0
  python3 promo/clips_v59/make_clips_v59.py --all-audio
"""
import argparse
import math
import subprocess
import sys
import wave
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "promo" / "trailer"))
import make_trailer_058 as TR  # noqa: E402
from make_trailer_058 import K, T, W, H, FPS  # noqa: E402

W_GAME_LINK = "https://www.roblox.com/games/135232626548054"
GAME_NAME_1 = "STEAL A"
GAME_NAME_2 = "MANHWA PACK"
TAGLINE = "STEAL A PACK. HATCH THE HERO."
FREE_LINE = "FREE TO PLAY · NO ROBUX ITEMS"
BUILD_LINE = "LIVE BUILD 0.55.0"

WHITE = (245, 250, 255)
CYAN = T.CYAN
CYAN_SOFT = T.CYAN_SOFT
GOLD = T.LEGENDARY
EPIC = T.EPIC
RED = (255, 64, 72)
GREEN = T.GREEN
INK = T.INK
FONT_HEAD = T.FONT_HEAD
FONT_BOLD = T.FONT_BOLD
FONT_SEMI = T.FONT_SEMI

PLATES = HERE / "_plates"
FRAMES = HERE / "_frames"
AUDIO = HERE / "_audio"
PREVIEW = HERE / "_preview"
OUT = HERE / "out"
BED = ROOT / "promo" / "trailer" / "music" / "trailer_bed_v3_058.wav"
SR = 48000
TARGET_WAV_PEAK_DB = -2.8
PLATE_FIRST = 0
PLATE_LAST = 569  # source frames 0..569 = trailer time 0.0-18.9667 s

_c = {}


def clamp(x, lo=0.0, hi=1.0):
    return lo if x < lo else hi if x > hi else x


def ease_out(t):
    t = clamp(t)
    return 1.0 - (1.0 - t) ** 3


def ease_io(t):
    t = clamp(t)
    return t * t * (3.0 - 2.0 * t)


def beatp(t, freq=2.0, phase=0.0):
    return 0.5 + 0.5 * math.cos(math.tau * freq * t + phase)


def cached(key, fn):
    if key not in _c:
        _c[key] = fn()
    return _c[key]


def suppress_plate_text():
    """Hide every trailer caption and build tag so the plates are clean scene art."""
    def noop(*args, **kwargs):
        return None

    def noop_chip(*args, **kwargs):
        return 0, 0

    T.headline = noop
    T.chip = noop_chip
    T.build_tag = noop
    TR.put_text_l = noop
    TR.put_text_c = noop
    TR.put_chip = noop


# ---------------------------------------------------------------- clip table
# captions: (source start s, duration s, crop centre start, crop centre end, headline, sub)
# audio:    (trailer audio start s, duration s), same total length as the picture
CLIPS = {
    "v59_01_hook_hatch_1080x1920": {
        "shape": "v", "accent": GOLD, "end": 3.0,
        "segments": [
            (0.0, 4.0, 470, 630, "HATCH A HERO", "Tap your plot. 30s hatch."),
            (1.0, 3.0, 600, 660, "RARE HATCH!", "The card bursts. A unit stands up."),
            (2.0, 2.0, 610, 655, "30s HATCH", "Your unit earns coins every second."),
        ],
        "audio": [(0.0, 4.0), (1.0, 3.0), (2.0, 2.0), (25.0, 3.0)],
    },
    "v59_02_steal_chase_1080x1920": {
        "shape": "v", "accent": CYAN, "end": 3.5,
        "segments": [
            (4.0, 3.0, 300, 560, "STEAL A PACK", "Slip past the guardian. Hold PULL."),
            (7.0, 3.0, 340, 590, "GUARDIAN SPOTTED", "Chase! Run home."),
            (7.0, 3.0, 540, 680, "GUARDIAN ALARM", "Guardian overdrive after 12s."),
        ],
        "audio": [(4.0, 3.0), (7.0, 3.0), (7.0, 3.0), (25.0, 3.5)],
    },
    "v59_03_summon_1080x1920": {
        "shape": "v", "accent": EPIC, "end": 3.5,
        "segments": [
            (10.0, 3.0, 370, 620, "GOSU", "Epic summon. Pulls one guardian."),
            (10.0, 3.0, 560, 700, "EPIC SUMMON", "Pulls one guardian for 20s."),
            (10.0, 3.0, 650, 470, "SUMMON CALL", "Call GOSU from the SUMMON panel."),
        ],
        "audio": [(10.0, 3.0), (10.0, 3.0), (10.0, 3.0), (25.0, 3.5)],
    },
    "v59_04_trails_treadmill_1080x1920": {
        "shape": "v", "accent": GOLD, "end": 3.0,
        "segments": [
            (13.0, 3.0, 304, 806, "SOLAR STREAK", "Legendary trail. Sprint between Speed gates."),
            (16.0, 3.0, 594, 612, "SPEED RING", "Step into the lit ring at your plot."),
            (13.0, 3.0, 806, 304, "SPEED GATES", "100 Speed opens Zone 2. 200 opens Zone 3."),
            (16.0, 3.0, 612, 594, "TREADMILL SPEED", "Next level: $3,600 for +31 Speed."),
        ],
        "audio": [(13.0, 3.0), (16.0, 3.0), (13.0, 3.0), (16.0, 3.0), (25.0, 3.0)],
    },
    "v59_05_hatch_1080x1080": {
        "shape": "s", "accent": GOLD, "end": 3.5,
        "segments": [
            (0.0, 4.0, 540, 610, "HATCHED!", "Tap your plot. 30s hatch."),
            (1.0, 3.0, 580, 650, "RARE HATCH!", "The card bursts. A unit stands up."),
            (2.0, 2.0, 610, 660, "YOUR FIRST UNIT", "Every unit earns coins every second."),
        ],
        "audio": [(0.0, 4.0), (1.0, 3.0), (2.0, 2.0), (25.0, 3.5)],
    },
    "v59_06_chase_1080x1080": {
        "shape": "s", "accent": RED, "end": 3.5,
        "segments": [
            (7.0, 3.0, 500, 580, "GUARDIAN SPOTTED", "Chase! Run home."),
            (7.0, 3.0, 700, 560, "GUARDIAN ALARM", "The guardian is on your tail."),
            (7.0, 3.0, 520, 610, "RUN HOME", "Keep the card. Lose the guardian."),
        ],
        "audio": [(7.0, 3.0), (7.0, 3.0), (7.0, 3.0), (25.0, 3.5)],
    },
}
CLIP_ORDER = list(CLIPS.keys())


def clip_duration(spec):
    return sum(s[1] for s in spec["segments"]) + spec["end"]


def size_for(shape):
    return (1080, 1920) if shape == "v" else (1080, 1080)


# ---------------------------------------------------------------- text and overlay helpers
def text_spec(txt, size, fill, glow, font_file, tracking, glow_radius, max_width):
    def build():
        eff, tw = K.fit_text_size(txt, font_file, size, tracking, max_width)
        f = K.font(font_file, eff)
        asc, desc = f.getmetrics()
        th = asc + desc
        sp = K.make_text_sprite(txt, font_file, eff, fill, glow, glow_radius, 1.0, 0, (0, 0, 0), None, tracking)
        return sp, tw, th, eff
    return cached(("tx", txt, size, fill, glow, font_file, tracking, glow_radius, max_width), build)


def put_text_center(dst, txt, cx, cy, size, fill=WHITE, glow=CYAN, font_file=FONT_HEAD, tracking=2,
                    glow_radius=26, max_width=None, alpha=1.0, scale=1.0):
    sp, tw, th, eff = text_spec(txt, size, fill, glow, font_file, tracking, glow_radius, max_width)
    K.paste_sprite(dst, sp, cx, cy, scale=scale, alpha=alpha)


def put_text_left(dst, txt, x, y, size, fill=WHITE, glow=CYAN, font_file=FONT_HEAD, tracking=2,
                  glow_radius=26, max_width=None, alpha=1.0):
    sp, tw, th, eff = text_spec(txt, size, fill, glow, font_file, tracking, glow_radius, max_width)
    K.paste_sprite(dst, sp, x + tw / 2.0, y + th / 2.0, alpha=alpha)


def band_overlay(shape):
    """Dark navy bands that keep the caption zone and the top/bottom safe areas clean."""
    def build():
        w, h = size_for(shape)
        arr = np.zeros((h, w, 4), dtype=np.uint8)
        ys = np.arange(h, dtype=np.float32)
        if shape == "v":
            a_top = np.where(ys < 432, 255.0, np.clip(1.0 - (ys - 432.0) / 150.0, 0, 1) * 255.0)
            a_bot = np.clip((ys - 1430.0) / 470.0, 0, 1) ** 1.3 * 235.0
            a_top[:230] = 255.0  # top 12% is clean background, never caption text
        else:
            a_top = np.where(ys < 262, 255.0, np.clip(1.0 - (ys - 262.0) / 120.0, 0, 1) * 255.0)
            a_bot = np.clip((ys - 760.0) / 310.0, 0, 1) ** 1.3 * 225.0
        alpha = np.clip(np.maximum(a_top, a_bot), 0, 255).astype(np.uint8)
        # navy top, deeper bottom
        use_bot = a_bot > a_top
        arr[:, :, 0] = np.where(use_bot, 4, 5)[:, None]
        arr[:, :, 1] = np.where(use_bot, 14, 20)[:, None]
        arr[:, :, 2] = np.where(use_bot, 30, 40)[:, None]
        arr[:, :, 3] = alpha[:, None]
        ov = Image.fromarray(arr, "RGBA")
        d = ImageDraw.Draw(ov)
        if shape == "v":
            d.line([(72, 444), (1008, 444)], fill=CYAN + (110,), width=2)
        else:
            d.line([(60, 274), (1020, 274)], fill=CYAN + (110,), width=2)
        return ov
    return cached(("band", shape), build)


# ---------------------------------------------------------------- end card (inside safe area)
def rays_end(shape):
    def build():
        if shape == "v":
            return TR.rays_layer(780, 780, 390, 390, 110, 370, 24, (CYAN, GOLD), 62, 0.35)
        return TR.rays_layer(660, 660, 330, 330, 95, 310, 24, (CYAN, GOLD), 56, 0.35)
    return cached(("end_rays", shape), build)


def end_layers(shape):
    def build():
        w, h = size_for(shape)
        bg = K.vgrad([(0.0, (8, 26, 52)), (0.5, (6, 21, 42)), (1.0, (4, 14, 30))], w, h)
        if shape == "v":
            K.paste_glow(bg, CYAN, 540, 410, 560, 0.20, 2.0)
            K.paste_glow(bg, GOLD, 540, 880, 520, 0.08, 2.2)
        else:
            K.paste_glow(bg, CYAN, 540, 270, 480, 0.20, 2.0)
            K.paste_glow(bg, GOLD, 540, 640, 440, 0.08, 2.2)
        fg = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        icon = TR.icon_sprite()

        if shape == "v":
            put_text_center(fg, GAME_NAME_1, 540, 654, 100, WHITE, GOLD, tracking=3, glow_radius=34, max_width=960)
            put_text_center(fg, GAME_NAME_2, 540, 756, 96, WHITE, GOLD, tracking=3, glow_radius=34, max_width=960)
            put_text_center(fg, TAGLINE, 540, 828, 32, CYAN_SOFT, None, font_file=FONT_BOLD, tracking=3,
                            glow_radius=0, max_width=960)
            K.paste_sprite(fg, icon, 540, 410, scale=0.80)
            pill = Image.new("RGBA", (980, 114), (0, 0, 0, 0))
            T.glass_card(pill, 0, 0, 980, 114, top=(11, 36, 68), bottom=(5, 18, 38), outline=CYAN,
                         outline_alpha=245, radius=57, width=4, ticks=False, shadow=True)
            put_text_center(pill, W_GAME_LINK, 490, 55, 40, WHITE, CYAN, font_file=FONT_BOLD, tracking=1,
                            glow_radius=14, max_width=888)
            fg.alpha_composite(pill, (50, 862))
            K.paste_sprite(fg, TR.free_sprite(), 540, 1050, scale=0.82)
            put_text_center(fg, FREE_LINE, 540, 1152, 25, (150, 192, 226), None, font_file=FONT_SEMI,
                            tracking=3, glow_radius=0, max_width=960)
            put_text_center(fg, BUILD_LINE, 540, 1420, 24, (118, 148, 186), None, font_file=FONT_SEMI,
                            tracking=2, glow_radius=0, max_width=600)
        else:
            K.paste_sprite(fg, icon, 540, 262, scale=0.62)
            put_text_center(fg, "STEAL A MANHWA PACK", 540, 436, 76, WHITE, GOLD, tracking=2, glow_radius=28, max_width=960)
            put_text_center(fg, TAGLINE, 540, 488, 27, CYAN_SOFT, None, font_file=FONT_BOLD, tracking=2,
                            glow_radius=0, max_width=960)
            pill = Image.new("RGBA", (930, 86), (0, 0, 0, 0))
            T.glass_card(pill, 0, 0, 930, 86, top=(11, 36, 68), bottom=(5, 18, 38), outline=CYAN,
                         outline_alpha=245, radius=43, width=4, ticks=False, shadow=True)
            put_text_center(pill, W_GAME_LINK, 465, 41, 34, WHITE, CYAN, font_file=FONT_BOLD, tracking=1,
                            glow_radius=12, max_width=844)
            fg.alpha_composite(pill, (75, 529))
            K.paste_sprite(fg, TR.free_sprite(), 540, 660, scale=0.62)
            put_text_center(fg, FREE_LINE, 540, 730, 22, (150, 192, 226), None, font_file=FONT_SEMI,
                            tracking=2, glow_radius=0, max_width=940)
            put_text_center(fg, BUILD_LINE, 540, 802, 20, (118, 148, 186), None, font_file=FONT_SEMI,
                            tracking=2, glow_radius=0, max_width=600)
        return bg, fg
    return cached(("end", shape), build)


def render_end(t, shape, dur):
    bg, fg = end_layers(shape)
    dst = bg.copy()
    rays = rays_end(shape)
    rcx, rcy = (540, 410) if shape == "v" else (540, 262)
    ryy = 15.0 * t if shape == "v" else 9.0 * t
    rot = rays.rotate(ryy, resample=Image.BILINEAR)
    K.paste_sprite(dst, rot, rcx, rcy, alpha=0.82 + 0.12 * beatp(t, 2.0))
    bp = beatp(t, 2.0)
    K.paste_glow(dst, CYAN, 540, rcy, 430 if shape == "v" else 360, 0.13 + 0.06 * bp, 2.2)
    if shape == "v":
        K.paste_glow(dst, GOLD, 540, 1050, 320, 0.14 + 0.08 * bp, 2.0)
    else:
        K.paste_glow(dst, GOLD, 540, 660, 260, 0.14 + 0.08 * bp, 2.0)
    # soft drifting sparks before the text layer so text stays crisp
    rng = np.random.default_rng(59 if shape == "v" else 60)
    for i in range(20):
        x0 = rng.uniform(40, 1040)
        y0 = rng.uniform(40, size_for(shape)[1] - 40)
        x = x0 + 18 * math.sin(t * 0.7 + i)
        y = y0 - ((t * 24.0 + i * 19.0) % 120.0) + 60.0
        col = CYAN if i % 3 else GOLD
        K.paste_glow(dst, col, int(x), int(y), 14 if i % 2 else 22, 0.26 * clamp((t + 0.2) / 0.5), 2.0)
    dst.alpha_composite(fg)
    return dst


# ---------------------------------------------------------------- crop + compose
def segment_layout(spec):
    out = []
    pos = 0.0
    for seg in spec["segments"]:
        src0, dur, c0, c1, head, sub = seg
        out.append({"t0": pos, "dur": dur, "src0": src0, "c0": c0, "c1": c1, "head": head, "sub": sub})
        pos += dur
    return out


def render_clip_frame(spec, t):
    shape = spec["shape"]
    accent = spec["accent"]
    segs = segment_layout(spec)
    seg_dur = sum(s["dur"] for s in segs)
    if t >= seg_dur - 1e-9:
        img = render_end(t - seg_dur, shape, spec["end"])
        img = img.convert("RGB")
    else:
        seg = segs[-1]
        for s in segs:
            if s["t0"] <= t < s["t0"] + s["dur"] - 1e-9:
                seg = s
                break
        lt = t - seg["t0"]
        prog = ease_io(clamp(lt / seg["dur"]))
        cx = seg["c0"] + (seg["c1"] - seg["c0"]) * prog
        src_t = seg["src0"] + lt
        idx = int(math.floor(src_t * FPS + 1e-6))
        idx = max(PLATE_FIRST, min(PLATE_LAST, idx))
        plate = Image.open(PLATES / ("f%04d.png" % idx)).convert("RGB")
        if shape == "v":
            cx = max(303.75, min(1616.25, cx))
            img = plate.resize((1080, 1920), Image.LANCZOS, box=(cx - 303.75, 0.0, cx + 303.75, 1080.0))
        else:
            cx = max(540.0, min(1380.0, cx))
            x0 = cx - 540.0
            img = plate.resize((1080, 1080), Image.LANCZOS, box=(x0, 0.0, x0 + 1080.0, 1080.0))
        img = img.convert("RGBA")
        img.alpha_composite(band_overlay(shape))
        a = ease_out(clamp(lt / 0.16))
        sc = 0.97 + 0.03 * a
        if shape == "v":
            put_text_left(img, seg["head"], 72, 266, 84, WHITE, accent, tracking=2, glow_radius=30, max_width=930, alpha=a)
            put_text_left(img, seg["sub"], 76, 378, 33, CYAN_SOFT, None, font_file=FONT_BOLD, tracking=2,
                          glow_radius=0, max_width=920, alpha=a)
        else:
            put_text_left(img, seg["head"], 60, 150, 64, WHITE, accent, tracking=2, glow_radius=26, max_width=960, alpha=a)
            put_text_left(img, seg["sub"], 64, 228, 29, CYAN_SOFT, None, font_file=FONT_BOLD, tracking=2,
                          glow_radius=0, max_width=940, alpha=a)
        # short clean flash on each segment cut (no camera shake, no zoom)
        if seg["t0"] > 0 and lt < 0.08:
            fl = 0.15 * (1.0 - lt / 0.08) ** 2
            img.alpha_composite(Image.new("RGBA", img.size, (225, 247, 255, int(255 * fl))))
        img = img.convert("RGB")
    return img


# ---------------------------------------------------------------- audio
def read_bed_stereo(path):
    with wave.open(str(path), "rb") as w:
        ch = w.getnchannels()
        sw = w.getsampwidth()
        sr = w.getframerate()
        raw = w.readframes(w.getnframes())
    assert sw == 2, "expect 16-bit wav"
    a = np.frombuffer(raw, dtype="<i2").astype(np.float32) / 32768.0
    a = a.reshape(-1, ch)
    if ch == 1:
        a = np.repeat(a, 2, axis=1)
    assert sr == SR, "bed must be 48 kHz"
    return a


def build_clip_audio(clip_id, spec):
    if not BED.exists():
        raise SystemExit("missing %s; run promo/trailer/make_music_058.py first" % BED)
    bed = read_bed_stereo(BED)
    total = clip_duration(spec)
    n = int(round(total * SR))
    out = np.zeros((n, 2), dtype=np.float32)
    pos = 0
    slices = spec["audio"]
    assert abs(sum(d for _, d in slices) - total) < 1e-9, (clip_id, "audio length")
    edge = int(0.005 * SR)
    for i, (st, dur) in enumerate(slices):
        i0 = int(round(st * SR))
        m = int(round(dur * SR))
        seg = bed[i0:i0 + m].copy()
        assert seg.shape[0] == m, (clip_id, st, dur)
        na = min(edge, m)
        seg[:na] *= np.linspace(0.0, 1.0, na, dtype=np.float32)[:, None]
        seg[-na:] *= np.linspace(1.0, 0.0, na, dtype=np.float32)[:, None]
        out[pos:pos + m] += seg
        pos += m
    assert pos == n, (clip_id, pos, n)
    # gentle start fade and 0.65 s tail fade
    ni = int(0.012 * SR)
    out[:ni] *= np.linspace(0.0, 1.0, ni, dtype=np.float32)[:, None]
    no = int(0.65 * SR)
    out[-no:] *= (np.linspace(1.0, 0.0, no, dtype=np.float32) ** 1.15)[:, None]
    peak = float(np.max(np.abs(out)))
    target = 10.0 ** (TARGET_WAV_PEAK_DB / 20.0)
    out *= target / max(1e-9, peak)
    rms = float(np.sqrt(np.mean(out ** 2)))
    AUDIO.mkdir(parents=True, exist_ok=True)
    path = AUDIO / (clip_id + ".wav")
    pcm = np.clip(np.round(out * 32767.0), -32768, 32767).astype("<i2")
    with wave.open(str(path), "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    print("%s audio %.2fs peak %.2f dBFS rms %.2f dBFS -> %s" % (
        clip_id, n / SR, 20.0 * math.log10(float(np.max(np.abs(out)))), 20.0 * math.log10(max(1e-9, rms)), path), flush=True)
    return path


def encode_clip(clip_id, spec, crf=20):
    dur = clip_duration(spec)
    nframes = int(round(dur * FPS))
    fdir = FRAMES / clip_id
    audio = AUDIO / (clip_id + ".wav")
    missing = [i for i in range(nframes) if not (fdir / ("f%04d.png" % i)).exists()]
    if missing:
        raise SystemExit("%s: missing %d frames, first %d" % (clip_id, len(missing), missing[0]))
    if not audio.exists():
        raise SystemExit("%s: missing audio %s" % (clip_id, audio))
    OUT.mkdir(parents=True, exist_ok=True)
    dst = OUT / (clip_id + ".mp4")
    cmd = [
        "ffmpeg", "-y", "-hide_banner", "-loglevel", "error",
        "-framerate", str(FPS), "-start_number", "0", "-i", str(fdir / "f%04d.png"),
        "-i", str(audio),
        "-c:v", "libx264", "-preset", "slow", "-crf", str(crf), "-pix_fmt", "yuv420p",
        "-profile:v", "high", "-level", "4.2", "-r", str(FPS), "-g", "60",
        "-c:a", "aac", "-b:a", "160k", "-ar", "48000", "-ac", "2",
        "-t", "%.3f" % dur, "-movflags", "+faststart", str(dst),
    ]
    subprocess.run(cmd, check=True)
    print("%s encoded %.3fs %d bytes -> %s" % (clip_id, dur, dst.stat().st_size, dst), flush=True)
    return dst


# ---------------------------------------------------------------- CLI
def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--plates-start", type=int, default=None)
    ap.add_argument("--plates-end", type=int, default=None)
    ap.add_argument("--clip", default=None)
    ap.add_argument("--preview", default=None, help="clip_id:t1,t2,t3")
    ap.add_argument("--all-audio", action="store_true")
    ap.add_argument("--audio-only", default=None)
    ap.add_argument("--crf", type=int, default=20)
    args = ap.parse_args()

    suppress_plate_text()

    if args.plates_start is not None and args.plates_end is not None:
        PLATES.mkdir(parents=True, exist_ok=True)
        for i in range(args.plates_start, args.plates_end):
            img = TR.render_frame(i)
            img.save(PLATES / ("f%04d.png" % i), "PNG", compress_level=1)
        print("plates %d..%d -> %s" % (args.plates_start, args.plates_end - 1, PLATES), flush=True)
        return

    if args.all_audio:
        for cid in CLIP_ORDER:
            build_clip_audio(cid, CLIPS[cid])
        return

    if args.audio_only:
        build_clip_audio(args.audio_only, CLIPS[args.audio_only])
        return

    if args.preview:
        cid, times = args.preview.split(":", 1)
        spec = CLIPS[cid]
        PREVIEW.mkdir(parents=True, exist_ok=True)
        for k, s in enumerate(times.split(",")):
            t = float(s)
            img = render_clip_frame(spec, t)
            path = PREVIEW / ("%s_%s.png" % (cid, s.replace(".", "_")))
            img.save(path, "PNG", compress_level=2)
            print("preview", path, img.size, flush=True)
        return

    if args.clip:
        cid = args.clip
        spec = CLIPS[cid]
        dur = clip_duration(spec)
        nframes = int(round(dur * FPS))
        fdir = FRAMES / cid
        fdir.mkdir(parents=True, exist_ok=True)
        for i in range(nframes):
            img = render_clip_frame(spec, i / FPS)
            img.save(fdir / ("f%04d.png" % i), "PNG", compress_level=1)
        build_clip_audio(cid, spec)
        encode_clip(cid, spec, crf=args.crf)
        return

    ap.print_help()


if __name__ == "__main__":
    main()
