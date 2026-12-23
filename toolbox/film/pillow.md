# Pillow (PIL)

- URL: https://github.com/python-pillow/Pillow
- Licence: HPND (MIT-like)
- What it does: Python image library used by this repo for reference sheets, contact sheets, VFX texture generation and every promo/shorts frame.
- Verdict: keep
- Tested: 2026-12-23 - installed Pillow 13.0.0 from PyPI; `python3 vfxkit/build_vfx2.py --only verify` passed using it; `refsheets/make_refsheet.py --help` ran.
- Use: `pip install pillow` then run the repo scripts (`vfxkit/build_vfx2.py`, `promo/...`, `refsheets/make_refsheet.py`).
- Reach for it when: You need to draw text, layout PNGs or tile contact sheets on a headless Linux box.
