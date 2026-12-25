#!/usr/bin/env python3
"""build_spec.py: Terrain Ground Pass (0.78.0) design table -> terrain_spec.json.

One source of truth for the terrain pass. Everything else reads terrain_spec.json:
  - apply_terrain_v78.luau  (builds the parts in Place1.rbxl later, publisher chat only)
  - render_terrain.py       (top-down map, six ground-level shots, contact sheets)
  - gen_textures.py         (texture list: file names, reserved upload names)
  - part_table.md / report.json (part and triangle tables)

Run from the repo root or from terrain_v78/:
    python3 terrain_v78/build_spec.py

Nothing here edits Place1.rbxl. Layout facts are read from the 0.76.0 place dump
(devtools/extracted/ReplicatedStorage.ZoneArtCatalog.luau and the saved part scan):
lane centre x = -183.5, lane floor top y = 16.2, road half width 17, lane length 198,
zone gate z = 366, 166, -34, -234, -434, -634. The new ground keeps every walkable
top at the same height (apron 16.2, road 16.22) so movement, raycasts and the map
proof do not change.
"""

from __future__ import annotations

import json
from pathlib import Path

VERSION = "0.78.0"
GROUP_ID = "5809182"
CX = -183.5
LANE_TOP = 16.2
ROAD_W = 34.0
LANE_W = 162.0
LANE_D = 198.0
RUNTIME_PARTS = 893
WORKSPACE_PARTS_BEFORE = 2026
TRI_PER_BOX = 12  # every new ground part is a Block Part = 12 triangles

# Locked zone table. Accents never change.
#   base_target / road_target: final look colour of the tinted detail textures
#   path_fallback / curb_fallback / rubble: plain Part colours when a texture id is not filled yet
#   manhole: (x offset from lane centre in studs, z offset from gate in studs)
ZONES = [
    dict(
        id="p1", zone=1, name="Newsstand Alley", title="The Sound of Your Heart", identity="Awning Street",
        accent="#FF8A2B", second="#FFD24A", gate=366, lane="Lane_p1_Newsstand_Alley",
        base_target="#2E2B40", road_target="#3A3648", curb_fallback="#3E4564",
        path_fallback="#2A1F30", manhole=(-7.1, -92), manhole_side="left",
        rubble=("#6B6A82", "#585770", "#7C7B96"),
        path="awning stripes: orange #FF8A2B and sunny yellow #FFD24A on a dark plum channel",
        cracks="warm hairline cracks across the apron slabs and three trunk cracks on the road",
    ),
    dict(
        id="p2", zone=2, name="Bookstore Row", title="Lookism", identity="Crosswalk Hall",
        accent="#00D4FF", second="#F2F7FF", gate=166, lane="Lane_p2_Bookstore_Row",
        base_target="#27304F", road_target="#303C5E", curb_fallback="#3B4A6E",
        path_fallback="#0B4C70", manhole=(7.1, -122), manhole_side="right",
        rubble=("#6A748C", "#566078", "#7C879F"),
        path="cyan runner #00D4FF with white dashed centre line and white chevrons",
        cracks="cool blue hairline cracks and a crosswalk grid on the apron",
    ),
    dict(
        id="p3", zone=3, name="Print House", title="Wind Breaker", identity="Print Floor",
        accent="#C8F53A", second="#FF6A3D", gate=-34, lane="Lane_p3_Print_House",
        base_target="#20343D", road_target="#2A4049", curb_fallback="#36505A",
        path_fallback="#16262C", manhole=(-7.1, -148), manhole_side="left",
        rubble=("#66797F", "#53656B", "#7A8D93"),
        path="registration plates alternating lime #C8F53A and coral #FF6A3D with halftone dots and crop marks",
        cracks="ink-dark cracks and print roller seams on the apron",
    ),
    dict(
        id="p4", zone=4, name="Webtoon Studio", title="Noblesse", identity="Carpet Gallery",
        accent="#5B33D6", second="#E8C15A", gate=-234, lane="Lane_p4_Webtoon_Studio",
        base_target="#251F4E", road_target="#322B62", curb_fallback="#403A76",
        path_fallback="#2A1680", manhole=(7.1, -88), manhole_side="right",
        rubble=("#6E6A8F", "#5A567A", "#827EA3"),
        path="violet carpet #5B33D6 with gold #E8C15A double border and diamond weave",
        cracks="violet-grey hairline cracks and marble veins on the apron",
    ),
    dict(
        id="p5", zone=5, name="Archive Tower", title="Tower of God", identity="Flagstone Terraces",
        accent="#14C7B0", second="#FFC94A", gate=-434, lane="Lane_p5_Archive_Tower",
        base_target="#252E40", road_target="#303A4E", curb_fallback="#3C4A60",
        path_fallback="#0E4E48", manhole=(-7.1, -110), manhole_side="left",
        rubble=("#66738A", "#545F76", "#7A879E"),
        path="flagstone runner: teal #14C7B0 and dark slate stones with bevels",
        cracks="stone joint cracks and moss-dark seams on the apron",
    ),
    dict(
        id="p6", zone=6, name="Finale Spire", title="Solo Leveling", identity="Rift Walk",
        accent="#F0384B", second="#8B4DFF", gate=-634, lane="Lane_p6_Finale_Spire",
        base_target="#1B172B", road_target="#261F3C", curb_fallback="#34304E",
        path_fallback="#141128", manhole=(7.1, -96), manhole_side="right",
        rubble=("#5F5A7A", "#4B4666", "#716C8C"),
        path="obsidian #141128 strip with violet #8B4DFF fissures and crimson #F0384B rune bars",
        cracks="glowing-free obsidian fissures and hairline cracks on the apron",
    ),
]

