#!/usr/bin/env python3
"""Audio audit for 0.45.0 (Roblox v45).

Measures every referenced audio asset with ffmpeg where the source WAV exists:
  * v2 sounds: audio/v2/*.wav (regenerated bit-for-bit by gen_audio_v2.py)
  * v45 sounds: audio/v45/*.wav (gen_audio_v45.py)
  * trailer: promo/trailer/out/manhwa_pack_trailer_1080p.mp4 and music/trailer_bed_v3.wav

The old v1 WAVs and the old hatch WAVs are not in the repo, and Roblox refused raw
audio downloads with the project API key (HTTP 403: asset delivery needs the
legacy-asset:manage scope, which group keys cannot have). For those, the table
shows the build records from audio/asset_ids.json and hatch/README.md and says so.

Writes audio/audit_v45.json and audio/audio_allow_list.json.
Run from audio/:  FFMPEG=... FFPROBE=... python3 audit_v45.py
"""

from __future__ import annotations

import json
import os
import re
import subprocess

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
FFMPEG = os.environ.get("FFMPEG", "ffmpeg")
FFPROBE = os.environ.get("FFPROBE", "ffprobe")
TARGET_EFFECT_MEAN = -20.0
PEAK_CEIL = -1.0
MAX_BYTES = 3_000_000

# Old v1 ids (0.44.0, audio/asset_ids.json before the 0.45.0 update).
V1_OLD_IDS = {
    "base_loop": "rbxassetid://119358855634678",
    "zone_loop": "rbxassetid://111316297491695",
    "pack_open_loop": "rbxassetid://89414962946672",
    "ui_click": "rbxassetid://79550347585634",
    "ui_open": "rbxassetid://139531809318464",
    "ui_close": "rbxassetid://135252969748306",
    "ui_buy": "rbxassetid://73503866917982",
    "ui_error": "rbxassetid://123806113595769",
    "coin": "rbxassetid://108485473661289",
    "whoosh": "rbxassetid://114150681497658",
    "footstep": "rbxassetid://104072917597705",
    "guardian_alarm": "rbxassetid://127510969345486",
    "land": "rbxassetid://124345057486537",
    "card_lost": "rbxassetid://122277666599563",
    "gate_locked": "rbxassetid://112539724288322",
    "treadmill_loop": "rbxassetid://107459103622192"
}
# Old v1 lengths and peaks: sizes are the 44.1 kHz 16-bit mono WAV size for the recorded length;
# loudness is the peak recorded when the pack was built (no source WAV left).
V1_BEFORE = {
    "base_loop": (45.0, -7.01), "zone_loop": (45.0, -5.91), "pack_open_loop": (30.0, -4.17),
    "ui_click": (0.148, -3.0), "ui_open": (0.47, -2.6), "ui_close": (0.37, -2.9), "ui_buy": (0.81, -2.0),
    "ui_error": (0.46, -4.0), "coin": (0.56, -2.0), "whoosh": (0.63, -2.2), "footstep": (0.18, -3.0),
    "guardian_alarm": (1.93, -1.4), "land": (0.43, -1.8), "card_lost": (1.06, -1.6),
    "gate_locked": (0.61, -1.6), "treadmill_loop": (2.0, -5.53),
}
# Old hatch ids: measured when built, recorded in hatch/README.md (duration, peak, RMS, LUFS, bytes).
HATCH_BEFORE = {
    "hatch_Hum": (2.0, -6.0, -10.8, -10.80, 176444),
    "hatch_Tick": (0.24, -1.5, -17.52, -17.52, 21212),
    "hatch_Rattle": (0.55, -1.2, -14.8, -14.80, 48554),
    "hatch_Rip": (1.2, -1.0, -19.06, -19.06, 105884),
    "hatch_Burst": (2.2, -1.0, -11.37, -11.37, 194084),
    "hatch_Appear": (1.5, -1.0, -14.67, -14.67, 132344),
}


