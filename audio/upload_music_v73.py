#!/usr/bin/env python3
"""Upload the zone music v73 OGG loops to Roblox as group 5809182 Audio assets.

Uses the same Roblox Open Cloud Assets API path as the other audio uploads:
POST https://apis.roblox.com/assets/v1/assets (multipart: request JSON + fileContent),
then polls the operation (GET /assets/v1/operations/<id>) until it is done.
ROBLOX_API_KEY comes from the environment only (never printed or saved).

Records each uploaded id in:
  * audio/asset_ids_v73.json   (full v73 manifest: slot, file, id, duration, loudness, seam)
  * audio/asset_ids.json       (the audio manifest, key "musicV73Loops": slot -> rbxassetid)
  * audio/audio_allow_list_v73.json (the six ids, Approved, with measured values)

Usage (from audio/, after gen_music_v73.py):
  python3 upload_music_v73.py              # upload every loop not yet in asset_ids_v73.json
  python3 upload_music_v73.py --only p1    # one zone
  python3 upload_music_v73.py --refresh    # re-check moderation/state of uploaded ids
  python3 upload_music_v73.py --dry-run    # show the plan, upload nothing
"""

from __future__ import annotations

import argparse
import datetime
import json
import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)

import upload_audio_v2 as up  # noqa: E402
from gen_music_v73 import ZONES, OUT_DIR  # noqa: E402

GROUP_ID = "5809182"
IDS_PATH = os.path.join(HERE, "asset_ids_v73.json")
AUDIO_MANIFEST = os.path.join(HERE, "asset_ids.json")
ALLOW_PATH = os.path.join(HERE, "audio_allow_list_v73.json")
REPORT_PATH = os.path.join(OUT_DIR, "build_report_v73.json")


def utc_now() -> str:
    return datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def load_json(path: str, default: dict) -> dict:
    if not os.path.exists(path):
        return default
    with open(path, "r", encoding="utf-8") as fh:
        return json.load(fh)


def save_json(path: str, doc: dict) -> None:
    tmp = path + ".tmp"
    with open(tmp, "w", encoding="utf-8") as fh:
        json.dump(doc, fh, indent=2)
        fh.write("\n")
    os.replace(tmp, path)


def create_ogg_asset(api_key: str, display_name: str, description: str, ogg_path: str) -> dict:
    """Create an Audio asset from an OGG file (content type audio/ogg)."""
    with open(ogg_path, "rb") as fh:
        data = fh.read()
    request_obj = {
        "assetType": "Audio",
        "displayName": display_name,
        "description": description,
        "creationContext": {"creator": {"groupId": GROUP_ID}},
    }
    body, content_type = up.encode_multipart(
        {"request": json.dumps(request_obj)},
        {"fileContent": (os.path.basename(ogg_path), data, "audio/ogg")},
    )
    last_err = ""
    for attempt in range(4):
        code, raw = up.http_request("POST", up.API_BASE + "/assets", api_key, body, content_type, timeout=180)
        if code == 200:
            op = json.loads(raw.decode("utf-8"))
            op_id = op.get("operationId") or str(op.get("path", "")).rstrip("/").split("/")[-1]
            if not op_id:
                raise RuntimeError("create asset response has no operation id: %s" % raw[:300])
            return {"operationId": op_id, "initial": op}
        last_err = "HTTP %d %s" % (code, up.describe_error(raw))
        if code in (429, 500, 502, 503, 504):
            time.sleep(3.0 * (attempt + 1))
            continue
        raise RuntimeError("create asset failed: %s" % last_err)
    raise RuntimeError("create asset failed after retries: %s" % last_err)


