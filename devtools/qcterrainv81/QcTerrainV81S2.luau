--!strict
-- QcTerrainV81S2: pure data, edit model and validators for Ground and Terrain QC pass V81,
-- stage 2 (G9..G13). No Roblox APIs, so the Lune tests, apply script, check script and
-- render helpers can load this exact file.
--
-- Stage 2 applies on top of stage 1 (marker Workspace.MapAdditions.QcTerrainV81 = "V81-QC"):
--   G9  Paves: 16 Pave textures onto one 16-stud world grid (origin -312, 376) with
--       OffsetStudsU/V (29 property edits on 16 parts; 3 offsets are already 0).
--   G10 Zone lanes: lighten Road part + Texture tint per zone and p4 Path part colour for
--       WCAG contrast >= 1.35 (13 edits on 7 parts; Base already has the target colour).
--   G11 Curb glow strips: width 0.22 -> 0.30 studs, centre x and top 16.45 kept (12 edits).
--   G12 Curbs: CanCollide = false -> true, 0.42-stud step (12 edits).
--   G13 Plot paths/dividers: recolour to hub navy #3D4E78, share the TerrainV78_hub_plaza
--       Texture grid (Face Top, 16 x 16, world-aligned offset) on 9 parts and lower
--       DividerPath top 16.17 -> 16.16 (9 colours + 4 PosY + 9 Texture children = 22 edits).
-- Total: 88 edits on 44 parts, 0 BaseParts added or removed, +9 Texture children.
--
-- Pass marker: ReplicatedStorage attribute QcTerrainV81S2 = "V81-QC-T-S2".

local QcTerrainV81 = require("./QcTerrainV81")

local QcTerrainV81S2: any = {}

QcTerrainV81S2.PassName = "Ground and terrain QC pass (V81), stage 2"
QcTerrainV81S2.MarkerParent = "ReplicatedStorage"
QcTerrainV81S2.Marker = "QcTerrainV81S2"
QcTerrainV81S2.MarkerValue = "V81-QC-T-S2"

QcTerrainV81S2.PlotNavy = "#3D4E78"
QcTerrainV81S2.PlotPathTint = "#B9A6FF"
QcTerrainV81S2.HubTextureName = "TerrainV78_hub_plaza"
QcTerrainV81S2.HubTextureAsset = "rbxassetid://127418323810587"
QcTerrainV81S2.CurbGlowOldWidth = 0.22
QcTerrainV81S2.CurbGlowWidth = 0.30
QcTerrainV81S2.CurbGlowXOffset = 17.22
QcTerrainV81S2.DividerOldY = 16.13
QcTerrainV81S2.DividerNewY = 16.12
QcTerrainV81S2.PlotPathY = 16.12
QcTerrainV81S2.PlotPathZ = 675.75
QcTerrainV81S2.PlotPathSize = { 5, 0.08, 8.5 }
QcTerrainV81S2.DividerZ = 698.75
QcTerrainV81S2.DividerSize = { 2.4, 0.08, 54.5 }

-- Old and target colours. Base part/tint already match the target in every zone, so only the
-- Road part + Texture tint change, plus the p4 Path part colour.
QcTerrainV81S2.ZoneColors = {
	p1 = { base = "#2E2B40", roadOld = "#3A3648", roadNew = "#4A4560" },
	p2 = { base = "#27304F", roadOld = "#303C5E", roadNew = "#4A6088" },
	p3 = { base = "#20343D", roadOld = "#2A4049", roadNew = "#48606E" },
	p4 = { base = "#251F4E", roadOld = "#322B62", roadNew = "#554B9A", pathOld = "#2A1680", pathNew = "#B9A6FF" },
	p5 = { base = "#252E40", roadOld = "#303A4E", roadNew = "#4C5D7A" },
	p6 = { base = "#1B172B", roadOld = "#261F3C", roadNew = "#4A4263" },
}

QcTerrainV81S2.PlotPathCount = 5
QcTerrainV81S2.DividerCount = 4

