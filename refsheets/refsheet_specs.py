"""Turn a character spec plus its built model into SheetData for the house template.

Pure Python (no Blender). Inputs:
  - the spec JSON (blender/specs/<id>.json or blender/guardians/specs/<gid>.json)
  - metrics.json from refsheet_views.py (measured bbox, parts, bones, used materials)
  - <id>.clips.json from the build (clip names and durations)
  - the model asset id from blender/ServerStorage/UnitManifest.lua or
    blender/guardians/asset_ids.json

Mismatches are only reported when the built model or its code really disagrees with
the spec: an unused spec colour, a part the spec asks for that the builder skips, or
a title claim the geometry does not match. Nothing is silently resolved.
"""
from __future__ import annotations

import json
import re
from pathlib import Path

from refsheet_template import ClipInfo, SheetData, Swatch

RARITY_ACCENT = {
    "Common": "#9AA7B8",
    "Rare": "#4A8BE0",
    "Epic": "#A45CFF",
    "Legendary": "#F2B93B",
    "Mythic": "#FF4A4A",
}
CHEST_STYLES = ("long_coat", "school_blazer", "casual")

# Things the guardian code puts on both arms even though the design text names one arm,
# and other code-vs-design checks that cannot be read from material usage alone.
GUARDIAN_DESIGN_CHECKS = {
    "hallway": (
        "Design text says 'crimson left-arm band', but guardian_models.py (_g2 arm_extra and the "
        "_arm band) puts the crimson band on BOTH upper arms."
    ),
    "courier": (
        "Design text says 'glowing shin and wrist lines', but the glowing forearm plate in _g3 is "
        "added only when sx > 0: it is on the right arm only, the left arm has just its cuff ring."
    ),
}


# --------------------------------------------------------------------- loading
def load_json(path: Path) -> dict:
    return json.loads(path.read_text(encoding="utf-8"))


def load_unit_manifest(path: Path) -> dict[str, str]:
    """card id -> model asset id, read from blender/ServerStorage/UnitManifest.lua."""
    text = path.read_text(encoding="utf-8") if path.exists() else ""
    return {m.group(1): m.group(2) for m in re.finditer(r'\["([^"]+)"\]\s*=\s*\{\s*modelAssetId\s*=\s*"(\d+)"', text)}


def load_clips(path: Path) -> list[ClipInfo]:
    if not path.exists():
        return []
    data = load_json(path)
    clips = data.get("clips", [])
    return [ClipInfo(str(c.get("name", "")), float(c.get("duration", 0.0))) for c in clips]


# --------------------------------------------------------------------- shared helpers
def _dedupe(swatches: list[Swatch]) -> list[Swatch]:
    """Drop repeated hex codes, folding the second role's note into the first swatch."""
    out: list[Swatch] = []
    by_hex: dict[str, int] = {}
    for sw in swatches:
        key = sw.hex.upper()
        if key in by_hex:
            i = by_hex[key]
            prev = out[i]
            if sw.note.lower() not in prev.note.lower():
                out[i] = Swatch(prev.hex, prev.role, f"{prev.note}. Also {sw.role.lower()}: {sw.note}")
            continue
        by_hex[key] = len(out)
        out.append(sw)
    return out[:6]


def unit_glow_parts(spec: dict) -> list[str]:
    extras = spec.get("extras") or {}
    style = ((spec.get("outfit") or {}).get("style") or "").lower()
    glow = extras.get("glow") or {}
    parts: list[str] = []
    if glow:
        if glow.get("chest") and style in CHEST_STYLES:
            parts.append("chest gem")
        if glow.get("cuffs"):
            parts.append("cuff rings")
        if glow.get("buckle") and not extras.get("skirt"):
            parts.append("belt buckle")
    if extras.get("sword"):
        parts.append("sword glow lines")
    return parts


def style_label(style: str) -> str:
    return {
        "school_gakuran": "gakuran", "school_blazer": "blazer", "long_coat": "long coat",
        "preppy_girl": "cardigan", "casual": "casual top",
    }.get(style, style.replace("_", " "))


