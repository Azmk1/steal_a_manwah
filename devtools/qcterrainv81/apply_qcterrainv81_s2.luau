--!strict
-- apply_qcterrainv81_s2.luau: Ground and Terrain QC pass V81, stage 2 apply and rollback.
-- Headless, no Studio. Run from the repo root:
--   lune run devtools/qcterrainv81/apply_qcterrainv81_s2.luau                    -- dry run
--   lune run devtools/qcterrainv81/apply_qcterrainv81_s2.luau --apply            -- write place
--   lune run devtools/qcterrainv81/apply_qcterrainv81_s2.luau --apply --place /tmp/Place_qct_s2.rbxl
--   lune run devtools/qcterrainv81/apply_qcterrainv81_s2.luau --rollback --apply
--   lune run devtools/qcterrainv81/apply_qcterrainv81_s2.luau --rollback <json> --apply
-- Options: --place <path> (default Place1.rbxl), --rollback [json], --rollback-file <json>.
--
-- Stage 2 applies on top of stage 1: marker ReplicatedStorage.QcTerrainV81S2 = "V81-QC-T-S2".
-- A second --apply prints "already applied" and writes nothing. Every anchor and old value is
-- checked before any write; any mismatch stops with nothing written. --rollback restores every
-- touched part and Texture, removes the 9 added Texture children and clears the marker; the
-- place returns byte-identical to the source (Paves restore their original Texture through a
-- saved model blob so default-0 OffsetStudsU/V is not serialised explicitly).
-- Never changes GameConfig.Version, never writes .env, never runs publish.mjs, no network.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local QcTerrainV81S2 = require("./QcTerrainV81S2")

local args = process.args
local function flag(name: string): string?
	for i, a in ipairs(args) do
		if a == name and args[i + 1] ~= nil and string.sub(args[i + 1], 1, 2) ~= "--" then
			return args[i + 1]
		end
	end
	return nil
end

local placePath = flag("--place") or "Place1.rbxl"
if not fs.metadata(placePath) then
	if flag("--place") == nil and fs.metadata("../Place1.rbxl") then
		placePath = "../Place1.rbxl"
	end
end
local apply = table.find(args, "--apply") ~= nil
local inDevtools = fs.metadata("devtools") == nil and fs.metadata("../devtools") ~= nil
local defaultRb = if inDevtools then "../devtools/qcterrainv81/rollback_qcterrainv81_s2.json" else "devtools/qcterrainv81/rollback_qcterrainv81_s2.json"
local rollbackOut = flag("--rollback-file") or (if placePath == "Place1.rbxl" or placePath == "../Place1.rbxl" then defaultRb else placePath .. ".rollback_qcterrainv81_s2.json")
local rollbackArg: string? = nil
if table.find(args, "--rollback") ~= nil then
	rollbackArg = flag("--rollback") or defaultRb
end

local game = roblox.deserializePlace(fs.readFile(placePath))
local workspace = game:GetService("Workspace")
local replicatedStorage = game:GetService("ReplicatedStorage")
local mapAdditions = workspace:FindFirstChild("MapAdditions")
if mapAdditions == nil then
	error("anchor invalid: Workspace.MapAdditions missing (run stage 1 first)")
end

local function resolve(path: string): any
	local cur: any = workspace
	for seg in string.gmatch(path, "[^%.]+") do
		if cur == nil then
			return nil
		end
		cur = cur:FindFirstChild(seg)
	end
	return cur
end

local function mustPart(path: string): any
	local inst = resolve(path)
	if inst == nil then
		error("anchor invalid: missing " .. path)
	end
	if not inst:IsA("BasePart") then
		error("anchor invalid: " .. path .. " is not a BasePart")
	end
	return inst
end

local function findTexture(part: any, name: string?): any
	local found: any = nil
	for _, child in ipairs(part:GetChildren()) do
		if child:IsA("Texture") and (name == nil or child.Name == name) then
			if found ~= nil and name == nil then
				error("anchor invalid: " .. part.Name .. " has more than one Texture child")
			end
			if found == nil then
				found = child
			end
		end
	end
	return found
end

local function mustTexture(path: string): any
	local part = mustPart(path)
	local tex = findTexture(part)
	if tex == nil then
		error("anchor invalid: " .. path .. " has no Texture child")
	end
	return tex
end

