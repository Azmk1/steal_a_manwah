# Trailers - Steal a Manhwa Pack

## Trailer v3 launch (0.58.0, current)

A 30-second launch trailer: video, poster and docs only. `Place1.rbxl` is not touched or published. The 0.72.0 Promo Refresh re-encoded the same shots with the live 0.71.0 numbers: the treadmill Speed ring plate now reads `SPEED UPGRADE · LV 0` / `NEXT $170  +31 SPEED` / `STEP INTO THE RING` (was the old 0.69.0 level 1 cost), and the poster was re-rendered from the same frames. Same 900 frames, cuts, duration, resolution, frame rate, CRF 21, audio bed and loudness targets.

- Video: `out/manhwa_pack_trailer_v3_1080p.mp4` - 30.000 s, 1920x1080, 30 fps, 900 frames, H.264 High yuv420p + AAC LC stereo 48 kHz 192 kb/s, `+faststart`, 5,558,724 bytes (under 16 MB; 0.72.0 re-encode of the same shots).
- Poster: `out/manhwa_pack_trailer_v3_poster.png` - 1920x1080 end-card frame at 29.0 s, ready for the store page.
- Check frames: `out/check_v3/` - 10 PNGs taken from the encoded MP4 across every cut (0.9, 2.3, 5.7, 8.6, 11.6, 14.5, 17.5, 20.5, 23.5 and 28.5 s).
- Old trailer kept untouched as history: `out/manhwa_pack_trailer_1080p.mp4` (0.37.0, 16,387,044 bytes, SHA-256 `2d16593c...5e9b5`), `out/manhwa_pack_trailer_still.png`, `make_trailer_v3.py` and `make_music_v3.py`. It shows the 0.37.0 economy and is not the current trailer.

### Shot list and timecodes

Every cut lands on the 120 BPM 0.5 s beat grid: `0.0, 4.0, 7.0, 10.0, 13.0, 16.0, 19.0, 22.0, 25.0, 30.0`. Shot (g) is split into two clean beats at 22.0 s (DAILY then LEADERBOARD), so there are 8 shot groups (a)-(h) and 9 picture shots after the opening frame.

| Time (s) | Shot | On screen | Real source |
| --- | --- | --- | --- |
| 0.0-4.0 | (a) hook | `HATCHED!` / `TAP YOUR PLOT. 30s HATCH.` Card pack rattles, rip seam grows, bursts on the 2.0 s beat, `RARE HATCH!` chip pops, unit stands up on the hatch pad. | `stills/pack_p6.png`, `stills/p2-09_idle.png`, hatch pad kit |
| 4.0-7.0 | (b) steal | `STEAL A PACK` / `SLIP PAST THE GUARDIAN. HOLD PULL.` / `FREE PACK`. Player slides past the Shadow Gatekeeper, PULL ring fills over the buried pack, pack lifts, gold card lands in hand. | `stills/p6-09_run.png`, `stills/g6_idle.png`, `stills/pack_p6.png` |
| 7.0-10.0 | (c) chase | `GUARDIAN SPOTTED` / `CHASE! RUN HOME` / `GUARDIAN OVERDRIVE AFTER 12s`. Guardian pursuit, red alarm edge pulses on the beat, card in the runner's hand. | `stills/p6-09_run.png`, `stills/g6_run.png` |
| 10.0-13.0 | (d) summon | `GOSU` / `EPIC SUMMON` / `PULLS ONE GUARDIAN FOR 20s` and a live `ACTIVE 20s` to `ACTIVE 18s` chip. Purple ring, attention arcs and moving chevrons point the guardian at GOSU while the player escapes left with the card. | `units_v3/p3-06_390.png`, `stills/g3_idle.png`, `stills/p6-09_run.png` |
| 13.0-16.0 | (e) trails | `SOLAR STREAK` / `LEGENDARY TRAIL` / `SPRINT THROUGH THE SPEED GATES`. Gold trail flows between the `SPEED 100` (Zone 2 - Bookstore Row) and `SPEED 200` (Zone 3 - Print House) gates; gate glows pulse on the beat. | `stills/p6-09_run.png`, gate and trail kit |
| 16.0-19.0 | (f) treadmill | `STEP INTO THE RING` / `TREADMILL SPEED RING · PLOT FRONT`, the real three-line `SPEED UPGRADE · LV 0` plate, moving treadmill belt, lit cyan Speed ring pulsing on the beat, three units walking behind it. | `stills/p1-04_run.png`, `stills/p6-02_run.png`, `stills/p3-07_run.png`, treadmill kit |
| 19.0-22.0 | (g1) daily | Real `DAILY GOALS` panel with streak, three goal rows and reset time, plus the first-goal card (`Hatch your first unit` / `Tap your plot. 30s hatch.`). Claim buttons light on alternating beats, gold coins rise. | 0.57.0 kit: `thumb_daily` layout, real HUD copy |
| 22.0-25.0 | (g2) leaderboard | Real in-world `TOP 10` base board beside the `LEADERBOARD` panel with the same 10 rows and pinned `YOUR RANK` footer. Refresh scan light slides down both, top rows pulse. | 0.57.0 kit: `thumb_leaderboard` layout, real HUD copy |
| 25.0-30.0 | (h) end card | Game icon, `STEAL A MANHWA PACK`, `STEAL A PACK. HATCH THE HERO.`, `https://www.roblox.com/games/135232626548054`, gold `FREE` badge, `FREE TO PLAY · NO ROBUX ITEMS`, `0.55.0` build tag. | `launch/icon_512.png` |