# --------------------------------------------------------------------- mismatches
def unit_mismatches(spec: dict, used: set[str], metrics: dict) -> list[str]:
    out: list[str] = []
    hair = spec.get("hair") or {}
    face = spec.get("face") or {}
    extras = spec.get("extras") or {}
    outfit = spec.get("outfit") or {}
    title = spec.get("title") or ""
    style = (hair.get("style") or "short").lower()
    expr = face.get("expression", "calm")
    glow = extras.get("glow") or {}

    if hair.get("highlight") and "hair_hi" not in used:
        note = f"Spec sets hair.highlight {hair['highlight']} for the '{style}' hair, but the '{style}' hair builder never uses the hair_hi colour: the highlight is missing on the model."
        if "streak" in title.lower():
            note += " The title also names this streak."
        out.append(note)
    if face.get("lip") and "lip" not in used:
        out.append(f"Spec sets face.lip {face['lip']}, but the '{expr}' expression draws the mouth with the mouth colour only: the lip colour is not on the model.")
    if face.get("blush") and "blush" not in used and expr != "bright":
        out.append(f"Spec sets face.blush {face['blush']}, but the '{expr}' expression never draws blush.")
    if glow.get("buckle") and extras.get("skirt"):
        out.append("Spec asks for glow.buckle = true, but the skirt replaces the belt: the model has no belt buckle to glow.")
    if glow.get("chest") and (outfit.get("style") in ("school_gakuran", "preppy_girl")):
        out.append(f"Spec asks for a glowing chest gem (glow.chest = true), but the {style_label(outfit.get('style', ''))} torso builder never draws a chest gem.")
    if extras.get("glasses") and "round glasses" in title.lower():
        out.append("Title says 'round glasses', but unit_parts.py builds the glasses from square boxes (0.43 x 0.335 frames), not round lenses.")
    if metrics:
        spec_h = float(spec.get("height", 5.0))
        if abs(float(metrics.get("height_studs", spec_h)) - spec_h) > 0.02:
            out.append(f"Spec height is {spec_h:.2f} studs, but the built mesh measures {metrics['height_studs']:.2f} studs.")
    return out


def guardian_mismatches(spec: dict, used: set[str], metrics: dict, asset_row: dict | None) -> list[str]:
    out: list[str] = []
    colors = spec.get("colors") or {}
    kind = spec.get("kind", "")
    check = GUARDIAN_DESIGN_CHECKS.get(kind)
    if check:
        out.append(check)
    if kind == "warden":
        out.append(
            "Design text says 'amber diamond core' and colors.glow2 is amber "
            f"{colors.get('glow2', '#FF9F1C')}, but glow2 is not used by the model: the core and lights use "
            f"glow {colors.get('glow', '#FFE066')} (pale yellow)."
        )
    for key in ("glow", "glow2"):
        hexv = colors.get(key)
        if not hexv or key in used:
            continue
        if hexv.upper() in {str(colors.get(k, "")).upper() for k in used}:
            continue
        if kind == "warden" and key == "glow2":
            continue  # already described above
        out.append(f"Spec colors.{key} {hexv} is defined, but no face of the built model uses the {key} colour.")
    if metrics:
        spec_h = float(spec.get("height", 7.0))
        if abs(float(metrics.get("height_studs", spec_h)) - spec_h) > 0.02:
            out.append(f"Spec height is {spec_h:.2f} studs, but the built mesh measures {metrics['height_studs']:.2f} studs.")
        recorded_tris = (asset_row or {}).get("triangles")
        if recorded_tris and int(recorded_tris) != int(metrics.get("triangles", recorded_tris)):
            out.append(
                f"asset_ids.json records {int(recorded_tris):,} triangles, but the model rebuilt from the "
                f"current spec has {int(metrics['triangles']):,} triangles."
            )
    return out