local function colorFromHex(hex: string): any
	local rgb = QcTerrainV81S2.hexToRgb(hex)
	return roblox.Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

local function colorHex(c: any): string
	return QcTerrainV81S2.rgbToHex(c)
end

local function cframeOf(part: any): { number }
	local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = part.CFrame:GetComponents()
	return { x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 }
end

local function snapshotPart(part: any): any
	local rec: any = {
		cframe = cframeOf(part),
		size = { part.Size.X, part.Size.Y, part.Size.Z },
		color = { part.Color.R, part.Color.G, part.Color.B },
		canCollide = part.CanCollide,
	}
	local tex = findTexture(part)
	if tex ~= nil then
		rec.tex = {
			name = tex.Name,
			u = tex.StudsPerTileU,
			v = tex.StudsPerTileV,
			ou = tex.OffsetStudsU,
			ov = tex.OffsetStudsV,
			color = { tex.Color3.R, tex.Color3.G, tex.Color3.B },
		}
	end
	return rec
end

local function currentValue(part: any, prop: string): number
	if prop == "PosX" then
		return part.CFrame.Position.X
	elseif prop == "PosY" then
		return part.CFrame.Position.Y
	elseif prop == "PosZ" then
		return part.CFrame.Position.Z
	elseif prop == "SizeX" then
		return part.Size.X
	elseif prop == "SizeY" then
		return part.Size.Y
	elseif prop == "SizeZ" then
		return part.Size.Z
	end
	local tex = findTexture(part)
	if tex == nil then
		error("no Texture child on " .. part.Name)
	end
	if prop == "OffU" then
		return tex.OffsetStudsU
	elseif prop == "OffV" then
		return tex.OffsetStudsV
	end
	error("unknown property: " .. prop)
end

local function setNumber(part: any, prop: string, value: number): ()
	if prop == "SizeX" or prop == "SizeY" or prop == "SizeZ" then
		local s = part.Size
		if prop == "SizeX" then
			part.Size = roblox.Vector3.new(value, s.Y, s.Z)
		elseif prop == "SizeY" then
			part.Size = roblox.Vector3.new(s.X, value, s.Z)
		else
			part.Size = roblox.Vector3.new(s.X, s.Y, value)
		end
		return
	end
	if prop == "PosX" or prop == "PosY" or prop == "PosZ" then
		local c = cframeOf(part)
		if prop == "PosX" then
			c[1] = value
		elseif prop == "PosY" then
			c[2] = value
		else
			c[3] = value
		end
		part.CFrame = roblox.CFrame.new(c[1], c[2], c[3], c[4], c[5], c[6], c[7], c[8], c[9], c[10], c[11], c[12])
		return
	end
	local tex = findTexture(part)
	if tex == nil then
		error("no Texture child on " .. part.Name)
	end
	if prop == "OffU" then
		tex.OffsetStudsU = value
	elseif prop == "OffV" then
		tex.OffsetStudsV = value
	else
		error("unknown property: " .. prop)
	end
end

local function targetCurrent(part: any, e: any): boolean
	if e.kind == "number" then
		local ok, cur = pcall(currentValue, part, e.prop)
		return ok and math.abs(cur - e.new) <= 0.001
	elseif e.kind == "color" then
		if e.prop == "PartColor" then
			return colorHex(part.Color) == e.new
		end
		local tex = findTexture(part)
		return tex ~= nil and colorHex(tex.Color3) == e.new
	elseif e.kind == "bool" then
		return part.CanCollide == e.new
	elseif e.kind == "addTexture" then
		return false
	end
	return false
end

