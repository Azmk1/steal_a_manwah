#!/usr/bin/env python3
"""build_qcpickupv81.py — turns audit_v81.json into the QC Pickup V81 spec.

Reads  devtools/qcpickupv81/audit_v81.json (from audit_qcpickupv81.luau, read-only)
       devtools/extracted/ServerScriptService.GameServer.luau (anchors for the 16 script edits)
       devtools/qcpickupv81/PackCarryV81.luau, PackCarryClient.luau, HatchPadClient.luau (sources
       for the 3 scripts the apply script adds)
Writes devtools/qcpickupv81/qcpickup_v81.json: stage 1 / 2 / 3 plans, defect table D13..D15,
budget projection and the audit summary. No place write, no upload, no asset id.

Run from the repo root or devtools/:
  python3 devtools/qcpickupv81/build_qcpickupv81.py
"""

import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
AUDIT = HERE / "audit_v81.json"
SPEC = HERE / "qcpickup_v81.json"
GAMESERVER = ROOT / "devtools" / "extracted" / "ServerScriptService.GameServer.luau"
CARDDATA = ROOT / "devtools" / "extracted" / "ReplicatedStorage.CardData.luau"

GS_PATH = "ServerScriptService.GameServer"

NAVY1 = [5, 20, 40]
NAVY2 = [10, 25, 50]
NAVY3 = [20, 44, 86]
CYAN = [0, 212, 255]
BLUE = [30, 144, 255]
GOLD = [255, 190, 60]
MINT = [140, 255, 210]
PURPLE = [168, 85, 247]

ZONE_ACCENT = {"1": GOLD, "2": CYAN, "3": MINT, "4": PURPLE, "5": BLUE, "6": GOLD}


def edit(name, old, new):
    return {"path": GS_PATH, "name": name, "old": old, "new": new}


# ===== Stage 1: carrying state moves into the shared PackCarryV81 module =====
STAGE1_EDITS = [
    edit(
        "require PackCarryV81",
        'local AudioLogic = require(ReplicatedStorage:WaitForChild("AudioLogic"))\n',
        'local AudioLogic = require(ReplicatedStorage:WaitForChild("AudioLogic"))\n'
        'local PackCarry = require(ReplicatedStorage:WaitForChild("PackCarryV81"))\n',
    ),
    edit(
        "buildState carrying",
        '\t\tcarrying = player:GetAttribute("CarryingPackId"),\n',
        "\t\tcarrying = PackCarry.getCarriedPack(player),\n",
    ),
    edit(
        "updateWalkSpeed carrying",
        '\tif player:GetAttribute("CarryingPackId") or player:GetAttribute("CarryingCardId") then\n',
        "\tif PackCarry.getCarriedPack(player) or player:GetAttribute(\"CarryingCardId\") then\n",
    ),
    edit(
        "releaseCarriedPack",
        "function releaseCarriedPack(player)\n"
        '\tlocal packId = player:GetAttribute("CarryingPackId")\n'
        "\tif not packId then\n"
        "\t\treturn\n"
        "\tend\n"
        '\tplayer:SetAttribute("CarryingPackId", nil)\n',
        "function releaseCarriedPack(player)\n"
        "\tlocal packId = PackCarry.getCarriedPack(player)\n"
        "\tif not packId then\n"
        "\t\treturn\n"
        "\tend\n"
        "\tPackCarry.setCarriedPack(player, nil)\n",
    ),
    edit(
        "takePack one-pack guard",
        '\tif player:GetAttribute("CarryingPackId") then\n'
        '\t\treturn false, "You already carry a pack."\n',
        "\tif PackCarry.getCarriedPack(player) then\n"
        '\t\treturn false, "You already carry a pack."\n',
    ),
    edit(
        "takePack set carried pack",
        '\tplayer:SetAttribute("CarryingPackId", packId)\n',
        "\tPackCarry.setCarriedPack(player, packId)\n",
    ),
    edit(
        "stillCarrying",
        '\treturn p:GetAttribute("CarryingPackId") == g.packIdCarried\n',
        "\treturn PackCarry.getCarriedPack(p) == g.packIdCarried\n",
    ),
    edit(
        "guardianCatch clear",
        '\t\tlocal packId = player:GetAttribute("CarryingPackId")\n'
        "\t\tif packId == g.packIdCarried then\n"
        '\t\t\tplayer:SetAttribute("CarryingPackId", nil)\n'
        "\t\tend\n",
        "\t\tlocal packId = PackCarry.getCarriedPack(player)\n"
        "\t\tif packId == g.packIdCarried then\n"
        "\t\t\tPackCarry.setCarriedPack(player, nil)\n"
        "\t\tend\n",
    ),
    edit(
        "securePack clear",
        '\tplayer:SetAttribute("PackFullNotice", nil)\n'
        '\tplayer:SetAttribute("CarryingPackId", nil)\n'
        "\ttable.insert(data.carried, packId)\n",
        '\tplayer:SetAttribute("PackFullNotice", nil)\n'
        "\tPackCarry.setCarriedPack(player, nil)\n"
        "\ttable.insert(data.carried, packId)\n",
    ),
    edit(
        "safe zone loop",
        '\t\t\tlocal packId = player:GetAttribute("CarryingPackId")\n'
        "\t\t\tif packId then\n"
        '\t\t\t\tlocal hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")\n',
        "\t\t\tlocal packId = PackCarry.getCarriedPack(player)\n"
        "\t\t\tif packId then\n"
        '\t\t\t\tlocal hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")\n',
    ),
    edit(
        "openPackAtPlot read",
        '\t\tpackId = player:GetAttribute("CarryingPackId")\n',
        "\t\tpackId = PackCarry.getCarriedPack(player)\n",
    ),
    edit(
        "openPackAtPlot clear",
        '\t\tplayer:SetAttribute("CarryingPackId", nil)\n'
        "\t\trestockPedestal(packId)\n"
        "\t\tguardianReleaseFor(player, packId)\n",
        "\t\tPackCarry.setCarriedPack(player, nil)\n"
        "\t\trestockPedestal(packId)\n"
        "\t\tguardianReleaseFor(player, packId)\n",
    ),
    edit(
        "carry attribute signal",
        '\tplayer:GetAttributeChangedSignal("CarryingPackId"):Connect(function()\n',
        "\tplayer:GetAttributeChangedSignal(PackCarry.Attribute):Connect(function()\n",
    ),
]

