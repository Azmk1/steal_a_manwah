# Vertical shorts — Steal a Manhwa Pack

Three vertical clips for TikTok, Reels and Shorts. All are **1080x1920, 30 fps, H.264 High MP4
with AAC stereo audio**, 15 to 20 seconds and under 25 MB, with captions burned in.

| Clip | File | Length | Frames | Size | Poster frame |
| --- | --- | --- | --- | --- | --- |
| 1. PULL AND RUN | `short_1_pull_and_run.mp4` | 18.0 s | 540 | 8.65 MB (8,649,316 B) | `short_1_pull_and_run_poster.png` (1080x1920) |
| 2. THEY HATCH | `short_2_they_hatch.mp4` | 18.0 s | 540 | 10.52 MB (10,520,963 B) | `short_2_they_hatch_poster.png` (1080x1920) |
| 3. ONE MINUTE, SIX ZONES | `short_3_six_zones.mp4` | 20.0 s | 600 | 9.13 MB (9,129,395 B) | `short_3_six_zones_poster.png` (1080x1920) |

Each poster is the full end-card frame of its clip (game icon, title, link, tagline).

## Safe margins

The bottom 260 px and the right 120 px stay free of text. Every text draw in
`shorts_kit.py` (`paste_text`, `pill_text`, the logo and the link pill) checks its glyph box and
stops the build if `x > 960` or `y > 1660`. The final renders peaked at right `x = 960` and
bottom `y = 1642`.

## What is in each clip

### 1. PULL AND RUN (18.0 s)

| Time | Picture | Captions |
| --- | --- | --- |
| 0.0–4.2 s | Buried pack glowing in cracked ground, hero pulling it out on a 3.7 s hold, guardian g6 rising behind under a red alarm | `PULL AND RUN`, `PULL`, `HOLD TO PULL` |
| 4.2–9.0 s | Chase lane: hero sprints in front, guardian g6 chases behind, speed lines and alarm chevrons | `PULL AND RUN`, `RUN!`, `RUN IT HOME` |
| 9.0–12.6 s | Bright safe zone: cyan barrier stops the guardian, hero runs in | `PULL AND RUN`, `BRING IT HOME` |
| 12.6–18.0 s | End card: game icon, logo lockup, link pill, tagline | `STEAL A MANHWA PACK` (logo art), `roblox.com/games/135232626548054`, `55 HEROES. 6 ZONES.` |

Real renders: `pack_p6`, `p6-09_run`, `g6_run` (from `promo/trailer/stills/`).

### 2. THEY HATCH (18.0 s)

| Time | Picture | Captions |
| --- | --- | --- |
| 0.0–2.4 s | Pack hovers over the hatch pad, shakes, cyan cracks spread across the card, light leaks | `THEY HATCH`, `CRACK THE CARD` |
| 2.4–5.4 s | Burst: card halves fly apart, confetti, hero p2-09 steps out of the ring | `THEY HATCH`, `A HERO STEPS OUT` |
| 5.4–11.4 s | 12 heroes, 0.5 s each (the same 12 as the trailer montage), rarity chip and counter | `12 HEROES`, `COMMON` / `RARE` / `EPIC` / `LEGENDARY` / `MYTHIC`, `01 / 12` … `12 / 12` |
| 11.4–13.2 s | 3 guardians, 0.6 s each: g1, g3, g6 | `3 GUARDIANS`, `GUARDIAN`, `1 / 3` … `3 / 3` |
| 13.2–18.0 s | End card | `STEAL A MANHWA PACK`, `roblox.com/games/135232626548054`, `55 HEROES. 6 ZONES.` |

Real renders: `pack_p6`, `p2-09_idle`, the 12 montage run stills (`p1-01 p1-04 p1-06 p1-08 p1-09
p2-04 p2-08 p3-01 p3-07 p3-09 p4-09 p6-02`), `g1_idle`, `g3_idle`, `g6_run`.

### 3. ONE MINUTE, SIX ZONES (20.0 s)

| Time | Picture | Captions (plain text) |
| --- | --- | --- |
| 0.0–12.0 s | Six zone cards, 2.0 s each: zone guardian large, two zone heroes in front, zone colour | `ONE MINUTE, SIX ZONES`, `ZONE 01 / 06` … `ZONE 06 / 06`, `The Sound of Your Heart`, `Lookism`, `Wind Breaker`, `Noblesse`, `Tower of God`, `Solo Leveling` |
| 12.0–14.7 s | Short hatch: pack cracks, bursts, hero p2-09 steps out | `HATCH YOUR HERO`, `CRACK THE CARD`, `A HERO STEPS OUT` |
| 14.7–16.2 s | The plot full of characters: 6 guardians and 14 heroes pop in on the stone plot | `55 HEROES. 6 ZONES.`, `A PLOT FULL OF HEROES` |
| 16.2–20.0 s | End card | `STEAL A MANHWA PACK`, `roblox.com/games/135232626548054`, `55 HEROES. 6 ZONES.` |