-- Once any Texture has a non-default OffsetStudsU/V, the place serialiser materialises
-- default-0 OffsetStudsU/V on every Texture when the file is read back. Rollback rebuilds every
-- remaining Texture from its effective values without touching OffsetStuds/ZIndex (defaults) so
-- the saved file omits them again and returns byte-identical. Texture children are re-created in
-- their original sibling order (all textured parts have Texture last, or Texture-only children).
local function resetAllTextures(game: any): ()
	local plans: { any } = {}
	for _, d in ipairs(game:GetDescendants()) do
		if d:IsA("BasePart") then
			local list: { any } = {}
			for _, c in ipairs(d:GetChildren()) do
				if c:IsA("Texture") then
					table.insert(list, {
						name = c.Name,
						face = c.Face,
						content = c.TextureContent,
						u = c.StudsPerTileU,
						v = c.StudsPerTileV,
						color = c.Color3,
						transparency = c.Transparency,
						zIndex = c.ZIndex,
						attrs = c:GetAttributes(),
					})
				end
			end
			if #list > 0 then
				table.insert(plans, { part = d, texs = list })
			end
		end
	end
	for _, plan in ipairs(plans) do
		for _, c in ipairs(plan.part:GetChildren()) do
			if c:IsA("Texture") then
				c:Destroy()
			end
		end
		for _, rec in ipairs(plan.texs) do
			local n = roblox.Instance.new("Texture")
			n.Name = rec.name
			n.Face = rec.face
			n.TextureContent = rec.content
			n.StudsPerTileU = rec.u
			n.StudsPerTileV = rec.v
			n.Color3 = rec.color
			n.Transparency = rec.transparency
			if rec.zIndex ~= 1 then
				n.ZIndex = rec.zIndex
			end
			for k, v in pairs(rec.attrs) do
				n:SetAttribute(k, v)
			end
			n.Parent = plan.part
		end
	end
end

