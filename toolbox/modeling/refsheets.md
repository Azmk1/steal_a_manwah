# Reference sheet generator (own repo refsheets/)

- URL: https://github.com/Azmk1/steal_a_manwah/tree/main/refsheets
- Licence: Own repo (internal; no public licence file). Poppins fonts are OFL.
- What it does: Renders front, 3/4, side and back views of a built model and lays out the seven-block house-style sheet (silhouette test, palette hex codes, sizes in studs, do/don't, checklist).
- Verdict: keep
- Tested: 2026-12-23 - `PYTHONPATH` with Pillow 13.0.0: `python3 refsheets/make_refsheet.py --help` printed usage; Python files compile. Full sheet render not run (needs Blender 4.5.18 + Pillow).
- Use: `python3 refsheets/make_refsheet.py p1-01` or `python3 refsheets/make_refsheet.py --all --jobs 3`
- Reach for it when: A new model, prop, animation or screen needs its reference sheet before any build work starts.