# --------------------------------------------------------------------- palettes
def unit_palette(spec: dict, used: set[str], glow_parts: list[str]) -> list[Swatch]:
    hair = spec.get("hair") or {}
    outfit = spec.get("outfit") or {}
    extras = spec.get("extras") or {}
    rarity = spec.get("rarity", "Common")
    style = (outfit.get("style") or "casual").lower()
    trim = outfit.get("trim", "#8E98A6")
    sword = extras.get("sword")
    skirt = extras.get("skirt") or {}
    coat = extras.get("coat") or {}
    glow_cfg = extras.get("glow") or {}

    top_notes = {
        "school_gakuran": "Gakuran jacket, stand collar and sleeves",
        "long_coat": "Long coat body and sleeves",
        "school_blazer": "Blazer body, lapels and sleeves",
        "preppy_girl": "Cardigan / top body and sleeves",
        "casual": "Top body and sleeves",
    }
    swatches = [Swatch(outfit.get("top", "#2B3242"), "Top", top_notes.get(style, "Top body and sleeves"))]

    if skirt:
        swatches.append(Swatch(
            skirt.get("color", "#2F7FA8"), "Skirt",
            f"Skirt cone, {float(skirt.get('length', 0.72)):.2f} studs long; hem {skirt.get('trim', trim)}"))
    else:
        note = "Trousers and leg parts"
        if coat.get("length", "none") != "none":
            note = f"Trousers; {coat.get('length')} coat panels in {coat.get('color', outfit.get('top'))}"
        swatches.append(Swatch(outfit.get("pants", "#24262F"), "Trousers", note))

    trim_note = f"{rarity} trim: buttons, soles, shoe accents"
    if style == "school_gakuran":
        trim_note = f"{rarity} trim: buttons, pocket line, soles, shoe accents"
    if sword:
        trim_note += ", sword guard"
    swatches.append(Swatch(trim, "Trim", trim_note))

    hair = hair or {}
    style_h = (hair.get("style") or "short").lower()
    hi = hair.get("highlight")
    hair_note = f"{style_h.capitalize()} hair and brows"
    if hi:
        hair_note += f"; highlight {hi}" + ("" if "hair_hi" in used else " (not built)")
    swatches.append(Swatch(hair.get("color", "#1A1A1F"), "Hair", hair_note))

    skin = spec.get("skin", "#E9B892")
    hands = outfit.get("hands", skin)
    skin_note = "Face, neck and hands" if hands.upper() == skin.upper() else f"Face and neck; hands are {hands}"
    swatches.append(Swatch(skin, "Skin", skin_note))

    if glow_cfg:
        parts = ", ".join(glow_parts) if glow_parts else "glow requested but not built"
        swatches.append(Swatch(glow_cfg.get("color", trim), "Glow", f"Emissive: {parts}"))
    elif extras.get("shirt") or outfit.get("shirt"):
        shirt = outfit.get("shirt", "#F2F3F5")
        swatches.append(Swatch(shirt, "Shirt", "Inner shirt panel and collar"))
    else:
        swatches.append(Swatch(outfit.get("shoes", "#16171C"), "Shoes", f"Shoes with {outfit.get('sole', trim)} soles"))
    return _dedupe(swatches)