# Old ground/treatment parts removed per zone (owner-approved replacement list).
# BuriedRubble is removed as a folder (11 parts: CardRubble_1..8 + CardShard_1..3).
OLD_TREATMENT_REMOVE = {
    "p1": ["AccentLine_L", "AccentLine_R", "GroundRunner_L", "GroundRunner_R", "GroundBand_1", "GroundBand_2", "GroundBand_3"],
    "p2": ["AccentLine_L", "AccentLine_R", "GroundCross_1", "GroundCross_2", "GroundCross_3", "GroundCross_4", "GroundCross_5", "GroundRunner_Center"],
    "p3": ["AccentLine_L", "AccentLine_R", "GroundPlate_1", "GroundPlate_2", "GroundPlate_3", "GroundPlate_4", "GroundRunner_Center"],
    "p4": ["AccentLine_L", "AccentLine_R", "GroundCarpet", "GroundCarpetEdge_L", "GroundCarpetEdge_R"],
    "p5": ["AccentLine_L", "AccentLine_R", "GroundTile_1", "GroundTile_2", "GroundTile_3", "GroundTile_4", "GroundTile_5"],
    "p6": ["AccentLine_L", "AccentLine_R", "GroundRift", "GroundRune_1", "GroundRune_2", "GroundRune_3"],
}
DECO_REMOVE_PARTS = ["Road", "RoadGuide1", "RoadGuide-1", "LaneSeam", "LaneSeamRoad"]
# ZoneDeco_p6 has no LaneSeam / LaneSeamRoad parts (checked in the 0.76.0 place dump), so p6
# only loses Road, RoadGuide1, RoadGuide-1 and BuriedRubble.
DECO_REMOVE_BY_ZONE = {
    "p1": DECO_REMOVE_PARTS,
    "p2": DECO_REMOVE_PARTS,
    "p3": DECO_REMOVE_PARTS,
    "p4": DECO_REMOVE_PARTS,
    "p5": DECO_REMOVE_PARTS,
    "p6": ["Road", "RoadGuide1", "RoadGuide-1"],
}
DECO_REMOVE_FOLDER = "BuriedRubble"  # 11 parts
RUBBLE_FOLDER_PARTS = 11

# Hub (safe zone + yard) in-place restyle: no new parts, no removed parts.
TINT_PLAZA = "#3D4E78"
TINT_PAD = "#FBF4E6"
PAVE_NAMES = [
    "PaveAvenue", "PaveBoardPad", "PaveCraftEast", "PaveCraftPad", "PaveCraftSouth", "PaveGardenSouth",
    "PaveGradeLinkE", "PaveGradeLinkW", "PaveMarketLane", "PavePlotLane", "PaveSafeLink", "PaveSellPad",
    "PaveServicePlaza", "PaveSpawnPlaza", "PaveWestEnd", "PaveWestPath",
]
BORDER_NAMES = [
    "BoardPadBorder_E", "BoardPadBorder_N", "BoardPadBorder_S", "BoardPadBorder_W",
    "CraftPadBorder_E", "CraftPadBorder_N", "CraftPadBorder_S", "CraftPadBorder_W",
    "SellPadBorder_E", "SellPadBorder_N", "SellPadBorder_S", "SellPadBorder_W",
    "ServicePlazaBorder_E", "ServicePlazaBorder_N", "ServicePlazaBorder_S", "ServicePlazaBorder_W",
    "SpawnPlazaBorder_E", "SpawnPlazaBorder_N", "SpawnPlazaBorder_S", "SpawnPlazaBorder_W",
    "WestEndBorder_E", "WestEndBorder_N", "WestEndBorder_S", "WestEndBorder_W",
]

