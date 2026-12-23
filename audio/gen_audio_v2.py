#!/usr/bin/env python3
"""Steal a Manhwa Pack audio pack v2 generator.

Makes 17 new sounds as 44.1 kHz, 16-bit PCM, mono WAV files:
  - 6 zone music loops (seamless, one per pack zone p1..p6)
  - 5 stingers (hatch_rare, hatch_epic, hatch_legendary, rebirth, level_up)
  - 5 gameplay sounds (zone_gate_open, pack_land, struggle_tick, guardian_growl, ui_toggle)
  - 1 soft Mythic hatch victory jingle (mythic_victory)

Every file stays under the upload caps: under 30 s and under 3 MB.

Usage (from the audio/ folder):
  python gen_audio_v2.py                 # build all 17 into audio/v2/
  python gen_audio_v2.py --only hatch_rare zone_p1_loop
  python gen_audio_v2.py --out some_dir
  python gen_audio_v2.py --report        # only print metrics of existing WAVs

The six zone loops are mastered to the same peak as the existing zone loop
(-5.91 dBFS, from audio/asset_ids.json) and to the same integrated loudness
(-16.0 LUFS) so they match each other and the v1 zone loop.
"""

from __future__ import annotations

import argparse
import json
import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)

import synth_v2 as sy  # noqa: E402
from gen_v2_common import MASTER_LUFS, MASTER_PEAK_DB, MAX_BYTES, MAX_SECONDS, band_profile  # noqa: E402
from gen_v2_gameplay import (  # noqa: E402
    build_guardian_growl,
    build_mythic_victory,
    build_pack_land,
    build_struggle_tick,
    build_ui_toggle,
    build_zone_gate_open,
)
from gen_v2_music_a import build_zone_p1, build_zone_p2  # noqa: E402
from gen_v2_music_b import build_zone_p3, build_zone_p4  # noqa: E402
from gen_v2_music_c import build_zone_p5, build_zone_p6  # noqa: E402
from gen_v2_stingers import build_hatch_epic, build_hatch_legendary, build_hatch_rare, build_level_up, build_rebirth  # noqa: E402

PREFIX = "Steal a Manhwa Pack"

