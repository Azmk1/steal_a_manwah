--!strict
-- audit_qcppackv81.luau: read-only audit dump for the Pack Loop Furniture QC pass V81.
-- Walks the six pack podiums (Pedestal_p1..p6 + ZoneDeco_pN pedestal dais and glow ring), the five
-- plot hatch pads (HatchPadCore / HatchPadRing_1..16 / PerfV81_HatchPadMark_1..4) and reads the
-- runtime prompt / carry contract out of the place scripts. It never writes Place1.rbxl.
--
-- Run from the repo root or devtools/:
--   lune run devtools/qcppackv81/audit_qcppackv81.luau
--   lune run devtools/qcppackv81/audit_qcppackv81.luau --place /tmp/Place.rbxl --out /tmp/audit.json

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
local outPath = flag("--out") or pick({ "devtools/qcppackv81/audit_v81.json", "qcppackv81/audit_v81.json" })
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
	return (string.gsub(text, "^Enum%.[%w]+%.", ""))
end

-- World AABB of a base part (rotation aware).
local function aabbOf(part: any): { number }
	local cf, s = part.CFrame, part.Size
	local hx, hy, hz = s.X / 2, s.Y / 2, s.Z / 2
	local min = { math.huge, math.huge, math.huge }
	local max = { -math.huge, -math.huge, -math.huge }
	for _, sx in ipairs({ -hx, hx }) do
		for _, sy in ipairs({ -hy, hy }) do
			for _, sz in ipairs({ -hz, hz }) do
				local w = cf.Position + cf.RightVector * sx + cf.UpVector * sy + cf.LookVector * sz
				local t = { w.X, w.Y, w.Z }
				for i = 1, 3 do
					min[i] = math.min(min[i], t[i])
					max[i] = math.max(max[i], t[i])
				end
			end
		end
	end
	return { min[1], min[2], min[3], max[1], max[2], max[3] }
end

local function partRec(part: any): any
	local a = aabbOf(part)
	return {
		path = PlaceV81.fullName(game, part),
		className = part.ClassName,
		name = part.Name,
		shape = if part:IsA("Part") then shortEnum(tostring(part.Shape)) else "",
		pos = v3(part.CFrame.Position),
		size = v3(part.Size),
		right = v3(part.CFrame.RightVector),
		look = v3(part.CFrame.LookVector),
		rgb = rgbOf(part),
		material = shortEnum(tostring(part.Material)),
		transparency = part.Transparency,
		collide = part.CanCollide,
		query = part.CanQuery,
		touch = part.CanTouch,
		anchored = part.Anchored,
		aabb = a,
		top = a[5],
		bottom = a[2],
		attrs = part:GetAttributes(),
	}
end

-- ===== 1. Pack podiums: Pedestal_p1..p6 + their zone deco dais and glow ring =====
local pedestalFolder = PlaceV81.resolveDot(game, "Workspace.MapAdditions.PackPedestals")
local zonesRoot = PlaceV81.resolveDot(game, "Workspace.MapAdditions.Zones")
local pedestals: { any } = {}
if pedestalFolder ~= nil then
	for _, ped in ipairs(pedestalFolder:GetChildren()) do
		if ped:IsA("BasePart") then
			local zone = tonumber(string.match(ped.Name, "Pedestal_p(%d+)$") or "") or 0
			local rec = partRec(ped)
			rec.zone = zone
			local z = zonesRoot and zonesRoot:FindFirstChild("ZoneDeco_p" .. tostring(zone))
			if z ~= nil then
				local dais = z:FindFirstChild("PedestalDais")
				if dais ~= nil and dais:IsA("BasePart") then
					rec.dais = partRec(dais)
				end
				local rings: { any } = {}
				local ringChildren: { any } = {}
				for _, c in ipairs(z:GetChildren()) do
					local num = tonumber(string.match(c.Name, "^PedestalDaisRing_(%d+)$") or "")
					if num ~= nil and c:IsA("BasePart") then
						table.insert(ringChildren, { n = num, node = c })
					end
				end
				table.sort(ringChildren, function(a, b)
					return a.n < b.n
				end)
				for _, rc in ipairs(ringChildren) do
					local ring = rc.node
					local rr = partRec(ring)
					rr.index = rc.n
					local c = rr.pos
					local d = rec.dais
					if d ~= nil then
						local dx, dz = c[1] - d.pos[1], c[3] - d.pos[3]
						rr.radius = math.sqrt(dx * dx + dz * dz)
						rr.chord = rr.size[1]
						rr.arcDeg = math.deg(2 * math.asin(math.min(1, (rr.chord / 2) / math.max(rr.radius, 1e-6))))
						rr.gapToDais = rr.bottom - d.top
					end
					table.insert(rings, rr)
				end
				rec.rings = rings
				rec.ringCount = #rings
				if #rings > 0 then
					rec.ringCoverageDeg = 0
					for _, r in ipairs(rings) do
						rec.ringCoverageDeg += r.arcDeg or 0
					end
					rec.ringRadius = rings[1].radius
				end
			end
			table.insert(pedestals, rec)
		end
	end