GUARDIAN_PALETTE: dict[str, list[tuple[str, str, str]]] = {
    "newsstand": [
        ("body", "Body", "Newsstand box body, arms and legs"),
        ("trim", "Trim", "Newsboy cap, awning, guard rings and shoe tops"),
        ("accent", "Accent", "Front-page panel, rolled paper club and gloves"),
        ("glow", "Glow", "News badge, cuffs, eye lights and soles"),
        ("glow2", "Second glow", "Cap button, club tip and shoulder trim"),
        ("dark", "Deep shade", "Eye backing, print lines and mouth recess"),
    ],
    "hallway": [
        ("body", "Body", "Lime gakuran jacket, upper arms and knee plates"),
        ("body_dark", "Deep shade", "Navy lapels, forearms, pelvis and pompadour"),
        ("trim", "Trim", "Crimson tie, crest and upper-arm bands"),
        ("accent", "Accent", "White shirt, collar, shoulder panels and shoes"),
        ("glow", "Glow", "Lime lenses, pompadour streak, sword edge and soles"),
        ("trim_dark", "Sword wood", "Wooden practice sword blade"),
    ],
    "courier": [
        ("body", "Body", "Coral windbreaker, forearms and helmet stripe"),
        ("trim", "Trim", "White chevron, helmet shell, sleeves and shoes"),
        ("glow", "Glow", "Cyan visor, shin lines, delivery-box glow and cuffs"),
        ("dark", "Deep shade", "Visor band, spare tyre, zip line and spokes"),
        ("body_dark", "Coral shade", "Wheel spokes and delivery-box shade"),
        ("pants", "Legs", "Trousers on upper and lower legs"),
    ],
    "noble": [
        ("body", "Body", "Midnight tailcoat, back cape and coat tails"),
        ("trim", "Trim", "Gold epaulettes, buttons, cuffs and coat hem"),
        ("accent", "Accent", "Crimson mantle lining, fangs and coat edges"),
        ("glow", "Glow", "Ice-blue chest gem, V lines, cuffs and eye cores"),
        ("glow2", "Second glow", "Crimson eye surrounds and cravat knot"),
        ("hair", "Hair", "Swept silver hair (skin is porcelain #F2ECF4)"),
    ],
    "warden": [
        ("body", "Body", "Basalt torso, arms and upper legs"),
        ("trim", "Trim", "Gold head band, torso bands, cuffs, shield frame and soles"),
        ("glow", "Glow", "Eye slits, core diamonds, shield emblem and shin lines"),
        ("body_dark", "Deep shade", "Turret head, pelvis, back shield and mouth"),
        ("body_light", "Light stone", "Forearms, legs, mouth plate and chest blocks"),
        ("dark", "Core frame", "Eye recess, core frames and buckle base"),
    ],
    "shadow": [
        ("body", "Body", "Obsidian helm, chest and upper legs"),
        ("trim", "Trim", "Violet collar, tassets, mantle band and sword guard"),
        ("glow", "Glow", "Cyan visor slit, core, V lines, mantle hems and sword edge"),
        ("accent", "Metal", "Silver cheek guards, horns, chest plates and arm fins"),
        ("body_light", "Light plate", "Forearms, shins, mantle tips and sword blade"),
        ("glow2", "Pommel", "Violet pommel of the greatsword"),
    ],
}


def guardian_palette(spec: dict, used: set[str]) -> list[Swatch]:
    colors = spec.get("colors") or {}
    kind = spec.get("kind", "")
    rows = GUARDIAN_PALETTE.get(kind, [])
    swatches: list[Swatch] = []
    for key, role, note in rows:
        hexv = colors.get(key)
        if not hexv:
            continue
        if key in ("glow2",) and key not in used:
            continue  # do not show a palette colour the model does not carry
        swatches.append(Swatch(hexv, role, note))
    return _dedupe(swatches)