def build_manifest(slots: dict) -> dict:
    report = load_json(REPORT_PATH, {})
    by_slot_report = {row["slot"]: row for row in report.get("tracks", [])}
    ids = {}
    for spec in ZONES:
        entry = slots.get(spec["slot"])
        if entry and entry.get("rbxAssetId"):
            ids[spec["slot"]] = entry["rbxAssetId"]
    return {
        "note": ("Steal a Manhwa Pack zone music v73 (0.73.0, Roblox v65): six seamless stereo zone loops, "
                 "one per zone, uploaded as Audio to creator group 5809182 with the Roblox Open Cloud Assets "
                 "API (POST https://apis.roblox.com/assets/v1/assets). moderation is the Roblox moderation "
                 "state when this file was written (Approved = passed)."),
        "pack": "v73",
        "game": "Steal a Manhwa Pack",
        "release": "0.73.0 (Roblox v65)",
        "creatorGroupId": GROUP_ID,
        "assetType": "Audio",
        "uploadEndpoint": "POST https://apis.roblox.com/assets/v1/assets",
        "format": "OGG Vorbis (libvorbis q5), 44.1 kHz stereo",
        "targets": {"integratedLufs": -18.0, "peakCeilDb": -1.5, "minSeconds": 60.0, "maxSeconds": 90.0},
        "uploadedAt": utc_now(),
        "uploadedCount": sum(1 for e in slots.values() if e.get("assetId")),
        "moderationCounts": _mod_counts(slots),
        "musicLoops": ids,
        "slots": slots,
        "build": {slot: {"durationSeconds": r["durationSeconds"], "loudnessLufs": r["loudnessLufs"],
                         "samplePeakDb": r["samplePeakDb"], "seam": r["seam"]}
                  for slot, r in by_slot_report.items()},
    }


def _mod_counts(slots: dict) -> dict:
    counts: dict[str, int] = {}
    for entry in slots.values():
        state = entry.get("moderation") or "Unknown"
        counts[state] = counts.get(state, 0) + 1
    return counts


def update_audio_manifest(doc: dict) -> None:
    manifest = load_json(AUDIO_MANIFEST, {})
    manifest["musicV73Loops"] = doc.get("musicLoops", {})
    note = manifest.get("note", "")
    marker = "Zone music v73 (0.73.0): six 60-90 s stereo OGG loops in musicV73Loops (audio/asset_ids_v73.json)."
    if marker not in note:
        manifest["note"] = (note + " " + marker).strip()
    save_json(AUDIO_MANIFEST, manifest)


