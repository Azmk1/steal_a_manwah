--!strict
-- QcGuardS3: shared module for Guardian QC pass V81, stage 3 (nests, spawn A, summary board).
-- Loaded by apply_s3.luau, check_s3.luau, export_s3_scene.luau and the Lune tests. It reads
-- spec_s3.json and edits an in-memory Place1.rbxl game object; only the apply script writes the
-- place file and only when --apply is given. No asset ids, no uploads, no script edits.

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local Vector3 = roblox.Vector3
local Vector2 = roblox.Vector2
local CFrame = roblox.CFrame
local Color3 = roblox.Color3
local UDim2 = roblox.UDim2
local Instance = roblox.Instance

local QcGuardS3: any = {}

QcGuardS3.Pass = "Guardian QC pass V81 - stage 3"
QcGuardS3.Marker = "QcGuardianV81S3"
QcGuardS3.MarkerValue = "V81-QC-G3"
QcGuardS3.MarkerSpawnB = "QcGuardianV81S3SpawnB"
QcGuardS3.Cap = 3000
QcGuardS3.BaselinePeakProxies = 2892

QcGuardS3.Phone = {
	screenHeightPt = 390,
	verticalFovDeg = 70,
	dpr = 3,
	standStuds = 11,
	eyeAboveGround = 5.0,
	capHeightPerEm = 0.70,
	advancePerCharEm = 0.70,
	lineHeightPerEm = 1.05,
	primaryPt = 16.0,
	secondaryPt = 12.0,
	plateMarginStuds = 0.20,
	textMarginStuds = 0.10,
}

function QcGuardS3.specPath(): string
	for _, p in ipairs({
		"qcguardianv81/s3/spec_s3.json",
		"devtools/qcguardianv81/s3/spec_s3.json",
		"../devtools/qcguardianv81/s3/spec_s3.json",
	}) do
		if fs.isFile(p) then
			return p
		end
	end
	return "devtools/qcguardianv81/s3/spec_s3.json"
end

function QcGuardS3.loadSpec(path: string?): any
	local p = path or QcGuardS3.specPath()
	if not fs.isFile(p) then
		error("spec missing: " .. p .. " (run python3 devtools/qcguardianv81/s3/build_s3_spec.py)")
	end
	return serde.decode("json", fs.readFile(p))
end

function QcGuardS3.resolve(game: any, path: string): any?
	local cur: any = game
	for seg in string.gmatch(path, "[^%.]+") do
		if cur == nil then
			return nil
		end
		cur = cur:FindFirstChild(seg)
	end
	return cur
end

function QcGuardS3.fullName(game: any, inst: any): string
	local segs: { string } = {}
	local cur: any = inst
	while cur ~= nil and cur ~= game do
		table.insert(segs, 1, cur.Name)
		cur = cur.Parent
	end
	return table.concat(segs, ".")
end

function QcGuardS3.hex(c: any): string
	local function byte(v: number): number
		return math.floor(math.max(0, math.min(255, v * 255 + 0.5)))
	end
	return string.format("#%02X%02X%02X", byte(c.R), byte(c.G), byte(c.B))
end

function QcGuardS3.colorFromHex(hex: string): any
	local h = string.upper(hex)
	local r = tonumber(string.sub(h, 2, 3), 16) or 0
	local g = tonumber(string.sub(h, 4, 5), 16) or 0
	local b = tonumber(string.sub(h, 6, 7), 16) or 0
	return Color3.fromRGB(r, g, b)
end

function QcGuardS3.colorFromRgb(rgb: { number }): any
	return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

function QcGuardS3.rotCFrame(pos: { number }, rot: { number }): any
	local rx = math.rad(rot[1] or 0)
	local ry = math.rad(rot[2] or 0)
	local rz = math.rad(rot[3] or 0)
	return CFrame.new(pos[1], pos[2], pos[3]) * CFrame.Angles(rx, ry, rz)
end

function QcGuardS3.partCFrame(def: any): any
	return QcGuardS3.rotCFrame(def.pos, def.rot or { 0, 0, 0 })
end

function QcGuardS3.shortEnum(text: string): string
	return (string.gsub(tostring(text), "^Enum%.[A-Za-z]+%.", ""))
end

function QcGuardS3.hashText(text: string): string
	local h: number = 5381
	for i = 1, #text do
		h = (h * 33 + string.byte(text, i)) % 4294967296
	end
	return string.format("%08x", h)