# --------------------------------------------------------------------- do / don't
def unit_dos_donts(spec: dict, glow_parts: list[str]) -> tuple[list[str], list[str]]:
    hair = spec.get("hair") or {}
    outfit = spec.get("outfit") or {}
    extras = spec.get("extras") or {}
    rarity = spec.get("rarity", "Common")
    style = (hair.get("style") or "short").lower()
    hair_col = hair.get("color", "#1A1A1F")
    top = outfit.get("top", "#2B3242")
    trim = outfit.get("trim", "#8E98A6")
    buttons = outfit.get("buttons", trim)
    sole = outfit.get("sole", trim)
    glow = extras.get("glow") or {}
    height = float(spec.get("height", 5.0))
    sword = extras.get("sword")
    coat = extras.get("coat") or {}
    skirt = extras.get("skirt") or {}
    headband = extras.get("headband")
    glasses = extras.get("glasses")
    hairclip = extras.get("hairclip")
    coat_len = coat.get("length", "none")

    dos = [f"Keep the build at {height:.2f} studs overall; scale the whole rig, never one part."]

    if sword:
        blade = sword.get("blade", "#C3D0E0")
        sglow = sword.get("glow", glow.get("color", trim))
        angle = float(sword.get("angle", 32))
        sig_do = (f"Keep the sword on UpperTorso: {blade} blade, {sglow} glow lines, hilt over the right "
                  f"shoulder at {angle:g} degrees.")
        sig_dont = (f"Do not move the sword to LowerTorso or flatten its {angle:g}-degree tilt; "
                    "it is part of the UpperTorso mesh.")
    elif headband:
        hb = headband.get("color", "#D64545")
        hbt = headband.get("trim", hb)
        bow = " with the top-left bow" if headband.get("bow") else ""
        sig_do = f"Keep the {hb} headband on the Head part with its {hbt} trim{bow}."
        sig_dont = "Do not move the headband to UpperTorso or drop its trim stripe."
    elif glasses:
        fr = glasses.get("frame", "#16181D")
        ln = glasses.get("lens", "#26384A")
        sig_do = f"Keep the glasses on the Head part: {fr} frames, {ln} lenses, bridge and both temples."
        sig_dont = "Do not drop the glasses or reparent them off Head; frames, lenses and temples stay together."
    elif coat_len in ("long", "short"):
        inner = coat.get("inner", "#FFFFFF")
        sig_do = (f"Keep the {coat_len} {coat.get('color', top)} coat panels on the pelvis part, open at the "
                  f"front, with the {inner} inner panel.")
        sig_dont = "Do not attach the coat panels to the legs or close the front; they belong to LowerTorso."
    elif skirt:
        s_col = skirt.get("color", "#2F7FA8")
        s_trim = skirt.get("trim", trim)
        s_len = float(skirt.get("length", 0.72))
        rib = outfit.get("ribbon")
        rib_note = f" and the {rib} ribbon" if rib and rib.upper() != s_trim.upper() else ""
        sig_do = f"Keep the {s_col} skirt {s_len:.2f} studs long with the {s_trim} hem{rib_note}."
        sig_dont = "Do not swap the skirt for trousers or move the hem trim off the skirt cone."
    elif hairclip:
        hclip = hair.get("clip", trim)
        sig_do = f"Keep the {hclip} hairclip on the Head part where the {style} hair meets the temple."
        sig_dont = "Do not move the hairclip to the torso or hide it inside the hair mesh."
    elif glow:
        sig_do = f"Keep the {glow.get('color', '#35C8FF')} glow on the {', '.join(glow_parts)} only."
        sig_dont = "Do not spread the glow to skin, hair or shoes; only the listed faces emit."
    else:
        sig_do = (f"Keep the {outfit.get('shirt', '#F2F3F5')} shirt panel, {trim} trim and plain "
                  f"{style_label(outfit.get('style', 'casual'))} silhouette exactly as built.")
        sig_dont = "Do not add accessories that are not in the spec; this card's identity is its plain silhouette."
    dos.append(sig_do)

    if glow:
        dos.append(f"Hold the {rarity} palette: {top} top, {hair_col} hair, {trim} trim and {glow.get('color', trim)} glow.")
    else:
        dos.append(f"Hold the {rarity} palette: {top} top, {hair_col} hair and grey accent {trim} "
                   f"(buttons {buttons}, soles {sole}).")

    donts = [
        sig_dont,
        f"Do not recolour past the listed hex codes (top {top}, hair {hair_col}, trim {trim}"
        + (f", glow {glow.get('color')}" if glow else "") + ").",
        "Do not add parts, bones, textures or extra materials; keep 16 parts, 15 joints and COLOR_0 vertex colours.",
    ]
    return dos[:3], donts[:3]


GUARDIAN_SIGNATURE: dict[str, tuple[str, str]] = {
    "newsstand": (
        "Keep the red newsboy cap on Head and the rolled paper club on the back of UpperTorso, hilt over the right shoulder.",
        "Do not move the paper club or the cream front-page panel off UpperTorso.",
    ),
    "hallway": (
        "Keep the lime pompadour with its streak, the lime-lens sunglasses and the wooden practice sword on the back.",
        "Do not replace the wooden blade with grey metal or drop the sunglasses frames.",
    ),
    "courier": (
        "Keep the white aero helmet with cyan visor and the back delivery box with its spare wheel.",
        "Do not move the delivery box or spare wheel off UpperTorso, or turn the visor dark.",
    ),
    "noble": (
        "Keep the midnight coat tails on the pelvis part with the crimson lining and gold epaulettes.",
        "Do not attach the coat tails to the legs or drop the crimson cravat.",
    ),
    "warden": (
        "Keep the crenellated tower head, gold bands and the back tower shield with its glowing emblem.",
        "Do not replace the stacked basalt blocks or the back shield with smooth cloth or skin.",
    ),
    "shadow": (
        "Keep the swept horns, cyan visor slit, tattered mantle and greatsword on UpperTorso.",
        "Do not hide the cyan core, V lines or mantle glow hems.",
    ),
}