# Texture ledger. Names are reserved for upload to creator group 5809182 as Image assets.
# tinted = grey detail map multiplied by Texture.Color3 (one upload serves six zone colours).
TEXTURES = {
    "slab_apron": dict(reserved_name="TerrainV78_SlabApron", file="slab_apron.png", px=[512, 512], tile_studs=[16, 16], tinted=True,
                       used_on="Ground_pN_Base (tinted per zone)", look="large ashlar apron slabs, bevels, joints, hairline cracks"),
    "asphalt_road": dict(reserved_name="TerrainV78_AsphaltRoad", file="asphalt_road.png", px=[512, 512], tile_studs=[17, 17], tinted=True,
                         used_on="Ground_pN_Road (tinted per zone)", look="fine aggregate asphalt grain, worn lanes, three trunk cracks"),
    "curb_stone": dict(reserved_name="TerrainV78_CurbStone", file="curb_stone.png", px=[256, 512], tile_studs=[1.1, 8], tinted=False,
                       used_on="Ground_pN_CurbL / CurbR", look="dark steel-blue stone curb blocks with bevels and joints"),
    "path_p1": dict(reserved_name="TerrainV78_PathP1", file="path_p1.png", px=[512, 512], tile_studs=[6, 20], tinted=False,
                    used_on="Ground_p1_Path", look="awning stripes, orange and sunny yellow on dark plum"),
    "path_p2": dict(reserved_name="TerrainV78_PathP2", file="path_p2.png", px=[512, 512], tile_studs=[6, 20], tinted=False,
                    used_on="Ground_p2_Path", look="cyan runner with white dashes and chevrons"),
    "path_p3": dict(reserved_name="TerrainV78_PathP3", file="path_p3.png", px=[512, 512], tile_studs=[6, 20], tinted=False,
                    used_on="Ground_p3_Path", look="lime and coral registration plates, halftone dots, crop marks"),
    "path_p4": dict(reserved_name="TerrainV78_PathP4", file="path_p4.png", px=[512, 512], tile_studs=[6, 20], tinted=False,
                    used_on="Ground_p4_Path", look="violet carpet with gold border and diamond weave"),
    "path_p5": dict(reserved_name="TerrainV78_PathP5", file="path_p5.png", px=[512, 512], tile_studs=[6, 20], tinted=False,
                    used_on="Ground_p5_Path", look="teal and dark slate flagstones with bevels"),
    "path_p6": dict(reserved_name="TerrainV78_PathP6", file="path_p6.png", px=[512, 512], tile_studs=[6, 20], tinted=False,
                    used_on="Ground_p6_Path", look="obsidian strip with violet fissures and crimson rune bars"),
    "drain_grate": dict(reserved_name="TerrainV78_DrainGrate", file="drain_grate.png", px=[512, 256], tile_studs=[2.8, 1.4], tinted=False,
                        used_on="Ground_pN_Drain1 / Drain2", look="steel slotted drain grate with bolts (alpha PNG, drawn once on an invisible base part)"),
    "puddle": dict(reserved_name="TerrainV78_Puddle", file="puddle.png", px=[512, 384], tile_studs=[5.6, 3.8], tinted=False,
                   used_on="Ground_pN_Puddle1 / Puddle2", look="stylised rain puddle with ripple and sky reflection (alpha PNG, drawn once on an invisible base part)"),
    "manhole_cover": dict(reserved_name="TerrainV78_ManholeCover", file="manhole_cover.png", px=[512, 512], tile_studs=[4.2, 4.2], tinted=False,
                          used_on="Ground_pN_Manhole", look="round iron manhole cover with bolts and radial pattern (alpha PNG, drawn once on an invisible base part)"),
    "hub_lawn": dict(reserved_name="TerrainV78_HubLawn", file="hub_lawn.png", px=[512, 512], tile_studs=[32, 32], tinted=False,
                     used_on="Yard.Floor.YardFloor", look="dark stylised lawn, mowing stripes and leaf flecks"),
    "hub_plaza": dict(reserved_name="TerrainV78_HubPlaza", file="hub_plaza.png", px=[512, 512], tile_studs=[16, 16], tinted=True,
                      used_on="Yard.Paths Pave* and PlotDoormat (tinted)", look="dark navy plaza tiles with inlay lines and corner studs"),
    "hub_safe_band": dict(reserved_name="TerrainV78_HubSafeBand", file="hub_safe_band.png", px=[1024, 256], tile_studs=[24, 10], tinted=False,
                          used_on="Yard.Floor.SafeBorder", look="navy glass safe-zone band with cyan edge lines and chevron ticks"),
    "hub_avenue": dict(reserved_name="TerrainV78_HubAvenue", file="hub_avenue.png", px=[256, 512], tile_studs=[4.2, 24], tinted=False,
                       used_on="Yard.Paths.AvenueRunner", look="navy avenue runner with cyan dashes and chevrons toward the plots"),
    "plot_pad": dict(reserved_name="TerrainV78_PlotPad", file="plot_pad.png", px=[512, 512], tile_studs=[20, 20], tinted=True,
                     used_on="PlotYard.PlotN.Pad (tinted)", look="cream plot-yard tiles with joins, speckle and corner ticks"),
}
UPLOAD_ORDER = list(TEXTURES.keys())