### Look, source and locked rules

- All scene art is built by `make_trailer_058.py` from the repo's real renders: `promo/trailer/stills/`, `promo/shorts/stills/`, `promo/units_v3/p3-06_390.png`, `launch/icon_512.png`, and the 0.55.0 thumbnail compositor kit (`promo/shorts/shorts_kit.py` + `promo/thumbs_v57/make_thumbs_v57.py`). No gameplay capture is used.
- Palette matches the live game: dark navy glass `#051428-#0a1932`, cyan `#00d4ff`, tier accents Common `#8E98A6`, Rare `#4A8BE0`, Epic `#9B5CF0`, Legendary `#F2B93B`, Mythic `#E0362F`. Fonts: Michroma + Rajdhani from `fonts/`.
- One clean focal point per shot, no camera shake and no fake zoom; only element motion (rip, burst, ring fill, bob, arcs, trail flow, belt, scan light, pulses). On-screen captions use only real game terms and real HUD copy; every shot carries the `0.55.0` build tag.
- Real manhwa titles stay plain text only; no cover art, character likeness or logo is used. Free packs only, no PvP, no paid items, no new asset uploads, experience not public. `Place1.rbxl` SHA-256 unchanged: `d98ff2dd8f2ee1046c5265cef6c3a798717861341f3e02d5eec28b5480de10f0`.

### Audio

`make_music_058.py` generates the original 120 BPM bed (numpy synth, no samples) and layers real game sounds rendered by `audio/gen_audio_v45.py` and `audio/gen_audio_v2.py` into `music/pack58/` (build artifact, not committed). Master is `music/trailer_bed_v3_058.wav` (30.00 s, 48 kHz stereo, 16-bit; build artifact).

| Time (s) | Picture beat | Real game cues (source slot) |
| --- | --- | --- |
| 0.0 | hook cut | heartbeat kick, riser; `hatch_Rip` at 0.72, `hatch_rare` 2.0, `hatch_Burst` 2.0, `hatch_Appear` 2.03 |
| 4.0 | steal cut | `whoosh`, `struggle_tick` x5 over PULL (5.0-6.0), `pack_land` 6.28, `coin` 6.5 |
| 7.0 | chase cut | `whoosh`, `guardian_alarm` 7.0 / 8.0 / 9.0, `guardian_growl` 7.0 |
| 10.0 | summon cut | `whoosh`, `ui_toggle` (real HUD summon CALL cue), `hatch_epic`, `guardian_growl` 10.35 |
| 13.0 | trails cut | `zone_gate_open` 13.0 and 14.0, `whoosh` 13.1 |
| 16.0 | treadmill cut | `treadmill_loop` (16.0-19.0), `whoosh`, `ui_buy` 16.25, `coin` 17.0-18.5 |
| 19.0 / 22.0 | daily / leaderboard cuts | `ui_open` 19.0 and 22.0, `ui_toggle` claim/refresh, `coin` runs |
| 25.0 | end-card cut (biggest hit) | `rebirth` 25.0, `ui_toggle` 25.0, boom + crash |

