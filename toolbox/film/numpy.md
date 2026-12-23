# NumPy

- URL: https://github.com/numpy/numpy
- Licence: BSD-3-Clause
- What it does: Python array library used by the repo for VFX alpha/texture math, audio synthesis (`audio/gen_*`, `promo/trailer/make_music.py`) and the economy model.
- Verdict: keep
- Tested: 2026-12-23 - installed numpy 2.5.5 from PyPI; `python3 promo/trailer/make_music.py /tmp/trailer_bed.wav` wrote a 5.76 MB WAV with peak -4.0 dBFS; `vfxkit/build_vfx2.py --only verify` passed with it.
- Use: `pip install numpy` then run `promo/trailer/make_music.py <out.wav>` or `vfxkit/build_vfx2.py`.
- Reach for it when: You generate textures, synthesized audio or numeric sheets in Python without samples.
