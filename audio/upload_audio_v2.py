#!/usr/bin/env python3
"""Upload the Steal a Manhwa Pack audio v2 WAV files to Roblox as group Audio assets.

Uses the Roblox Open Cloud Assets API (POST https://apis.roblox.com/assets/v1/assets)
with the project secret ROBLOX_API_KEY (env var; never written to a file or printed).
The assets are created as Audio for creator group 5809182.

Usage (from the audio/ folder, after gen_audio_v2.py):
  python upload_audio_v2.py               # upload every WAV not yet in asset_ids_v2.json
  python upload_audio_v2.py --only rebirth
  python upload_audio_v2.py --refresh     # only re-check moderation of uploaded ids
  python upload_audio_v2.py --dry-run     # show what would be uploaded

The script saves progress to audio/asset_ids_v2.json after every upload, so it can
be stopped and restarted without making duplicate assets.
"""

from __future__ import annotations

import argparse
import datetime
import json
import os
import sys
import time
import urllib.error
import urllib.request
import uuid

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)

import synth_v2 as sy  # noqa: E402
from gen_audio_v2 import GROUPS, SOUNDS  # noqa: E402
from gen_v2_common import MASTER_LUFS, MASTER_PEAK_DB, MAX_BYTES, MAX_SECONDS  # noqa: E402

GROUP_ID = "5809182"
API_BASE = "https://apis.roblox.com/assets/v1"
IDS_PATH = os.path.join(HERE, "asset_ids_v2.json")
DEFAULT_OUT = os.path.join(HERE, "v2")
REPORT_PATH = os.path.join(HERE, "v2", "build_report_v2.json")


def utc_now() -> str:
    return datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%S.") + "%03dZ" % (
        datetime.datetime.now(datetime.timezone.utc).microsecond // 1000
    )


def today() -> str:
    return datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%d")


def encode_multipart(fields: dict[str, str], files: dict[str, tuple[str, bytes, str]]) -> tuple[bytes, str]:
    boundary = "----samv2audio" + uuid.uuid4().hex
    body = bytearray()
    for name, value in fields.items():
        body += ("--%s\r\nContent-Disposition: form-data; name=\"%s\"\r\n\r\n" % (boundary, name)).encode("utf-8")
        body += value.encode("utf-8") + b"\r\n"
    for name, (filename, data, ctype) in files.items():
        body += ("--%s\r\nContent-Disposition: form-data; name=\"%s\"; filename=\"%s\"\r\nContent-Type: %s\r\n\r\n"
                 % (boundary, name, filename, ctype)).encode("utf-8")
        body += data + b"\r\n"
    body += ("--%s--\r\n" % boundary).encode("utf-8")
    return bytes(body), "multipart/form-data; boundary=" + boundary


def http_request(method: str, url: str, api_key: str, data: bytes | None = None, content_type: str | None = None,
                 timeout: int = 90) -> tuple[int, bytes]:
    req = urllib.request.Request(url, data=data, method=method)
    req.add_header("x-api-key", api_key)
    req.add_header("Accept", "application/json")
    if content_type:
        req.add_header("Content-Type", content_type)
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            return resp.status, resp.read()
    except urllib.error.HTTPError as exc:
        return exc.code, exc.read()


def describe_error(raw: bytes) -> str:
    try:
        j = json.loads(raw.decode("utf-8", "replace"))
    except Exception:
        return raw.decode("utf-8", "replace")[:300]
    parts = []
    if isinstance(j, dict):
        for key in ("code", "message", "error", "errors"):
            if key in j:
                parts.append("%s=%s" % (key, j[key]))
    return "; ".join(parts)[:400] or str(j)[:400]


def create_asset(api_key: str, display_name: str, description: str, wav_path: str) -> dict:
    with open(wav_path, "rb") as fh:
        wav_bytes = fh.read()
    request_obj = {
        "assetType": "Audio",
        "displayName": display_name,
        "description": description,
        "creationContext": {"creator": {"groupId": GROUP_ID}},
    }
    body, content_type = encode_multipart(
        {"request": json.dumps(request_obj)},
        {"fileContent": (os.path.basename(wav_path), wav_bytes, "audio/wav")},
    )
    last_err = ""
    for attempt in range(4):
        code, raw = http_request("POST", API_BASE + "/assets", api_key, body, content_type, timeout=180)
        if code == 200:
            op = json.loads(raw.decode("utf-8"))
            op_id = op.get("operationId") or str(op.get("path", "")).rstrip("/").split("/")[-1]
            if not op_id:
                raise RuntimeError("create asset response has no operation id: %s" % raw[:300])
            return {"operationId": op_id, "initial": op}
        last_err = "HTTP %d %s" % (code, describe_error(raw))
        if code in (429, 500, 502, 503, 504):
            time.sleep(3.0 * (attempt + 1))
            continue
        raise RuntimeError("create asset failed: %s" % last_err)
    raise RuntimeError("create asset failed after retries: %s" % last_err)


