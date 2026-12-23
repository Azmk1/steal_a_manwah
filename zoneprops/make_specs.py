#!/usr/bin/env python3
"""Design table for the 27 zone props: writes zoneprops/specs/<id>.json.

Run from the repo root: python3 zoneprops/make_specs.py

Models:
  6 zone entry signs   zone_sign_p1 .. zone_sign_p6   (one frame shape, per-zone accent colour)
  18 street props      bin_p1..p6, bench_p1..p6, planter_p1..p6   (under 900 triangles each)
  2 market props       market_crate_stack, market_sandwich_board
  1 base floor emblem  safe_zone_emblem               (flat plate, 10 studs wide, shield shape)
"""
import json
from pathlib import Path

HERE = Path(__file__).resolve().parent
SPECS = HERE / "specs"

# Per-zone colour set. `accent` is the zone accent colour from the brief:
# p1 warm orange, p2 cyan, p3 lime, p4 deep violet, p5 teal, p6 red.
ZONES = [
    {
        "zone": 1, "zoneId": "p1", "manhwa": "The Sound of Your Heart", "prose": "warm orange",
        "accent": "#FF8A2B", "accent_dark": "#C25E12", "accent_light": "#FFB46B",
        "second": "#FFD24A", "second_prose": "sunny yellow", "second_dark": "#B9861C",
        "dark": "#1B2A4A", "dark2": "#101827",
        "leaf": "#3F9B4A", "leaf_dark": "#2A6E36", "leaf_light": "#68BE5E",
        "flower": "#FFD24A", "flower2": "#FFF1D6",
        "floor": "#4C8FE8", "backdrop": "#12346E",
        "locale": "Newsstand Alley",
    },
    {
        "zone": 2, "zoneId": "p2", "manhwa": "Lookism", "prose": "cyan",
        "accent": "#00D4FF", "accent_dark": "#0B84A8", "accent_light": "#7FE9FF",
        "second": "#F2F7FF", "second_prose": "clean white", "second_dark": "#9FB4CC",
        "dark": "#1E2A52", "dark2": "#131B38",
        "leaf": "#2F8F5B", "leaf_dark": "#1F6842", "leaf_light": "#55B77E",
        "flower": "#E0415A", "flower2": "#FFE9EC",
        "floor": "#805CE0", "backdrop": "#4C2A96",
        "locale": "Bookstore Row",
    },
    {
        "zone": 3, "zoneId": "p3", "manhwa": "Wind Breaker", "prose": "lime",
        "accent": "#C8F53A", "accent_dark": "#7FA31C", "accent_light": "#E3FF8A",
        "second": "#FF6A3D", "second_prose": "coral", "second_dark": "#B8431F",
        "dark": "#18294A", "dark2": "#0E1A33",
        "leaf": "#6FBF3A", "leaf_dark": "#4A8A26", "leaf_light": "#A6E05C",
        "flower": "#FF6A3D", "flower2": "#FFF4D6",
        "floor": "#30A684", "backdrop": "#0C685A",
        "locale": "Print House",
    },
    {
        "zone": 4, "zoneId": "p4", "manhwa": "Noblesse", "prose": "deep violet",
        "accent": "#5B33D6", "accent_dark": "#3A1E96", "accent_light": "#9A7CFF",
        "second": "#E8C15A", "second_prose": "gold", "second_dark": "#A67C28",
        "dark": "#161C40", "dark2": "#10152F",
        "leaf": "#3D6B5A", "leaf_dark": "#294A3E", "leaf_light": "#5E947E",
        "flower": "#9A7CFF", "flower2": "#E8C15A",
        "floor": "#FFA246", "backdrop": "#16244A",
        "locale": "Webtoon Studio",
    },
    {
        "zone": 5, "zoneId": "p5", "manhwa": "Tower of God", "prose": "teal",
        "accent": "#14C7B0", "accent_dark": "#0B8378", "accent_light": "#72EADB",
        "second": "#FFC94A", "second_prose": "amber", "second_dark": "#B9861C",
        "dark": "#3E3B58", "dark2": "#24213A",
        "leaf": "#1E8F7A", "leaf_dark": "#16695A", "leaf_light": "#46B8A2",
        "flower": "#FFC94A", "flower2": "#EAFBF7",
        "floor": "#CEB2FF", "backdrop": "#8462CC",
        "locale": "Archive Tower",
    },
    {
        "zone": 6, "zoneId": "p6", "manhwa": "Solo Leveling", "prose": "red",
        "accent": "#F0384B", "accent_dark": "#A81E30", "accent_light": "#FF8A96",
        "second": "#8B4DFF", "second_prose": "violet", "second_dark": "#4B2FA8",
        "dark": "#1E1A38", "dark2": "#141128",
        "leaf": "#3D5A55", "leaf_dark": "#283E3B", "leaf_light": "#5F847D",
        "flower": "#F0384B", "flower2": "#D9C4FF",
        "floor": "#B03050", "backdrop": "#58142A",
        "locale": "Finale Spire",
    },
]