-- Extra pins used by existing terrain/sections tests when the stage 2 marker is present.
QcTerrainV81S2.PartColorByPath = {}
QcTerrainV81S2.TextureColorByPath = {}
for i = 1, 6 do
	local id = "p" .. tostring(i)
	local col = QcTerrainV81S2.ZoneColors[id]
	local basePath = "MapAdditions.Terrain.Zone_" .. id .. ".Ground_" .. id .. "_Base"
	local roadPath = "MapAdditions.Terrain.Zone_" .. id .. ".Ground_" .. id .. "_Road"
	QcTerrainV81S2.PartColorByPath[basePath] = col.base
	QcTerrainV81S2.PartColorByPath[roadPath] = col.roadNew
	QcTerrainV81S2.TextureColorByPath[roadPath] = col.roadNew
end
local p4Path = "MapAdditions.Terrain.Zone_p4.Ground_p4_Path"
QcTerrainV81S2.PartColorByPath[p4Path] = QcTerrainV81S2.ZoneColors.p4.pathNew

local function hexByte(hex: string, at: number): number
	return tonumber(string.sub(hex, at, at + 1), 16) or 0
end

function QcTerrainV81S2.hexToRgb(hex: string): { number }
	return { hexByte(hex, 2), hexByte(hex, 4), hexByte(hex, 6) }
end

function QcTerrainV81S2.rgbToHex(c: any): string
	local function b(v: number): number
		return math.floor(math.max(0, math.min(255, v * 255 + 0.5)))
	end
	return string.format("#%02X%02X%02X", b(c.R), b(c.G), b(c.B))
end

local function channel(v: number): number
	local c = v / 255
	if c <= 0.03928 then
		return c / 12.92
	end
	return ((c + 0.055) / 1.055) ^ 2.4
end

function QcTerrainV81S2.luminance(hex: string): number
	local r, g, b = hexByte(hex, 2), hexByte(hex, 4), hexByte(hex, 6)
	return 0.2126 * channel(r) + 0.7152 * channel(g) + 0.0722 * channel(b)
end

function QcTerrainV81S2.contrast(a: string, b: string): number
	local l1, l2 = QcTerrainV81S2.luminance(a), QcTerrainV81S2.luminance(b)
	if l1 < l2 then
		l1, l2 = l2, l1
	end
	return (l1 + 0.05) / (l2 + 0.05)
end

local function plotPathPath(k: number): string
	return "MapAdditions.SectionsV78.PlotRow.PlotPaths.PlotPath_" .. tostring(k)
end

local function dividerPathPath(k: number): string
	return "MapAdditions.SectionsV78.PlotRow.PlotDividers.DividerPath_" .. tostring(k)
end

QcTerrainV81S2.PlotPathPath = plotPathPath
QcTerrainV81S2.DividerPathPath = dividerPathPath

