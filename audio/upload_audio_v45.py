#!/usr/bin/env python3
"""Upload the audio v45 WAV files to Roblox as group 5809182 Audio assets.

Uses the Roblox Open Cloud Assets API with ROBLOX_API_KEY from the environment
(never printed or saved). Saves each uploaded id to audio/asset_ids_v45.json so
the script can be stopped and resumed without duplicate uploads.

Usage (from audio/, after gen_audio_v45.py):
  python3 upload_audio_v45.py --only base_loop zone_loop
  python3 upload_audio_v45.py --refresh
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
from gen_audio_v45 import SOUNDS, OUT_DIR  # noqa: E402

IDS_PATH = os.path.join(HERE, "asset_ids_v45.json")
GROUP_ID = "5809182"


def utc_now() -> str:
    return datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def load_doc() -> dict:
    if not os.path.exists(IDS_PATH):
        return {"pack": "v45", "game": "Steal a Manhwa Pack", "creatorGroupId": GROUP_ID, "slots": {}}
    with open(IDS_PATH, "r", encoding="utf-8") as fh:
        return json.load(fh)


def save_doc(doc: dict) -> None:
    doc["uploadedAt"] = utc_now()
    doc["uploadedCount"] = sum(1 for e in doc["slots"].values() if e.get("rbxAssetId"))
    tmp = IDS_PATH + ".tmp"
    with open(tmp, "w", encoding="utf-8") as fh:
        json.dump(doc, fh, indent=2)
        fh.write("\n")
    os.replace(tmp, IDS_PATH)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--only", nargs="*", default=None)
    ap.add_argument("--refresh", action="store_true")
    args = ap.parse_args()
    doc = load_doc()
    slots = doc["slots"]
    api_key = os.environ.get("ROBLOX_API_KEY", "").strip()
    if not args.refresh and not api_key:
        print("ERROR: ROBLOX_API_KEY is not set in the environment.")
        return 2
    picked = [s for s in SOUNDS if not args.only or s["slot"] in set(args.only)]
    failures = []
    if args.refresh:
        for spec in picked:
            e = slots.get(spec["slot"])
            if not e:
                continue
            meta = up.get_asset(api_key, e["assetId"])
            if meta:
                e["moderation"] = (meta.get("moderationResult") or {}).get("moderationState") or e.get("moderation")
                e["state"] = meta.get("state") or e.get("state")
                print("%-16s %s moderation %s state %s" % (spec["slot"], e["assetId"], e["moderation"], e["state"]))
        save_doc(doc)
        return 0
    for spec in picked:
        slot = spec["slot"]
        existing = slots.get(slot)
        if existing and existing.get("assetId"):
            print("%-16s already uploaded as %s, skipping" % (slot, existing["assetId"]))
            continue
        wav_path = os.path.join(OUT_DIR, spec["file"])
        if not os.path.exists(wav_path):
            failures.append(slot + ": missing WAV " + wav_path)
            print("%-16s MISSING %s" % (slot, wav_path))
            continue
        metrics = up.sy.wav_metrics(wav_path)
        size = os.path.getsize(wav_path)
        try:
            created = up.create_asset(api_key, spec["displayName"], spec["description"], wav_path)
            op = up.poll_operation(api_key, created["operationId"])
            resp = op.get("response") or {}
            asset_id = str(resp.get("assetId", ""))
            if not asset_id or asset_id == "0":
                raise RuntimeError("no assetId in operation response: " + json.dumps(resp)[:200])
            moderation = (resp.get("moderationResult") or {}).get("moderationState") or "Reviewing"
            state = resp.get("state") or "Active"
            moderation, state2 = up.wait_for_moderation(api_key, asset_id, moderation)
            state = state2 or state
            slots[slot] = {
                "slot": slot, "group": spec["group"], "file": spec["file"], "loop": spec["loop"],
                "displayName": spec["displayName"], "description": spec["description"],
                "rbxAssetId": "rbxassetid://" + asset_id, "assetId": asset_id, "assetType": "Audio",
                "groupId": GROUP_ID, "durationSeconds": metrics["durationSeconds"], "fileSizeBytes": size,
                "peakDbfs": metrics["peakDbfs"], "rmsDbfs": metrics["rmsDbfs"],
                "loudnessLufs": metrics["loudnessLufs"], "moderation": moderation, "state": state,
                "operationId": created["operationId"], "uploadedAt": utc_now(),
            }
            save_doc(doc)
            print("%-16s uploaded %s moderation %s state %s (%.3f s, %d B)" % (
                slot, asset_id, moderation, state, metrics["durationSeconds"], size), flush=True)
            time.sleep(1.0)
        except Exception as exc:
            failures.append(slot + ": " + str(exc))
            print("%-16s FAILED: %s" % (slot, exc), flush=True)
            if "401" in str(exc) or "403" in str(exc):
                print("Stopping: API key rejected.")
                break
    save_doc(doc)
    print("uploaded %d total" % doc["uploadedCount"])
    if failures:
        print("FAILURES:")
        for f in failures:
            print("  - " + f)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
