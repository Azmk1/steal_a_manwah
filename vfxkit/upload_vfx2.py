#!/usr/bin/env python3
"""Upload the VFX pack 2 PNGs to Roblox as group Image assets and record their ids.

Uses the Roblox Open Cloud Assets API (POST https://apis.roblox.com/assets/v1/assets)
with the project secret ROBLOX_API_KEY from the environment (never written to a
file or printed). Assets are created as Image for creator group 5809182 and are
usable directly as rbxassetid://<id> on ParticleEmitter.Texture, Beam.Texture and
ImageLabel.Image.

Usage (from the repo root, after vfxkit/build_vfx2.py):
  python3 vfxkit/upload_vfx2.py            # upload every PNG not yet in asset_ids.json
  python3 vfxkit/upload_vfx2.py --only coin_pop,spark_trail
  python3 vfxkit/upload_vfx2.py --refresh  # only re-check moderation of recorded ids
  python3 vfxkit/upload_vfx2.py --dry-run  # show what would be uploaded

Progress is saved to vfxkit/asset_ids.json after every upload, so the script can
be stopped and restarted without making duplicate assets. Exit code 0 means every
selected texture has a recorded id with moderationState Approved.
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
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
TEXTURES_DIR = HERE / "textures"
IDS_PATH = HERE / "asset_ids.json"
GROUP_ID = "5809182"
API_BASE = "https://apis.roblox.com/assets/v1"
MAX_BYTES = 200 * 1024

ORDER = [
    "hatch_burst_2",
    "card_shine",
    "coin_pop",
    "gate_flash",
    "shadow_smoke",
    "spark_trail",
    "zone_mote_warm",
    "zone_mote_cool",
    "ripple_ring",
]

DESCRIPTIONS = {
    "hatch_burst_2": "Bigger, sharper six-spoke burst ring for a Legendary or Mythic hatch",
    "card_shine": "Thin diagonal light streak that sweeps across a card face",
    "coin_pop": "Small soft gold coin glint for income pickups",
    "gate_flash": "Vertical cyan light curtain for a zone gate opening",
    "shadow_smoke": "Soft dark smoke puff with a cyan rim light",
    "spark_trail": "Small bright cyan-white spark for the sprint trail",
    "zone_mote_warm": "Tiny warm gold drifting mote",
    "zone_mote_cool": "Tiny cool cyan-blue drifting mote",
    "ripple_ring": "Flat elliptical ground ripple ring for a landing or rebirth pulse",
}


def utc_now() -> str:
    return datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def today() -> str:
    return datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%d")


def encode_multipart(fields: dict[str, str], files: dict[str, tuple[str, bytes, str]]) -> tuple[bytes, str]:
    boundary = "----sampvfx2" + uuid.uuid4().hex
    body = bytearray()
    for name, value in fields.items():
        body += ("--%s\r\nContent-Disposition: form-data; name=\"%s\"\r\n\r\n" % (boundary, name)).encode("utf-8")
        body += value.encode("utf-8") + b"\r\n"
    for name, (filename, data, ctype) in files.items():
        body += (
            "--%s\r\nContent-Disposition: form-data; name=\"%s\"; filename=\"%s\"\r\nContent-Type: %s\r\n\r\n"
            % (boundary, name, filename, ctype)
        ).encode("utf-8")
        body += data + b"\r\n"
    body += ("--%s--\r\n" % boundary).encode("utf-8")
    return bytes(body), "multipart/form-data; boundary=" + boundary


def describe_error(raw: bytes) -> str:
    try:
        parsed = json.loads(raw.decode("utf-8", "replace"))
    except Exception:
        return raw.decode("utf-8", "replace")[:300]
    parts = []
    if isinstance(parsed, dict):
        for key in ("code", "message", "error", "errors"):
            if key in parsed:
                parts.append("%s=%s" % (key, parsed[key]))
    return "; ".join(parts)[:400] or str(parsed)[:400]


def http_request(
    method: str,
    url: str,
    api_key: str,
    data: bytes | None = None,
    content_type: str | None = None,
    timeout: int = 90,
) -> tuple[int, bytes]:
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


def create_image(api_key: str, name: str, png_bytes: bytes) -> dict:
    request_obj = {
        "assetType": "Image",
        "displayName": f"RiseAndShineVfx_{name}",
        "description": f"Steal a Manhwa Pack VFX pack 2: {DESCRIPTIONS[name]}",
        "creationContext": {"creator": {"groupId": GROUP_ID}},
    }
    body, content_type = encode_multipart(
        {"request": json.dumps(request_obj)},
        {"fileContent": (f"{name}.png", png_bytes, "image/png")},
    )
    last_err = ""
    for attempt in range(4):
        code, raw = http_request("POST", API_BASE + "/assets", api_key, body, content_type, timeout=180)
        if code == 200:
            op = json.loads(raw.decode("utf-8"))
            path = str(op.get("path", ""))
            op_id = op.get("operationId") or path.rstrip("/").split("/")[-1]
            if not op_id:
                raise RuntimeError("create asset response has no operation id: %s" % raw[:300])
            return {"operationId": op_id, "path": path, "initial": op}
        last_err = "HTTP %d %s" % (code, describe_error(raw))
        if code in (429, 500, 502, 503, 504):
            time.sleep(3.0 * (attempt + 1))
            continue
        raise RuntimeError("create asset failed: %s" % last_err)
    raise RuntimeError("create asset failed after retries: %s" % last_err)


def poll_operation(api_key: str, op_id: str, timeout: int = 180) -> dict:
    started = time.time()
    delay = 1.5
    while time.time() - started < timeout:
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


def moderation_of(meta: dict | None) -> str | None:
    if not meta:
        return None
    return (meta.get("moderationResult") or {}).get("moderationState")


def png_facts(name: str) -> dict:
    path = TEXTURES_DIR / f"{name}.png"
    data = path.read_bytes()
    with Image.open(path) as img:
        if img.format != "PNG" or img.mode != "RGBA":
            raise RuntimeError(f"{name}.png must be an RGBA PNG")
        width, height = img.size
    if len(data) >= MAX_BYTES:
        raise RuntimeError(f"{name}.png is {len(data)} bytes, not under {MAX_BYTES}")
    return {"bytes": len(data), "width": width, "height": height}


def load_doc() -> dict:
    if IDS_PATH.is_file():
        doc = json.loads(IDS_PATH.read_text("utf-8"))
        if isinstance(doc.get("textures"), dict):
            return doc
    return {
        "schema": 1,
        "pack": "vfx2",
        "game": "Steal a Manhwa Pack",
        "creatorGroupId": GROUP_ID,
        "assetType": "Image",
        "uploadEndpoint": "https://apis.roblox.com/assets/v1/assets",
        "maxBytes": MAX_BYTES,
        "note": (
            "VFX pack 2 textures uploaded as Image assets to creator group 5809182 with the Roblox Open "
            "Cloud Assets API. Use rbxassetid on ParticleEmitter.Texture, Beam.Texture or ImageLabel.Image. "
            "moderationState is the Roblox moderation state when this file was written (Approved = passed)."
        ),
        "updatedAt": today(),
        "textures": {},
    }


def save_doc(doc: dict) -> None:
    textures = doc.get("textures", {})
    ordered = {name: textures[name] for name in ORDER if name in textures}
    for name, entry in textures.items():
        if name not in ordered:
            ordered[name] = entry
    doc["textures"] = ordered
    states: dict[str, int] = {}
    for entry in ordered.values():
        state = entry.get("moderationState") or "Unknown"
        states[state] = states.get(state, 0) + 1
    doc["count"] = len(ordered)
    doc["moderationCounts"] = states
    doc["updatedAt"] = today()
    tmp = IDS_PATH.with_suffix(".json.tmp")
    tmp.write_text(json.dumps(doc, indent=2) + "\n", "utf-8")
    os.replace(tmp, IDS_PATH)


def make_entry(name: str, asset_id: str, meta: dict | None, fallback: dict | None = None) -> dict:
    facts = png_facts(name)
    display_name = f"RiseAndShineVfx_{name}"
    if meta:
        display_name = meta.get("displayName") or display_name
    elif fallback:
        display_name = fallback.get("displayName") or display_name
    return {
        "file": f"vfxkit/textures/{name}.png",
        "assetId": int(asset_id),
        "rbxassetid": f"rbxassetid://{asset_id}",
        "assetType": "Image",
        "displayName": display_name,
        "moderationState": moderation_of(meta) or "Unknown",
        "state": (meta or {}).get("state"),
        "width": facts["width"],
        "height": facts["height"],
        "bytes": facts["bytes"],
        "uploadedAt": utc_now(),
    }


def refresh_moderation(api_key: str, doc: dict, names: list[str], wait_seconds: int) -> None:
    deadline = time.time() + max(0, wait_seconds)
    pending = [n for n in names if n in doc["textures"]]
    while True:
        still = []
        for name in pending:
            entry = doc["textures"][name]
            meta = get_asset(api_key, str(entry["assetId"]))
            if meta:
                entry["moderationState"] = moderation_of(meta) or entry.get("moderationState") or "Unknown"
                entry["state"] = meta.get("state") or entry.get("state")
                entry["displayName"] = meta.get("displayName") or entry.get("displayName")
                if meta.get("assetType"):
                    entry["assetType"] = meta.get("assetType")
            if entry.get("moderationState") != "Approved":
                still.append(name)
        save_doc(doc)
        if not still or time.time() >= deadline:
            if still:
                print("still waiting for moderation: " + ", ".join(
                    f"{n}={doc['textures'][n].get('moderationState')}" for n in still
                ))
            return
        pending = still
        time.sleep(min(5.0, max(0.0, deadline - time.time())))


def main() -> int:
    parser = argparse.ArgumentParser(description="Upload VFX pack 2 PNGs as Roblox Image assets.")
    parser.add_argument("--only", default="", help="comma list of texture names (default: all)")
    parser.add_argument("--refresh", action="store_true", help="only re-check moderation of recorded ids")
    parser.add_argument("--dry-run", action="store_true", help="print the plan without uploading")
    parser.add_argument("--force", action="store_true", help="re-upload textures that already have an id")
    parser.add_argument("--wait", type=int, default=90, help="seconds to wait for moderation at the end")
    args = parser.parse_args()

    only = [part.strip() for part in args.only.split(",") if part.strip()]
    selected = ORDER if not only else only
    for name in selected:
        if name not in ORDER:
            parser.error(f"unknown texture {name!r} (choose from {', '.join(ORDER)})")

    doc = load_doc()
    textures = doc["textures"]

    if args.dry_run:
        for name in selected:
            facts = png_facts(name)
            state = "upload" if args.force or name not in textures else f"skip ({textures[name].get('assetId')})"
            print(f"{name}: {facts['width']}x{facts['height']}, {facts['bytes']} bytes -> {state}")
        return 0

    api_key = os.environ.get("ROBLOX_API_KEY", "").strip()
    if not api_key:
        print("error: ROBLOX_API_KEY is not set in the environment", file=sys.stderr)
        return 2

    if not args.refresh:
        for name in selected:
            existing = textures.get(name)
            if existing and existing.get("assetId") and not args.force:
                print(f"{name}: already uploaded as {existing['assetId']} ({existing.get('moderationState')}), skipping")
                continue
            facts = png_facts(name)
            data = (TEXTURES_DIR / f"{name}.png").read_bytes()
            print(f"uploading Image: RiseAndShineVfx_{name} ({facts['width']}x{facts['height']}, {facts['bytes']} bytes)")
            try:
                created = create_image(api_key, name, data)
                done = poll_operation(api_key, created["operationId"])
            except Exception as exc:  # noqa: BLE001 - report without leaking the key
                message = str(exc).replace(api_key, "<REDACTED>")
                print(f"  upload failed for {name}: {message}", file=sys.stderr)
                save_doc(doc)
                return 3
            asset = done.get("response") or {}
            asset_id = asset.get("assetId")
            if not asset_id:
                print(f"  upload finished without an assetId for {name}: {json.dumps(done)[:300]}", file=sys.stderr)
                save_doc(doc)
                return 3
            meta = get_asset(api_key, str(asset_id))
            entry = make_entry(name, str(asset_id), meta, asset)
            textures[name] = entry
            save_doc(doc)
            print(f"  -> asset {asset_id} ({asset.get('assetType', 'Image')}, moderation {entry['moderationState']})")

    refresh_moderation(api_key, doc, selected, args.wait if not args.refresh else max(args.wait, 10))
    save_doc(doc)

    print()
    print(f"{'texture':<16} {'asset id':>18} {'state':<10} file")
    bad = []
    for name in selected:
        entry = textures.get(name)
        if not entry or not entry.get("assetId"):
            print(f"{name:<16} {'-':>18} {'MISSING':<10} -")
            bad.append(name)
            continue
        state = entry.get("moderationState") or "Unknown"
        print(f"{name:<16} {str(entry['assetId']):>18} {state:<10} {entry.get('rbxassetid')}")
        if state != "Approved":
            bad.append(name)
    if bad:
        print("NOT APPROVED: " + ", ".join(bad) + " (rerun with --refresh)")
        return 4
    print(f"ALL APPROVED: {len(selected)} image asset(s)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