# Shared sign frame colours (the same navy frame on all six signs so the set reads as one family).
SIGN_FRAME = {
    "body": "#1B2438", "body_dark": "#101827", "body_light": "#2C3A58",
    "trim": "#5B6C8C", "trim_dark": "#2E3B56", "accent": "#FFD24A",
    "screen": "#0B1322", "metal": "#C9D4E3", "dark": "#0C1220",
}

# Sign panel contract (identical on all six zone signs).
SIGN_PANEL = {
    "part": "Panel", "size": [3.6, 2.1, 0.14], "center": [0.0, 3.98, -0.345],
    "frontFace": "Front (-Z)", "surfaceSize": [3.6, 2.1],
}
SIGN_SIZE = {"width": 4.40, "depth": 1.36, "height": 5.73}
SIGN_BUDGET = 2000
STREET_BUDGET = {"bin": 600, "bench": 800, "planter": 750}

MARKET_COLORS = {
    "crate": {
        "floor": "#B98A5A", "backdrop": "#3A2A1C",
        "wood": "#A9744A", "wood_dark": "#6E4A2E", "wood_light": "#C99562",
        "paper": "#FFF8E6", "fabric_red": "#E84A5F", "fabric_cream": "#FFF4DC",
        "cover_red": "#E84A5F", "dark": "#2A1C12",
    },
    "sandwich": {
        "floor": "#B98A5A", "backdrop": "#2A2030",
        "body": "#1C2A48", "body_dark": "#111B33", "body_light": "#2C3E66",
        "trim": "#3E5588", "trim_dark": "#24345A", "screen": "#061022",
        "accent": "#FFD24A", "glow": "#00D4FF", "glow2": "#7FE9FF", "dark": "#0C1220",
    },
    "emblem": {
        "floor": "#6E7B94", "backdrop": "#16233B",
        "body": "#1B2742", "body_dark": "#0F1930", "trim": "#2C7FA8",
        "accent": "#FFD24A", "glow": "#00D4FF", "glow2": "#7FE9FF", "dark": "#0B1322",
    },
}


def swatches(pairs):
    """Swatch list from (hex, role, note) tuples; repeated hexes merge their roles and notes."""
    out = []
    index = {}
    for hexcolor, role, note in pairs:
        key = hexcolor.upper()
        if key in index:
            cur = out[index[key]]
            if role not in cur["roles"]:
                cur["roles"].append(role)
            if note not in cur["notes"]:
                cur["notes"].append(note)
        else:
            index[key] = len(out)
            out.append({"hex": hexcolor, "roles": [role], "notes": [note]})
    merged = []
    for item in out:
        merged.append({
            "hex": item["hex"],
            "role": " + ".join(item["roles"]),
            "note": "; ".join(item["notes"]),
        })
    return merged[:6]