-- ===== STAGE 2 EDITS =====
-- Each edit is one of:
--   { path, fault, kind = "number", prop = "OffU"|"OffV"|"SizeX"|"PosY", old, new }
--   { path, fault, kind = "color", prop = "PartColor"|"TexColor", old = "#hex", new = "#hex" }
--   { path, fault, kind = "bool", prop = "CanCollide", old = false, new = true }
--   { path, fault, kind = "addTexture", name, face = "Top", u, v, offU, offV, color, transparency, zIndex }
function QcTerrainV81S2.buildEdits(): { any }
	local edits: { any } = {}
	local function addNum(path: string, fault: string, prop: string, old: number, new: number)
		if math.abs(old - new) < 1e-6 then
			return
		end
		table.insert(edits, { path = path, fault = fault, kind = "number", prop = prop, old = old, new = new })
	end
	local function addColor(path: string, fault: string, prop: string, old: string, new: string)
		if old == new then
			return
		end
		table.insert(edits, { path = path, fault = fault, kind = "color", prop = prop, old = old, new = new })
	end

	-- G9: align every Pave texture to the same 16-stud world grid.
	for _, pv in ipairs(QcTerrainV81.Paves) do
		local path = "MapAdditions.Yard.Paths." .. pv.name
		local u, v = QcTerrainV81.paveOffset(pv.x, pv.z, pv.sx, pv.sz)
		if math.abs(u) < 1e-6 then
			u = 0
		end
		if math.abs(v) < 1e-6 then
			v = 0
		end
		addNum(path, "G9", "OffU", 0, u)
		addNum(path, "G9", "OffV", 0, v)
	end

	-- G10: raise Base/Road contrast to >= 1.35 and p4 Road/Path contrast to >= 1.35.
	for i = 1, 6 do
		local id = "p" .. tostring(i)
		local col = QcTerrainV81S2.ZoneColors[id]
		local roadPath = "MapAdditions.Terrain.Zone_" .. id .. ".Ground_" .. id .. "_Road"
		addColor(roadPath, "G10", "PartColor", col.roadOld, col.roadNew)
		addColor(roadPath, "G10", "TexColor", col.roadOld, col.roadNew)
	end
	addColor("MapAdditions.Terrain.Zone_p4.Ground_p4_Path", "G10", "PartColor", QcTerrainV81S2.ZoneColors.p4.pathOld, QcTerrainV81S2.ZoneColors.p4.pathNew)

	-- G11: widen each curb glow strip from 0.22 to 0.30 studs (centre x and top kept).
	-- G12: make each curb collidable (0.42-stud step).
	for i = 1, 6 do
		local id = "p" .. tostring(i)
		local root = "MapAdditions.Terrain.Zone_" .. id .. ".Ground_" .. id .. "_"
		for _, side in ipairs({ "L", "R" }) do
			addNum(root .. "CurbGlow" .. side, "G11", "SizeX", QcTerrainV81S2.CurbGlowOldWidth, QcTerrainV81S2.CurbGlowWidth)
			local curbPath = root .. "Curb" .. side
			table.insert(edits, { path = curbPath, fault = "G12", kind = "bool", prop = "CanCollide", old = false, new = true })
		end
	end

	-- G13: plot paths and dividers onto the hub navy + hub_plaza grid; divider top 16.17 -> 16.16.
	for k = 1, QcTerrainV81S2.PlotPathCount do
		local path = plotPathPath(k)
		local x = QcTerrainV81.PlotPads[k]
		local u, v = QcTerrainV81.paveOffset(x, QcTerrainV81S2.PlotPathZ, QcTerrainV81S2.PlotPathSize[1], QcTerrainV81S2.PlotPathSize[3])
		addColor(path, "G13", "PartColor", "#C8BEAA", QcTerrainV81S2.PlotNavy)
		table.insert(edits, {
			path = path,
			fault = "G13",
			kind = "addTexture",
			name = QcTerrainV81S2.HubTextureName,
			face = "Top",
			u = 16,
			v = 16,
			offU = u,
			offV = v,
			color = QcTerrainV81S2.PlotNavy,
			transparency = 0,
			zIndex = 1,
		})
	end
	for k = 1, QcTerrainV81S2.DividerCount do
		local path = dividerPathPath(k)
		local x = QcTerrainV81.PlotPads[k] + 24
		local u, v = QcTerrainV81.paveOffset(x, QcTerrainV81S2.DividerZ, QcTerrainV81S2.DividerSize[1], QcTerrainV81S2.DividerSize[3])
		addColor(path, "G13", "PartColor", "#C8BEAA", QcTerrainV81S2.PlotNavy)
		addNum(path, "G13", "PosY", QcTerrainV81S2.DividerOldY, QcTerrainV81S2.DividerNewY)
		table.insert(edits, {
			path = path,
			fault = "G13",
			kind = "addTexture",
			name = QcTerrainV81S2.HubTextureName,
			face = "Top",
			u = 16,
			v = 16,
			offU = u,
			offV = v,
			color = QcTerrainV81S2.PlotNavy,
			transparency = 0,
			zIndex = 1,
		})
	end
	return edits
end

QcTerrainV81S2.Edits = QcTerrainV81S2.buildEdits()

