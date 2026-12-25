--!strict
-- audit_qcpickupv81.luau: read-only audit dump for the QC Pickup V81 pass (design and tooling only).
-- Walks the 6 pack podiums, the 5 plot hatch pads, the carrying / pickup script contract and the
-- existing audio + VFX cue ids in the saved place. It never writes Place1.rbxl.
--
-- Run from the repo root or devtools/:
--   lune run devtools/qcpickupv81/audit_qcpickupv81.luau
--   lune run devtools/qcpickupv81/audit_qcpickupv81.luau --place /tmp/Place.rbxl --out /tmp/audit.json

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local PlaceV81 = require("../perfv81/PlaceV81")

local args = process.args
local function flag(name: string): string?
	for i, a in ipairs(args) do
		if a == name then
			return args[i + 1]
		end
	end
	return nil
end

local function pick(rels: { string }): string
	for _, rel in ipairs(rels) do
		if fs.isFile(rel) then
			return rel
		end
	end
	return rels[1]
end

local placePath = flag("--place") or pick({ "Place1.rbxl", "../Place1.rbxl" })
local outPath = flag("--out") or pick({ "devtools/qcpickupv81/audit_v81.json", "qcpickupv81/audit_v81.json" })
local game = roblox.deserializePlace(fs.readFile(placePath))
local rep = game:GetService("ReplicatedStorage")
local ws = game:GetService("Workspace")

local function v3(v: any): { number }
	return { v.X, v.Y, v.Z }
end

local function rgbOf(part: any): { number }
	local c = part.Color
	return { math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5) }
end

local function shortEnum(text: string): string
	return (string.gsub(tostring(text), "^Enum%.[%w]+%.", ""))
end

local function find(root: any, path: string): any?
	local cur: any = root
	for seg in string.gmatch(path, "[^%.]+") do
		if cur == nil then
			return nil
		end
		cur = cur:FindFirstChild(seg)
	end
	return cur
end

local function attrsOf(part: any): any
	local out: any = {}
	for k, v in pairs(part:GetAttributes()) do
		out[k] = v
	end
	return out
end

local function partInfo(part: any, path: string): any
	return {
		path = path,
		className = part.ClassName,
		shape = shortEnum(part.Shape),
		pos = v3(part.CFrame.Position),
		size = v3(part.Size),
		rgb = rgbOf(part),
		material = shortEnum(part.Material),
		transparency = part.Transparency,
		anchored = part.Anchored,
		collide = part.CanCollide,
		query = part.CanQuery,
		touch = part.CanTouch,
		attrs = attrsOf(part),
	}
end

local function countOccurrences(src: string, needle: string): number
	local n, pos = 0, 1
	while true do
		local a, b = string.find(src, needle, pos, true)
		if a == nil then
			break
		end
		n += 1
		pos = b + 1
	end
	return n
end

-- ===== budget / asset ids (same formulas as the V81 gates) =====
local budget = PlaceV81.budget(game, 893)
local assetIds = PlaceV81.assetIds(game)
local assetIdCount = 0
for _ in pairs(assetIds) do
	assetIdCount += 1
end

local gc = rep:FindFirstChild("GameConfig")
local gcSource: string = if gc ~= nil and gc:IsA("LuaSourceContainer") then (gc :: any).Source else ""
local version = string.match(gcSource, 'GameConfig%.Version%s*=%s*"([^"]+)"') or "unknown"

-- ===== scripts =====
local scripts: { [string]: string } = {}
local scriptsByName: { [string]: any } = {}
for _, d in ipairs(game:GetDescendants()) do
	if d:IsA("LuaSourceContainer") then
		local full = PlaceV81.fullName(game, d)
		scripts[full] = (d :: any).Source
		scriptsByName[d.Name] = d
	end
end
local gs = scripts["ServerScriptService.GameServer"] or ""