# ============================ zone entry signs ============================
def zone_sign_spec(z):
    zid = z["zoneId"]
    mid = f"zone_sign_{zid}"
    colors = dict(SIGN_FRAME)
    colors.update({
        "glow": z["accent"], "glow2": z["accent_light"],
        "floor": z["floor"], "backdrop": z["backdrop"],
    })

    return {
        "id": mid,
        "kind": "zone_sign",
        "group": "zone_sign",
        "zone": z["zone"], "zoneId": zid, "pack": zid,
        "manhwa": z["manhwa"], "accentName": z["prose"], "accent": z["accent"],
        "name": f"Zone {z['zone']} Entry Sign - {z['manhwa']}",
        "title": (f"Sturdy shared navy sign frame {SIGN_SIZE['height']} studs tall with a blank dark Panel "
                  f"(3.6 x 2.1 studs) and {z['prose']} Neon accent strips"),
        "design": (
            f"Zone {z['zone']} ({z['manhwa']}, {z['locale']}) entry sign. One shared frame shape for all six "
            "zones: wide navy foot (3.90 x 1.30 studs) with a step and a square post, a 4.40 x 2.96 stud navy "
            "frame board, a steel bezel, a blank dark Panel 3.60 x 2.10 studs on the front, a dark header cap "
            "with a gold crest diamond, gold foot caps, and three Neon accent strips (top bar and both side "
            f"rails) in the zone accent colour {z['accent']} ({z['prose']}). Only the palette changes between "
            "the six signs; geometry, part names and sizes are identical."),
        "sizeStuds": dict(SIGN_SIZE),
        "triBudget": SIGN_BUDGET,
        "panel": dict(SIGN_PANEL),
        "origin": "ground centre: y = 0 is the floor, sign panel faces -Z",
        "placement": (f"lane {z['zone']} entry, at the lane edge with the sign back toward the lane wall: "
                      "footprint 3.90 x 1.30 studs, the road stays clear"),
        "previewDir": [0.78, 1.42, 0.40],
        "glowEmission": {"glow": 0.8, "glow2": 0.8},
        "colors": colors,
        "accent": z["accent"],
        "palette": swatches([
            (z["accent"], "Neon accent", f"AccentStripTop, AccentStrip_L, AccentStrip_R - zone {z['zone']} {z['prose']}"),
            (SIGN_FRAME["body"], "frame body", "Frame board and Base post"),
            (SIGN_FRAME["body_dark"], "frame dark", "Base foot, SignHeader cap"),
            (SIGN_FRAME["trim"], "bezel", "FrameBezel around the panel"),
            (SIGN_FRAME["screen"], "blank panel", "Panel - dark, not Neon; the game writes the title here"),
            (SIGN_FRAME["accent"], "gold accent", "CrestDiamond and FootCap_L/R"),
        ]),
        "dos": [
            "Keep the shared frame shape, part names and sizes; only the accent colour changes per zone.",
            "Write the zone title as plain text on a SurfaceGui on Panel (front face -Z, 3.6 x 2.1 studs).",
            "Place it at the lane edge with the back toward the lane wall so the road stays clear.",
        ],
        "donts": [
            "Don't bake the title, a logo or manhwa cover art into the mesh or a texture.",
            "Don't make Panel Neon or bright; the game writes light text on the dark blank panel.",
            "Don't put Neon on the frame, bezel, post or crest; only AccentStrip* parts are Neon.",
        ],
        "checklist": [
            "Base sits on the floor at y = 0; every part connects to Base",
            "Panel is a separate flat part, 3.60 x 2.10 studs, front face -Z, not Neon",
            "Frame shape, part names and sizes match the other five zone signs",
            "Height 5.73 studs, inside the 5 to 7 stud window",
            "Neon appears only on AccentStripTop, AccentStrip_L and AccentStrip_R",
            f"Triangles within the {SIGN_BUDGET:,} budget; every primitive has COLOR_0 vertex colours",
        ],
    }