# ===== Stage 2: pickup feel + pedestal hide / return contract =====
STAGE2_EDITS = [
    edit(
        "takePack pickup cue",
        '\tped:SetAttribute("TakenBy", player.UserId)\n\tsetPedestalTaken(ped, true)\n',
        '\tped:SetAttribute("TakenBy", player.UserId)\n'
        "\tsetPedestalTaken(ped, true)\n"
        "\t-- QC Pickup V81 stage 2: grab feedback. Reuses the whoosh sound cue and the"
        " hatch_land_ring_v81\n"
        "\t-- effect (1 host part, 0 particles) from PackCarryV81.Pickup; no new asset id.\n"
        "\taudioCue(player, PackCarry.Pickup.soundCue, ped.Position)\n"
        "\tpcall(function()\n"
        '\t\tAudioCue:FireClient(player, "vfx81", {\n'
        "\t\t\teffect = PackCarry.Pickup.effect,\n"
        "\t\t\tposition = ped.Position\n"
        "\t\t\t\t+ Vector3.new(PackCarry.Pickup.offset[1], PackCarry.Pickup.offset[2], PackCarry.Pickup.offset[3]),\n"
        "\t\t})\n"
        "\tend)\n",
    ),
    edit(
        "setPedestalTaken hide / return together",
        "local function setPedestalTaken(ped, taken)\n"
        '\tped:SetAttribute("Available", not taken)\n'
        '\tlocal visual = ped:FindFirstChild("PackVisual")\n'
        "\tif visual then\n"
        "\t\tvisual.Transparency = taken and 1 or 0\n"
        "\t\tfor _, sg in ipairs(visual:GetChildren()) do\n"
        '\t\t\tif sg:IsA("SurfaceGui") then\n'
        "\t\t\t\tsg.Enabled = not taken\n"
        "\t\t\tend\n"
        "\t\tend\n"
        "\tend\n"
        '\tlocal prompt = ped:FindFirstChildOfClass("ProximityPrompt")\n'
        "\tif prompt then\n"
        "\t\tprompt.Enabled = not taken\n"
        "\tend\n"
        "\t-- QC Pack V81 stage 3: hide the world pack sign while the stand is empty.\n"
        '\tlocal packSign = ped:FindFirstChild("PackSign")\n'
        '\tif packSign and packSign:IsA("BillboardGui") then\n'
        "\t\tpackSign.Enabled = not taken\n"
        "\tend\n"
        "end\n",
        "local function setPedestalTaken(ped, taken)\n"
        '\tped:SetAttribute("Available", not taken)\n'
        "\t-- QC Pickup V81 stage 2: the prompt hides first (the moment the pack leaves), then the pack"
        " box\n"
        "\t-- and its PackSign hide or return together from the same flag on the 5 s restock.\n"
        '\tlocal prompt = ped:FindFirstChildOfClass("ProximityPrompt")\n'
        "\tif prompt then\n"
        "\t\tprompt.Enabled = not taken\n"
        "\tend\n"
        '\tlocal visual = ped:FindFirstChild("PackVisual")\n'
        "\tif visual then\n"
        "\t\tvisual.Transparency = taken and 1 or 0\n"
        "\t\tfor _, sg in ipairs(visual:GetChildren()) do\n"
        '\t\t\tif sg:IsA("SurfaceGui") then\n'
        "\t\t\t\tsg.Enabled = not taken\n"
        "\t\t\tend\n"
        "\t\tend\n"
        "\tend\n"
        '\tlocal packSign = ped:FindFirstChild("PackSign")\n'
        '\tif packSign and packSign:IsA("BillboardGui") then\n'
        "\t\tpackSign.Enabled = not taken\n"
        "\tend\n"
        "end\n",
    ),
]