def r3(v: float) -> float:
    return round(v + 0.0, 3)


def zone_parts(z: dict) -> list[dict]:
    """Return the 20 new ground parts for one zone, in a fixed order."""
    zid = z["id"]
    G = z["gate"]
    lane_z = G - 89.0          # lane centre: lane spans G-188 .. G+10
    road_z = G - 89.0
    p = zid
    rl, rd, rp = z["rubble"]
    parts: list[dict] = []

    def add(name, role, size, pos, color, material="SmoothPlastic", transparency=0.0,
            collide=False, query=False, touch=False, shadow=False, tex=None, rx=0.0, yaw=0.0, rz=0.0):
        parts.append(dict(
            name=f"Ground_{p}_{name}", folder=f"Zone_{p}", role=role, zone=p,
            size=[r3(s) for s in size], pos=[r3(c) for c in pos], yaw=r3(yaw), rx=r3(rx), rz=r3(rz),
            color=color, material=material, transparency=r3(transparency),
            collide=collide, query=query, touch=touch, shadow=shadow, texture=tex,
        ))

    # 1-2. Walkable base: same footprint and top height as the old Lane_pN and Road.
    add("Base", "base", (LANE_W, 0.2, LANE_D), (CX, LANE_TOP - 0.1, lane_z), z["base_target"], collide=True, query=True, touch=True, shadow=True,
        tex=dict(key="slab_apron", tint=z["base_target"], studs_u=16.0, studs_v=16.0, transparency=0.0))
    add("Road", "road", (ROAD_W, 0.08, LANE_D), (CX, LANE_TOP + 0.02 - 0.04, road_z), z["road_target"], collide=True, query=True, touch=True, shadow=True,
        tex=dict(key="asphalt_road", tint=z["road_target"], studs_u=17.0, studs_v=17.0, transparency=0.0))

    # 3. Signature path runner down the lane, top at 16.26 (0.04 above the road).
    add("Path", "path", (6.0, 0.05, 140.0), (CX, 16.235, G - 96.0), z["path_fallback"],
        tex=dict(key=f"path_{p}", tint="#FFFFFF", studs_u=6.0, studs_v=20.0, transparency=0.0))

    # 4-7. Curbs at the road edges plus a thin Neon inlay on the road side of each curb.
    add("CurbL", "curb", (1.1, 0.30, 190.0), (CX - 17.6, 16.27, G - 89.0), z["curb_fallback"],
        tex=dict(key="curb_stone", tint="#FFFFFF", studs_u=1.1, studs_v=8.0, transparency=0.0))
    add("CurbR", "curb", (1.1, 0.30, 190.0), (CX + 17.6, 16.27, G - 89.0), z["curb_fallback"],
        tex=dict(key="curb_stone", tint="#FFFFFF", studs_u=1.1, studs_v=8.0, transparency=0.0))
    add("CurbGlowL", "curb_glow", (0.22, 0.04, 176.0), (CX - 17.22, 16.43, G - 89.0), z["accent"], material="Neon", transparency=0.05)
    add("CurbGlowR", "curb_glow", (0.22, 0.04, 176.0), (CX + 17.22, 16.43, G - 89.0), z["accent"], material="Neon", transparency=0.05)

    # 8-9. Zone border strips in the zone accent (entry) and second colour (exit).
    add("BorderEntry", "border", (154.0, 0.06, 2.4), (CX, 16.26, G + 8.4), z["accent"], material="Neon", transparency=0.08)
    add("BorderExit", "border", (154.0, 0.06, 2.4), (CX, 16.26, G - 186.4), z["second"], material="Neon", transparency=0.08)

    # 10-11. Drain grates hugging the curbs, left at G-64 and right at G-132.
    # Alpha decals: the part base is invisible (Transparency = 1) and the Texture child draws the
    # PNG once, fitted to the face. Empty texels let the road surface show through.
    add("Drain1", "drain", (2.8, 0.05, 1.4), (CX - 15.4, 16.245, G - 64.0), "#1C2130", transparency=1.0,
        tex=dict(key="drain_grate", tint="#FFFFFF", studs_u=2.8, studs_v=1.4, transparency=0.0))
    add("Drain2", "drain", (2.8, 0.05, 1.4), (CX + 15.4, 16.245, G - 132.0), "#1C2130", transparency=1.0,
        tex=dict(key="drain_grate", tint="#FFFFFF", studs_u=2.8, studs_v=1.4, transparency=0.0))

    # 12-13. Puddles (flat translucent blobs on the road).
    add("Puddle1", "puddle", (5.6, 0.04, 4.2), (CX - 10.9, 16.235, G - 56.0), "#16507A", transparency=1.0,
        tex=dict(key="puddle", tint="#FFFFFF", studs_u=5.6, studs_v=4.2, transparency=0.0))
    add("Puddle2", "puddle", (4.6, 0.04, 3.45), (CX + 11.5, 16.235, G - 110.0), "#16507A", transparency=1.0,
        tex=dict(key="puddle", tint="#FFFFFF", studs_u=4.6, studs_v=3.45, transparency=0.0))

    # 14. Manhole cover (one per zone, alternating sides).
    mx = CX + z["manhole"][0]
    mz = G + z["manhole"][1]
    add("Manhole", "manhole", (4.2, 0.06, 4.2), (mx, 16.22, mz), "#232838", transparency=1.0,
        tex=dict(key="manhole_cover", tint="#FFFFFF", studs_u=4.2, studs_v=4.2, transparency=0.0))

    # 15-20. Rubble ring around the buried pack spot (-175.5, G-21): four chunks and two Neon shards.
    px, pz = -175.5, G - 21.0
    add("Rubble1", "rubble", (1.50, 0.70, 1.20), (px - 2.8, 16.54, pz - 0.6), rl, material="Slate", rx=4, yaw=18)
    add("Rubble2", "rubble", (1.15, 0.55, 0.95), (px + 2.6, 16.465, pz - 1.4), rd, material="Slate", rx=-5, yaw=-32)
    add("Rubble3", "rubble", (0.95, 0.45, 1.10), (px + 0.5, 16.40, pz - 3.5), rl, material="Slate", rx=3, yaw=64)
    add("Rubble4", "rubble", (1.70, 0.16, 0.95), (px + 2.4, 16.27, pz + 2.2), rp, material="Slate", yaw=22)
    add("RubbleShard1", "rubble_shard", (0.20, 0.95, 0.20), (px - 2.1, 16.62, pz + 2.0), z["accent"], material="Neon", transparency=0.05, rx=16, yaw=30)
    add("RubbleShard2", "rubble_shard", (0.18, 1.10, 0.18), (px + 1.9, 16.68, pz - 2.6), z["second"], material="Neon", transparency=0.05, rx=-14, yaw=-25)
    return parts