# ============================ street props ============================
def bin_spec(z):
    zid = z["zoneId"]
    mid = f"bin_{zid}"
    colors = {
        "floor": z["floor"], "backdrop": z["backdrop"],
        "body": z["accent"], "body_dark": z["dark"], "body_light": z["accent_light"],
        "trim": z["second"], "trim_dark": z["accent_dark"], "dark": "#0C1220",
        "glow": z["accent"], "glow2": z["accent_light"], "metal": "#C9D4E3",
    }
    return {
        "id": mid, "kind": "bin", "group": "street_prop", "prop": "bin",
        "zone": z["zone"], "zoneId": zid, "pack": zid, "manhwa": z["manhwa"],
        "accent": z["accent"],
        "name": f"Zone {z['zone']} Street Bin - {z['manhwa']}",
        "title": (f"Small 12-sided street bin 2.42 studs tall in the zone {z['zone']} colour set "
                  f"({z['prose']} body, {z['second_prose']} band, Neon accent ring)"),
        "design": (
            f"Zone {z['zone']} street bin. Low-poly 12-sided drum ({z['prose']} body) on a dark round foot, "
            f"accent-dark low band, {z['second_prose']} high band, dark overhanging rim, 12-sided lid frustum "
            "with a small top knob, a dark slot plate on the front (-Z), and one Neon accent ring strip "
            f"({z['accent']}, {z['prose']}) around the drum. Sits flat on its foot at y = 0."),
        "sizeStuds": {"width": 1.42, "depth": 1.42, "height": 2.42},
        "triBudget": STREET_BUDGET["bin"],
        "origin": "ground centre: y = 0 is the floor, slot plate faces -Z",
        "placement": "lane edge next to lamps and stalls; footprint 1.42 x 1.42 studs, clear of the road",
        "previewDir": [0.80, 1.42, 0.50],
        "glowEmission": {"glow": 0.8, "glow2": 0.8},
        "colors": colors,
        "palette": swatches([
            (z["accent"], "Neon accent + body", "BinAccent ring is Neon; Base drum is painted the same zone colour"),
            (z["second"], "trim", "BinBandHigh and BinKnob"),
            (z["accent_dark"], "trim dark", "BinBandLow and BinRim"),
            (z["dark"], "dark", "Base foot and BinLid"),
            ("#0C1220", "slot", "BinSlot front plate"),
        ]),
        "dos": [
            "Place at the lane edge beside a lamp post or stall, slot plate facing the walkway (-Z).",
            f"Keep the zone {z['zone']} colour set: {z['prose']} drum, {z['second_prose']} band, dark lid.",
            "Keep it under 900 triangles; the 12-sided drum and lid are the whole shape.",
        ],
        "donts": [
            "Don't use smooth 32-sided cylinders or rounded bevels that push it over 900 triangles.",
            "Don't add Neon anywhere except the thin BinAccent ring.",
            "Don't make it taller than a player's waist or wider than 1.5 studs; lanes stay clear.",
        ],
        "checklist": [
            "Base (foot + drum) sits on the floor at y = 0; every part connects to Base",
            "Under 900 triangles and within the 600 triangle budget",
            "Neon only on BinAccent; dark slot plate on the front (-Z)",
            "No part thinner than 0.14 studs or more than 2.42 studs high",
            "12-sided cylinders, smooth = false; COLOR_0 vertex colours on every face",
            f"Zone {z['zone']} colours match the spec palette hex codes",
        ],
    }