def guardian_dos_donts(spec: dict, glow_parts: list[str], used: set[str]) -> tuple[list[str], list[str]]:
    colors = spec.get("colors") or {}
    kind = spec.get("kind", "")
    height = float(spec.get("height", 7.0))
    body = colors.get("body", "#3A4256")
    trim = colors.get("trim", "#F2C14E")
    glow = colors.get("glow", "#35D6FF")
    glow2 = colors.get("glow2", "#FFE066")
    sig_do, sig_dont = GUARDIAN_SIGNATURE.get(
        kind, (f"Keep the silhouette and colour blocks of {spec.get('name', 'this guardian')} exactly as built.",
               "Do not add parts or change the palette."))
    if "glow2" in used:
        colour_do = f"Hold the zone palette: {body} body, {trim} trim, {glow} glow and {glow2} as the second glow."
    else:
        colour_do = (f"Hold the zone palette: {body} body, {trim} trim and {glow} glow; "
                     f"spec glow2 {glow2} has no faces on this model.")
    dos = [
        f"Keep the build at {height:.2f} studs (1.40x the unit scale) on the same 16-part R15 rig.",
        sig_do,
        colour_do,
    ]
    donts = [
        sig_dont,
        f"Do not recolour past the zone hex codes (body {body}, trim {trim}, glow {glow}).",
        "Do not add attack clips or extra bones; the rig stays 16 parts, 15 joints and idle, walk, run only.",
    ]
    return dos, donts


# --------------------------------------------------------------------- checklist
def build_checklist(data: SheetData, glow_note: str) -> list[str]:
    clip_text = ", ".join(f"{c.name} {c.seconds:g} s" for c in data.clips) or "idle, walk, run"
    hw, hh, hd = data.head_size
    items = [
        f"Rig: {data.parts} R15 parts, {data.joints} bones, 1 mesh material, COLOR_0 on every primitive; "
        f"all R15 part names match.",
        f"Size: bounding box {data.height_studs:.2f} studs tall, shoulder width {data.shoulder_width:.2f} studs, "
        f"head {hw:.2f} x {hh:.2f} x {hd:.2f} studs, feet on the ground line.",
        f"Clips: {clip_text}; 30 fps, seamless loops, loop error 0; names idle, walk, run.",
        "Views: front, 3/4, side and back read at thumbnail size; compare each to the silhouette strip.",
        glow_note,
        f"Upload: verify_glb.py, verify_rig.py and verify_clips.mjs pass; model id matches {data.model_ref or 'the manifest'}.",
    ]
    if data.mismatches:
        items.append("Resolve the listed spec vs model disagreements first, then rebuild and re-render this sheet.")
    return items