end

-- ===== state =====
function QcGuardS3.stateOf(game: any): any
	local rs = game:GetService("ReplicatedStorage")
	local m = rs:GetAttribute(QcGuardS3.Marker)
	local b = rs:GetAttribute(QcGuardS3.MarkerSpawnB)
	if m == nil then
		if b ~= nil then
			return "invalid"
		end
		return "pending"
	end
	if m ~= QcGuardS3.MarkerValue then
		return "invalid"
	end
	if b == true then
		return "applied-spawn-b"
	end
	return "applied"
end

-- ===== counts =====
function QcGuardS3.countBaseParts(game: any): number
	local n = 0
	for _, d in ipairs(game:GetDescendants()) do
		if d:IsA("BasePart") and d.ClassName ~= "Terrain" then
			n += 1
		end
	end
	return n
end

function QcGuardS3.budgetLike(game: any, runtimeParts: number): any
	local ws = game:GetService("Workspace")
	local parts, visible, surfaceGui, surfaceGuiOn, billboardGui, billboardGuiOn, images = 0, 0, 0, 0, 0, 0, 0
	for _, d in ipairs(ws:GetDescendants()) do
		if d:IsA("BasePart") and d.ClassName ~= "Terrain" then
			parts += 1
			if d.Transparency < 1 then
				visible += 1
			end
		elseif d.ClassName == "SurfaceGui" then
			surfaceGui += 1
			if d.Enabled then
				surfaceGuiOn += 1
			end
		elseif d.ClassName == "BillboardGui" then
			billboardGui += 1
			if d.Enabled then
				billboardGuiOn += 1
			end
		elseif d.ClassName == "ImageLabel" or d.ClassName == "ImageButton" then
			images += 1
		end
	end
	return {
		workspaceParts = parts,
		visibleParts = visible,
		surfaceGui = surfaceGui,
		surfaceGuiEnabled = surfaceGuiOn,
		billboardGui = billboardGui,
		billboardGuiEnabled = billboardGuiOn,
		images = images,
		runtimeParts = runtimeParts,
		partsTotal = parts + runtimeParts,
		drawCallProxies = visible + runtimeParts + surfaceGui + billboardGui + images + 9,
	}
end

-- ===== part creation, snapshot, restore =====
function QcGuardS3.createPart(game: any, def: any): any?
	local parent = QcGuardS3.resolve(game, def.parent)
	if parent == nil then
		error("parent missing for " .. tostring(def.name) .. ": " .. tostring(def.parent))
	end
	if parent:FindFirstChild(def.name) ~= nil then
		error("part already exists: " .. tostring(def.parent) .. "." .. tostring(def.name))
	end
	local part = Instance.new("Part")
	part.Name = def.name
	part.Anchored = def.anchored ~= false
	part.Shape = if def.shape == "Cylinder" then roblox.Enum.PartType.Cylinder else roblox.Enum.PartType.Block
	part.Size = Vector3.new(def.size[1], def.size[2], def.size[3])
	part.CFrame = QcGuardS3.partCFrame(def)
	part.Color = QcGuardS3.colorFromRgb(def.rgb)
	part.Material = (roblox.Enum.Material :: any)[def.material]
	part.Transparency = def.transparency or 0
	part.CanCollide = def.collide == true
	part.CanQuery = def.query == true
	part.CanTouch = def.touch == true
	part.CastShadow = def.castShadow == true
	part.Parent = parent
	return part
end

function QcGuardS3.snapshotPart(game: any, part: any): any
	local cf = part.CFrame
	local rec: any = {
		path = QcGuardS3.fullName(game, part),
		name = part.Name,
		parent = QcGuardS3.fullName(game, part.Parent),
		className = part.ClassName,
		cframe = { cf:GetComponents() },
		size = { part.Size.X, part.Size.Y, part.Size.Z },
		shape = if part:IsA("Part") then QcGuardS3.shortEnum(part.Shape) else "Block",
		rgb = { math.floor(part.Color.R * 255 + 0.5), math.floor(part.Color.G * 255 + 0.5), math.floor(part.Color.B * 255 + 0.5) },
		colour = QcGuardS3.hex(part.Color),
		material = QcGuardS3.shortEnum(part.Material),
		transparency = part.Transparency,
		reflectance = part.Reflectance,
		anchored = part.Anchored,
		collide = part.CanCollide,
		query = part.CanQuery,
		touch = part.CanTouch,
		castShadow = part.CastShadow,
	}
	return rec