def poll_operation(api_key: str, op_id: str, timeout: int = 180) -> dict:
    t0 = time.time()
    delay = 1.5
    while time.time() - t0 < timeout:
        code, raw = http_request("GET", API_BASE + "/operations/" + op_id, api_key, timeout=60)
        if code == 200:
            op = json.loads(raw.decode("utf-8"))
            if op.get("error"):
                raise RuntimeError("operation error: %s" % op["error"])
            if op.get("done"):
                return op
        elif code in (401, 403):
            raise RuntimeError("operation poll denied: HTTP %d %s" % (code, describe_error(raw)))
        elif code not in (404, 429, 500, 502, 503, 504):
            raise RuntimeError("operation poll failed: HTTP %d %s" % (code, describe_error(raw)))
        time.sleep(delay)
        delay = min(delay + 0.5, 4.0)
    raise RuntimeError("operation %s not done after %d s" % (op_id, timeout))


def get_asset(api_key: str, asset_id: str) -> dict | None:
    code, raw = http_request("GET", API_BASE + "/assets/" + str(asset_id), api_key, timeout=60)
    if code != 200:
        return None
    try:
        return json.loads(raw.decode("utf-8"))
    except Exception:
        return None


def wait_for_moderation(api_key: str, asset_id: str, current: str, tries: int = 4, gap: float = 5.0) -> tuple[str, str | None]:
    """If Roblox is still reviewing, check a few times. Returns (moderation, state)."""
    moderation = current
    state = None
    for k in range(tries):
        if moderation and moderation != "Reviewing":
            break
        if k > 0:
            time.sleep(gap)
        meta = get_asset(api_key, asset_id)
        if meta:
            moderation = (meta.get("moderationResult") or {}).get("moderationState") or moderation
            state = meta.get("state") or state
    return moderation, state


def local_metrics(out_dir: str, spec: dict) -> dict:
    path = os.path.join(out_dir, spec["file"])
    if not os.path.exists(path):
        return {}
    m = sy.wav_metrics(path)
    return m


def build_document(slots: dict[str, dict]) -> dict:
    counts: dict[str, int] = {}
    for entry in slots.values():
        mod = entry.get("moderation") or "Unknown"
        counts[mod] = counts.get(mod, 0) + 1
    ids_by_group: dict[str, dict] = {g: {} for g in GROUPS}
    for slot, entry in slots.items():
        if entry.get("rbxAssetId"):
            ids_by_group[entry["group"]][slot] = entry["rbxAssetId"]
    uploaded = sum(1 for e in slots.values() if e.get("rbxAssetId"))
    return {
        "note": ("Steal a Manhwa Pack music and sound pack v2 (creator group 5809182). Uploaded as Audio "
                 "with the Roblox Open Cloud Assets API. Use rbxAssetId on Sound.SoundId or AudioPlayer.Asset. "
                 "moderation is the Roblox moderation state when this file was written (Approved = passed)."),
        "pack": "v2",
        "game": "Steal a Manhwa Pack",
        "creatorGroupId": GROUP_ID,
        "assetType": "Audio",
        "uploadEndpoint": "POST https://apis.roblox.com/assets/v1/assets",
        "format": "44.1 kHz, 16-bit PCM WAV, mono",
        "uploadedAt": today(),
        "uploadedCount": uploaded,
        "moderationCounts": counts,
        "sizeCap": {"maxSeconds": MAX_SECONDS, "maxBytes": MAX_BYTES},
        "musicLoudnessTarget": {
            "peakDbfs": MASTER_PEAK_DB,
            "integratedLufs": MASTER_LUFS,
            "note": ("All six zone loops are mastered to the same peak as the v1 zone_loop in audio/asset_ids.json "
                     "(-5.91 dBFS) and to the same integrated loudness (BS.1770, -16.0 LUFS)."),
        },
        "musicLoops": ids_by_group["musicLoops"],
        "stingers": ids_by_group["stingers"],
        "gameplay": ids_by_group["gameplay"],
        "jingles": ids_by_group["jingles"],
        "slots": slots,
    }


def save_document(slots: dict[str, dict]) -> None:
    doc = build_document(slots)
    tmp = IDS_PATH + ".tmp"
    with open(tmp, "w", encoding="utf-8") as fh:
        json.dump(doc, fh, indent=2)
        fh.write("\n")
    os.replace(tmp, IDS_PATH)


def load_slots() -> dict[str, dict]:
    if not os.path.exists(IDS_PATH):
        return {}
    with open(IDS_PATH, "r", encoding="utf-8") as fh:
        doc = json.load(fh)
    return doc.get("slots", {})