Zone art: guardians `g1_idle` … `g6_idle` and heroes `p1-01`, `p1-09`, `p2-04`, `p2-09`, `p3-01`,
`p3-07`, `p4-09`, `p5-01`, `p5-09`, `p6-02`, `p6-09` (run stills). The zone titles come from
`audio/asset_ids_v2.json` (zones p1–p6) and stay plain text: no cover art, no logos, no likeness.

## Art and music sources

- **Stills** are Blender renders of the real models, made with `promo/trailer/render_still.py`.
  The 20 stills in `promo/trailer/stills/` are reused as they are. `build_stills.sh` here adds six
  more into `promo/shorts/stills/`: guardians `g2_idle`, `g4_idle`, `g5_idle` (needed for the six
  zone cards) and heroes `p5-01_run`, `p5-09_run`, `p2-09_run`. `load_still()` checks
  `promo/shorts/stills/` first, then `promo/trailer/stills/`.
- **Existing promo art**: `promo/set2/logo_steal_a_manhwa_pack_1024.png` (end-card title lockup)
  and `promo/trailer/assets/game_icon_512.png` (the uploaded game icon art).
- **Fonts**: Michroma and Rajdhani from `promo/trailer/fonts/` (same faces as `GuiTheme`).
- **No gameplay footage, no cover art, no AI art.** Every character and prop is a real render.
  The cracked-ground, lane, safe-zone, hatch-plaza and plot backdrops are drawn in code with
  Pillow, in the same style as the 30 s trailer.
- **Music and SFX** are only tracks from the uploaded audio pack v2 (`audio/asset_ids_v2.json`).
  No new music is made. The WAVs are rebuilt from `audio/gen_audio_v2.py` into a temp folder at
  build time (like the trailer, the WAVs are build output and are not committed):

| Clip | Music | SFX and stingers |
| --- | --- | --- |
| 1 | `zone_p6_loop` (0–12.75 s) | `struggle_tick` ×11 under the pull, `guardian_growl` at 1.35 s, `zone_gate_open` at 8.95 s, `hatch_legendary` at 12.62 s (end card) |
| 2 | `zone_p5_loop` tension 0–2.5 s → `zone_p3_loop` 5.4–11.45 s → `zone_p6_loop` 11.4–13.35 s → `mythic_victory` 13.28–18.0 s | `pack_land`, `struggle_tick` ×6, `hatch_legendary` at 2.4 s (burst), `level_up` at 5.42 s, `guardian_growl` at 11.42 s |
| 3 | `zone_p1_loop` … `zone_p6_loop`, one per zone card (2.0 s each), then `zone_p6_loop` 12.0–13.0 s, `zone_p3_loop` 14.7–16.22 s, `mythic_victory` 16.3–20.0 s | `pack_land`, `struggle_tick` ×3, `hatch_legendary` at 12.95 s (burst), `level_up` at 14.72 s |

Mixes peak at -1.0 to -1.9 dBFS with about -16 to -17 dBFS RMS.

## Files

| File | Purpose |
| --- | --- |
| `make_shorts.py` | Builds the three clips and posters (audio mix → raw frames piped to ffmpeg), plus `--preview`. |
| `shorts_kit.py` | Shared drawing kit: palette, fonts, text sprites, glow, stills loader, safe-margin guard. |
| `shorts_scenes.py` | The scenes and timelines for clips 1–3 (including the end card). |
| `build_stills.sh` | Builds the six extra models/stills into `promo/shorts/stills/` with the existing Blender builders. |
| `stills/` | The six extra transparent 800x800 renders. |
| `short_*.mp4`, `short_*_poster.png` | The deliverables. |

## Rebuild

From the repo root:

```sh
# 1. Python deps (Pillow, numpy, imageio-ffmpeg provides ffmpeg)
pip install pillow numpy imageio-ffmpeg

# 2. Only if promo/shorts/stills/ or promo/trailer/stills/ are missing: headless Blender stills
bash blender/install_blender.sh
bash promo/shorts/build_stills.sh

# 3. Build all three clips + posters into promo/shorts/ (about 6 min for the clips on 4 cores)
python3 promo/shorts/make_shorts.py

# One clip only, or quick PNG previews without encoding:
python3 promo/shorts/make_shorts.py --clip 2
python3 promo/shorts/make_shorts.py --preview "1:0,60,126;3:180,600"   # -> promo/shorts/_preview/
```

The first run also builds the uploaded pack v2 WAVs into `promo/shorts/_audio/` with
`audio/gen_audio_v2.py` (about 3 min, standard library only) and removes that folder after the
encode. Pass `--keep-audio` or `--audio-dir <dir>` to reuse an existing set.

Encode settings: libx264 High@4.2, yuv420p, CRF 20, 30 fps, GOP 60; AAC LC 160 kbps, 48 kHz
stereo; `+faststart`. Raw frames are piped straight into ffmpeg, so no `_frames/` folder is made.

Not touched by any step: `Place1.rbxl`, `blender/` source files, `audio/`, `promo/trailer/`,
`promo/set2/` and `.env`. Nothing was uploaded or published to Roblox.