def bench_spec(z):
    zid = z["zoneId"]
    mid = f"bench_{zid}"
    colors = {
        "floor": z["floor"], "backdrop": z["backdrop"],
        "body": z["accent"], "body_dark": z["dark"], "body_light": z["accent_light"],
        "trim": z["second"], "trim_dark": z["accent_dark"], "dark": z["dark2"],
        "glow": z["accent"], "glow2": z["accent_light"], "metal": "#C9D4E3",
    }
    return {
        "id": mid, "kind": "bench", "group": "street_prop", "prop": "bench",
        "zone": z["zone"], "zoneId": zid, "pack": zid, "manhwa": z["manhwa"],
        "accent": z["accent"],
        "name": f"Zone {z['zone']} Street Bench - {z['manhwa']}",
        "title": (f"Two-seat street bench 3.60 studs wide and 1.97 tall in the zone {z['zone']} colour set "
                  f"({z['prose']} seat and backrest, {z['second_prose']} foot caps, Neon accent strips)"),
        "design": (
            f"Zone {z['zone']} street bench. Dark ground beam (3.10 x 1.10 studs) on the floor, two "
            f"{z['prose']} legs, a {z['prose']} seat slab with a centre armrest divider, a lighter-tone backrest "
            "held by two dark posts, accent-coloured foot caps on the beam ends, and two Neon accent strips "
            f"({z['accent']}, {z['prose']}): one on the front edge of the seat and one across the backrest."),
        "sizeStuds": {"width": 3.60, "depth": 1.30, "height": 1.97},
        "triBudget": STREET_BUDGET["bench"],
        "origin": "ground centre: y = 0 is the floor, seat front faces -Z",
        "placement": "lane edge parallel to the road, seat front facing the walkway (-Z); 3.60 x 1.30 studs",
        "previewDir": [0.80, 1.42, 0.50],
        "glowEmission": {"glow": 0.8, "glow2": 0.8},
        "colors": colors,
        "palette": swatches([
            (z["accent"], "Neon accent + seat", "BenchAccent_Seat and BenchAccent_Back are Neon; Seat and Leg_L/R use the same zone colour"),
            (z["accent_light"], "backrest", "Backrest panel (lighter tint of the zone accent)"),
            (z["second"], "trim", "FootCap_L/R at the beam ends"),
            (z["accent_dark"], "trim dark", "BenchDivider armrest"),
            (z["dark"], "base dark", "Base ground beam and BackPost_L/R"),
        ]),
        "dos": [
            "Place it parallel to the lane edge with the seat front facing the walkway (-Z).",
            f"Keep the zone {z['zone']} set: {z['prose']} seat and legs, {z['second_prose']} end caps, dark beam.",
            "Keep it under 900 triangles: one bevel segment per box, no cylinders.",
        ],
        "donts": [
            "Don't block the road: depth stays at 1.30 studs and width at 3.60 studs.",
            "Don't put Neon on the seat, backrest or legs; only BenchAccent_Seat and BenchAccent_Back are Neon.",
            "Don't use 2-segment bevels on every box; that doubles the triangle count past 900.",
        ],
        "checklist": [
            "Base ground beam sits on the floor at y = 0; every part connects to Base",
            "Under 900 triangles and within the 800 triangle budget",
            "Neon only on BenchAccent_Seat (seat front edge) and BenchAccent_Back (backrest strip)",
            "Seat top about 1.3 studs high, backrest top 1.97 studs; player-scale check",
            "Legs and back posts are solid boxes, no thin unanchored pieces",
            f"Zone {z['zone']} colours match the spec palette hex codes",
        ],
    }