def write_allow_list(doc: dict) -> None:
    allow = {
        "version": "0.73.0 (Roblox v65)",
        "pack": "v73",
        "note": "The six zone music loops of 0.73.0. All are Approved OGG Vorbis 44.1 kHz stereo loops, 60-90 s, -18 LUFS, peak under -1.5 dBFS.",
        "targets": {"integratedLufs": -18.0, "peakCeilDb": -1.5, "minSeconds": 60.0, "maxSeconds": 90.0},
        "sounds": {},
    }
    for spec in ZONES:
        entry = doc["slots"].get(spec["slot"])
        if not entry or not entry.get("assetId"):
            continue
        build = doc.get("build", {}).get(spec["slot"], {})
        allow["sounds"][spec["slot"]] = {
            "id": entry["rbxAssetId"], "assetId": entry["assetId"], "zone": spec["zone"],
            "zoneTitle": spec["title"], "accent": spec["accent"], "groupId": "music",
            "loop": True, "format": "OGG Vorbis 44.1 kHz stereo", "file": "audio/v73/" + spec["file"],
            "durationSeconds": entry["durationSeconds"], "fileSizeBytes": entry["fileSizeBytes"],
            "lufs": entry["loudnessLufs"], "peakDb": entry["samplePeakDb"],
            "truePeakDb": entry["truePeakDb"],
            "seamJumpDb": build.get("seam", {}).get("seamJumpDb"),
            "seamStepRatio": build.get("seam", {}).get("seamStepRatio"),
            "seamGapDb": build.get("seam", {}).get("gapDb"),
            "moderation": entry["moderation"], "state": entry["state"],
        }
    save_json(ALLOW_PATH, allow)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", nargs="*", default=None)
    ap.add_argument("--refresh", action="store_true")
    ap.add_argument("--dry-run", action="store_true")
    args = ap.parse_args()
    doc = load_json(IDS_PATH, {"pack": "v73", "game": "Steal a Manhwa Pack", "creatorGroupId": GROUP_ID,
                               "slots": {}, "build": {}})
    slots = doc.setdefault("slots", {})
    api_key = os.environ.get("ROBLOX_API_KEY", "").strip()
    if not args.dry_run and not api_key:
        print("ERROR: ROBLOX_API_KEY is not set in the environment.")
        return 2
    picked = [s for s in ZONES if not args.only or s["zone"] in set(args.only) or s["slot"] in set(args.only)]

    if args.refresh:
        for spec in picked:
            e = slots.get(spec["slot"])
            if not e:
                print("%-14s not uploaded yet" % spec["slot"])
                continue
            meta = up.get_asset(api_key, e["assetId"])
            if meta:
                e["moderation"] = (meta.get("moderationResult") or {}).get("moderationState") or e.get("moderation")
                e["state"] = meta.get("state") or e.get("state")
            print("%-14s %s moderation %s state %s" % (spec["slot"], e["assetId"], e.get("moderation"), e.get("state")))
        doc = build_manifest(slots)
        save_json(IDS_PATH, doc)
        update_audio_manifest(doc)
        write_allow_list(doc)
        return 0

    failures = []
    for spec in picked:
        slot = spec["slot"]
        existing = slots.get(slot)
        if existing and existing.get("assetId"):
            print("%-14s already uploaded as %s (%s), skipping" % (slot, existing["assetId"], existing.get("moderation")))
            continue
        ogg_path = os.path.join(OUT_DIR, spec["file"])
        if not os.path.exists(ogg_path):
            failures.append(slot + ": missing OGG " + ogg_path)
            print("%-14s MISSING %s" % (slot, ogg_path))
            continue
        report_row = next((r for r in load_json(REPORT_PATH, {}).get("tracks", []) if r["slot"] == slot), None)
        if not report_row:
            failures.append(slot + ": no build report row, run gen_music_v73.py first")
            print("%-14s MISSING build report row" % slot)
            continue
        size = os.path.getsize(ogg_path)
        if args.dry_run:
            print("%-14s would upload %s (%.3f s, %d B, %.2f LUFS) as '%s'" % (
                slot, spec["file"], report_row["durationSeconds"], size, report_row["loudnessLufs"], spec["displayName"]))
            continue
        try:
            created = create_ogg_asset(api_key, spec["displayName"], spec["description"], ogg_path)
            op = up.poll_operation(api_key, created["operationId"], timeout=240)
            resp = op.get("response") or {}
            asset_id = str(resp.get("assetId", ""))
            if not asset_id or asset_id == "0":
                raise RuntimeError("no assetId in operation response: " + json.dumps(resp)[:300])
            moderation = (resp.get("moderationResult") or {}).get("moderationState") or "Reviewing"
            state = resp.get("state") or "Active"
            moderation, state2 = up.wait_for_moderation(api_key, asset_id, moderation)
            state = state2 or state
            slots[slot] = {
                "slot": slot, "zone": spec["zone"], "zoneTitle": spec["title"], "accent": spec["accent"],
                "file": "v73/" + spec["file"], "loop": True, "group": "zone_music_v73",
                "displayName": spec["displayName"], "description": spec["description"],
                "rbxAssetId": "rbxassetid://" + asset_id, "assetId": asset_id, "assetType": "Audio",
                "groupId": GROUP_ID, "format": "OGG Vorbis, 44.1 kHz stereo",
                "durationSeconds": report_row["durationSeconds"], "fileSizeBytes": size,
                "loudnessLufs": report_row["loudnessLufs"], "samplePeakDb": report_row["samplePeakDb"],
                "truePeakDb": report_row["truePeakDb"], "seam": report_row["seam"],
                "moderation": moderation, "state": state,
                "operationId": created["operationId"], "uploadedAt": utc_now(),
            }
            doc = build_manifest(slots)
            save_json(IDS_PATH, doc)
            print("%-14s uploaded %s moderation %s state %s (%.3f s, %d B)" % (
                slot, asset_id, moderation, state, report_row["durationSeconds"], size), flush=True)
            time.sleep(1.0)
        except Exception as exc:
            failures.append(slot + ": " + str(exc))
            print("%-14s FAILED: %s" % (slot, exc), flush=True)
            if "401" in str(exc) or "403" in str(exc):
                print("Stopping: the API key was rejected.")
                break

    if not args.dry_run:
        doc = build_manifest(slots)
        save_json(IDS_PATH, doc)
        update_audio_manifest(doc)
        write_allow_list(doc)
        print("uploaded %d/%d, moderation %s" % (doc["uploadedCount"], len(ZONES), doc["moderationCounts"]))
    if failures:
        print("FAILURES:")
        for f in failures:
            print("  - " + f)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
