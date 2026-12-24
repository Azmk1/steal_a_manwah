# Launch Clip Pack - Steal a Manhwa Pack (0.59.0)

Six phone-first clips cut from the 0.58.0 Trailer v3 picture and audio, plus ready-to-post captions. Video, docs and post copy only: `Place1.rbxl` is not touched or published, and the live build stays 0.55.0 (Roblox v55).

0.72.0 Promo Refresh: clip 4 (`v59_04_trails_treadmill_1080x1920.mp4`) was re-encoded from fresh clean plates of the same shots with the live 0.71.0 caption `Next level: $170 for +31 Speed.` (was the old 0.69.0 level 1 cost). Same 15.000 s, 450 frames at 30 fps, resolution, codecs, CRF 20, audio slice and peak. Clips 1, 2, 3, 5 and 6 show no price and stay unchanged.

## Files

All files are in `out/`. Every clip is H.264 High, yuv420p, 30 fps, AAC LC stereo 48 kHz 160 kb/s, `+faststart`, with `FREE` and the real link `https://www.roblox.com/games/135232626548054` held for at least 3.0 s at the end.

| File | Shape | Duration | Size | Audio peak (decoded) | Moment |
| --- | --- | --- | --- | --- | --- |
| `v59_01_hook_hatch_1080x1920.mp4` | 1080x1920 (9:16) | 12.000 s | 3,938,053 B (3.94 MB) | -3.3 dBFS sample / -3.3 dBFS true peak | (1) Hook and hatch: card pack bursts on the 2.0 s beat, unit stands up, `RARE HATCH!` |
| `v59_02_steal_chase_1080x1920.mp4` | 1080x1920 (9:16) | 12.500 s | 3,475,717 B (3.48 MB) | -3.5 dBFS sample / -3.4 dBFS true peak | (2) Steal and chase: hold PULL, grab the pack, guardian alarm, run home |
| `v59_03_summon_1080x1920.mp4` | 1080x1920 (9:16) | 12.500 s | 3,678,623 B (3.68 MB) | -3.1 dBFS sample / -3.1 dBFS true peak | (3) Summon: GOSU pulls one guardian off the player for 20s |
| `v59_04_trails_treadmill_1080x1920.mp4` | 1080x1920 (9:16) | 15.000 s | 4,808,134 B (4.81 MB) | -3.3 dBFS sample / -3.2 dBFS true peak | (4) Trails and treadmill: Solar Streak between both Speed gates, lit Speed ring with units walking behind |
| `v59_05_hatch_1080x1080.mp4` | 1080x1080 (1:1) | 12.500 s | 2,568,247 B (2.57 MB) | -3.3 dBFS sample / -3.3 dBFS true peak | Square: hatch |
| `v59_06_chase_1080x1080.mp4` | 1080x1080 (1:1) | 12.500 s | 2,339,669 B (2.34 MB) | -3.4 dBFS sample / -3.4 dBFS true peak | Square: chase |

All six clips are under 12 MB. Every encoded audio peak is at or below -3.1 dBFS (sample and true peak), under the -2.0 dBFS limit. `ffprobe` reports 360, 375, 375, 450, 375 and 375 frames at 30 fps, matching the durations in the table, with video encoded at CRF 20.

## Shot timing inside each clip

Cuts inside each clip land on the 120 BPM 0.5 s beat grid. The end card starts on the last 3.0 s (clips 1 and 4) or 3.5 s (clips 2, 3, 5, 6), so the game name, full link and `FREE` stay on screen for 3.0-3.5 s.