end
table.sort(pedestals, function(a, b)
	return a.zone < b.zone
end)

-- ===== 2. Hatch pads: Plot1..5 =====
local plotYard = PlaceV81.resolveDot(game, "Workspace.MapAdditions.PlotYard")
local plots: { any } = {}
if plotYard ~= nil then
	for i = 1, 5 do
		local plot = plotYard:FindFirstChild("Plot" .. tostring(i))
		if plot ~= nil then
			local rec: any = { plot = i, path = PlaceV81.fullName(game, plot), rings = {}, marks = {} }
			local pad = plot:FindFirstChild("Pad")
			if pad ~= nil and pad:IsA("BasePart") then
				rec.pad = partRec(pad)
			end
			local ped = plot:FindFirstChild("Pedestal")
			if ped ~= nil and ped:IsA("BasePart") then
				rec.pedestal = partRec(ped)
			end
			local core = plot:FindFirstChild("HatchPadCore")
			if core ~= nil and core:IsA("BasePart") then
				rec.core = partRec(core)
			end
			for _, c in ipairs(plot:GetChildren()) do
				if c:IsA("BasePart") then
					local num = tonumber(string.match(c.Name, "^HatchPadRing_(%d+)$") or "")
					if num ~= nil then
						local rr = partRec(c)
						rr.index = num
						if rec.core ~= nil then
							local dx, dz = rr.pos[1] - rec.core.pos[1], rr.pos[3] - rec.core.pos[3]
							rr.radius = math.sqrt(dx * dx + dz * dz)
							rr.arcDeg = math.deg(2 * math.asin(math.min(1, (rr.size[1] / 2) / math.max(rr.radius, 1e-6))))
						end
						table.insert(rec.rings, rr)
					end
					local mnum = tonumber(string.match(c.Name, "^PerfV81_HatchPadMark_(%d+)$") or "")
					if mnum ~= nil then
						local mr = partRec(c)
						mr.index = mnum
						table.insert(rec.marks, mr)
					end
				end
			end
			table.sort(rec.rings, function(a, b)
				return a.index < b.index
			end)
			table.sort(rec.marks, function(a, b)
				return a.index < b.index
			end)
			if #rec.rings > 0 then
				rec.ringCount = #rec.rings
				rec.ringCoverageDeg = 0
				for _, r in ipairs(rec.rings) do
					rec.ringCoverageDeg += r.arcDeg or 0
				end
				rec.ringRadius = rec.rings[1].radius
			end
			if rec.core ~= nil then
				rec.hatchCentre = { rec.core.pos[1], rec.core.pos[3] }
			end
			table.insert(plots, rec)
		end
	end
end

-- ===== 3. Script facts (runtime prompt, pack box, carry state, feedback) =====
local function sourceOf(path: string): string
	local inst = PlaceV81.resolveDot(game, path)
	if inst ~= nil and inst:IsA("LuaSourceContainer") then
		return (inst :: any).Source
	end
	return ""
end

local function countMatches(hay: string, needle: string): number
	local n, pos = 0, 1
	while true do
		local a, b = string.find(hay, needle, pos, true)
		if a == nil then
			break
		end
		n += 1
		pos = b + 1
	end
	return n
end