def main() -> int:
    ap = argparse.ArgumentParser(description="Upload audio v2 WAV files as Roblox group Audio assets.")
    ap.add_argument("--out", default=DEFAULT_OUT, help="folder with the generated WAVs (default: audio/v2)")
    ap.add_argument("--only", nargs="*", default=None, help="only these slots")
    ap.add_argument("--refresh", action="store_true", help="only refresh moderation/state of uploaded slots")
    ap.add_argument("--dry-run", action="store_true", help="check files and print the plan, upload nothing")
    args = ap.parse_args()

    out_dir = os.path.abspath(args.out)
    slots = load_slots()
    picked = SOUNDS if not args.only else [s for s in SOUNDS if s["slot"] in set(args.only)]
    api_key = os.environ.get("ROBLOX_API_KEY", "").strip()
    if not args.dry_run and not api_key:
        print("ERROR: ROBLOX_API_KEY is not set in the environment (project secret).")
        return 2

    if args.refresh:
        for spec in picked:
            entry = slots.get(spec["slot"])
            if not entry or not entry.get("assetId"):
                print("%-16s not uploaded yet" % spec["slot"])
                continue
            meta = get_asset(api_key, entry["assetId"])
            if not meta:
                print("%-16s asset %s: metadata not available (key may lack asset:read)" % (spec["slot"], entry["assetId"]))
                continue
            entry["moderation"] = (meta.get("moderationResult") or {}).get("moderationState") or entry.get("moderation")
            entry["state"] = meta.get("state") or entry.get("state")
            entry["checkedAt"] = utc_now()
            print("%-16s asset %s moderation %s state %s" % (spec["slot"], entry["assetId"], entry["moderation"], entry["state"]))
        save_document(slots)
        doc = build_document(slots)
        print("uploaded %d, moderation %s" % (doc["uploadedCount"], doc["moderationCounts"]))
        return 0

    failures: list[str] = []
    for spec in picked:
        slot = spec["slot"]
        entry = slots.get(slot)
        if entry and entry.get("assetId"):
            print("%-16s already uploaded as %s (%s), skipping" % (slot, entry["assetId"], entry.get("moderation")))
            continue
        wav_path = os.path.join(out_dir, spec["file"])
        if not os.path.exists(wav_path):
            failures.append(slot + ": missing WAV " + wav_path)
            print("%-16s MISSING %s" % (slot, wav_path))
            continue
        metrics = local_metrics(out_dir, spec)
        size = os.path.getsize(wav_path)
        if metrics["durationSeconds"] >= MAX_SECONDS or size >= MAX_BYTES:
            failures.append(slot + ": over caps (%.3f s, %d bytes)" % (metrics["durationSeconds"], size))
            print("%-16s OVER CAPS %.3f s %d bytes, not uploaded" % (slot, metrics["durationSeconds"], size))
            continue
        if args.dry_run:
            print("%-16s would upload %s (%.3f s, %d bytes) as '%s'" % (slot, spec["file"], metrics["durationSeconds"], size, spec["displayName"]))
            continue
        try:
            created = create_asset(api_key, spec["displayName"], spec["description"], wav_path)
            op = poll_operation(api_key, created["operationId"])
            resp = op.get("response") or {}
            asset_id = str(resp.get("assetId", ""))
            if not asset_id or asset_id == "0":
                raise RuntimeError("finished operation has no assetId: %s" % json.dumps(resp)[:300])
            moderation = (resp.get("moderationResult") or {}).get("moderationState") or "Reviewing"
            state = resp.get("state")
            moderation, state2 = wait_for_moderation(api_key, asset_id, moderation)
            state = state2 or state
            entry = {
                "slot": slot,
                "group": spec["group"],
                "file": spec["file"],
                "displayName": spec["displayName"],
                "description": spec["description"],
                "rbxAssetId": "rbxassetid://" + asset_id,
                "assetId": asset_id,
                "assetType": "Audio",
                "groupId": GROUP_ID,
                "durationSeconds": metrics["durationSeconds"],
                "fileSizeBytes": size,
                "peakDbfs": metrics["peakDbfs"],
                "rmsDbfs": metrics["rmsDbfs"],
                "loudnessLufs": metrics["loudnessLufs"],
                "loop": spec["loop"],
                "moderation": moderation,
                "state": state or "Active",
                "revisionId": resp.get("revisionId"),
                "operationId": created["operationId"],
                "uploadedAt": utc_now(),
            }
            for key in ("zone", "zoneTitle", "mood", "bpm", "bars", "key", "rank", "rankColour"):
                if key in spec:
                    entry[key] = spec[key]
            slots[slot] = entry
            save_document(slots)
            print("%-16s uploaded asset %s  moderation %s  state %s  (%.3f s, %d B, LUFS %.2f)" % (
                slot, asset_id, moderation, entry["state"], metrics["durationSeconds"], size, metrics["loudnessLufs"]), flush=True)
            time.sleep(1.0)
        except Exception as exc:  # keep going so one bad file does not hide the rest
            failures.append(slot + ": " + str(exc))
            print("%-16s FAILED: %s" % (slot, exc), flush=True)
            if "401" in str(exc) or "403" in str(exc):
                print("Stopping: the API key was rejected (check asset:write permission for group %s)." % GROUP_ID)
                break

    if not args.dry_run:
        save_document(slots)
        doc = build_document(slots)
        print("uploaded %d/%d, moderation %s" % (doc["uploadedCount"], len(SOUNDS), doc["moderationCounts"]))
    if failures:
        print("FAILURES:")
        for f in failures:
            print("  - " + f)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