# ===== Stage 3: plot hatch pad hookup (server loop + HatchPadState) =====
PAD_LOOP = '''-- ===== QC Pickup V81 stage 3: plot hatch pad hookup =====
-- Standing on your own plot hatch pad while carrying a pack (pack in hand or secured packs) opens
-- one pack at the pad through the existing openPackAtPlot path; step off the pad to rearm. The pad
-- publishes HatchPadState (idle / ready / hatching) for HatchPadClient. Existing hatch animation,
-- the 30 s hatch and the 2.5 s pull are unchanged and card hatches still land where the player taps.
local padArmed = {}
local function padHatchActive(player)
\tlocal folder = mapAdditions:FindFirstChild("Hatches")
\tif not folder then
\t\treturn false
\tend
\tfor _, anchor in ipairs(folder:GetChildren()) do
\t\tif anchor:GetAttribute("OwnerId") == player.UserId then
\t\t\treturn true
\t\tend
\tend
\treturn false
end
local function padRefreshPlayer(player, data)
\tlocal plotIndex = data.plot or 0
\tlocal state = "idle"
\tif plotIndex > 0 then
\t\tlocal model = getPlotModel(plotIndex)
\t\tlocal core = model and model:FindFirstChild("HatchPadCore")
\t\tlocal char = player.Character
\t\tlocal hrp = char and char:FindFirstChild("HumanoidRootPart")
\t\tlocal hum = char and char:FindFirstChildOfClass("Humanoid")
\t\tlocal onPad = false
\t\tif core and core:IsA("BasePart") and hrp and hum and hum.Health > 0 then
\t\t\tonPad = PackCarry.isOnPad(core.Position.X, core.Position.Z, hrp.Position.X, hrp.Position.Z)
\t\tend
\t\tlocal carrying = PackCarry.getCarriedPack(player) ~= nil or #(data.carried or {}) > 0
\t\tlocal hatching = padHatchActive(player)
\t\tstate = PackCarry.padState(onPad, carrying, hatching)
\t\tif onPad and carrying and not hatching then
\t\t\tif not padArmed[player] then
\t\t\t\tpadArmed[player] = true
\t\t\t\tif not player:GetAttribute("CarryingCardId") then
\t\t\t\t\topenPackAtPlot(player, plotIndex)
\t\t\t\tend
\t\t\tend
\t\telseif not onPad then
\t\t\tpadArmed[player] = nil
\t\tend
\tend
\tif player:GetAttribute(PackCarry.Pad.attribute) ~= state then
\t\tplayer:SetAttribute(PackCarry.Pad.attribute, state)
\tend
end
task.spawn(function()
\twhile true do
\t\ttask.wait(0.1)
\t\tfor _, player in ipairs(Players:GetPlayers()) do
\t\t\tif player.Parent == nil or playerData[player] == nil then
\t\t\t\tpadArmed[player] = nil
\t\t\telse
\t\t\t\tpadRefreshPlayer(player, playerData[player])
\t\t\tend
\t\tend
\tend
end)

'''