local function slice(src: string, startNeedle: string, endNeedle: string): string
	local a = string.find(src, startNeedle, 1, true)
	if a == nil then
		return ""
	end
	local b = string.find(src, endNeedle, a + #startNeedle, true)
	if b == nil then
		return string.sub(src, a)
	end
	return string.sub(src, a, b - 1)
end

local takeBlock = slice(gs, "function takePack(player, packId)", "-- ===== Opening packs =====")
local takenBlock = slice(gs, "local function setPedestalTaken(ped, taken)", "local function restockPedestal(packId)")

local clientCarryRefs = 0
local hatchPadRefs = 0
local packSignRefs = 0
for path, src in pairs(scripts) do
	hatchPadRefs += countOccurrences(src, "HatchPadCore") + countOccurrences(src, "HatchPadRing_") + countOccurrences(src, "HatchPadMark_")
	packSignRefs += countOccurrences(src, "PackSign")
	if path ~= "ServerScriptService.GameServer" then
		clientCarryRefs += countOccurrences(src, "CarryingPackId")
	end
end

local packVisualSize = { 3.4, 4, 0.9 }
local packVisualOffset = { 0, 1.0, 0 }
local packVisualRgb = { 215, 215, 222 }
local packVisualMaterial = "SmoothPlastic"
do
	if string.match(gs, "visual%.Size = Vector3%.new%(") ~= nil then
		packVisualSize = {
			tonumber((string.match(gs, "visual%.Size = Vector3%.new%(([%d%.]+),") or "3.4")) or 3.4,
			tonumber((string.match(gs, "visual%.Size = Vector3%.new%([%d%.]+, ([%d%.]+),") or "4")) or 4,
			tonumber((string.match(gs, "visual%.Size = Vector3%.new%([%d%.]+, [%d%.]+, ([%d%.]+)%)") or "0.9")) or 0.9,
		}
	end
	local o = string.match(gs, "visual%.CFrame = CFrame%.new%(ped%.Position %+ Vector3%.new%(([%d%.]+), ([%d%.]+), ([%d%.]+)%)%)")
	if o ~= nil then
		packVisualOffset = {
			tonumber((string.match(gs, "visual%.CFrame = CFrame%.new%(ped%.Position %+ Vector3%.new%(([%d%.]+),") or "0")) or 0,
			tonumber((string.match(gs, "visual%.CFrame = CFrame%.new%(ped%.Position %+ Vector3%.new%([%d%.]+, ([%d%.]+),") or "1.0")) or 1.0,
			tonumber((string.match(gs, "visual%.CFrame = CFrame%.new%(ped%.Position %+ Vector3%.new%([%d%.]+, [%d%.]+, ([%d%.]+)%)%)") or "0")) or 0,
		}
	end
	local c = string.match(gs, "visual%.Color = Color3%.fromRGB%((%d+), (%d+), (%d+)%)")
	if c ~= nil then
		local r = tonumber((string.match(gs, "visual%.Color = Color3%.fromRGB%((%d+),") or "215")) or 215
		local g = tonumber((string.match(gs, "visual%.Color = Color3%.fromRGB%([%d]+, (%d+),") or "215")) or 215
		local b = tonumber((string.match(gs, "visual%.Color = Color3%.fromRGB%([%d]+, [%d]+, (%d+)%)") or "222")) or 222
		local m = string.match(gs, "visual%.Material = Enum%.Material%.(%w+)")
		packVisualRgb = { r, g, b }
		packVisualMaterial = m or "SmoothPlastic"
	end
end

local prompt = {
	actionText = string.match(gs, 'prompt%.ActionText = "([^"]+)"')	
	or "",
	objectTextExpr = string.match(gs, "prompt%.ObjectText = ([%w%.]+)") or "",
	holdDuration = tonumber((string.match(gs, "prompt%.HoldDuration = (%d+)") or "")) or -1,
	maxActivationDistance = tonumber((string.match(gs, "prompt%.MaxActivationDistance = (%d+)") or "")) or -1,
	requiresLineOfSight = string.match(gs, "prompt%.RequiresLineOfSight = (%a+)") or "",
	promptCount = countOccurrences(gs, 'Instance.new("ProximityPrompt")'),
}

local function prefixId(id: string): string
	if id == "" or string.sub(id, 1, 11) == "rbxassetid:" then
		return id
	end
	return "rbxassetid://" .. id
end

local audioWhoosh = string.match(scripts["ReplicatedStorage.AudioLogic"] or "", 'whoosh = "rbxassetid://(%d+)"') or ""
local audioUiBuy = string.match(scripts["ReplicatedStorage.AudioLogic"] or "", 'ui_buy = "rbxassetid://(%d+)"') or ""

local eventsFolder = rep:FindFirstChild("VfxV81")
local effectsFolder = eventsFolder and eventsFolder:FindFirstChild("effects") or nil
local function effectAssetId(effectId: string): string
	local mod = effectsFolder and effectsFolder:FindFirstChild(effectId) or scriptsByName[effectId]
	if mod ~= nil and mod:IsA("LuaSourceContainer") then
		return string.match((mod :: any).Source, 'assetId = "rbxassetid://(%d+)"') or ""
	end
	return ""
end

local hatchMathSource = scripts["ReplicatedStorage.HatchMath"] or ""

-- ===== pedestals =====
local pedestals: { any } = {}
for zone = 1, 6 do
	local ped = find(ws, "MapAdditions.PackPedestals.Pedestal_p" .. tostring(zone))
	local trim = find(ws, "MapAdditions.PackPedestals.QcP2_PedestalTrim_p" .. tostring(zone))
	local beacon = find(ws, "MapAdditions.PackPedestals.QcP2_PedestalBeacon_p" .. tostring(zone))
	if ped ~= nil and ped:IsA("BasePart") then
		table.insert(pedestals, {
			zone = zone,
			packId = "p" .. tostring(zone),
			name = ped.Name,
			path = PlaceV81.fullName(game, ped),
			pos = v3(ped.CFrame.Position),
			size = v3(ped.Size),
			rgb = rgbOf(ped),
			material = shortEnum(ped.Material),
			trimRgb = if trim ~= nil and trim:IsA("BasePart") then rgbOf(trim) else nil,
			beaconRgb = if beacon ~= nil and beacon:IsA("BasePart") then rgbOf(beacon) else nil,
			packVisual = {
				source = "GameServer.setupPedestals (runtime Part PackVisual)",
				size = packVisualSize,
				offset = packVisualOffset,
				rgb = packVisualRgb,
				material = packVisualMaterial,
			},
		})
	end
end

-- ===== plot hatch pads =====
local plots: { any } = {}
for plotIndex = 1, 5 do
	local base = "MapAdditions.PlotYard.Plot" .. tostring(plotIndex)
	local model = find(ws, base)
	local core = find(ws, base .. ".HatchPadCore")
	local pad = find(ws, base .. ".Pad")
	if model ~= nil and core ~= nil and core:IsA("BasePart") and pad ~= nil and pad:IsA("BasePart") then
		local cx, cz = core.CFrame.Position.X, core.CFrame.Position.Z
		local rings: { any } = {}
		local coverage = 0
		local radius = 0
		for n = 1, 64 do
			local ring = model:FindFirstChild("HatchPadRing_" .. tostring(n))
			if ring == nil or not ring:IsA("BasePart") then
				break
			end
			local dx = ring.CFrame.Position.X - cx
			local dz = ring.CFrame.Position.Z - cz
			local r = math.sqrt(dx * dx + dz * dz)
			radius = r
			local arc = 2 * math.asin(math.min(1, (ring.Size.X / 2) / math.max(r, 1e-6)))
			coverage += arc
			table.insert(rings, {
				index = n,
				name = ring.Name,
				path = PlaceV81.fullName(game, ring),
				pos = v3(ring.CFrame.Position),
				size = v3(ring.Size),
				rgb = rgbOf(ring),
				material = shortEnum(ring.Material),
				transparency = ring.Transparency,
				arcDeg = math.deg(arc),
				radius = r,
			})
		end
		local info = partInfo(core, PlaceV81.fullName(game, core))
		info.diameter = math.min(core.Size.Y, core.Size.Z)
		info.top = core.CFrame.Position.Y + core.Size.X / 2
		table.insert(plots, {
			plot = plotIndex,
			path = PlaceV81.fullName(game, model),
			hatchCentre = { cx, cz },
			padTop = pad.CFrame.Position.Y + pad.Size.Y / 2,
			padSize = v3(pad.Size),
			core = info,
			rings = rings,
			ringCount = #rings,
			ringRadius = radius,
			ringCoverageDeg = math.deg(coverage),
			ringRgb = if #rings > 0 then rings[1].rgb else nil,
			ringMaterial = if #rings > 0 then rings[1].material else nil,
		})
	end
end

-- ===== audit report =====
local audit: any = {
	pass = "QC Pickup V81",
	place = placePath,
	gameConfigVersion = version,
	runtimeParts = 893,
	workspaceParts = budget.workspaceParts,
	visibleParts = budget.visibleParts,
	surfaceGui = budget.surfaceGui,
	billboardGui = budget.billboardGui,
	images = budget.images,
	partsTotal = budget.partsTotal,
	drawCallProxies = budget.drawCallProxies,
	assetIdCount = assetIdCount,
	markers = {
		s1 = rep:GetAttribute("QcPickupV81"),
		s2 = rep:GetAttribute("QcPickupV81S2"),
		s3 = rep:GetAttribute("QcPickupV81S3"),
	},
	pedestals = pedestals,
	plots = plots,
	script = {
		gameServerLines = #(string.split(gs, "\n")),
		carryingWrites = countOccurrences(gs, 'SetAttribute("CarryingPackId"'),
		carryingReads = countOccurrences(gs, 'GetAttribute("CarryingPackId")'),
		carryingSignals = countOccurrences(gs, 'GetAttributeChangedSignal("CarryingPackId")'),
		clientCarryRefs = clientCarryRefs,
		hasPackCarryModule = rep:FindFirstChild("PackCarryV81") ~= nil,
		hasPackCarryRequire = string.find(gs, "PackCarryV81", 1, true) ~= nil,
		takePackAudioCalls = countOccurrences(takeBlock, "audioCue("),
		takePackVfxCalls = countOccurrences(takeBlock, '"vfx81"'),
		takenSetsPrompt = countOccurrences(takenBlock, "prompt.Enabled = not taken"),
		takenSetsVisual = countOccurrences(takenBlock, "visual.Transparency = taken and 1 or 0"),
		takenSetsSign = countOccurrences(takenBlock, "packSign.Enabled = not taken"),
		hatchPadRefs = hatchPadRefs,
		packSignRefs = packSignRefs,
		restockSeconds = tonumber((string.match(gs, "local RESTOCK_SECONDS = (%d+)") or "")) or -1,
		reachDistance = tonumber((string.match(gs, "local REACH_DISTANCE = (%d+)") or "")) or -1,
		prompt = prompt,
		hatchPadLoop = string.find(gs, "PadState", 1, true) ~= nil or string.find(gs, "HatchPadCore", 1, true) ~= nil,
	},
	hatchMath = {
		pullSeconds = tonumber((string.match(hatchMathSource, "HatchMath%.PullSeconds = ([%d%.]+)") or "")) or -1,
		incubateSeconds = tonumber((string.match(hatchMathSource, "HatchMath%.IncubateSeconds = (%d+)") or "")) or -1,
	},
	audio = {
		whoosh = if audioWhoosh ~= "" then "rbxassetid://" .. audioWhoosh else "",
		ui_buy = if audioUiBuy ~= "" then "rbxassetid://" .. audioUiBuy else "",
	},
	vfx = {
		hatch_land_ring_v81 = prefixId(effectAssetId("hatch_land_ring_v81")),
		hatch_burst_v81 = prefixId(effectAssetId("hatch_burst_v81")),
	},
}

fs.writeFile(outPath, serde.encode("json", audit, true))
print(
	string.format(
		"[qcpickupv81] audit: %d pedestals, %d plots, %d workspace parts, %d proxies, carry writes %d / reads %d, takePack audio %d vfx %d, hatch pad refs %d, GameConfig %s -> %s",
		#pedestals,
		#plots,
		budget.workspaceParts,
		budget.drawCallProxies,
		audit.script.carryingWrites,
		audit.script.carryingReads,
		audit.script.takePackAudioCalls,
		audit.script.takePackVfxCalls,
		audit.script.hatchPadRefs,
		version,
		outPath
	)
)
process.exit(0)