end

function QcGuardS3.recreateRemoved(game: any, rec: any): any?
	local existing = QcGuardS3.resolve(game, rec.path)
	if existing ~= nil then
		return existing
	end
	local parent = QcGuardS3.resolve(game, rec.parent)
	if parent == nil then
		return nil
	end
	local part = Instance.new(rec.className or "Part")
	part.Name = rec.name
	if part:IsA("Part") then
		part.Shape = (roblox.Enum.PartType :: any)[rec.shape or "Block"]
	end
	part.Size = Vector3.new(rec.size[1], rec.size[2], rec.size[3])
	local c = rec.cframe
	part.CFrame = CFrame.new(c[1], c[2], c[3], c[4], c[5], c[6], c[7], c[8], c[9], c[10], c[11], c[12])
	part.Color = QcGuardS3.colorFromRgb(rec.rgb)
	part.Material = (roblox.Enum.Material :: any)[rec.material]
	part.Transparency = rec.transparency
	part.Reflectance = rec.reflectance or 0
	part.Anchored = rec.anchored
	part.CanCollide = rec.collide
	part.CanQuery = rec.query
	part.CanTouch = rec.touch
	part.CastShadow = rec.castShadow
	part.Parent = parent
	return part
end

local function close(a: number, b: number): boolean
	return math.abs(a - b) <= 1e-3
end

function QcGuardS3.partMatchesDef(part: any, def: any): boolean
	if part == nil or not part:IsA("BasePart") then
		return false
	end
	if part.Name ~= def.name then
		return false
	end
	if not (close(part.Size.X, def.size[1]) and close(part.Size.Y, def.size[2]) and close(part.Size.Z, def.size[3])) then
		return false
	end
	local p = QcGuardS3.partCFrame(def).Position
	local q = part.CFrame.Position
	if not (close(p.X, q.X) and close(p.Y, q.Y) and close(p.Z, q.Z)) then
		return false
	end
	if QcGuardS3.hex(part.Color) ~= string.upper(def.colour) then
		return false
	end
	if QcGuardS3.shortEnum(part.Material) ~= def.material then
		return false
	end
	if not close(part.Transparency, def.transparency or 0) then
		return false
	end
	if part.CanCollide ~= (def.collide == true) then
		return false
	end
	return true
end

-- ===== board =====
local function makeTextLabel(parent: any, label: any): any
	local t = Instance.new("TextLabel")
	t.Name = label.name
	t.BackgroundTransparency = 1
	t.Text = label.text
	t.TextScaled = label.TextScaled == true
	t.TextWrapped = label.TextWrapped == true
	t.TextColor3 = QcGuardS3.colorFromRgb(label.textColor3)
	t.FontFace = roblox.Font.fromEnum((roblox.Enum.Font :: any)[label.font])
	t.TextXAlignment = if label.TextXAlignment == "Center" then roblox.Enum.TextXAlignment.Center else roblox.Enum.TextXAlignment.Left
	t.TextYAlignment = roblox.Enum.TextYAlignment.Center
	t.Position = UDim2.fromOffset(label.posPx[1], label.posPx[2])
	t.Size = UDim2.fromOffset(label.sizePx[1], label.sizePx[2])
	t.Parent = parent
	return t
end