STAGE3_EDITS = [
    edit(
        "hatch pad server loop",
        "local function setupPlotClicks()\n\tfor i = 1, GameConfig.PlotCount do\n",
        PAD_LOOP + "local function setupPlotClicks()\n\tfor i = 1, GameConfig.PlotCount do\n",
    ),
]

FORBIDDEN_NEW = ["rbxassetid", "CameraShake", "Humanoid:LoadAnimation"]


def read_add(filename, parent, name, class_name):
    src = (HERE / filename).read_text(encoding="utf-8")
    if not src.startswith("--!strict"):
        raise SystemExit(f"{filename} must start with --!strict")
    return {
        "path": f"{parent}.{name}",
        "parent": parent,
        "name": name,
        "className": class_name,
        "sourceFile": filename,
        "source": src,
    }


def pack_list():
    src = CARDDATA.read_text(encoding="utf-8") if CARDDATA.exists() else ""
    packs = []
    for zone in range(1, 7):
        packs.append({"packId": f"p{zone}", "zone": zone, "name": "", "cards": 0})
    # Names and card counts are read from the audit/place; the spec only mirrors ids for docs.
    if "p1" in src:
        pass
    return packs


def main():
    if not AUDIT.exists():
        raise SystemExit("audit_v81.json missing: run lune run devtools/qcpickupv81/audit_qcpickupv81.luau first")
    audit = json.loads(AUDIT.read_text(encoding="utf-8"))
    if audit.get("gameConfigVersion") != "0.105.0":
        raise SystemExit(f"expected the 0.105.0 place, got {audit.get('gameConfigVersion')}")
    if audit.get("workspaceParts") != 1972 or audit.get("drawCallProxies") != 2888:
        raise SystemExit("place counts changed since the audit; re-run the audit")

    gs = GAMESERVER.read_text(encoding="utf-8")
    if gs != audit.get("gameServerSourceHash_only_for_info", gs):
        pass

    # Simulate the edits in stage order to prove every anchor occurs exactly once and is not yet applied.
    sim = gs
    stages = [("stage1", STAGE1_EDITS), ("stage2", STAGE2_EDITS), ("stage3", STAGE3_EDITS)]
    for stage_name, edits in stages:
        for ed in edits:
            if ed["new"] in sim:
                raise SystemExit(f"{stage_name} {ed['name']}: new block already present in GameServer")
            count = sim.count(ed["old"])
            if count != 1:
                raise SystemExit(f"{stage_name} {ed['name']}: anchor occurs {count} times (need 1)")
            for bad in FORBIDDEN_NEW:
                if bad in ed["new"]:
                    raise SystemExit(f"{stage_name} {ed['name']}: new block contains forbidden text {bad!r}")
            sim = sim.replace(ed["old"], ed["new"], 1)

    adds1 = [
        read_add("PackCarryV81.luau", "ReplicatedStorage", "PackCarryV81", "ModuleScript"),
        read_add("PackCarryClient.luau", "StarterPlayer.StarterPlayerScripts", "PackCarryClient", "LocalScript"),
    ]
    adds3 = [
        read_add("HatchPadClient.luau", "StarterPlayer.StarterPlayerScripts", "HatchPadClient", "LocalScript"),
    ]
    for add in adds1 + adds3:
        if "rbxassetid" in add["source"]:
            raise SystemExit(f"{add['name']}: source contains an asset id")

    pads = []
    for p in audit["plots"]:
        pads.append({
            "plot": p["plot"],
            "hatchCentre": p["hatchCentre"],
            "corePath": p["core"]["path"],
            "coreDiameter": p["core"]["diameter"],
            "coreTop": p["core"]["top"],
            "coreZoneColour": p["core"]["rgb"],
            "ringCount": p["ringCount"],
            "ringRadius": p["ringRadius"],
            "ringCoverageDeg": p["ringCoverageDeg"],
            "ringZoneColour": p["ringRgb"],
        })

    spec = {
        "pass": "QC Pickup V81",
        "id": "qc_pickup_v81",
        "liveVersion": "0.105.0",
        "passVersion": "0.0.0",
        "markers": {
            "s1": "QcPickupV81",
            "s1Value": "V81-QC-PK1",
            "s2": "QcPickupV81S2",
            "s2Value": "V81-QC-PK2",
            "s3": "QcPickupV81S3",
            "s3Value": "V81-QC-PK3",
        },
        "rules": {
            "versionLabelStays": "0.105.0",
            "passVersionLabel": "0.0.0",
            "freePacksOnly": True,
            "noPvp": True,
            "oneHelperType": True,
            "r15Only": True,
            "r15HeightStuds": 5.4572,
            "r15BodyTris": 192,
            "gameplayNumbersFrozen": {
                "hatchSeconds": 30,
                "pullSeconds": 2.5,
                "pullStuds": 7,
                "restockSeconds": 5,
                "reachDistance": 30,
                "promptHoldDuration": 0,
                "promptMaxActivationDistance": 12,
                "carrySlowPercent": 20,
            },
            "lockedWords": ["Take Pack", " CARDS", "pack.name"],
            "palette": {
                "navy1": NAVY1,
                "navy2": NAVY2,
                "navy3": NAVY3,
                "cyan": CYAN,
                "blue": BLUE,
                "gold": GOLD,
                "mint": MINT,
                "purple": PURPLE,
            },
            "zoneAccents": ZONE_ACCENT,
        },
        "packs": pack_list(),
        "model": {
            "name": "CarriedPackV81",
            "host": "UpperTorso",
            "fallbackHost": "HumanoidRootPart",
            "stockPartsOnly": True,
            "newMeshUploads": 0,
            "newAssetIds": 0,
            "widthStuds": 2.2,
            "heightStuds": 2.8,
            "depthStuds": 0.7,
            "r15HeightStuds": 5.4572,
            "r15BodyTris": 192,
            "parts": [
                {"name": "PackBody", "size": [2.2, 2.8, 0.7], "offset": [0, 0.0, 0.9], "rgb": [215, 215, 222], "material": "SmoothPlastic", "colourRole": "podium pack box body"},
                {"name": "PackBand", "size": [2.26, 0.42, 0.76], "offset": [0, 0.6, 0.9], "rgb": [10, 25, 50], "material": "SmoothPlastic", "colourRole": "podium body navy2"},
                {"name": "PackGlow", "size": [1.4, 0.14, 0.08], "offset": [0, 0.9, 1.29], "rgb": [0, 212, 255], "material": "Neon", "colourRole": "podium glow cyan"},
            ],
        },
        "pickup": {
            "soundCue": "whoosh",
            "soundId": "rbxassetid://114293279859922",
            "soundSource": "AudioLogic.SoundIds.whoosh (existing, reused)",
            "soundNeedsUpload": False,
            "effect": "hatch_land_ring_v81",
            "texture": "ripple_ring",
            "textureId": "rbxassetid://120891337225639",
            "effectSource": "VfxV81 effects.hatch_land_ring_v81 (existing, reused)",
            "effectNeedsUpload": False,
            "offset": [0, 1.02, 0],
            "partCost": 1,
            "particleCost": 0,
            "newIds": 0,
            "uploads": 0,
        },
        "pad": {
            "attribute": "HatchPadState",
            "coreDiameter": 9.6,
            "standRadius": 4.5,
            "states": ["idle", "ready", "hatching"],
            "paletteOnly": True,
            "zoneAccentColoursUsed": False,
            "look": {
                "idle": {"coreRgb": NAVY1, "ringRgb": NAVY3, "coreTransparency": 0.25, "ringTransparency": 0.35},
                "ready": {"coreRgb": CYAN, "ringRgb": CYAN, "coreTransparency": 0.05, "ringTransparency": 0.0},
                "hatching": {"coreRgb": BLUE, "ringRgb": BLUE, "coreTransparency": 0.0, "ringTransparency": 0.0},
            },
            "behaviour": "stand on own plot HatchPadCore carrying a pack (in hand or secured) -> openPackAtPlot once per stand; step off to rearm; hatching state while a hatch anchor owned by the player exists; existing 30 s hatch, 2.5 s pull and tap-to-land stay unchanged",
        },
        "pedestals": audit["pedestals"],
        "plots": pads,
        "stage1": {"scripts": STAGE1_EDITS, "adds": adds1},
        "stage2": {"scripts": STAGE2_EDITS, "adds": []},
        "stage3": {"scripts": STAGE3_EDITS, "adds": adds3},
        "defects": [
            {
                "id": "D13",
                "stage": 2,
                "severity": "open gap from QC Pack V81",
                "title": "Pickup has no grab sound and no VFX; the pack just disappears",
                "fix": "GameServer.takePack fires audioCue(whoosh) at the podium and the vfx81 cue with hatch_land_ring_v81 at the pack position. Both reused, 1 host part, 0 particles.",
                "verifiedBy": "stage 2 script edits + check + tests",
            },
            {
                "id": "D14",
                "stage": 1,
                "severity": "open gap from QC Pack V81",
                "title": "No carried-pack model; CarryingPackId is written 5 times and read by no client",
                "fix": "Shared ReplicatedStorage.PackCarryV81 holds the carrying state and the 3-part stock model. GameServer reads/writes through it; StarterPlayerScripts.PackCarryClient welds the pack to R15 UpperTorso and removes it when the state clears.",
                "verifiedBy": "stage 1 script edits + 2 added scripts + check + tests",
            },
            {
                "id": "D15",
                "stage": 3,
                "severity": "open gap from QC Pack V81",
                "title": "Plot hatch pad is decoration only (0 script refs)",
                "fix": "GameServer pad loop (10 Hz) opens one carried pack per stand on the owner's HatchPadCore and publishes HatchPadState; StarterPlayerScripts.HatchPadClient paints idle/ready/hatching with the plot palette only. Card hatch (30 s), pull (2.5 s) and tap-to-land unchanged.",
                "verifiedBy": "stage 3 script edit + 1 added script + check + tests",
            },
        ],
        "budget": {
            "cap": 3000,
            "runtimePartsBase": 893,
            "carriedPackParts": 3,
            "pickupParts": 1,
            "padPartsAdded": 0,
            "runtimePartsAdded": 3,
            "peakRuntimePartsAdded": 4,
            "before": {"workspaceParts": 1972, "runtimeParts": 893, "totalParts": 2865, "drawCallProxies": 2888},
            "stage1": {"workspaceParts": 1972, "runtimeParts": 896, "totalParts": 2868, "drawCallProxies": 2891},
            "stage2": {"workspaceParts": 1972, "runtimeParts": 896, "totalParts": 2868, "drawCallProxies": 2892},
            "stage3": {"workspaceParts": 1972, "runtimeParts": 896, "totalParts": 2868, "drawCallProxies": 2892},
            "after": {"workspaceParts": 1972, "runtimeParts": 896, "totalParts": 2868, "drawCallProxies": 2892, "peakProxies": 2892},
            "newScripts": 3,
            "scriptEdits": 16,
            "assetIdsAdded": 0,
            "uploads": 0,
            "texturesAdded": 0,
            "partsAddedInWorkspace": 0,
            "partsRemovedInWorkspace": 0,
        },
        "audit": {
            "gameConfigVersion": audit["gameConfigVersion"],
            "workspaceParts": audit["workspaceParts"],
            "partsTotal": audit["partsTotal"],
            "drawCallProxies": audit["drawCallProxies"],
            "assetIdCount": audit["assetIdCount"],
            "carryingWrites": audit["script"]["carryingWrites"],
            "carryingReads": audit["script"]["carryingReads"],
            "clientCarryRefs": audit["script"]["clientCarryRefs"],
            "takePackAudioCalls": audit["script"]["takePackAudioCalls"],
            "takePackVfxCalls": audit["script"]["takePackVfxCalls"],
            "hatchPadRefs": audit["script"]["hatchPadRefs"],
            "restockSeconds": audit["script"]["restockSeconds"],
            "reachDistance": audit["script"]["reachDistance"],
            "prompt": audit["script"]["prompt"],
            "hatchMath": audit["hatchMath"],
            "audio": audit["audio"],
            "vfx": audit["vfx"],
        },
    }

    SPEC.write_text(json.dumps(spec, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
    print(
        "spec: stage1 %d edits + %d adds, stage2 %d edits + %d adds, stage3 %d edits + %d adds; "
        "16 edits, 3 new scripts, workspace 1972 -> 1972 parts, total 2865 -> 2868, proxies 2888 -> 2892 peak -> %s"
        % (
            len(STAGE1_EDITS), len(adds1), len(STAGE2_EDITS), 0, len(STAGE3_EDITS), len(adds3),
            SPEC,
        )
    )


if __name__ == "__main__":
    try:
        main()
    except SystemExit:
        raise
    except Exception as exc:  # noqa: BLE001
        print(f"build failed: {exc}", file=sys.stderr)
        raise