def recordings() -> dict:
    zones_out = []
    removals = []
    parts = []
    hub_updates = []
    counts = []

    for z in ZONES:
        zid = z["id"]
        zones_out.append(dict(
            id=zid, zone=z["zone"], name=z["name"], title=z["title"], identity=z["identity"],
            accent=z["accent"], second=z["second"], gate_z=z["gate"],
            lane=dict(x=CX, z=z["gate"] - 89.0, top=LANE_TOP, w=LANE_W, d=LANE_D, z1=z["gate"] - 188.0, z2=z["gate"] + 10.0),
            road=dict(x=CX, z=z["gate"] - 89.0, top=16.22, w=ROAD_W, d=LANE_D),
            palette=dict(base_target=z["base_target"], road_target=z["road_target"], curb_fallback=z["curb_fallback"],
                         path_fallback=z["path_fallback"], accent=z["accent"], second=z["second"], rubble=list(z["rubble"])),
            path=z["path"], cracks=z["cracks"],
        ))
        # removals
        removals.append(dict(kind="part", parent="MapAdditions.Zones", name=z["lane"], parts=1))
        deco_remove = DECO_REMOVE_BY_ZONE[zid]
        for nm in deco_remove:
            removals.append(dict(kind="part", parent=f"MapAdditions.Zones.ZoneDeco_{zid}", name=nm, parts=1))
        removals.append(dict(kind="folder", parent=f"MapAdditions.Zones.ZoneDeco_{zid}", name=DECO_REMOVE_FOLDER, parts=RUBBLE_FOLDER_PARTS))
        for nm in OLD_TREATMENT_REMOVE[zid]:
            removals.append(dict(kind="part", parent=f"MapAdditions.ZoneDetail.Zone_{zid}.Treatment", name=nm, parts=1, detail_role=True))
        zp = zone_parts(z)
        parts.extend(zp)
        removed_zone = sum(r["parts"] for r in removals if f"{zid}" in r["parent"] or r["name"] == z["lane"])
        counts.append(dict(
            id=zid, removed=removed_zone, added=len(zp), net=len(zp) - removed_zone,
            removed_tris=removed_zone * TRI_PER_BOX, added_tris=len(zp) * TRI_PER_BOX, net_tris=(len(zp) - removed_zone) * TRI_PER_BOX,
            zone_deco_removed=len(deco_remove) + RUBBLE_FOLDER_PARTS,
            treatment_removed=len(OLD_TREATMENT_REMOVE[zid]),
        ))

    # Hub in-place updates (no part count change).
    hub_updates.append(dict(parent="MapAdditions.Yard.Floor", name="YardFloor", color="#3D7A54", material="SmoothPlastic", transparency=0.0,
                            texture=dict(key="hub_lawn", tint="#FFFFFF", studs_u=32.0, studs_v=32.0, transparency=0.0)))
    hub_updates.append(dict(parent="MapAdditions.Yard.Floor", name="SafeBorder", color="#0E1D3A", material="SmoothPlastic", transparency=0.0,
                            texture=dict(key="hub_safe_band", tint="#FFFFFF", studs_u=24.0, studs_v=10.0, transparency=0.0)))
    hub_updates.append(dict(parent="MapAdditions.Yard.Paths", name="AvenueRunner", color="#12224A", material="SmoothPlastic", transparency=0.0,
                            texture=dict(key="hub_avenue", tint="#FFFFFF", studs_u=4.2, studs_v=24.0, transparency=0.0)))
    for nm in PAVE_NAMES:
        hub_updates.append(dict(parent="MapAdditions.Yard.Paths", name=nm, color=TINT_PLAZA, material="SmoothPlastic", transparency=0.0,
                                texture=dict(key="hub_plaza", tint=TINT_PLAZA, studs_u=16.0, studs_v=16.0, transparency=0.0)))
    for nm in BORDER_NAMES:
        hub_updates.append(dict(parent="MapAdditions.Yard.Paths", name=nm, color="#4B5E86", material="SmoothPlastic", transparency=0.0, texture=None))
    for i in range(1, 6):
        hub_updates.append(dict(parent=f"MapAdditions.PlotYard.Plot{i}", name="Pad", color="#E9E1CF", material="SmoothPlastic", transparency=0.0,
                                texture=dict(key="plot_pad", tint=TINT_PAD, studs_u=20.0, studs_v=20.0, transparency=0.0)))
        hub_updates.append(dict(parent=f"MapAdditions.PlotYard.Plot{i}", name="PlotDoormat", color="#33415F", material="SmoothPlastic", transparency=0.0,
                                texture=dict(key="hub_plaza", tint=TINT_PLAZA, studs_u=17.0, studs_v=5.4, transparency=0.0)))

    removed_total = sum(r["parts"] for r in removals)
    added_total = len(parts)
    net = added_total - removed_total
    report = dict(
        version=VERSION,
        pass_name="Terrain Ground Pass",
        workspace_parts_before=WORKSPACE_PARTS_BEFORE,
        runtime_parts=RUNTIME_PARTS,
        removed_parts=removed_total,
        added_parts=added_total,
        net_parts=net,
        removed_triangles=removed_total * TRI_PER_BOX,
        added_triangles=added_total * TRI_PER_BOX,
        net_triangles=net * TRI_PER_BOX,
        workspace_parts_after=WORKSPACE_PARTS_BEFORE - removed_total + added_total,
        runtime_parts_after=RUNTIME_PARTS,
        parts_total_before=WORKSPACE_PARTS_BEFORE + RUNTIME_PARTS,
        parts_total_after=WORKSPACE_PARTS_BEFORE - removed_total + added_total + RUNTIME_PARTS,
        parts_cap=3000,
        hub_new_parts=0,
        hub_removed_parts=0,
        hub_updates=len(hub_updates),
        hub_triangles=0,
        per_zone=counts,
        parts_per_zone_after=dict(p1=200, p2=199, p3=208, p4=227, p5=231, p6=217),
        zone_deco_after=dict(p1=82, p2=73, p3=87, p4=82, p5=108, p6=82),
        treatment_parts_after=dict(p1=4, p2=4, p3=4, p4=4, p5=4, p6=4),
    )
    return dict(
        version=VERSION, pass_name="Terrain Ground Pass", group_id=GROUP_ID,
        constants=dict(lane_x=CX, lane_top=LANE_TOP, road_w=ROAD_W, lane_w=LANE_W, lane_d=LANE_D, tri_per_box=TRI_PER_BOX),
        zones=zones_out, removals=removals, parts=parts, hub_updates=hub_updates,
        textures=textures_with_uploads(), upload_order=UPLOAD_ORDER, report=report,
    )