def planter_spec(z):
    zid = z["zoneId"]
    mid = f"planter_{zid}"
    colors = {
        "floor": z["floor"], "backdrop": z["backdrop"],
        "body": z["second"], "body_dark": z["dark2"], "body_light": z["accent_light"],
        "trim": z["accent"], "trim_dark": z["accent_dark"],
        "soil": "#3A2A20", "leaf": z["leaf"], "leaf_dark": z["leaf_dark"], "leaf_light": z["leaf_light"],
        "flower": z["flower"], "flower2": z["flower2"],
        "glow": z["accent"], "glow2": z["accent_light"], "dark": "#0C1220",
    }
    return {
        "id": mid, "kind": "planter", "group": "street_prop", "prop": "planter",
        "zone": z["zone"], "zoneId": zid, "pack": zid, "manhwa": z["manhwa"],
        "accent": z["accent"],
        "name": f"Zone {z['zone']} Street Planter - {z['manhwa']}",
        "title": (f"Square street planter with a low-poly shrub 2.6 studs tall in the zone {z['zone']} colour set "
                  f"({z['second_prose']} box, {z['prose']} rim and Neon belt, zone-tinted leaves and flowers)"),
        "design": (
            f"Zone {z['zone']} street planter. Dark foot slab (2.44 x 2.44 studs) on the floor, a "
            f"{z['second_prose']} square planter box, a {z['prose']} overhanging rim, dark soil, a low-poly "
            "shrub of three 8-sided leaf spheres in the zone leaf greens, five small 6-sided flowers, and one "
            f"Neon accent belt ({z['accent']}, {z['prose']}) around the box."),
        "sizeStuds": {"width": 2.44, "depth": 2.44, "height": 2.57},
        "triBudget": STREET_BUDGET["planter"],
        "origin": "ground centre: y = 0 is the floor, no front or back (symmetric)",
        "placement": "lane edge or beside a bench; footprint 2.44 x 2.44 studs, clear of the road",
        "previewDir": [0.80, 1.42, 0.50],
        "glowEmission": {"glow": 0.8, "glow2": 0.8},
        "colors": colors,
        "palette": swatches([
            (z["second"], "planter box", "Base planter box body"),
            (z["accent"], "Neon accent + rim", "PlanterAccent belt is Neon; PlanterRim uses the same zone colour"),
            ("#3A2A20", "soil", "Soil top inside the rim"),
            (z["leaf"], "leaf", "Shrub centre sphere; darker and lighter tones on the side spheres"),
            (z["flower"], "flowers", "Flower heads; second flower colour is the zone light tint"),
            (z["dark2"], "base dark", "Base foot slab"),
        ]),
        "dos": [
            "Place it at the lane edge or beside a bench; it is symmetric, so any rotation works.",
            f"Keep the zone {z['zone']} set: {z['second_prose']} box, {z['prose']} rim and Neon belt, zone flowers.",
            "Keep the shrub low-poly: 8-sided, 5-ring spheres; stay under 900 triangles.",
        ],
        "donts": [
            "Don't use 16- or 18-sided spheres; three of them would blow the 900 triangle limit.",
            "Don't put Neon on the leaves, flowers or box; only the PlanterAccent belt is Neon.",
            "Don't make the box wider than 2.5 studs or leave the shrub floating above the soil.",
        ],
        "checklist": [
            "Base (foot + box) sits on the floor at y = 0; every part connects to Base",
            "Under 900 triangles and within the 750 triangle budget",
            "Neon only on PlanterAccent belt; rim, soil and shrub are not Neon",
            "Shrub bottom overlaps the soil top; no floating flowers",
            "Sphere segment counts: shrub 8x5, flowers 6x3; smooth = true",
            f"Zone {z['zone']} colours match the spec palette hex codes",
        ],
    }


# ============================ market props and base emblem ============================
def crate_spec():
    return {
        "id": "market_crate_stack", "kind": "crate_stack", "group": "market_prop", "zone": 0, "zoneId": "base",
        "name": "Market Crate Stack",
        "title": "Three wooden market crates stacked 2.78 studs tall with dark bands, a paper label and a red book on top",
        "design": (
            "Base market crate stack. Two dark skids on the floor, a big wooden crate (2.30 studs cube) in Base "
            "with two dark bands and a paper label on the front (-Z), a lighter wooden crate on top left with a "
            "dark band and a red strap, a narrow crate on the right of the big crate with a cream band, and a "
            "small red book on top. No Neon parts; market wood and paper colours only."),
        "sizeStuds": {"width": 2.46, "depth": 2.43, "height": 2.78},
        "triBudget": 800,
        "origin": "ground centre: y = 0 is the floor, paper label faces -Z",
        "placement": "base market stall row, behind or beside the manhwa stall; footprint 2.38 x 2.40 studs",
        "previewDir": [0.80, 1.42, 0.50],
        "colors": MARKET_COLORS["crate"],
        "accent": "#E84A5F",
        "palette": swatches([
            ("#A9744A", "wood", "Base bottom crate, CrateC"),
            ("#C99562", "wood light", "CrateB top-left crate"),
            ("#6E4A2E", "wood dark", "Base skids, crate bands"),
            ("#FFF8E6", "paper", "CrateA_Label front plate"),
            ("#E84A5F", "red", "CrateB strap and CrateTopBook"),
            ("#FFF4DC", "cream", "CrateC_Band"),
        ]),
        "dos": [
            "Place it against a stall or wall behind the counter line so the lane stays clear.",
            "Keep it low (2.78 studs) so players can see over it and it reads as cover, not a wall.",
            "Keep one bevel segment per box; the whole stack stays under 800 triangles.",
        ],
        "donts": [
            "Don't make the top crates float: each crate overlaps the one below by at least 0.04 studs.",
            "Don't add Neon; crates are plain market wood and paper.",
            "Don't use real manhwa titles or cover art on the paper label.",
        ],
        "checklist": [
            "Base (skids + bottom crate) sits on the floor at y = 0; every part connects to Base",
            "CrateB, CrateC and CrateTopBook each overlap the part below them",
            "No Neon parts; 6 palette colours as listed",
            "Within the 800 triangle budget",
            "Paper label on the front (-Z), flush with the crate face",
            "COLOR_0 vertex colours on every primitive",
        ],
    }