| Clip | Picture segments (all real-time trailer source) | End card |
| --- | --- | --- |
| `v59_01_hook_hatch_1080x1920` | 0.0-4.0 source 0.0-4.0 (`HATCH A HERO`) -> 4.0-7.0 source 1.0-4.0 (`RARE HATCH!`) -> 7.0-9.0 source 2.0-4.0 (`30s HATCH`) | 9.0-12.0 |
| `v59_02_steal_chase_1080x1920` | 0.0-3.0 source 4.0-7.0 (`STEAL A PACK`) -> 3.0-6.0 source 7.0-10.0 (`GUARDIAN SPOTTED`) -> 6.0-9.0 source 7.0-10.0 (`GUARDIAN ALARM`) | 9.0-12.5 |
| `v59_03_summon_1080x1920` | 0.0-3.0 source 10.0-13.0 (`GOSU`) -> 3.0-6.0 source 10.0-13.0 (`EPIC SUMMON`) -> 6.0-9.0 source 10.0-13.0 (`SUMMON CALL`) | 9.0-12.5 |
| `v59_04_trails_treadmill_1080x1920` | 0.0-3.0 source 13.0-16.0 (`SOLAR STREAK`) -> 3.0-6.0 source 16.0-19.0 (`SPEED RING`) -> 6.0-9.0 source 13.0-16.0 (`SPEED GATES`) -> 9.0-12.0 source 16.0-19.0 (`TREADMILL SPEED`) | 12.0-15.0 |
| `v59_05_hatch_1080x1080` | 0.0-4.0 source 0.0-4.0 (`HATCHED!`) -> 4.0-7.0 source 1.0-4.0 (`RARE HATCH!`) -> 7.0-9.0 source 2.0-4.0 (`YOUR FIRST UNIT`) | 9.0-12.5 |
| `v59_06_chase_1080x1080` | 0.0-3.0 source 7.0-10.0 (`GUARDIAN SPOTTED`) -> 3.0-6.0 source 7.0-10.0 (`GUARDIAN ALARM`) -> 6.0-9.0 source 7.0-10.0 (`RUN HOME`) | 9.0-12.5 |

## Reframing, safe area and look

- The 16:9 source is the clean, text-free 1920x1080 plate set rendered from the same scene functions as `promo/trailer/make_trailer_058.py` (real renders, real HUD copy, 0.55.0 build). No image is stretched or squashed:
  - Vertical: exact `607.5x1080` crop from the plate, resized with Pillow `LANCZOS` box to `1080x1920`, with a smooth eased pan that follows each shot's focal point (for trails the pan goes from the full `SPEED 100` gate to the full `SPEED 200` gate).
  - Square: exact `1080x1080` crop at 1:1, with a slow focal-point pan.
- Safe area: caption text stays clear of the top 12% and bottom 20% of every frame. That is y < 230 px and y > 1536 px on vertical clips, and y < 130 px and y > 864 px on square clips.
  - Vertical captions: headline top at y = 266, sub top at y = 378, inside the navy top band (`0-444` solid, fades out by `582`). End-card text runs y = 604-1432; nothing below y = 1432.
  - Square captions: headline top at y = 150, sub top at y = 228, inside the navy top band (`0-274` solid, fades out by `382`). End-card text runs y = 396-830; nothing above a safe margin or below the 864 px line.
  - The bottom 20% of each vertical frame and the bottom 20% of each square frame carry only the background gradient, never caption text, so short-video app buttons and captions do not cover words.
- Palette matches the game (navy glass `#051428-#0a1932`, cyan `#00d4ff`, tier accents) and fonts are Michroma + Rajdhani from `promo/trailer/fonts/`. Captions use only real game terms and numbers: 30s hatch, 2.5 s PULL, guardian alarm and 12s overdrive, GOSU 20s, Speed gates 100/200, ring `$170` for `+31 Speed`, `FREE TO PLAY · NO ROBUX ITEMS`.
- Locked rules kept: real manhwa titles plain text only, no cover art or likeness, free packs only, no PvP, no paid items, no new asset uploads, experience stays not public.

## Audio