SOUNDS = [
    # ---------------- zone music loops ----------------
    {
        "slot": "zone_p1_loop", "group": "musicLoops", "file": "music/zone_p1_loop.wav", "loop": True, "builder": build_zone_p1,
        "displayName": "SAM Zone P1 Loop - Sound of Your Heart",
        "description": PREFIX + " music v2: zone p1 (The Sound of Your Heart) bright playful pop loop in D major, 132 BPM, 16 bars, seamless 29.1 s loop.",
        "zone": "p1", "zoneTitle": "The Sound of Your Heart", "mood": "Bright, playful pop", "bpm": 132, "bars": 16, "key": "D major",
    },
    {
        "slot": "zone_p2_loop", "group": "musicLoops", "file": "music/zone_p2_loop.wav", "loop": True, "builder": build_zone_p2,
        "displayName": "SAM Zone P2 Loop - Lookism",
        "description": PREFIX + " music v2: zone p2 (Lookism) street cool beat in E minor, 98 BPM swung boom-bap with electric piano and flute hook, seamless 29.4 s loop.",
        "zone": "p2", "zoneTitle": "Lookism", "mood": "Street, cool beat", "bpm": 98, "bars": 12, "key": "E minor",
    },
    {
        "slot": "zone_p3_loop", "group": "musicLoops", "file": "music/zone_p3_loop.wav", "loop": True, "builder": build_zone_p3,
        "displayName": "SAM Zone P3 Loop - Wind Breaker",
        "description": PREFIX + " music v2: zone p3 (Wind Breaker) fast bike courier drum and bass in G minor, 174 BPM, breakbeat, reese bass and arps, seamless 29.0 s loop.",
        "zone": "p3", "zoneTitle": "Wind Breaker", "mood": "Fast bike courier city energy", "bpm": 174, "bars": 21, "key": "G minor",
    },
    {
        "slot": "zone_p4_loop", "group": "musicLoops", "file": "music/zone_p4_loop.wav", "loop": True, "builder": build_zone_p4,
        "displayName": "SAM Zone P4 Loop - Noblesse",
        "description": PREFIX + " music v2: zone p4 (Noblesse) dark noble strings and choir in D minor, 68 BPM slow, timpani, drone and harp, seamless 28.2 s loop.",
        "zone": "p4", "zoneTitle": "Noblesse", "mood": "Dark noble, strings, slow", "bpm": 68, "bars": 8, "key": "D minor",
    },
    {
        "slot": "zone_p5_loop", "group": "musicLoops", "file": "music/zone_p5_loop.wav", "loop": True, "builder": build_zone_p5,
        "displayName": "SAM Zone P5 Loop - Tower of God",
        "description": PREFIX + " music v2: zone p5 (Tower of God) mystic climbing tension in E minor, 100 BPM, glass music-box ostinato, rising pads, bells, seamless 28.8 s loop.",
        "zone": "p5", "zoneTitle": "Tower of God", "mood": "Mystic, climbing tension", "bpm": 100, "bars": 12, "key": "E minor",
    },
    {
        "slot": "zone_p6_loop", "group": "musicLoops", "file": "music/zone_p6_loop.wav", "loop": True, "builder": build_zone_p6,
        "displayName": "SAM Zone P6 Loop - Solo Leveling",
        "description": PREFIX + " music v2: zone p6 (Solo Leveling) heavy epic shadow gate in D minor, 140 BPM, distorted bass, brass, choir and impacts, seamless 27.4 s loop.",
        "zone": "p6", "zoneTitle": "Solo Leveling", "mood": "Shadow gate, heavy, epic", "bpm": 140, "bars": 16, "key": "D minor",
    },
    # ---------------- stingers (2-4 s) ----------------
    {
        "slot": "hatch_rare", "group": "stingers", "file": "stingers/hatch_rare.wav", "loop": False, "builder": build_hatch_rare,
        "displayName": "SAM Hatch Rare",
        "description": PREFIX + " v2 stinger: Rare hatch (blue). Clean crystalline three-note rise with a glassy chord bed and sparkle.",
        "rank": "Rare", "rankColour": "blue", "minSeconds": 2.0, "maxSeconds": 4.0,
    },
    {
        "slot": "hatch_epic", "group": "stingers", "file": "stingers/hatch_epic.wav", "loop": False, "builder": build_hatch_epic,
        "displayName": "SAM Hatch Epic",
        "description": PREFIX + " v2 stinger: Epic hatch (purple). Low boom, rising pluck arpeggio and a C minor to C major swell with glitter.",
        "rank": "Epic", "rankColour": "purple", "minSeconds": 2.0, "maxSeconds": 4.0,
    },
    {
        "slot": "hatch_legendary", "group": "stingers", "file": "stingers/hatch_legendary.wav", "loop": False, "builder": build_hatch_legendary,
        "displayName": "SAM Hatch Legendary",
        "description": PREFIX + " v2 stinger: Legendary hatch (gold). Impact, brass fanfare, wide D major chord and a gold bell cascade.",
        "rank": "Legendary", "rankColour": "gold", "minSeconds": 2.0, "maxSeconds": 4.0,
    },
    {
        "slot": "rebirth", "group": "stingers", "file": "stingers/rebirth.wav", "loop": False, "builder": build_rebirth,
        "displayName": "SAM Rebirth",
        "description": PREFIX + " v2 stinger: Rebirth. Big swelling suspended chord that rises with air and opens into a bright C major add9 chord.",
        "rank": "Rebirth", "rankColour": "white-gold", "minSeconds": 2.0, "maxSeconds": 4.0,
    },
    {
        "slot": "level_up", "group": "stingers", "file": "stingers/level_up.wav", "loop": False, "builder": build_level_up,
        "displayName": "SAM Level Up",
        "description": PREFIX + " v2 stinger: Level up. Quick bright C major arpeggio with pluck bells, warm pad and a soft sparkle tail.",
        "rank": "Level Up", "rankColour": "cyan", "minSeconds": 2.0, "maxSeconds": 4.0,
    },
    # ---------------- gameplay sounds ----------------
    {
        "slot": "zone_gate_open", "group": "gameplay", "file": "gameplay/zone_gate_open.wav", "loop": False, "builder": build_zone_gate_open,
        "displayName": "SAM Zone Gate Open",
        "description": PREFIX + " v2 SFX: a zone gate opens. Low rumble, metal clunk, grinding slide, rising air, chain rattle and an open chime.",
    },
    {
        "slot": "pack_land", "group": "gameplay", "file": "gameplay/pack_land.wav", "loop": False, "builder": build_pack_land,
        "displayName": "SAM Pack Land",
        "description": PREFIX + " v2 SFX: a card pack is tossed onto your plot ground. Short soft whoosh, paper slap and fluttering bounces.",
    },
    {
        "slot": "struggle_tick", "group": "gameplay", "file": "gameplay/struggle_tick.wav", "loop": False, "builder": build_struggle_tick,
        "displayName": "SAM Struggle Tick",
        "description": PREFIX + " v2 SFX: short creaky creak and paper tick played while pulling a card out of the ground.",
    },
    {
        "slot": "guardian_growl", "group": "gameplay", "file": "gameplay/guardian_growl.wav", "loop": False, "builder": build_guardian_growl,
        "displayName": "SAM Guardian Growl",
        "description": PREFIX + " v2 SFX: 3 s guardian growl for when a guardian wakes. Sub rumble, rough low saw, breath and a short snarl; layered under the guardian alarm.",
    },
    {
        "slot": "ui_toggle", "group": "gameplay", "file": "gameplay/ui_toggle.wav", "loop": False, "builder": build_ui_toggle,
        "displayName": "SAM UI Toggle",
        "description": PREFIX + " v2 SFX: soft two-tone UI toggle tick with a small click, for switches and toggles.",
    },
    # ---------------- Mythic victory jingle ----------------
    {
        "slot": "mythic_victory", "group": "jingles", "file": "jingles/mythic_victory.wav", "loop": False, "builder": build_mythic_victory,
        "displayName": "SAM Mythic Victory",
        "description": PREFIX + " v2 jingle: soft 6 s Mythic hatch victory in D major. Harp and bell melody with a warm pad and soft choir, no drums.",
        "rank": "Mythic", "rankColour": "red",
    },
]

