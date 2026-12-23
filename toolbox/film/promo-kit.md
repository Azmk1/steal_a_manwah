# Promo trailer + vertical shorts kit (own repo promo/)

- URL: https://github.com/Azmk1/steal_a_manwah/tree/main/promo
- Licence: Own repo (internal; no public licence file). Michroma and Rajdhani fonts are OFL.
- What it does: Composes the 30 s 1080p trailer and three 1080x1920 shorts from Blender stills of real models: Pillow draws every frame, numpy synthesizes the music bed, ffmpeg encodes H.264/AAC with burned captions and safe-margin guards.
- Verdict: keep
- Tested: 2026-12-23 - Python files compile; `python3 promo/trailer/make_music.py /tmp/trailer_bed.wav` printed `peak -4.0 dBFS, rms -19.3 dBFS` (5.76 MB WAV); `python3 promo/trailer/make_trailer.py --frames 66` printed `frame 66 in 0.73s` and wrote the PNG (preview folder removed after). Full video encode not run.
- Use: `python3 promo/trailer/make_trailer.py --frames 66,222,420` for cheap stills, then `python3 promo/trailer/make_trailer.py` for the full MP4.
- Reach for it when: You need a trailer, short or poster built from real model stills with no gameplay footage.