Audio is spliced from `promo/trailer/music/trailer_bed_v3_058.wav` (the 0.58.0 trailer's original 120 BPM bed plus real game cues: hatch rip/burst/appear, PULL ticks, pack land, guardian alarm and growl, summon-call `ui_toggle`, gate open, treadmill loop, coins, rebirth). Each clip uses the bed slice that matches its picture segments plus the 3.0/3.5 s end-card slice from 25.0 s, spliced on the 0.5 s beat grid with 5 ms edge fades and a 0.65 s tail fade. Each WAV master is normalized to -2.8 dBFS sample peak; the decoded AAC peaks are -3.1 to -3.5 dBFS sample and -3.1 to -3.4 dBFS true peak (integrated loudness -21.2 to -22.0 LUFS), at or below the -2.0 dBFS limit. Caption bands are dark navy with white/cyan text, so captions stay readable over the mix.

## Post captions (one per clip, 2 lines each, plain text)

**1. Hook and hatch (vertical)**
```
Tap your plot. Wait 30s. Meet your new unit.
Steal a Manhwa Pack is free on Roblox: https://www.roblox.com/games/135232626548054
```

**2. Steal and chase (vertical)**
```
Hold PULL for 2.5s, grab the pack, then run. The guardian alarm means it saw you.
Play free: https://www.roblox.com/games/135232626548054
```

**3. Summon (vertical)**
```
GOSU pulls one guardian off you for 20s. Use that window to slip home with the card.
Free on Roblox: https://www.roblox.com/games/135232626548054
```

**4. Trails and treadmill (vertical)**
```
Solar Streak between the Speed gates. Step into the lit Speed ring at your plot.
Free to play: https://www.roblox.com/games/135232626548054
```

**5. Hatch (square)**
```
The card rips open, bursts, and a unit stands up. 30s hatch on your own plot.
Steal a Manhwa Pack, free on Roblox: https://www.roblox.com/games/135232626548054
```

**6. Chase (square)**
```
Guardian spotted. Overdrive after 12s. Keep the card and run home.
Free on Roblox: https://www.roblox.com/games/135232626548054
```

## Launch post (3 lines, for the store owner to copy)

```
Steal a Manhwa Pack is live and free on Roblox. Steal a buried pack, hatch a unit, and grow your plot while guardians try to stop you.
GOSU can pull a guardian off your back, Solar Streak and the Speed ring speed up your run, and daily goals keep the coins coming.
Play free: https://www.roblox.com/games/135232626548054
```

## Export commands

Needs Pillow, numpy and `ffmpeg` in `PATH`. Run from the repo root. `make_music_058.py` rebuilds the trailer bed WAV (build artifact, not committed).

```sh
# 1. Trailer bed WAV (0.58.0 script; also renders the real game SFX into music/pack58/)
python3 promo/trailer/make_music_058.py

# 2. Clean 16:9 plates for source frames 0-569 (trailer time 0.0-18.9667 s)
for r in "0 150" "150 300" "300 450" "450 570"; do set -- $r; python3 promo/clips_v59/make_clips_v59.py --plates-start $1 --plates-end $2 & done; wait

# 3. Render, mix and encode all six clips (each command renders its own frames, cuts audio, runs ffmpeg)
for cid in v59_01_hook_hatch_1080x1920 v59_02_steal_chase_1080x1920 v59_03_summon_1080x1920 v59_04_trails_treadmill_1080x1920 v59_05_hatch_1080x1080 v59_06_chase_1080x1080; do
  python3 promo/clips_v59/make_clips_v59.py --clip "$cid" &
done
wait
```

Per-clip encode command used inside the script (CRF 20, H.264 High 4.2, AAC 160k):

```sh
ffmpeg -y -framerate 30 -start_number 0 -i promo/clips_v59/_frames/<clip>/f%04d.png -i promo/clips_v59/_audio/<clip>.wav \
  -c:v libx264 -preset slow -crf 20 -pix_fmt yuv420p -profile:v high -level 4.2 -r 30 -g 60 \
  -c:a aac -b:a 160k -ar 48000 -ac 2 -t <duration> -movflags +faststart promo/clips_v59/out/<clip>.mp4
```

Quick preview of one frame without encoding:

```sh
python3 promo/clips_v59/make_clips_v59.py --preview "v59_01_hook_hatch_1080x1920:2.3,8.2,10.8"
```

Probe every clip and audio peak:

```sh
for f in promo/clips_v59/out/v59_*.mp4; do
  echo "== $f"
  ffprobe -v error -show_entries format=duration,size:stream=codec_name,profile,width,height,r_frame_rate,nb_frames,sample_rate,channels -of default=nw=1 "$f"
  ffmpeg -hide_banner -i "$f" -af volumedetect -f null - 2>&1 | grep -E "mean_volume|max_volume"
done
```

Check frames (3 per clip, saved to a temporary folder and not synced):

```sh
mkdir -p promo/clips_v59/_check
for t in 2.3 8.2 10.8; do ffmpeg -y -hide_banner -loglevel error -ss $t -i promo/clips_v59/out/v59_01_hook_hatch_1080x1920.mp4 -frames:v 1 "promo/clips_v59/_check/v59_01_t${t}.png"; done
```

`_plates/`, `_frames/`, `_audio/`, `_preview/` and `_check/` are temporary build and check folders. They are not part of the release.