- Summon sound: the live game plays the HUD `ui_toggle` cue when a summon CALL succeeds (`HudClient.summonActionFlow`), so the summon cut uses that real cue plus `whoosh` and the guardian growl.
- Peak rules: master WAV peak is -2.0 dBFS; the end-card hit at 25.0 s is the loudest moment (2.0 dB under full scale). Encoded MP4 audio: sample peak -2.5 dBFS (`volumedetect`), true peak -2.2 dBFS (`ebur128`), integrated loudness -20.9 LUFS. This is below the -1.0 dBFS ceiling and keeps phone speakers clean.

### Rebuild and checks

Needs Pillow, numpy and `ffmpeg`/`ffprobe` in `PATH`. From the repo root:

```sh
python3 promo/trailer/make_music_058.py
for r in "0 225" "225 450" "450 675" "675 900"; do set -- $r; python3 promo/trailer/make_trailer_058.py --start $1 --end $2 & done; wait
python3 promo/trailer/make_trailer_058.py --encode --crf 21
python3 promo/trailer/make_trailer_058.py --poster --poster-time 29.0
```

Rebuild check frames from the encoded MP4 (matches `out/check_v3/`):

```sh
mkdir -p promo/trailer/out/check_v3
for spec in "0.9 00_hook_ripping" "2.3 01_hook_burst" "5.7 02_steal_pull" "8.6 03_chase" "11.6 04_summon" "14.5 05_trails" "17.5 06_treadmill" "20.5 07_daily" "23.5 08_leaderboard" "28.5 09_end_card"; do set -- $spec; ffmpeg -y -hide_banner -loglevel error -ss $1 -i promo/trailer/out/manhwa_pack_trailer_v3_1080p.mp4 -frames:v 1 "promo/trailer/out/check_v3/$2.png"; done
```

Probe:

```sh
ffprobe -v error -show_entries format=duration,size:stream=codec_name,profile,width,height,r_frame_rate,nb_frames,sample_rate,channels -of default=nw=1 promo/trailer/out/manhwa_pack_trailer_v3_1080p.mp4
ffmpeg -hide_banner -i promo/trailer/out/manhwa_pack_trailer_v3_1080p.mp4 -af volumedetect -f null - 2>&1 | grep max_volume
```

`_frames058/`, `_preview058/` and `music/pack58/` are temporary build folders; they are not part of the release.

---

## Older trailer files (0.37.0, kept untouched)

`trailer_v2.mp4` is a 30 s, 1920x1080, 30 fps, H.264 MP4 with AAC stereo audio.
`poster.png` (1920x1080) is the end-card frame. `frames/` holds one PNG per scene.

## What is in the video

| Time | Scene | Text | Real art used |
| --- | --- | --- | --- |
| 0-4 s | Buried card in cracked ground, cyan glow | STEAL A PACK | `stills/pack_p6.png` (buried pack model p6) |
| 4-9 s | Hero pulls the card while the guardian wakes behind | RUN | `stills/p6-09_run.png`, `stills/g6_run.png` |
| 9-15 s | Chase down a zone lane, then the safe zone | BRING IT HOME | `stills/p6-09_run.png`, `stills/g6_run.png` |
| 15-22 s | Hatch ring, card bursts, hero steps out | HATCH YOUR HERO | `stills/pack_p6.png`, `stills/p2-09_idle.png` |
| 22-27 s | 12 heroes from the 55, then 3 guardians | 55 HEROES. 6 ZONES. | 12 unit renders + `g1`, `g3`, `g6` |
| 27-30 s | End card with the game icon and link | STEAL A MANHWA PACK, roblox.com/games/135232626548054 | `assets/game_icon_512.png` |