local function lineAfter(src: string, needle: string): string
	local a = string.find(src, needle, 1, true)
	if a == nil then
		return ""
	end
	local nl = string.find(src, "\n", a, true)
	return string.sub(src, a, if nl then nl - 1 else #src)
end

local function numAfter(src: string, needle: string): number
	local line = lineAfter(src, needle)
	return tonumber(string.match(line, "([%-]?[%d%.]+)%s*$") or "") or -1
end

-- Returns the slice that starts at startNeedle and ends after endNeedle (plain substring search).
local function sliceBetween(src: string, startNeedle: string, endNeedle: string): string
	local a = string.find(src, startNeedle, 1, true)
	if a == nil then
		return ""
	end
	local b = string.find(src, endNeedle, a + #startNeedle, true)
	if b == nil then
		return ""
	end
	return string.sub(src, a, b + #endNeedle - 1)
end

local function blockBraces(src: string, startNeedle: string): string
	local a = string.find(src, startNeedle, 1, true)
	if a == nil then
		return ""
	end
	local depth, i = 0, a
	while i <= #src do
		local ch = string.sub(src, i, i)
		if ch == "{" then
			depth += 1
		elseif ch == "}" then
			depth -= 1
			if depth == 0 then
				return string.sub(src, a, i)
			end
		end
		i += 1
	end
	return ""
end

local gameServer = sourceOf("ServerScriptService.GameServer")
local hatchClient = sourceOf("StarterPlayer.StarterPlayerScripts.HatchClient")
local hudClient = sourceOf("StarterGui.Hud.HudClient")
local audioLogic = sourceOf("ReplicatedStorage.AudioLogic")
local vfxCatalog = sourceOf("ReplicatedStorage.VfxV81.VfxV81Catalog")
local allScripts = ""
local extractedDir = "devtools/extracted"
if fs.isDir(extractedDir) then
	for _, name in ipairs(fs.readDir(extractedDir)) do
		if string.match(name, "%.luau$") then
			allScripts ..= fs.readFile(extractedDir .. "/" .. name) .. "\n"
		end
	end
end

local takeFn = sliceBetween(gameServer, "function takePack(player, packId)", "\treturn true, pack.name\nend")
local prompt = {
	actionText = string.match(lineAfter(gameServer, "prompt.ActionText"), '"([^"]*)"') or "",
	objectTextExpr = string.match(lineAfter(gameServer, "prompt.ObjectText"), "=%s*(.+)$") or "",
	holdDuration = numAfter(gameServer, "prompt.HoldDuration"),
	maxActivationDistance = numAfter(gameServer, "prompt.MaxActivationDistance"),
	requiresLineOfSight = string.match(lineAfter(gameServer, "prompt.RequiresLineOfSight"), "=%s*(%a+)$") or "",
	promptCount = countMatches(gameServer, 'Instance.new("ProximityPrompt")'),
}
local carry = {
	attributeWrites = countMatches(gameServer, 'SetAttribute("CarryingPackId"'),
	clientRefs = countMatches(hatchClient, "CarryingPackId") + countMatches(hudClient, "CarryingPackId"),
	carriedPackModelRefs = countMatches(allScripts, "CarriedPackModel") + countMatches(allScripts, "PackCarryModel") + countMatches(hudClient, "CarryingPackId"),
	slowPercentLine = lineAfter(gameServer, "GameConfig.CarrySlowPercent"),
}
local feedback = {
	takePackCallsAudio = countMatches(takeFn, "audioCue"),
	takePackCallsVfx = countMatches(takeFn, "vfxCue"),
	audioHasTakeCue = string.find(audioLogic, "take_pack", 1, true) ~= nil or string.find(audioLogic, '"pack_take"', 1, true) ~= nil,
	vfxHasTakeCue = string.find(vfxCatalog, "take_pack", 1, true) ~= nil,
}
local hatchPadRefs = {
	scriptRefs = countMatches(allScripts, "HatchPadCore") + countMatches(allScripts, "HatchPadRing_") + countMatches(allScripts, "HatchPadMark_"),
}

local promptParentBlock = sliceBetween(gameServer, '\t\t\t\tlocal prompt = Instance.new("ProximityPrompt")\n', "\t\t\t\tprompt.Parent = ped\n")
local labelBlock = sliceBetween(gameServer, "\t\t\t\tfor _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do\n", "\t\t\t\t\tstroke.Parent = t\n\t\t\t\tend\n")
local takenBlock = sliceBetween(gameServer, '\tlocal prompt = ped:FindFirstChildOfClass("ProximityPrompt")\n', "\t\tprompt.Enabled = not taken\n\tend\n")
local packVisualBlock = sliceBetween(gameServer, 'visual.Name = "PackVisual"', "visual.Parent = ped\n")
local packBox = {
	visualSize = string.match(lineAfter(packVisualBlock, "visual.Size ="), "=%s*(.+)$") or "",
	visualYOffset = lineAfter(packVisualBlock, "visual.CFrame ="),
	pixelsPerStud = numAfter(packVisualBlock, "sg.PixelsPerStud"),
	textExpr = string.match(lineAfter(packVisualBlock, "t.Text ="), "=%s*(.+)$") or "",
	textScaled = string.match(lineAfter(packVisualBlock, "t.TextScaled"), "=%s*(%a+)$") or "",
	textWrappedPresent = string.find(packVisualBlock, "t.TextWrapped", 1, true) ~= nil,
	fontLine = lineAfter(packVisualBlock, "t.FontFace ="),
	accentsBlock = blockBraces(gameServer, "local PEDESTAL_ACCENTS = {"),
	restockSeconds = numAfter(gameServer, "local RESTOCK_SECONDS ="),
	reachDistance = numAfter(gameServer, "local REACH_DISTANCE ="),
	promptParentBlock = promptParentBlock,
	labelBlock = labelBlock,
	takenBlock = takenBlock,
}

-- ===== 4. Counts =====
local RUNTIME = 893
local budget = PlaceV81.budget(game, RUNTIME)
local assets = PlaceV81.assetIds(game)

-- ===== 5. Ground height under one podium and beside one plot hatch pad =====
local groundProbe: any = {}
local function probeGround(x: number, z: number): number?
	local best: number? = nil
	for _, d in ipairs(ws:GetDescendants()) do
		if d:IsA("BasePart") and d.CanCollide then
			local a = aabbOf(d)
			if x >= a[1] - 1e-3 and x <= a[4] + 1e-3 and z >= a[3] - 1e-3 and z <= a[6] + 1e-3 then
				if a[5] <= 17.0 then
					if best == nil or a[5] > best then
						best = a[5]
					end
				end
			end
		end
	end
	return best
end
if #pedestals > 0 then
	local p = pedestals[1]
	groundProbe.podium1Road = probeGround(p.pos[1] + 9.0, p.pos[3])
end
if #plots > 0 and plots[1].core ~= nil then
	local c = plots[1].core.pos
	groundProbe.hatchPlot1Pad = probeGround(c[1] + 6.5, c[3])
end

local assetCount = 0
for _ in pairs(assets) do
	assetCount += 1
end

local out = {
	pass = "QC Pack V81",
	passVersion = "0.105.0",
	liveVersion = "0.104.0",
	place = placePath,
	markers = {
		s1 = rep:GetAttribute("QcPackV81"),
		s2 = rep:GetAttribute("QcPackV81S2"),
		s3 = rep:GetAttribute("QcPackV81S3"),
	},
	workspaceParts = budget.workspaceParts,
	runtimeParts = RUNTIME,
	partsTotal = budget.partsTotal,
	billboardGui = budget.billboardGui,
	surfaceGui = budget.surfaceGui,
	images = budget.images,
	visibleParts = budget.visibleParts,
	drawCallProxies = budget.drawCallProxies,
	assetIdCount = assetCount,
	gameConfigVersion = string.match(sourceOf("ReplicatedStorage.GameConfig"), 'GameConfig%.Version%s*=%s*"([^"]+)"') or "unknown",
	pedestals = pedestals,
	plots = plots,
	script = {
		prompt = prompt,
		carry = carry,
		feedback = feedback,
		hatchPadRefs = hatchPadRefs,
		packBox = packBox,
	},
	groundProbe = groundProbe,
}

fs.writeFile(outPath, serde.encode("json", out, true))
print(string.format(
	"[qc_pack_v81] audit: %d pedestals, %d plots, %d workspace parts, %d proxies, GameConfig %s -> %s",
	#pedestals, #plots, budget.workspaceParts, budget.drawCallProxies, out.gameConfigVersion, outPath
))
