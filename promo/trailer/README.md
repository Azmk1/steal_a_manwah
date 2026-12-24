# Trailer v2 - Steal a Manhwa Pack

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

## Trailer v3 (current)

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