No gameplay footage is used. Every character and card is a Blender render of the real models
(`blender/units/<id>/`, `blender/guardians/out/`, `blender/guardians/out/packs/`), and the icon is
the uploaded game icon art (`rbxassetid://105146130403590`, fetched from the Roblox asset thumbnail
endpoint and saved as `assets/game_icon_512.png`).

`promo/gui/*.png` are AI reference images (the repo docs say "layout and feel only, not in-game
art") and their button text is garbled, so they are not used in the video. The glass panels,
cyan hairlines, colours and the Michroma / Rajdhani fonts match the real GUI theme instead.

## Files

- `make_trailer.py` - composes all 900 frames with Pillow and encodes the MP4 with ffmpeg
  (from `imageio-ffmpeg`). Also writes `poster.png`, `poster.jpg` and `frames/*.png`.
- `make_music.py` - synthesizes the 30 s royalty-free music bed (numpy, no samples) to
  `music/trailer_bed.wav`.
- `render_still.py` - Blender script: renders one transparent 800x800 still of a built unit,
  guardian or pack `.blend` at a chosen clip and frame.
- `build_stills.sh` - builds the 14 units, 3 guardians and 1 pack with the existing builders
  (no render, no upload, no place changes) and renders every still into `stills/`.
- `stills/` - the renders used by the compositor.
- `fonts/` - Michroma and Rajdhani (SIL Open Font License, from Google Fonts); the same faces the
  game's `GuiTheme` uses.
- `assets/game_icon_512.png` - the real game icon art (512x512).

## Rebuild

From the repo root:

```sh
# 1. Blender 4.5.18 headless (once per fresh machine)
bash blender/install_blender.sh

# 2. Python deps (Pillow, numpy, imageio-ffmpeg)
pip install pillow numpy imageio-ffmpeg

# 3. Build models + render the 20 transparent stills (~5 min on 4 CPU cores)
bash promo/trailer/build_stills.sh

# 4. Music bed + full video (frames -> trailer_v2.mp4, poster, key frames; ~8 min)
python3 promo/trailer/make_music.py promo/trailer/music/trailer_bed.wav
python3 promo/trailer/make_trailer.py
```

Quick preview of single frames without encoding:

```sh
python3 promo/trailer/make_trailer.py --frames 66,222,420,570,720,858
# writes promo/trailer/_preview/fNNNN.png
```

Encode settings: libx264 High 4.1, yuv420p, CRF 20, 30 fps, GOP 60, AAC 160 kbps 48 kHz,
`+faststart`. The music bed is mixed at about -19 dBFS RMS (peak -4 dBFS) so the text stays
clear; raise it with ffmpeg `volume` if you want it louder.

`Place1.rbxl` is not touched by any of these steps.

## Old v3 pipeline (0.37.0, kept untouched)

`plan.md` holds the 8-shot photo board. `out/manhwa_pack_trailer_1080p.mp4` is the 30.0 s,
1920x1080, 30 fps, H.264 yuv420p faststart cut with AAC stereo audio; `out/manhwa_pack_trailer_still.png`
is the end card (frame 870, 29.0 s); `out/check/` holds 6 check frames taken from the encoded MP4.

- Art: real Blender renders in `stills/`, `assets/game_icon_512.png`, `set2/thumb_c_coin_army_1920x1080.png`.
  `promo/gui/*.png` are not used (old AI mockups, garbled text, real cover-like art).
- Words: Michroma (headings) and Rajdhani (body) from `fonts/`. Real manhwa titles are plain text only.
- Audio: `make_music_v3.py` builds `music/trailer_bed_v3.wav` (120 BPM, cuts on the beat) and layers the
  game sound effects from `audio/gen_audio_v2.py`.

Rebuild from the repo root (needs Pillow, numpy, imageio-ffmpeg):

```sh
python3 promo/trailer/make_music_v3.py
for r in "0 225" "225 450" "450 675" "675 900"; do set -- $r; python3 promo/trailer/make_trailer_v3.py --start $1 --end $2 & done; wait
python3 promo/trailer/make_trailer_v3.py --encode
```

`Place1.rbxl` is not touched by any of these steps.