function QcGuardS3.createBoard(game: any, spec: any): any
	local boardSpec = spec.summaryBoard
	local partRel = QcGuardS3.createPart(game, boardSpec.part)
	if partRel == nil then
		error("failed to create summary board part")
	end
	local sg = Instance.new("SurfaceGui")
	sg.Name = "GuardianSummaryGui"
	sg.Face = (roblox.Enum.NormalId :: any)[boardSpec.face]
	sg.CanvasSize = Vector2.new(boardSpec.canvasSize[1], boardSpec.canvasSize[2])
	sg.Enabled = true
	sg.LightInfluence = 0
	sg.ZIndexBehavior = roblox.Enum.ZIndexBehavior.Sibling
	sg.Parent = partRel

	local panelSpec = boardSpec.panel
	local panel = Instance.new("Frame")
	panel.Name = panelSpec.name
	panel.BackgroundColor3 = QcGuardS3.colorFromHex(panelSpec.colour)
	panel.BackgroundTransparency = panelSpec.transparency
	panel.BorderSizePixel = panelSpec.borderSize
	panel.BorderColor3 = QcGuardS3.colorFromHex(panelSpec.borderColour)
	panel.Position = UDim2.new(0, panelSpec.position.x, 0, panelSpec.position.y)
	panel.Size = UDim2.new(1, panelSpec.size.x, 1, panelSpec.size.y)
	panel.Parent = sg

	local barSpec = boardSpec.topBar
	local bar = Instance.new("Frame")
	bar.Name = barSpec.name
	bar.BackgroundColor3 = QcGuardS3.colorFromHex(barSpec.colour)
	bar.BackgroundTransparency = barSpec.transparency
	bar.BorderSizePixel = 0
	bar.Position = UDim2.new(0, barSpec.position.x, 0, barSpec.position.y)
	bar.Size = UDim2.new(1, barSpec.size.x, 0, barSpec.size.y)
	bar.Parent = sg

	for _, label in ipairs(boardSpec.labels) do
		makeTextLabel(sg, label)
	end
	return partRel
end

-- ===== apply / rollback on an in-memory game =====
function QcGuardS3.applyToGame(game: any, spec: any, opts: any?): any
	local o = opts or {}
	local wantSpawnB = o.spawnB == true
	local state = QcGuardS3.stateOf(game)
	if state == "invalid" then
		error("marker state is invalid; refusing to apply")
	end
	if state == "applied" or state == "applied-spawn-b" then
		local hasB = state == "applied-spawn-b"
		if hasB == wantSpawnB then
			return { changed = 0, already = true, removed = 0, addedNest = 0, board = 0, spawnB = 0, alreadyState = state }
		end
		error(string.format("stage 3 is already applied with spawnB=%s; roll back first to change spawn B", tostring(hasB)))
	end

	local removed: { any } = {}
	for _, g in ipairs(spec.guardians) do
		local deco = QcGuardS3.resolve(game, g.newParts[1].parent)
		if deco == nil then
			error("nest parent missing for " .. tostring(g.gid))
		end
		local found: { [string]: number } = {}
		for _, name in ipairs(g.oldNestNames) do
			local p = deco:FindFirstChild(name)
			if p ~= nil and p:IsA("BasePart") then
				found[name] = (found[name] or 0) + 1
				table.insert(removed, QcGuardS3.snapshotPart(game, p))
			end
		end
		if #g.oldNestNames ~= g.oldNestPartCount then
			error("spec old nest name list mismatch for " .. tostring(g.gid))
		end
		for _, name in ipairs(g.oldNestNames) do
			if found[name] ~= 1 then
				error(string.format("old nest anchor failure: %s.%s found %d times (need 1)", deco:GetFullName(), name, found[name] or 0))
			end
		end
	end

	-- Remove the old 60 nest parts.
	local removedCount = 0
	for _, rec in ipairs(removed) do
		local p = QcGuardS3.resolve(game, rec.path)
		if p == nil then
			error("old nest part vanished: " .. rec.path)
		end
		p:Destroy()
		removedCount += 1
	end

	-- Add the new 9-part nests.
	local addedPaths: { string } = {}
	local addedNest = 0
	for _, g in ipairs(spec.guardians) do
		for _, def in ipairs(g.newParts) do
			QcGuardS3.createPart(game, def)
			table.insert(addedPaths, def.parent .. "." .. def.name)
			addedNest += 1
		end
	end

	-- Add the safe-room summary board.
	local boardPart = QcGuardS3.createBoard(game, spec)
	table.insert(addedPaths, QcGuardS3.fullName(game, boardPart))
	local boardAdds = { QcGuardS3.fullName(game, boardPart), QcGuardS3.fullName(game, boardPart) .. ".GuardianSummaryGui" }

	-- Optional spawn B parts (off by default).
	local spawnB = 0
	if wantSpawnB then
		for _, def in ipairs(spec.spawn.spawnB.parts) do
			QcGuardS3.createPart(game, def)
			table.insert(addedPaths, def.parent .. "." .. def.name)
			spawnB += 1
		end
	end

	local rs = game:GetService("ReplicatedStorage")
	rs:SetAttribute(QcGuardS3.Marker, QcGuardS3.MarkerValue)
	if wantSpawnB then
		rs:SetAttribute(QcGuardS3.MarkerSpawnB, true)
	else
		rs:SetAttribute(QcGuardS3.MarkerSpawnB, nil)
	end

	return {
		changed = (if wantSpawnB then 1 else 0) + removedCount + addedNest + 1,
		already = false,
		removed = removedCount,
		addedNest = addedNest,
		board = 1,
		spawnB = spawnB,
		removedRecords = removed,
		addedPaths = addedPaths,
		boardAdds = boardAdds,
		spawnBFlag = wantSpawnB,
	}