def sandwich_spec():
    panel = {
        "part": "Panel", "size": [2.5, 2.3, 0.14], "center": [0.0, 1.89, -0.755],
        "frontFace": "Front (-Z, tilted 10 deg back)", "surfaceSize": [2.5, 2.3],
    }
    return {
        "id": "market_sandwich_board", "kind": "sandwich_board", "group": "market_prop", "zone": 0, "zoneId": "base",
        "name": "Market Sandwich Board Sign",
        "title": "A-frame sidewalk sign 3.66 studs tall with a blank front Panel (2.5 x 2.3 studs) and cyan Neon accent strips",
        "design": (
            "Base market sandwich board. Dark plinth (3.10 x 2.40 studs) with a step on the floor, two tilted "
            "A-frame boards meeting under a top hinge, a steel bezel and a blank dark Panel (2.50 x 2.30 studs, "
            "tilted 10 degrees, front face -Z) for the game to fill with text, and two cyan Neon accent strips: "
            "one on the top hinge and one on the plinth front."),
        "sizeStuds": {"width": 3.14, "depth": 2.47, "height": 3.66},
        "triBudget": 700,
        "panel": panel,
        "origin": "ground centre: y = 0 is the floor, blank Panel faces -Z",
        "placement": "base market entrance, beside the stall row with the Panel facing the walkway (-Z)",
        "previewDir": [0.78, 1.42, 0.42],
        "glowEmission": {"glow": 0.8, "glow2": 0.8},
        "colors": MARKET_COLORS["sandwich"],
        "accent": "#00D4FF",
        "palette": swatches([
            ("#00D4FF", "Neon accent", "AccentStripTop on TopHinge, AccentStripBase on the Base plinth front"),
            ("#1C2A48", "board body", "BoardFront and Base step"),
            ("#111B33", "board dark", "BoardBack and Base plinth"),
            ("#2C3E66", "hinge", "TopHinge cap"),
            ("#3E5588", "bezel", "PanelBezel around Panel"),
            ("#061022", "blank panel", "Panel - dark, not Neon; the game writes text here"),
        ]),
        "dos": [
            "Write the sign text as plain text on a SurfaceGui on Panel (front face, 2.5 x 2.3 studs).",
            "Place it at the market entrance with the Panel facing the walkway (-Z).",
            "Keep the A-frame solid on its plinth so it cannot look thin or float.",
        ],
        "donts": [
            "Don't bake text, prices or cover art into Panel; keep it a blank dark part.",
            "Don't make Panel Neon or smaller than 2 x 1 studs; 2.5 x 2.3 studs is the minimum here.",
            "Don't put Neon on the boards or hinge cap; only AccentStripTop and AccentStripBase are Neon.",
        ],
        "checklist": [
            "Base (plinth + step) sits on the floor at y = 0; every part connects to Base",
            "Panel is a separate flat part, 2.50 x 2.30 studs, tilted with BoardFront, not Neon",
            "Neon only on AccentStripTop (hinge) and AccentStripBase (plinth front)",
            "Height 3.66 studs; footprint 3.14 x 2.40 studs",
            "Within the 700 triangle budget",
            "COLOR_0 vertex colours on every primitive",
        ],
    }