def textures_with_uploads() -> dict:
    """TEXTURES plus the uploaded asset id from textures/asset_ids.json when present."""
    out: dict = {}
    uploaded: dict = {}
    ids_path = Path(__file__).resolve().parent / "textures" / "asset_ids.json"
    try:
        raw = json.loads(ids_path.read_text(encoding="utf-8"))
        for k, v in raw.get("textures", raw).items():
            if isinstance(v, dict) and v.get("assetId"):
                uploaded[k] = v
    except Exception:
        uploaded = {}
    for key, t in TEXTURES.items():
        entry = dict(t)
        u = uploaded.get(key)
        if u:
            entry["asset_id"] = u.get("assetId")
            entry["rbxassetid"] = u.get("rbxassetid")
            entry["display_name"] = u.get("displayName") or t["reserved_name"]
            entry["moderation_state"] = u.get("moderationState")
        out[key] = entry
    return out


def write_part_table(spec: dict, path: Path) -> None:
    rep = spec["report"]
    uploaded_n = sum(1 for k in spec["upload_order"] if spec["textures"][k].get("asset_id"))
    lines = [
        "# Terrain Ground Pass 0.78.0 - part and triangle table (generated by build_spec.py)",
        "",
        "All new parts are Block Parts: 12 triangles each. Old ground parts removed were also Block Parts (12 triangles each).",
        "Workspace part budget from docs/PERF_V67.md: 2,026 saved parts in the 0.76.0 place, 893 runtime parts, 3,000 cap.",
        "Counts here match measure_v67 (Terrain object excluded). The perfv44 test counts the Terrain object as a saved part: 2,027 -> 2,007, rendered 2,920 -> 2,900.",
        "",
        "## Totals",
        "",
        "| Item | Parts | Triangles |",
        "| --- | ---: | ---: |",
        f"| Old ground parts removed (6 zones) | {rep['removed_parts']} | {rep['removed_triangles']:,} |",
        f"| New Terrain parts added (6 zones) | {rep['added_parts']} | {rep['added_triangles']:,} |",
        f"| Net change (zones) | {rep['net_parts']:+d} | {rep['net_triangles']:+,} |",
        f"| Hub in-place restyle (Yard + 5 plots, no new parts) | 0 | 0 |",
        f"| **Workspace parts** | **{rep['workspace_parts_before']:,} -> {rep['workspace_parts_after']:,}** | |",
        f"| Runtime parts (unchanged) | {rep['runtime_parts']:,} | |",
        f"| **Parts total (Workspace + runtime)** | **{rep['parts_total_before']:,} -> {rep['parts_total_after']:,}** (cap {rep['parts_cap']:,}) | |",
        "",
        "## Per zone",
        "",
        "| Zone | Old ground parts removed | New ground parts | Net | Old triangles | New triangles | Net triangles | Rendered zone parts after (280 cap) |",
        "| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |",
    ]
    for c in rep["per_zone"]:
        z = next(x for x in spec["zones"] if x["id"] == c["id"])
        lines.append(
            f"| {c['id']} {z['name']} | {c['removed']} | {c['added']} | {c['net']:+d} | {c['removed_tris']} | {c['added_tris']} | {c['net_tris']:+d} | {rep['parts_per_zone_after'][c['id']]} |"
        )
    lines += [
        "",
        "Removed per zone: old lane slab 1, old road 1, road guides 2, lane seams 2 (p1 to p5 only; ZoneDeco_p6 has no LaneSeam parts), BuriedRubble 11, old ground treatment and accent lines "
        + ", ".join(f"{c['id']} {c['treatment_removed']}" for c in rep["per_zone"]) + ".",
        "",
        "## New parts by zone (20 each)",
        "",
        "| Part | Role | Size (x, y, z) studs | Top height | Texture | Tint / colour |",
        "| --- | --- | --- | ---: | --- | --- |",
    ]
    for part in spec["parts"][:20]:
        tex = part["texture"]["key"] if part["texture"] else "-"
        top = part["pos"][1] + part["size"][1] / 2
        lines.append(
            f"| `{part['name'].replace('_p1_', '_pN_')}` | {part['role']} | {part['size'][0]:g} x {part['size'][1]:g} x {part['size'][2]:g} | {top:.2f} | {tex} | {part['color']} |"
        )
    lines += [
        "",
        "p1 positions are listed in terrain_spec.json; the other five zones use the same offsets from their own gate z:",
        "guide z = 366 (p1), 166 (p2), -34 (p3), -234 (p4), -434 (p5), -634 (p6).",
        "",
        "## Hub in-place restyle (no part count change)",
        "",
        "| Target | Parts | Change | Texture |",
        "| --- | ---: | --- | --- |",
        "| Yard.Floor.YardFloor | 1 | colour #68C660 -> #3D7A54, texture | hub_lawn |",
        "| Yard.Floor.SafeBorder | 1 | colour -> #0E1D3A, transparency 0.10 -> 0, texture | hub_safe_band |",
        f"| Yard.Paths.Pave* (16 paves) | 16 | marble beige -> dark plaza {TINT_PLAZA}, texture | hub_plaza |",
        "| Yard.Paths.AvenueRunner | 1 | beige runner -> navy runner #12224A, texture | hub_avenue |",
        "| Yard.Paths borders (24) | 24 | beige #C8BEAA -> steel blue #4B5E86 | - |",
        "| PlotYard.Plot1..5 Pad | 5 | marble -> SmoothPlastic + cream tile texture, tint " + TINT_PAD + " | plot_pad |",
        "| PlotYard.Plot1..5 PlotDoormat | 5 | beige -> navy plaza doormat #33415F, texture | hub_plaza |",
        "",
        f"## Textures ({uploaded_n} of {len(spec['upload_order'])} uploaded to group {spec['group_id']}, ids in textures/asset_ids.json)",
        "",
        "| Key | Upload name | Asset id | File | Pixels | Tile (studs U x V) | Tinted | Used on |",
        "| --- | --- | --- | --- | --- | --- | --- | --- |",
    ]
    for key in spec["upload_order"]:
        t = spec["textures"][key]
        aid = str(t["asset_id"]) if t.get("asset_id") else "not uploaded"
        lines.append(
            f"| {key} | `{t['reserved_name']}` | {aid} | `textures/{t['file']}` | {t['px'][0]}x{t['px'][1]} | {t['tile_studs'][0]:g} x {t['tile_studs'][1]:g} | {'yes' if t['tinted'] else 'no'} | {t['used_on']} |"
        )
    lines.append("")
    path.write_text("\n".join(lines), encoding="utf-8")


def main() -> None:
    here = Path(__file__).resolve().parent
    spec = recordings()
    (here / "terrain_spec.json").write_text(json.dumps(spec, indent=1) + "\n", encoding="utf-8")
    (here / "report.json").write_text(json.dumps(spec["report"], indent=1) + "\n", encoding="utf-8")
    write_part_table(spec, here / "part_table.md")
    rep = spec["report"]
    print(f"TERRAIN V78 SPEC: {len(spec['zones'])} zones, removed {rep['removed_parts']} parts, added {rep['added_parts']} parts, net {rep['net_parts']:+d}")
    print(f"  triangles: removed {rep['removed_triangles']}, added {rep['added_triangles']}, net {rep['net_triangles']:+d}")
    print(f"  workspace parts {rep['workspace_parts_before']} -> {rep['workspace_parts_after']}, total {rep['parts_total_before']} -> {rep['parts_total_after']} (cap {rep['parts_cap']})")
    print(f"  removed parts {rep['removed_parts']} added parts {rep['added_parts']} textures {len(spec['textures'])}")


if __name__ == "__main__":
    main()