end

function QcGuardS3.makeRollback(spec: any, result: any): any
	local adds: { string } = {}
	for _, p in ipairs(result.addedPaths or {}) do
		table.insert(adds, p)
	end
	return {
		version = QcGuardS3.MarkerValue,
		pass = "Guardian QC pass V81 stage 3",
		marker = QcGuardS3.Marker,
		markerSpawnB = QcGuardS3.MarkerSpawnB,
		spawnB = result.spawnBFlag == true,
		removed = result.removedRecords or {},
		adds = adds,
		boardAdds = result.boardAdds or {},
		scriptHashes = spec.baseline.scriptHashes,
	}
end

function QcGuardS3.rollbackGame(game: any, rb: any): any
	local state = QcGuardS3.stateOf(game)
	local rs = game:GetService("ReplicatedStorage")
	if state == "pending" then
		return { changed = 0, already = true, recreated = 0, removedAdds = 0 }
	end
	if state == "invalid" then
		error("marker state invalid; refusing to roll back")
	end
	local recreated = 0
	for _, rec in ipairs(rb.removed or {}) do
		if QcGuardS3.recreateRemoved(game, rec) ~= nil then
			recreated += 1
		else
			error("rollback could not recreate " .. tostring(rec.path))
		end
	end
	local removedAdds = 0
	for _, path in ipairs(rb.adds or {}) do
		local inst = QcGuardS3.resolve(game, path)
		if inst ~= nil then
			inst:Destroy()
			removedAdds += 1
		end
	end
	rs:SetAttribute(QcGuardS3.Marker, nil)
	rs:SetAttribute(QcGuardS3.MarkerSpawnB, nil)
	return { changed = recreated + removedAdds + 1, already = false, recreated = recreated, removedAdds = removedAdds }
end

-- ===== phone legibility model (same constants as QcGuardV81 / QcPackV81 / QcStationsV81) =====
function QcGuardS3.wrappedLines(text: string, widthUnits: number): { string }
	local lines: { string } = {}
	local cur = ""
	for _, w in ipairs(string.split(text, " ")) do
		local cand = if cur == "" then w else cur .. " " .. w
		if #cand <= widthUnits + 1e-9 then
			cur = cand
		else
			if cur ~= "" then
				table.insert(lines, cur)
			end
			cur = w
		end
	end
	if cur ~= "" then
		table.insert(lines, cur)
	end
	if #lines == 0 then
		table.insert(lines, "")
	end
	return lines
end

function QcGuardS3.emOf(text: string, w: number, h: number, wrapped: boolean): number
	local n = #text
	if n == 0 or w <= 0 or h <= 0 then
		return 0
	end
	local ph = QcGuardS3.Phone
	if not wrapped then
		return math.min(h / ph.lineHeightPerEm, w / (ph.advancePerCharEm * n))
	end
	local lo, hi = 0, h / ph.lineHeightPerEm
	for _ = 1, 40 do
		local mid = (lo + hi) / 2
		if mid <= 0 then
			lo = mid
		else
			local lines = QcGuardS3.wrappedLines(text, w / (ph.advancePerCharEm * mid))
			if ph.lineHeightPerEm * mid * #lines <= h + 1e-12 then
				lo = mid
			else
				hi = mid
			end
		end
	end
	return lo
end

function QcGuardS3.measureRow(row: any): any
	local ph = QcGuardS3.Phone
	local dist = math.sqrt(ph.standStuds * ph.standStuds + (row.cy - (row.ground + ph.eyeAboveGround)) ^ 2)
	local pp = ph.screenHeightPt / (2 * dist * math.tan(math.rad(ph.verticalFovDeg / 2)))
	local cap = ph.capHeightPerEm * QcGuardS3.emOf(row.text, row.boxW, row.boxH, row.wrapped) * pp
	local marginText = math.min((row.plateW - row.boxW) / 2, (row.plateH - row.boxH) / 2)
	local need = if row.threshold == "primary" then ph.primaryPt else ph.secondaryPt
	local ok = cap >= need - 0.05 and marginText >= ph.textMarginStuds - 0.005
	return { cap = cap, dist = dist, pp = pp, need = need, marginText = marginText, ok = ok }