# --------------------------------------------------------------------- sheet data
def unit_sheet_data(spec: dict, metrics: dict, clips: list[ClipInfo], model_ref: str,
                    source: str) -> SheetData:
    card_id = spec["id"]
    rarity = spec.get("rarity", "Common")
    zone = int(card_id.split("-")[0].lstrip("p"))
    style = (spec.get("outfit") or {}).get("style", "casual")
    used = set(metrics.get("used_materials", []))
    glow_parts = unit_glow_parts(spec)
    accent = RARITY_ACCENT.get(rarity, "#9AA7B8")
    height = float(spec.get("height", 5.0))
    glow = (spec.get("extras") or {}).get("glow") or {}
    if glow:
        parts = ", ".join(glow_parts) if glow_parts else "requested faces"
        glow_note = (f"Glow: only the {parts} emit ({glow.get('color', '#35C8FF')}); "
                     "skin, hair and clothes stay unlit.")
    else:
        glow_note = "Colours: no glow in this build; trim, hair and skin match the palette under game light."
    dos, donts = unit_dos_donts(spec, glow_parts)
    data = SheetData(
        card_id=card_id,
        kind="unit",
        name=spec.get("name", card_id),
        badge=f"{rarity.upper()} UNIT - ZONE {zone}",
        accent=accent,
        what_it_is=f"Zone {zone} {rarity} unit ({style_label(style)}) - {spec.get('title', '')}",
        purpose=(f"A hatchable {rarity} unit for pack p{zone} (zone {zone}); it idles, walks and runs in the lane."),
        model_ref=model_ref,
        source=source,
        palette=unit_palette(spec, used, glow_parts),
        height_studs=height,
        height_measured=float(metrics.get("height_studs", height)),
        shoulder_width=float(metrics.get("shoulder_width_studs", 0.0)),
        head_size=tuple(float(v) for v in metrics.get("head_size_studs", (0, 0, 0))),
        parts=int(metrics.get("parts", 16)),
        joints=int(metrics.get("joints", 15)),
        triangles=int(metrics.get("triangles", 0)),
        clips=clips,
        dos=dos,
        donts=donts,
        mismatches=unit_mismatches(spec, used, metrics),
        ground_y_px=float(metrics.get("ground_y_px", 391.0)),
        top_y_px=float(metrics.get("top_y_px", 29.0)),
        pixels_per_stud=float(metrics.get("pixels_per_stud", 72.4)),
        render_note="rest pose, rendered from the built .blend",
    )
    data.checklist = build_checklist(data, glow_note)
    return data


def guardian_sheet_data(spec: dict, metrics: dict, clips: list[ClipInfo], asset_row: dict | None,
                        source: str) -> SheetData:
    gid = spec["id"]
    zone = int(spec.get("zone", 1))
    kind = spec.get("kind", "")
    used = set(metrics.get("used_materials", []))
    colors = spec.get("colors") or {}
    accent = colors.get("trim", "#F2C14E")
    height = float(spec.get("height", 7.0))
    glow_parts = {
        "newsstand": ["news badge, cuff rings, eye lights, shoulder rims, soles"],
        "hallway": ["lime lenses, pompadour streak, sword edge, crest gem, cuffs, soles"],
        "courier": ["visor, shin lines, delivery-box strip, right forearm plate, cuffs"],
        "noble": ["ice-blue chest gem, V lines, cuff rings, all-seeing eyes"],
        "warden": ["eye slits, core diamonds, shield emblem, shin lines, cuffs"],
        "shadow": ["visor slit, core, V lines, mantle hems, sword edge, cuffs"],
    }.get(kind, ["glow faces"])
    glow_note = f"Glow: only the {', '.join(glow_parts)} emit ({colors.get('glow', '#35D6FF')}); check them in zone light."
    dos, donts = guardian_dos_donts(spec, glow_parts, used)
    mismatches = guardian_mismatches(spec, used, metrics, asset_row)
    data = SheetData(
        card_id=gid,
        kind="guardian",
        name=spec.get("name", gid),
        badge=f"GUARDIAN - ZONE {zone}",
        accent=accent,
        what_it_is=f"Zone {zone} guardian for {spec.get('manhwa', '')} - {spec.get('title', '')}",
        purpose=(f"Guards the zone {zone} nest in {spec.get('zoneName', 'its zone')}; it plays idle, walk and run, "
                 "with no attack clips."),
        model_ref=str((asset_row or {}).get("modelAssetId", "")),
        source=source,
        palette=guardian_palette(spec, used),
        height_studs=height,
        height_measured=float(metrics.get("height_studs", height)),
        shoulder_width=float(metrics.get("shoulder_width_studs", 0.0)),
        head_size=tuple(float(v) for v in metrics.get("head_size_studs", (0, 0, 0))),
        parts=int(metrics.get("parts", 16)),
        joints=int(metrics.get("joints", 15)),
        triangles=int(metrics.get("triangles", 0)),
        clips=clips,
        dos=dos,
        donts=donts,
        mismatches=mismatches,
        ground_y_px=float(metrics.get("ground_y_px", 391.0)),
        top_y_px=float(metrics.get("top_y_px", 29.0)),
        pixels_per_stud=float(metrics.get("pixels_per_stud", 51.85)),
        render_note="rest pose, rendered from the built .blend",
    )
    data.checklist = build_checklist(data, glow_note)
    return data