function QcTerrainV81S2.editCounts(edits: { any }): any
	local byFault: { [string]: number } = {}
	local byKind: { [string]: number } = {}
	local parts: { [string]: boolean } = {}
	local changedParts = 0
	for _, e in ipairs(edits) do
		byFault[e.fault] = (byFault[e.fault] or 0) + 1
		byKind[e.kind] = (byKind[e.kind] or 0) + 1
		if not parts[e.path] then
			parts[e.path] = true
			changedParts += 1
		end
	end
	return { total = #edits, parts = changedParts, byFault = byFault, byKind = byKind }
end

-- ===== PURE SNAPSHOT HELPERS (for tests and run-time checks) =====
local function near(a: number, b: number, tol: number?): boolean
	return math.abs(a - b) <= (tol or 0.002)
end

function QcTerrainV81S2.getValue(rec: any, prop: string): number?
	if prop == "PosX" then
		return rec.x
	elseif prop == "PosY" then
		return rec.y
	elseif prop == "PosZ" then
		return rec.z
	elseif prop == "SizeX" then
		return rec.sx
	elseif prop == "SizeY" then
		return rec.sy
	elseif prop == "SizeZ" then
		return rec.sz
	end
	if rec.tex == nil then
		return nil
	end
	if prop == "OffU" then
		return rec.tex.ou
	elseif prop == "OffV" then
		return rec.tex.ov
	end
	return nil
end

function QcTerrainV81S2.setNumber(rec: any, prop: string, value: number): ()
	if prop == "PosX" then
		rec.x = value
	elseif prop == "PosY" then
		rec.y = value
	elseif prop == "PosZ" then
		rec.z = value
	elseif prop == "SizeX" then
		rec.sx = value
	elseif prop == "SizeY" then
		rec.sy = value
	elseif prop == "SizeZ" then
		rec.sz = value
	elseif prop == "OffU" then
		rec.tex.ou = value
	elseif prop == "OffV" then
		rec.tex.ov = value
	else
		error("unknown numeric property: " .. prop)
	end
end

local function addedTextureRecord(e: any): any
	return {
		name = e.name,
		face = e.face,
		u = e.u,
		v = e.v,
		ou = e.offU,
		ov = e.offV,
		color = e.color,
		transparency = e.transparency,
		zIndex = e.zIndex,
		content = QcTerrainV81S2.HubTextureAsset,
	}
end

local function sameAddedTexture(rec: any, e: any): boolean
	if rec.tex == nil then
		return false
	end
	local t = rec.tex
	return t.name == e.name
		and t.face == e.face
		and near(t.u, e.u, 0.001)
		and near(t.v, e.v, 0.001)
		and near(t.ou, e.offU, 0.001)
		and near(t.ov, e.offV, 0.001)
		and t.color == e.color
end

-- In-memory transform of a snapshot map path -> record. direction = "apply" (old -> new)
-- or "revert" (new -> old). Returns (changedCount, skippedCount, errors).
function QcTerrainV81S2.transformSnapshot(snap: { [string]: any }, direction: string): (number, number, { string })
	local changed, skipped = 0, 0
	local errors: { string } = {}
	for _, e in ipairs(QcTerrainV81S2.Edits) do
		local rec = snap[e.path]
		if rec == nil then
			table.insert(errors, "anchor missing: " .. e.path)
		elseif e.kind == "addTexture" then
			if direction == "apply" then
				if sameAddedTexture(rec, e) then
					skipped += 1
				elseif rec.tex ~= nil then
					table.insert(errors, "unexpected Texture already on " .. e.path)
				else
					rec.tex = addedTextureRecord(e)
					changed += 1
				end
			else
				if rec.tex == nil then
					skipped += 1
				elseif sameAddedTexture(rec, e) then
					rec.tex = nil
					changed += 1
				else
					table.insert(errors, "Texture on " .. e.path .. " does not match stage 2")
				end
			end
		elseif e.kind == "number" then
			local from, to = (if direction == "apply" then e.old else e.new), (if direction == "apply" then e.new else e.old)
			local cur = QcTerrainV81S2.getValue(rec, e.prop)
			if cur == nil then
				table.insert(errors, "property missing: " .. e.path .. "." .. e.prop)
			elseif near(cur, to, 0.001) then
				skipped += 1
			elseif not near(cur, from, 0.002) then
				table.insert(errors, string.format("%s.%s expected %.4f, got %.4f", e.path, e.prop, from, cur))
			else
				QcTerrainV81S2.setNumber(rec, e.prop, to)
				changed += 1
			end
		elseif e.kind == "color" then
			local from, to = (if direction == "apply" then e.old else e.new), (if direction == "apply" then e.new else e.old)
			local cur
			if e.prop == "PartColor" then
				cur = rec.color
			else
				if rec.tex == nil then
					table.insert(errors, "Texture missing: " .. e.path)
				else
					cur = rec.tex.color
				end
			end
			if cur ~= nil then
				if cur == to then
					skipped += 1
				elseif cur ~= from then
					table.insert(errors, string.format("%s.%s expected %s, got %s", e.path, e.prop, from, tostring(cur)))
				else
					if e.prop == "PartColor" then
						rec.color = to
					else
						rec.tex.color = to
					end
					changed += 1
				end
			end
		elseif e.kind == "bool" then
			local from, to = (if direction == "apply" then e.old else e.new), (if direction == "apply" then e.new else e.old)
			if rec.canCollide == to then
				skipped += 1
			elseif rec.canCollide ~= from then
				table.insert(errors, "CanCollide mismatch on " .. e.path)
			else
				rec.canCollide = to
				changed += 1
			end
		end
	end
	return changed, skipped, errors
end

-- ===== PURE VALIDATORS (run on the AFTER snapshot) =====
function QcTerrainV81S2.validate(snap: { [string]: any }): { any }
	local out: { any } = {}
	local function check(ok: boolean, msg: string)
		table.insert(out, { ok = ok, msg = msg })
	end
	local function p(path: string): any
		return snap["MapAdditions." .. path]
	end
	local function bounds(rec: any): (number, number, number, number)
		return rec.x - rec.sx / 2, rec.x + rec.sx / 2, rec.z - rec.sz / 2, rec.z + rec.sz / 2
	end
	local function gridOk(minX: number, minZ: number, offU: number, offV: number): boolean
		local gx = minX + offU - QcTerrainV81.PaveGridX0
		local gz = minZ + offV - QcTerrainV81.PaveGridZ0
		local mx = math.abs(gx - math.floor(gx / 16 + 0.5) * 16)
		local mz = math.abs(gz - math.floor(gz / 16 + 0.5) * 16)
		return mx < 0.01 and mz < 0.01
	end

	-- G9: all 16 Paves share the 16-stud world grid and keep 16 x 16 tiles.
	local paveOk, paveTexOk = true, true
	for _, pv in ipairs(QcTerrainV81.Paves) do
		local rec = p("Yard.Paths." .. pv.name)
		if rec == nil or rec.tex == nil then
			paveTexOk = false
		else
			local x0, _, z0 = bounds(rec)
			if not gridOk(x0, z0, rec.tex.ou, rec.tex.ov) then
				paveOk = false
			end
			if not (near(rec.tex.u, 16, 0.001) and near(rec.tex.v, 16, 0.001)) then
				paveTexOk = false
			end
		end
	end
	check(paveOk, "G9: 16 Pave textures align on the 16-stud world grid (origin -312, 376)")
	check(paveTexOk, "G9: 16 Pave textures keep the 16 x 16 stud tile")

	-- G10: contrast >= 1.35 Base vs Road in every zone, and p4 Road vs Path.
	for i = 1, 6 do
		local id = "p" .. tostring(i)
		local base = p("Terrain.Zone_" .. id .. ".Ground_" .. id .. "_Base")
		local road = p("Terrain.Zone_" .. id .. ".Ground_" .. id .. "_Road")
		local ratio = QcTerrainV81S2.contrast(base.color, road.color)
		check(ratio >= 1.35, string.format("G10: %s Base %s vs Road %s contrast %.3f >= 1.35", id, base.color, road.color, ratio))
		check(road.tex ~= nil and road.tex.color == road.color, id .. " Road Texture tint matches its part colour")
	end
	local p4road = p("Terrain.Zone_p4.Ground_p4_Road")
	local p4path = p("Terrain.Zone_p4.Ground_p4_Path")
	local p4ratio = QcTerrainV81S2.contrast(p4road.color, p4path.color)
	check(p4ratio >= 1.35, string.format("G10: p4 Road %s vs Path %s contrast %.3f >= 1.35", p4road.color, p4path.color, p4ratio))

	-- G11 + G12: curb glow width, curb collision and step height.
	local CX = QcTerrainV81.CX
	for i = 1, 6 do
		local id = "p" .. tostring(i)
		local root = "Terrain.Zone_" .. id .. ".Ground_" .. id .. "_"
		local road = p(root .. "Road")
		for _, side in ipairs({ "L", "R" }) do
			local curb = p(root .. "Curb" .. side)
			local glow = p(root .. "CurbGlow" .. side)
			check(glow ~= nil and near(glow.sx, QcTerrainV81S2.CurbGlowWidth, 0.002), id .. " CurbGlow" .. side .. " width 0.30")
			local wantX = if side == "L" then CX - QcTerrainV81S2.CurbGlowXOffset else CX + QcTerrainV81S2.CurbGlowXOffset
			check(glow ~= nil and near(glow.x, wantX, 0.002), id .. " CurbGlow" .. side .. " centre X kept")
			check(glow ~= nil and near(glow.y + glow.sy / 2, 16.45, 0.002), id .. " CurbGlow" .. side .. " top 16.45 kept")
			check(curb ~= nil and curb.canCollide == true, id .. " Curb" .. side .. " CanCollide true")
			check(curb ~= nil and near(curb.y + curb.sy / 2, 16.42, 0.002), id .. " Curb" .. side .. " top 16.42")
			local baseTop = 16.20
			check(curb ~= nil and curb.y + curb.sy / 2 - baseTop <= 2.4, id .. " Curb" .. side .. " step under 2.4 studs")
			local roadEdge = if side == "L" then road.x - road.sx / 2 else road.x + road.sx / 2
			local inner = if side == "L" then curb.x + curb.sx / 2 else curb.x - curb.sx / 2
			check(curb ~= nil and near(inner, roadEdge, 0.002), id .. " Curb" .. side .. " inner face on road edge")
		end
	end

	-- G13: plot paths/dividers navy, textured on the hub grid and flush at top 16.16.
	local plotPathOk, dividerOk = true, true
	for k = 1, QcTerrainV81S2.PlotPathCount do
		local rec = p("SectionsV78.PlotRow.PlotPaths.PlotPath_" .. tostring(k))
		if rec == nil or rec.color ~= QcTerrainV81S2.PlotNavy or rec.tex == nil then
			plotPathOk = false
		else
			local x0, _, z0 = bounds(rec)
			if rec.tex.name ~= QcTerrainV81S2.HubTextureName
				or rec.tex.face ~= "Top"
				or not near(rec.tex.u, 16, 0.001)
				or not near(rec.tex.v, 16, 0.001)
				or rec.tex.color ~= QcTerrainV81S2.PlotNavy
				or not gridOk(x0, z0, rec.tex.ou, rec.tex.ov)
				or not near(rec.y + rec.sy / 2, 16.16, 0.002) then
				plotPathOk = false
			end
		end
	end
	for k = 1, QcTerrainV81S2.DividerCount do
		local rec = p("SectionsV78.PlotRow.PlotDividers.DividerPath_" .. tostring(k))
		if rec == nil or rec.color ~= QcTerrainV81S2.PlotNavy or rec.tex == nil then
			dividerOk = false
		else
			local x0, _, z0 = bounds(rec)
			if rec.tex.name ~= QcTerrainV81S2.HubTextureName
				or rec.tex.face ~= "Top"
				or not near(rec.tex.u, 16, 0.001)
				or not near(rec.tex.v, 16, 0.001)
				or rec.tex.color ~= QcTerrainV81S2.PlotNavy
				or not gridOk(x0, z0, rec.tex.ou, rec.tex.ov)
				or not near(rec.y + rec.sy / 2, 16.16, 0.002) then
				dividerOk = false
			end
		end
	end
	check(plotPathOk, "G13: 5 PlotPaths navy, hub_plaza Texture on the world grid, top 16.16")
	check(dividerOk, "G13: 4 DividerPaths navy, hub_plaza Texture on the world grid, top 16.16")
	return out
end

return QcTerrainV81S2