def emblem_spec():
    return {
        "id": "safe_zone_emblem", "kind": "safe_zone_emblem", "group": "base_floor", "zone": 0, "zoneId": "base",
        "name": "Safe Zone Floor Emblem",
        "title": "Flat shield-shaped floor plate 10.0 studs wide and 0.62 studs tall with a cyan Neon shield outline and a gold shield core",
        "design": (
            "Base entrance safe zone floor emblem. A flat shield plate 10.0 studs wide (top edge 10.0 studs, "
            "shoulders at z about 0.5, tip at z about 5.8) and 0.24 studs thick in navy on the floor, a steel-cyan "
            "trim shield at 0.90 scale, a dark field shield at 0.78 scale, a cyan Neon shield outline (three "
            "narrow strips: top bar and two angled V bars) at 0.62 scale, and a small gold shield core at 0.30 "
            "scale. Walkable flat plate: no part sticks up more than 0.62 studs."),
        "sizeStuds": {"width": 10.0, "depth": 10.74, "height": 0.62},
        "triBudget": 900,
        "origin": "ground centre: y = 0 is the floor, shield top edge points -Z (toward the gate), tip points +Z",
        "placement": "base entrance floor at the safe zone line (GameConfig.SafeZoneZ = 380), shield top toward the gate",
        "previewDir": [0.62, 1.30, 0.90],
        "sheetElevation": 52,
        "glowEmission": {"glow": 0.8, "glow2": 0.8},
        "colors": MARKET_COLORS["emblem"],
        "accent": "#00D4FF",
        "palette": swatches([
            ("#1B2742", "outer plate", "Base - navy shield plate on the floor"),
            ("#2C7FA8", "ring", "ShieldTrim - steel-cyan shield at 0.90 scale"),
            ("#0F1930", "field", "ShieldField - dark inner shield at 0.78 scale"),
            ("#00D4FF", "Neon accent", "EmblemGlow - Neon shield outline of three narrow strips"),
            ("#FFD24A", "core", "EmblemCore - small gold shield at 0.30 scale"),
        ]),
        "dos": [
            "Lay it flat on the base entrance floor at SafeZoneZ = 380 with the shield top toward the gate (-Z).",
            "Keep the outer plate exactly 10.0 studs wide so it matches the lane width mark.",
            "Anchor every part to Base; the whole emblem is at most 0.62 studs tall, so players walk over it.",
        ],
        "donts": [
            "Don't make it a tall sign or add posts; it is a flat floor plate, not an obstacle.",
            "Don't fill the whole shield with Neon; only the three EmblemGlow outline strips are Neon.",
            "Don't scale it past 10 studs wide or make the plate thinner than 0.14 studs.",
        ],
        "checklist": [
            "Base outer shield plate sits on the floor at y = 0; every part connects to Base",
            "Overall width is 10.00 studs (9.95 to 10.05 accepted) and height is at most 0.70 studs",
            "Shield silhouette: straight 10-stud top edge, shoulders, angled V to the tip",
            "Neon only on EmblemGlow outline strips; core is gold, not Neon",
            "Within the 900 triangle budget",
            "COLOR_0 vertex colours on every primitive",
        ],
    }


def main():
    SPECS.mkdir(parents=True, exist_ok=True)
    specs = []
    for z in ZONES:
        specs.append(zone_sign_spec(z))
    for z in ZONES:
        specs.append(bin_spec(z))
    for z in ZONES:
        specs.append(bench_spec(z))
    for z in ZONES:
        specs.append(planter_spec(z))
    specs.append(crate_spec())
    specs.append(sandwich_spec())
    specs.append(emblem_spec())
    for spec in specs:
        (SPECS / f"{spec['id']}.json").write_text(json.dumps(spec, indent=2) + "\n", encoding="utf-8")
    print(f"WROTE {len(specs)} specs to {SPECS}")


if __name__ == "__main__":
    main()