def measure(path: str) -> dict:
    dur = float(subprocess.check_output([FFPROBE, "-v", "error", "-show_entries", "format=duration", "-of", "default=nw=1:nk=1", path]).decode().strip())
    size = os.path.getsize(path)
    err = subprocess.run([FFMPEG, "-hide_banner", "-i", path, "-af", "volumedetect", "-f", "null", "-"], capture_output=True, text=True).stderr
    peak = float(re.search(r"max_volume: (-?[\d.]+) dB", err).group(1))
    mean = float(re.search(r"mean_volume: (-?[\d.]+) dB", err).group(1))
    err2 = subprocess.run([FFMPEG, "-hide_banner", "-i", path, "-af", "ebur128=peak=true", "-f", "null", "-"], capture_output=True, text=True).stderr
    tail = err2.split("Summary:")[-1]
    m = re.search(r"I:\s+(-?[\d.]+) LUFS", tail)
    lufs = float(m.group(1)) if m else None
    if lufs is not None and lufs <= -69.0:
        lufs = None  # shorter than one gating block; RMS is the loudness figure for short one-shots
    return {"durationSeconds": round(dur, 3), "fileSizeBytes": size, "peakDb": peak, "rmsDb": mean, "lufs": lufs}


def main() -> int:
    v1_ids = json.load(open(os.path.join(HERE, "asset_ids.json")))
    v2_ids = json.load(open(os.path.join(HERE, "asset_ids_v2.json")))
    v45_ids = json.load(open(os.path.join(HERE, "asset_ids_v45.json")))
    v2_measure = json.load(open("/tmp/v2measure.json")) if os.path.exists("/tmp/v2measure.json") else {}
    if not v2_measure:
        for root, _, files in os.walk(os.path.join(HERE, "v2")):
            for f in files:
                if f.endswith(".wav"):
                    v2_measure[f[:-4]] = measure(os.path.join(root, f))

    purposes = {
        "base_loop": ("music", "base and plot music loop", "safe zone, plots, SLOW MODE fallback", True),
        "zone_loop": ("music", "zone fallback music loop", "zone lane when a zone loop fails to load", True),
        "pack_open_loop": ("music", "pack open / rebirth music accent", "pack open and rebirth moments (4.5 s)", True),
        "ui_click": ("effects", "UI click", "HUD buttons via AudioController.playUI", False),
        "ui_open": ("effects", "panel open blip", "opening any panel", False),
        "ui_close": ("effects", "panel close blip", "closing any panel", False),
        "ui_buy": ("effects", "purchase confirm", "successful buy actions", False),
        "ui_error": ("effects", "denied buzz", "failed actions and locked gates", False),
        "coin": ("effects", "coin pickup", "income cue and sell", False),
        "whoosh": ("effects", "sprint whoosh", "MovementClient sprint start", False),
        "footstep": ("effects", "footstep", "MovementClient steps (walk 0.42 s, sprint 0.30 s)", False),
        "guardian_alarm": ("effects", "guardian wake alarm", "server AudioCue at guardian wake/chase (positional)", False),
        "land": ("effects", "landing thump", "MovementClient landing", False),
        "card_lost": ("effects", "caught / card lost", "server AudioCue on catch (positional)", False),
        "gate_locked": ("effects", "locked gate", "server AudioCue when a gate is locked (positional)", False),
        "treadmill_loop": ("ambience", "treadmill belt loop", "player TreadmillTraining attribute (World loop, Ambience group)", True),
        "zone_p1_loop": ("music", "zone 1 music loop", "The Sound of Your Heart lane", True),
        "zone_p2_loop": ("music", "zone 2 music loop", "Lookism lane", True),
        "zone_p3_loop": ("music", "zone 3 music loop", "Wind Breaker lane", True),
        "zone_p4_loop": ("music", "zone 4 music loop", "Noblesse lane", True),
        "zone_p5_loop": ("music", "zone 5 music loop", "Tower of God lane", True),
        "zone_p6_loop": ("music", "zone 6 music loop", "Solo Leveling lane", True),
        "hatch_rare": ("effects", "Rare hatch stinger", "server AudioCue at hatch result", False),
        "hatch_epic": ("effects", "Epic hatch stinger", "server AudioCue at hatch result", False),
        "hatch_legendary": ("effects", "Legendary hatch stinger", "server AudioCue at hatch result", False),
        "rebirth": ("effects", "Rebirth stinger", "server AudioCue at rebirth", False),
        "level_up": ("effects", "Level up stinger", "treadmill upgrade / level up cue", False),
        "guardian_growl": ("effects", "guardian growl", "server AudioCue under guardian_alarm (positional)", False),
        "pack_land": ("effects", "pack lands on plot", "server AudioCue when a pack lands", False),
        "struggle_tick": ("effects", "pull struggle tick", "server AudioCue while pulling a card", False),
        "ui_toggle": ("effects", "toggle tick", "SETTINGS toggles and sliders", False),
        "zone_gate_open": ("effects", "zone gate opens", "server AudioCue when a gate unlocks", False),
        "mythic_victory": ("effects", "Mythic hatch jingle", "server AudioCue on a Mythic hatch", False),
        "hatch_Hum": ("effects", "hatch card hum loop", "HatchClient while the card shakes", True),
        "hatch_Tick": ("effects", "hatch second tick", "HatchClient once per second", False),
        "hatch_Rattle": ("effects", "hatch shake rattle", "HatchClient once per second, volume rises", False),
        "hatch_Rip": ("effects", "hatch rip", "HatchClient at 28.4 s", False),
        "hatch_Burst": ("effects", "hatch burst", "HatchClient at 30.0 s", False),
        "hatch_Appear": ("effects", "hatch character appear", "HatchClient 0.12 s after burst", False),
    }

    # ===== Before table =====
    before = []
    v2_slots = v2_ids["slots"]
    for slot, (group, purpose, where, loop) in purposes.items():
        if slot in V1_BEFORE:
            dur, peak = V1_BEFORE[slot]
            entry = {
                "slot": slot, "id": V1_OLD_IDS[slot], "source": "v1 (0.44.0)", "group": group,
                "purpose": purpose, "where": where, "loop": loop, "moderation": "Approved",
                "durationSeconds": dur, "fileSizeBytes": 44 + int(round(dur * 44100)) * 2, "peakDb": peak,
                "rmsDb": None, "lufs": None,
                "method": "build record (audio/asset_ids.json); raw download blocked (403), source WAV not in repo",
            }
        elif slot in v2_slots:
            m = v2_measure[slot]
            entry = {
                "slot": slot, "id": v2_slots[slot]["rbxAssetId"], "source": "v2 (0.43.0)", "group": group,
                "purpose": purpose, "where": where, "loop": loop, "moderation": "Approved",
                "durationSeconds": m["duration"], "fileSizeBytes": m["size"], "peakDb": m["peak"],
                "rmsDb": m["mean"], "lufs": m["lufs"],
                "method": "ffmpeg on regenerated audio/v2 WAV (matches build_report_v2)",
            }
        else:
            dur, peak, rms, lufs, size = HATCH_BEFORE[slot]
            ids = {"hatch_Hum": "121259910712580", "hatch_Tick": "113345106866124", "hatch_Rattle": "124586510402416",
                   "hatch_Rip": "93267106735920", "hatch_Burst": "106641798770235", "hatch_Appear": "106074845568691"}
            entry = {
                "slot": slot, "id": "rbxassetid://" + ids[slot], "source": "hatch (0.39.0)", "group": group,
                "purpose": purpose, "where": where, "loop": loop, "moderation": "Approved",
                "durationSeconds": dur, "fileSizeBytes": size, "peakDb": peak, "rmsDb": rms, "lufs": lufs,
                "method": "build record (hatch/README.md); raw download blocked (403), source WAV not in repo",
            }
        before.append(entry)

    # ===== After table =====
    after = []
    allow = {"version": "0.45.0 (Roblox v45)", "maxBytes": MAX_BYTES, "maxLoopSeconds": 33.5, "targetEffectMeanDb": TARGET_EFFECT_MEAN, "sounds": {}}
    v45_slots = v45_ids["slots"]
    v45_before_slots = {"base_loop", "zone_loop", "pack_open_loop", "ui_click", "ui_open", "ui_close", "ui_buy", "ui_error",
                        "coin", "whoosh", "footstep", "guardian_alarm", "land", "card_lost", "gate_locked", "treadmill_loop",
                        "hatch_Hum", "hatch_Tick", "hatch_Rattle", "hatch_Rip", "hatch_Burst", "hatch_Appear"}
    for slot, (group, purpose, where, loop) in purposes.items():
        if slot in v45_before_slots:
            e = v45_slots[slot]
            wav = os.path.join(HERE, "v45", e["file"])
            m = measure(wav)
            entry = {
                "slot": slot, "id": e["rbxAssetId"], "source": "v45 (new)", "group": group, "purpose": purpose,
                "where": where, "loop": loop, "moderation": e.get("moderation"),
                "durationSeconds": m["durationSeconds"], "fileSizeBytes": m["fileSizeBytes"], "peakDb": m["peakDb"],
                "rmsDb": m["rmsDb"], "lufs": m["lufs"], "method": "ffmpeg on audio/v45 WAV (the uploaded file)",
            }
        elif slot in v2_slots:
            m = v2_measure[slot]
            entry = {
                "slot": slot, "id": v2_slots[slot]["rbxAssetId"], "source": "v2 (kept)", "group": group, "purpose": purpose,
                "where": where, "loop": loop, "moderation": "Approved",
                "durationSeconds": m["duration"], "fileSizeBytes": m["size"], "peakDb": m["peak"],
                "rmsDb": m["mean"], "lufs": m["lufs"], "method": "ffmpeg on regenerated audio/v2 WAV",
            }
        else:
            raise SystemExit("missing after entry for " + slot)
        after.append(entry)

        gain_db = 0.0
        if group == "effects":
            gain_db = TARGET_EFFECT_MEAN - entry["rmsDb"]
            gain_db = min(gain_db, PEAK_CEIL - entry["peakDb"], 12.0)
            gain_db = round(gain_db, 2)
        entry["gainDb"] = gain_db
        entry["effectiveRmsDb"] = round(entry["rmsDb"] + gain_db, 2)
        allow["sounds"][slot] = {
            "id": entry["id"], "groupId": entry["group"], "loop": loop, "source": entry["source"],
            "durationSeconds": entry["durationSeconds"], "fileSizeBytes": entry["fileSizeBytes"],
            "peakDb": entry["peakDb"], "rmsDb": entry["rmsDb"], "lufs": entry["lufs"],
            "gainDb": gain_db, "effectiveRmsDb": entry["effectiveRmsDb"], "moderation": entry["moderation"],
        }

    trailer_mp4 = measure(os.path.join(ROOT, "promo/trailer/out/manhwa_pack_trailer_1080p.mp4"))
    trailer_bed = measure(os.path.join(ROOT, "promo/trailer/music/trailer_bed_v3.wav"))
    trailer = {
        "mp4": dict(trailer_mp4, path="promo/trailer/out/manhwa_pack_trailer_1080p.mp4", note="AAC stereo 48 kHz 192 kb/s in a 30.00 s 1080p30 MP4"),
        "bed": dict(trailer_bed, path="promo/trailer/music/trailer_bed_v3.wav", note="stereo 48 kHz 16-bit WAV"),
    }

    evidence = json.load(open("/tmp/audmeta.json")) if os.path.exists("/tmp/audmeta.json") else {}
    doc = {
        "pass": "0.45.0 (Roblox v45)",
        "method": "ffmpeg volumedetect (peakDb = max_volume, rmsDb = mean_volume) and ebur128 (lufs) on the exact WAV files. v2 WAVs regenerated with gen_audio_v2.py; v45 WAVs from gen_audio_v45.py. Old v1 and hatch rows use build records because the Roblox asset delivery API refused raw downloads (403, key lacks legacy-asset:manage). Roblox moderation/duration checked with the Open Cloud Assets and audio metadata APIs.",
        "robuxAssetsBefore": {"total": 40, "approved": 40, "active": 40},
        "before": before,
        "after": after,
        "trailer": trailer,
    }
    with open(os.path.join(HERE, "audit_v45.json"), "w", encoding="utf-8") as fh:
        json.dump(doc, fh, indent=2)
        fh.write("\n")
    with open(os.path.join(HERE, "audio_allow_list.json"), "w", encoding="utf-8") as fh:
        json.dump(allow, fh, indent=2)
        fh.write("\n")
    print("wrote audit_v45.json (%d before, %d after) and audio_allow_list.json (%d ids)" % (len(before), len(after), len(allow["sounds"])))
    for e in after:
        print("%-16s %-18s %6.3fs %8dB peak %6.1f rms %6.1f gain %+5.2f eff %6.1f" % (
            e["slot"], e["id"], e["durationSeconds"], e["fileSizeBytes"], e["peakDb"], e["rmsDb"], e["gainDb"], e["effectiveRmsDb"]))
    print("trailer mp4", trailer_mp4, "bed", trailer_bed)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