GROUPS = ("musicLoops", "stingers", "gameplay", "jingles")


def build_one(spec: dict, out_dir: str) -> dict:
    t0 = time.time()
    samples, _ = spec["builder"]()
    rel = spec["file"]
    path = os.path.join(out_dir, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    sy.write_wav(path, samples)
    metrics = sy.wav_metrics(path)
    metrics["buildSeconds"] = round(time.time() - t0, 1)
    # hard caps
    problems = []
    if metrics["durationSeconds"] >= MAX_SECONDS:
        problems.append("duration %.3f s is not under 30 s" % metrics["durationSeconds"])
    if metrics["sizeBytes"] >= MAX_BYTES:
        problems.append("size %d bytes is not under 3 MB" % metrics["sizeBytes"])
    if metrics["sampleRate"] != 44100 or metrics["channels"] != 1:
        problems.append("format is not 44.1 kHz mono")
    if "minSeconds" in spec and not (spec["minSeconds"] <= metrics["durationSeconds"] <= spec["maxSeconds"]):
        problems.append("duration %.3f s outside %s-%s s" % (metrics["durationSeconds"], spec["minSeconds"], spec["maxSeconds"]))
    if spec["loop"] and abs(metrics["peakDbfs"] - MASTER_PEAK_DB) > 0.05:
        problems.append("loop peak %.2f dBFS is not on %.2f dBFS" % (metrics["peakDbfs"], MASTER_PEAK_DB))
    if spec["loop"] and abs(metrics["loudnessLufs"] - MASTER_LUFS) > 0.10:
        problems.append("loop loudness %.2f LUFS is not on %.2f LUFS" % (metrics["loudnessLufs"], MASTER_LUFS))
    if problems:
        raise SystemExit("CAP CHECK FAILED for %s: %s" % (spec["slot"], "; ".join(problems)))
    return metrics


def loop_seam_check(path: str) -> dict:
    """Seam test for a loop.

    hfSeam is the high-frequency energy (mean squared 2nd difference) in a 6 ms
    window centred on the wrap point. hfMax is the same measure at the busiest of
    500 evenly spaced windows inside the loop. A ratio near or below 1 means the
    wrap is no sharper than the loudest onsets inside the loop (for example a
    drum hit that lands on bar 1), so the loop has no click at the seam.
    """
    samples, _ = sy.read_wav(path)
    n = len(samples)
    w = int(0.006 * sy.SR)

    def hf(start: int) -> float:
        total = 0.0
        prev = samples[(start - 1) % n]
        cur = samples[start % n]
        for k in range(w):
            nxt = samples[(start + k + 1) % n]
            d = nxt - 2.0 * cur + prev
            total += d * d
            prev, cur = cur, nxt
        return total / w

    seam = hf(-w // 2)
    hf_max = 0.0
    for i in range(1, 501):
        v = hf((i * n) // 501)
        if v > hf_max:
            hf_max = v
    join = abs(samples[0] - samples[n - 1])
    return {
        "hfSeam": round(seam, 8),
        "hfMax": round(hf_max, 8),
        "hfRatio": round(seam / hf_max, 2) if hf_max > 0 else 0.0,
        "seamJump": round(join, 5),
    }


def main() -> int:
    ap = argparse.ArgumentParser(description="Generate the Steal a Manhwa Pack audio v2 WAV files.")
    ap.add_argument("--out", default=os.path.join(HERE, "v2"), help="output folder (default: audio/v2)")
    ap.add_argument("--only", nargs="*", default=None, help="only these slots")
    ap.add_argument("--report", action="store_true", help="print metrics of the existing WAVs, build nothing")
    ap.add_argument("--no-report-file", action="store_true", help="do not write build_report_v2.json")
    args = ap.parse_args()

    out_dir = os.path.abspath(args.out)
    slots = {s["slot"]: s for s in SOUNDS}
    specs = SOUNDS if not args.only else [slots[s] for s in args.only]
    report: dict = {}
    report_path = os.path.join(out_dir, "build_report_v2.json")
    if args.report and os.path.exists(report_path):
        report = json.load(open(report_path, "r", encoding="utf-8"))

    t_all = time.time()
    for spec in specs:
        path = os.path.join(out_dir, spec["file"])
        if args.report:
            if not os.path.exists(path):
                print("%-16s MISSING %s" % (spec["slot"], path))
                continue
            metrics = sy.wav_metrics(path)
        else:
            metrics = build_one(spec, out_dir)
        entry = {
            "slot": spec["slot"], "group": spec["group"], "file": spec["file"], "loop": spec["loop"],
            "displayName": spec["displayName"], "description": spec["description"],
            **metrics,
        }
        for key in ("zone", "zoneTitle", "mood", "bpm", "bars", "key", "rank", "rankColour"):
            if key in spec:
                entry[key] = spec[key]
        if spec["loop"]:
            entry["seam"] = loop_seam_check(path)
            entry["bandsDb"] = band_profile(sy.read_wav(path)[0])
        report[spec["slot"]] = entry
        print("%-16s %6.3fs %8d B  peak %6.2f dBFS  rms %6.2f  LUFS %6.2f%s" % (
            spec["slot"], metrics["durationSeconds"], metrics["sizeBytes"], metrics["peakDbfs"], metrics["rmsDbfs"], metrics["loudnessLufs"],
            ("  seam/maxHF %s" % entry["seam"]["hfRatio"]) if spec["loop"] else ""), flush=True)

    if not args.no_report_file:
        os.makedirs(out_dir, exist_ok=True)
        with open(report_path, "w", encoding="utf-8") as fh:
            json.dump(report, fh, indent=2)
            fh.write("\n")
    print("built %d sound(s) in %.1f s -> %s" % (len(specs), time.time() - t_all, out_dir))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