end

function QcGuardS3.legibility(spec: any): any
	local rows: { any } = {}
	local below = 0
	for _, r in ipairs(spec.summaryBoard.legibility.rows) do
		local m = QcGuardS3.measureRow(r)
		if not m.ok then
			below += 1
		end
		table.insert(rows, {
			id = r.id,
			text = r.text,
			threshold = r.threshold,
			need = m.need,
			cap = m.cap,
			ok = m.ok,
			dist = m.dist,
			marginText = m.marginText,
			boxW = r.boxW,
			boxH = r.boxH,
			cy = r.cy,
		})
	end
	return { rows = rows, below = below, total = #rows }
end

function QcGuardS3.legibilityGeometry(game: any, spec: any): any
	local mismatches: { string } = {}
	local checked = 0
	local board = QcGuardS3.resolve(game, spec.summaryBoard.parent .. "." .. spec.summaryBoard.part.name)
	if board == nil or not board:IsA("BasePart") then
		return { mismatches = { "summary board part missing" }, checked = 0 }
	end
	local sg = board:FindFirstChild("GuardianSummaryGui")
	if sg == nil or sg.ClassName ~= "SurfaceGui" then
		return { mismatches = { "summary board SurfaceGui missing" }, checked = 0 }
	end
	local bp = board.CFrame.Position
	for _, r in ipairs(spec.summaryBoard.legibility.rows) do
		if math.abs(r.cx - bp.X) > 0.51 then
			table.insert(mismatches, string.format("%s: board x %.2f != %.2f", r.id, r.cx, bp.X))
		end
		if math.abs(r.cz - bp.Z) > 0.51 then
			table.insert(mismatches, string.format("%s: board z %.2f != %.2f", r.id, r.cz, bp.Z))
		end
		local labelName = string.gsub(r.id, "^B%.", "")
		local label = sg:FindFirstChild(labelName)
		if label == nil then
			table.insert(mismatches, r.id .. ": label missing in SurfaceGui")
		else
			local p = label.Position
			local s = label.Size
			local hStud = s.Y.Offset / spec.summaryBoard.pixelsPerStud
			local yStud = p.Y.Offset / spec.summaryBoard.pixelsPerStud
			local cy = spec.summaryBoard.part.pos[2] - spec.summaryBoard.part.size[2] / 2 + yStud + hStud / 2
			checked += 1
			if math.abs(cy - r.cy) > 0.02 then
				table.insert(mismatches, string.format("%s: cy %.3f != spec %.3f", r.id, cy, r.cy))
			end
			if tostring(label.Text) ~= r.text then
				table.insert(mismatches, string.format("%s: text %q != spec %q", r.id, tostring(label.Text), r.text))
			end
		end
	end
	return { mismatches = mismatches, checked = checked }
end

-- ===== audit/proof helpers =====
function QcGuardS3.nestParts(game: any): { any }
	local out: { any } = {}
	for _, d in ipairs(game:GetDescendants()) do
		if d:IsA("BasePart") and (string.match(d.Name, "^GuardianNest_") or d.Name == "GuardianNestDisc" or string.match(d.Name, "^GuardianNestRing_%d+$") or string.match(d.Name, "^PerfV81_GuardianNestSpike_%d+$")) then
			table.insert(out, d)
		end
	end
	return out
end

function QcGuardS3.scriptHashes(game: any): any
	local function src(path: string): string
		local inst = QcGuardS3.resolve(game, path)
		if inst == nil or not inst:IsA("LuaSourceContainer") then
			return ""
		end
		return (inst :: any).Source
	end
	local gc = src("ReplicatedStorage.GameConfig")
	local gs = src("ServerScriptService.GameServer")
	return {
		GameConfig = { length = #gc, hash = QcGuardS3.hashText(gc) },
		GameServer = { length = #gs, hash = QcGuardS3.hashText(gs) },
	}
end

return QcGuardS3