-- ===== ROLLBACK MODE =====
if rollbackArg ~= nil then
	if not fs.metadata(rollbackArg) then
		error("rollback file missing: " .. rollbackArg)
	end
	local rb = serde.decode("json", fs.readFile(rollbackArg))
	local marker = replicatedStorage:GetAttribute(QcTerrainV81S2.Marker)
	if marker == nil then
		print(string.format("[qcterrainv81s2] already rolled back: ReplicatedStorage has no %s marker. No changes written.", QcTerrainV81S2.Marker))
		process.exit(0)
	end
	if marker ~= QcTerrainV81S2.MarkerValue or rb.version ~= QcTerrainV81S2.MarkerValue then
		error(string.format("marker mismatch: place %s=%s, rollback file %s", QcTerrainV81S2.Marker, tostring(marker), tostring(rb.version)))
	end
	-- Validate every rollback anchor before any write.
	for _, rec in ipairs(rb.parts) do
		local part = mustPart(rec.path)
		if rec.addedTexture then
			if findTexture(part, rec.addedTextureName) == nil then
				error("rollback anchor invalid: added Texture missing on " .. rec.path)
			end
		end
		if rec.texColorEdited and (rec.tex == nil or findTexture(part, rec.tex.name) == nil) then
			error("rollback anchor invalid: Texture " .. tostring(rec.tex and rec.tex.name) .. " missing on " .. rec.path)
		end
	end
	print(string.format("[qcterrainv81s2] %s ROLLBACK %s", QcTerrainV81S2.MarkerValue, if apply then "" else "DRY RUN "))
	print(string.format("  restore %d parts from %s", #rb.parts, rollbackArg))
	if apply then
		for i = #rb.parts, 1, -1 do
			local rec = rb.parts[i]
			local part = mustPart(rec.path)
			if rec.addedTexture then
				local added = findTexture(part, rec.addedTextureName)
				if added ~= nil then
					added:Destroy()
				end
			end
			if rec.posEdited and type(rec.cframe) == "table" and #rec.cframe == 12 then
				local c = rec.cframe
				part.CFrame = roblox.CFrame.new(c[1], c[2], c[3], c[4], c[5], c[6], c[7], c[8], c[9], c[10], c[11], c[12])
			end
			if rec.sizeEdited and type(rec.size) == "table" and #rec.size == 3 then
				part.Size = roblox.Vector3.new(rec.size[1], rec.size[2], rec.size[3])
			end
			if rec.partColorEdited and type(rec.color) == "table" and #rec.color == 3 then
				part.Color = roblox.Color3.new(rec.color[1], rec.color[2], rec.color[3])
			end
			if rec.collideEdited then
				part.CanCollide = rec.canCollide
			end
			if rec.texColorEdited and type(rec.tex) == "table" and type(rec.tex.color) == "table" then
				local tex = findTexture(part, rec.tex.name)
				if tex == nil then
					error("rollback failed: Texture " .. tostring(rec.tex.name) .. " missing on " .. rec.path)
				end
				tex.Color3 = roblox.Color3.new(rec.tex.color[1], rec.tex.color[2], rec.tex.color[3])
			end
		end
		resetAllTextures(game)
		replicatedStorage:SetAttribute(QcTerrainV81S2.Marker, nil)
		fs.writeFile(placePath, roblox.serializePlace(game))
		print(string.format("  WROTE %s (rolled back, marker cleared)", placePath))
	else
		print("  dry run only: no file written. Re-run with --rollback " .. rollbackArg .. " --apply to restore.")
	end
	process.exit(0)
end

-- ===== APPLY MODE =====
local marker = replicatedStorage:GetAttribute(QcTerrainV81S2.Marker)
if marker ~= nil then
	if marker ~= QcTerrainV81S2.MarkerValue then
		error(string.format("ReplicatedStorage has %s=%s but this script is %s; refusing to mix passes", QcTerrainV81S2.Marker, tostring(marker), QcTerrainV81S2.MarkerValue))
	end
	print(string.format("[qcterrainv81s2] already applied (%s): marker %s=%s. No changes written.", QcTerrainV81S2.MarkerValue, QcTerrainV81S2.Marker, QcTerrainV81S2.MarkerValue))
	print(string.format("[qcterrainv81s2] place file untouched: %s", placePath))
	process.exit(0)
end

local edits = QcTerrainV81S2.Edits
local counts = QcTerrainV81S2.editCounts(edits)
print(string.format("[qcterrainv81s2] %s %s", QcTerrainV81S2.MarkerValue, if apply then "APPLY" else "DRY RUN"))
print(string.format("  place        : %s", placePath))
print(string.format("  edits        : %d stage 2 edits on %d parts, 0 parts added/removed, +9 Texture children", counts.total, counts.parts))

-- Pass 1: validate every anchor and every old value before any write.
local toApply, skipped = 0, 0
local touched: { [string]: any } = {}
local touchedOrder: { string } = {}
local touchedFlags: { [string]: { [string]: boolean } } = {}
local failures: { string } = {}
for _, e in ipairs(edits) do
	local part = resolve(e.path)
	local needsApply = false
	if part == nil or not part:IsA("BasePart") then
		table.insert(failures, "anchor missing: Workspace." .. e.path)
	elseif e.kind == "number" then
		local ok, cur = pcall(currentValue, part, e.prop)
		if not ok then
			table.insert(failures, "anchor invalid: Workspace." .. e.path .. "." .. e.prop .. " " .. tostring(cur))
		elseif math.abs(cur - e.new) <= 0.001 then
			skipped += 1
		elseif math.abs(cur - e.old) > 0.002 then
			table.insert(failures, string.format("%s.%s expected old %.4f, found %.4f", e.path, e.prop, e.old, cur))
		else
			toApply += 1
			needsApply = true
		end
	elseif e.kind == "color" then
		local curHex
		if e.prop == "PartColor" then
			curHex = colorHex(part.Color)
		else
			local tex = findTexture(part)
			if tex == nil then
				table.insert(failures, "Texture missing: Workspace." .. e.path)
			else
				curHex = colorHex(tex.Color3)
			end
		end
		if curHex ~= nil then
			if curHex == e.new then
				skipped += 1
			elseif curHex ~= e.old then
				table.insert(failures, string.format("%s.%s expected old %s, found %s", e.path, e.prop, e.old, curHex))
			else
				toApply += 1
				needsApply = true
			end
		end
	elseif e.kind == "bool" then
		if part.CanCollide == e.new then
			skipped += 1
		elseif part.CanCollide ~= e.old then
			table.insert(failures, string.format("%s.%s expected old %s, found %s", e.path, e.prop, tostring(e.old), tostring(part.CanCollide)))
		else
			toApply += 1
			needsApply = true
		end
	elseif e.kind == "addTexture" then
		if findTexture(part) ~= nil then
			table.insert(failures, "unexpected Texture already on Workspace." .. e.path)
		else
			toApply += 1
			needsApply = true
		end
	end
	if needsApply then
		if touched[e.path] == nil then
			touched[e.path] = snapshotPart(part)
			table.insert(touchedOrder, e.path)
			touchedFlags[e.path] = {}
		end
		local fl = touchedFlags[e.path]
		if e.kind == "number" or e.kind == "color" or e.kind == "bool" then
			fl[e.prop] = true
		elseif e.kind == "addTexture" then
			fl.AddTexture = true
		end
	end
end
if #failures > 0 then
	for _, f in ipairs(failures) do
		print("  FAIL " .. f)
	end
	error(string.format("anchor failure: %d problem(s). Nothing written.", #failures))
end
print(string.format("  anchors      : OK, %d edits to apply, %d already at target", toApply, skipped))

-- Stage 2 summary (the new numbers).
print("  G9  paves    : 16 Paves onto one 16-stud world grid (origin -312, 376) with OffsetStudsU/V")
print("  G10 colours  : Road part + Texture tint lightened per zone (contrast >= 1.35); p4 Path #B9A6FF")
print("  G11 glow     : CurbGlowL/R width 0.22 -> 0.30 studs (centre x and top 16.45 kept)")
print("  G12 curbs    : CurbL/R CanCollide false -> true (top 16.42, 0.22 above lane base)")
print("  G13 plots    : 5 PlotPaths + 4 DividerPaths navy #3D4E78 with hub_plaza Texture grid, Divider top 16.16")

if apply and toApply > 0 then
	local hubTexture = mustTexture("MapAdditions.Yard.Paths.PaveSpawnPlaza")
	-- Apply all edits now that validation passed.
	for _, e in ipairs(edits) do
		local part = mustPart(e.path)
		if e.kind == "number" then
			if math.abs(currentValue(part, e.prop) - e.new) > 0.001 then
				setNumber(part, e.prop, e.new)
			end
		elseif e.kind == "color" then
			if e.prop == "PartColor" then
				if colorHex(part.Color) ~= e.new then
					part.Color = colorFromHex(e.new)
				end
			else
				local tex = findTexture(part)
				if tex == nil then
					error("Texture missing during apply: " .. e.path)
				end
				if colorHex(tex.Color3) ~= e.new then
					tex.Color3 = colorFromHex(e.new)
				end
			end
		elseif e.kind == "bool" then
			if part.CanCollide ~= e.new then
				part.CanCollide = e.new
			end
		elseif e.kind == "addTexture" then
			if findTexture(part) == nil then
				local tex = roblox.Instance.new("Texture")
				tex.Name = e.name
				tex.Face = roblox.Enum.NormalId.Top
				tex.TextureContent = hubTexture.TextureContent
				tex.StudsPerTileU = e.u
				tex.StudsPerTileV = e.v
				tex.OffsetStudsU = e.offU
				tex.OffsetStudsV = e.offV
				tex.Color3 = colorFromHex(e.color)
				tex.Transparency = e.transparency
				tex.ZIndex = e.zIndex
				tex.Parent = part
			end
		end
	end
	replicatedStorage:SetAttribute(QcTerrainV81S2.Marker, QcTerrainV81S2.MarkerValue)
	local partsRec: { any } = {}
	for _, path in ipairs(touchedOrder) do
		local snap = touched[path]
		local fl = touchedFlags[path] or {}
		local texRec = nil
		if snap.tex ~= nil then
			texRec = {
				name = snap.tex.name,
				u = snap.tex.u,
				v = snap.tex.v,
				ou = snap.tex.ou,
				ov = snap.tex.ov,
				color = snap.tex.color,
			}
		end
		table.insert(partsRec, {
			path = path,
			cframe = snap.cframe,
			size = snap.size,
			color = snap.color,
			canCollide = snap.canCollide,
			tex = texRec,
			posEdited = fl.PosY == true or fl.PosX == true or fl.PosZ == true,
			sizeEdited = fl.SizeX == true or fl.SizeY == true or fl.SizeZ == true,
			partColorEdited = fl.PartColor == true,
			collideEdited = fl.CanCollide == true,
			texColorEdited = fl.TexColor == true,
			addedTexture = fl.AddTexture == true,
			addedTextureName = if fl.AddTexture == true then QcTerrainV81S2.HubTextureName else nil,
		})
	end
	local rb = {
		version = QcTerrainV81S2.MarkerValue,
		marker = QcTerrainV81S2.Marker,
		edits = #edits,
		parts = partsRec,
	}
	fs.writeFile(rollbackOut, serde.encode("json", rb, true))
	fs.writeFile(placePath, roblox.serializePlace(game))
	print(string.format("  WROTE %s", placePath))
	print(string.format("  WROTE %s (%d parts)", rollbackOut, #partsRec))
elseif apply then
	print("  nothing to apply: place already matches stage 2; no file written.")
else
	print("  dry run only: no file written. Re-run with --apply to write the place.")
end
process.exit(0)
