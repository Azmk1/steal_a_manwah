--!strict
-- QcStationsV81: pure plan + edit helpers for the Stations and Signs QC pass V81.
-- Used by apply_qcstationsv81.luau, check_qcstationsv81.luau and the Lune tests.
-- Reads devtools/qcstationsv81/qcstations_v81.json (written by build_qcstationsv81.py from the
-- read-only audit_v81.json). No Roblox APIs, so the Lune scripts load this exact file.
--
-- Nothing here edits Place1.rbxl. GameConfig.Version is never changed (no release bump).
--   Stage 1: 287 position / size edits on existing parts + 4 lines in PlotMachineLogic.Layout.
--            0 parts added or removed. Marker QcStationsV81 = "V81-QC-S".
--   Stage 2: 131 colour / material edits + 66 new trim and sign-frame parts (0 textures, 0 asset
--            ids, 0 scripts). Marker QcStationsV81S2 = "V81-QC-S2".
--   Stage 3: 32 position / size edits, 103 GUI property edits (Size / Position / offsets / text
--            wrap / colours; no Text word is changed) and 12 invisible 1x1x1 billboard anchor
--            parts removed after their billboards move onto the plates. 0 parts added, 0 textures,
--            0 asset ids, 0 scripts, 0 mesh uploads. Marker QcStationsV81S3 = "V81-QC-S3".
--            Applied only by apply_qcstationsv81.luau --stage 3 (opt in; --stage all stays 1+2).

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local Vector3 = roblox.Vector3
local CFrame = roblox.CFrame
local Color3 = roblox.Color3

local QcStationsV81: any = {}

QcStationsV81.Pass = "QC Stations V81"
QcStationsV81.Id = "qc_stations_v81"
QcStationsV81.Marker = "QcStationsV81"
QcStationsV81.MarkerValue = "V81-QC-S"
QcStationsV81.MarkerS2 = "QcStationsV81S2"
QcStationsV81.MarkerS2Value = "V81-QC-S2"
QcStationsV81.MarkerS3 = "QcStationsV81S3"
QcStationsV81.MarkerS3Value = "V81-QC-S3"

-- Phone legibility model constants (the spec stores the same numbers in stage3.phone and
-- build_qcstationsv81.py uses the same model; the tests compare the three).
QcStationsV81.Phone = {
	screenHeightPt = 390,      -- landscape phone viewport height in pt
	verticalFovDeg = 70,       -- Roblox default camera FieldOfView
	dpr = 3,                   -- offset pixels are device pixels: 1 pt = 3 px on the phone
	standStuds = 11,           -- player stands 11 studs in front of the sign face
	eyeAboveGround = 5.0,      -- R15 eye height above the walking surface
	capHeightPerEm = 0.70,     -- Montserrat SemiBold cap height
	advancePerCharEm = 0.70,   -- conservative uppercase advance, space included
	lineHeightPerEm = 1.05,    -- Roblox single-line height
	primaryPt = 16.0,          -- titles, headlines, zone names, speed requirement
	secondaryPt = 12.0,        -- tags, sub lines, rows, footer
	plateMarginStuds = 0.20,   -- billboard rectangle stays this far inside its plate
	textMarginStuds = 0.10,    -- every text box stays this far inside its plate / face
}
QcStationsV81.Tolerance = 1e-3

QcStationsV81.Rules = {
	standardR15Height = 5.4572,
	workspaceCap = 3000,
	totalCap = 3000,
	proxyCap = 3000,
	texturesAdded = 0,
	assetIdsAdded = 0,
	uploads = 0,
	placeNotEditedByThisPass = true,
	publishByThisPass = false,
	gameConfigVersionUntouched = true,
	gameplayNumbersFrozen = {
		hatchSeconds = 30,
		pullSeconds = 2.5,
		pullStuds = 7,
		guardianWakeSeconds = 1.5,
		guardianChaseSeconds = 12,
		guardianCatchSeconds = 2.5,
		treadmillBase = 120,
		treadmillStep = 50,
		treadmillMaxLevel = 35,
		rebirthSpeed = 1000,
		rebirthPercent = 0.25,
		gateSpeeds = { 0, 100, 200, 300, 400, 500 },
	},
}

local function pick(paths: { string }): string
	for _, p in ipairs(paths) do
		if fs.isFile(p) then
			return p
		end
	end
	return paths[1]
end

function QcStationsV81.specPath(): string
	return pick({ "qcstationsv81/qcstations_v81.json", "devtools/qcstationsv81/qcstations_v81.json", "../devtools/qcstationsv81/qcstations_v81.json" })
end

function QcStationsV81.loadSpec(path: string?): any
	local p = path or QcStationsV81.specPath()
	if not fs.isFile(p) then
		error("spec missing: " .. p .. " (run python3 devtools/qcstationsv81/build_qcstationsv81.py)")
	end
	return serde.decode("json", fs.readFile(p))
end

function QcStationsV81.resolve(game: any, path: string): any?
	local cur: any = game
	for seg in string.gmatch(path, "[^%.]+") do
		if cur == nil then
			return nil
		end
		cur = cur:FindFirstChild(seg)
	end
	return cur
end

function QcStationsV81.fullName(game: any, inst: any): string
	local segs: { string } = {}
	local cur: any = inst
	while cur ~= nil and cur ~= game do
		table.insert(segs, 1, cur.Name)
		cur = cur.Parent
	end
	return table.concat(segs, ".")
end

-- ===== state =====
function QcStationsV81.stateOf(game: any): string
	local rs = game:GetService("ReplicatedStorage")
	local m1 = rs:GetAttribute(QcStationsV81.Marker)
	local m2 = rs:GetAttribute(QcStationsV81.MarkerS2)
	local m3 = rs:GetAttribute(QcStationsV81.MarkerS3)
	if m1 == nil and m2 == nil and m3 == nil then
		return "pending"
	end
	if m1 == QcStationsV81.MarkerValue and m2 == nil and m3 == nil then
		return "stage1"
	end
	if m1 == QcStationsV81.MarkerValue and m2 == QcStationsV81.MarkerS2Value then
		if m3 == nil then
			return "applied"
		end
		if m3 == QcStationsV81.MarkerS3Value then
			return "stage3"
		end
	end
	return "invalid"
end

-- ===== geometry helpers =====
local function near(a: number, b: number): boolean
	return math.abs(a - b) <= QcStationsV81.Tolerance
end

local function vec3Equal(v: any, t: { number }): boolean
	return near(v.X, t[1]) and near(v.Y, t[2]) and near(v.Z, t[3])
end

-- Set position only; the rotation (for the rotated ring discs) is kept.
function QcStationsV81.position(part: any, pos: { number }): any
	local cf = part.CFrame
	return cf.Rotation + Vector3.new(pos[1], pos[2], pos[3])
end

function QcStationsV81.rgbOf(part: any): { number }
	local c = part.Color
	return { math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5) }
end

function QcStationsV81.materialName(part: any): string
	return (string.gsub(tostring(part.Material), "^Enum%.Material%.", ""))
end

function QcStationsV81.cframeOf(part: any): { number }
	return { part.CFrame:GetComponents() }
end

function QcStationsV81.setCframe(part: any, raw: { number }): ()
	part.CFrame = CFrame.new(raw[1], raw[2], raw[3], raw[4], raw[5], raw[6], raw[7], raw[8], raw[9], raw[10], raw[11], raw[12])
end

-- ===== stage 3 overlay =====
-- Stage 3 edits some targets of stage 1 (helper Board, HelperBeacon) and of the stage 2 adds
-- (helper roof / posts / frames, gate speed plate, zone sign plate / top bar, altar plate / frame
-- top, spawn header / glow), and removes 12 stage 1 / 2 anchor parts. When the stage 3 pass is in
-- effect the stage 1 and stage 2 diffs must expect the stage 3 values instead; with opts.stage3
-- unset (the 0.103.0 state) they behave exactly as before.
function QcStationsV81.stage3Overlay(spec: any): any
	if spec.stage3 == nil or spec.stage3.partEdits == nil then
		return nil
	end
	local byPath: { [string]: any } = {}
	for _, e in ipairs(spec.stage3.partEdits) do
		byPath[e.path] = e
	end
	local removed: { [string]: boolean } = {}
	for _, r in ipairs(spec.stage3.removes) do
		removed[r.path] = true
	end
	return { byPath = byPath, removed = removed }
end

local function mergedEdit(e0: any, o: any): any
	if o == nil then
		return e0
	end
	return {
		path = e0.path,
		pos = if o.pos ~= nil then o.pos else e0.pos,
		size = if o.size ~= nil then o.size else e0.size,
		rgb = if o.rgb ~= nil then o.rgb else e0.rgb,
		material = if o.material ~= nil then o.material else e0.material,
		pos0 = e0.pos,
		size0 = e0.size,
	}
end

-- ===== stage 1: position / size edits on existing parts (absolute, idempotent) =====
-- Returns { pending = { edit... }, already = n, missing = n }
function QcStationsV81.stage1Diff(game: any, spec: any, opts: any?): any
	local ov = if opts ~= nil and opts.stage3 then QcStationsV81.stage3Overlay(spec) else nil
	local pending: { any } = {}
	local already, missing = 0, 0
	for _, e0 in ipairs(spec.stage1.partEdits) do
		if ov ~= nil and ov.removed[e0.path] then
			-- absorbed by stage 3: the part is gone on purpose, count it as at target
			already += 1
			continue
		end
		local e = mergedEdit(e0, if ov ~= nil then ov.byPath[e0.path] else nil)
		local part = QcStationsV81.resolve(game, e.path)
		if part == nil or not part:IsA("BasePart") then
			missing += 1
		else
			local changed = false
			if e.pos ~= nil and not vec3Equal(part.CFrame.Position, e.pos) then
				changed = true
			end
			if e.size ~= nil then
				local s = part.Size
				if not (near(s.X, e.size[1]) and near(s.Y, e.size[2]) and near(s.Z, e.size[3])) then
					changed = true
				end
			end
			if changed then
				table.insert(pending, e)
			else
				already += 1
			end
		end
	end
	return { pending = pending, already = already, missing = missing }
end

-- ===== stage 2: colour / material edits + added parts =====
function QcStationsV81.stage2EditDiff(game: any, spec: any): any
	local pending: { any } = {}
	local already, missing = 0, 0
	for _, e in ipairs(spec.stage2.partEdits) do
		local part = QcStationsV81.resolve(game, e.path)
		if part == nil or not part:IsA("BasePart") then
			missing += 1
		else
			local changed = false
			if e.rgb ~= nil then
				local c = QcStationsV81.rgbOf(part)
				if c[1] ~= e.rgb[1] or c[2] ~= e.rgb[2] or c[3] ~= e.rgb[3] then
					changed = true
				end
			end
			if e.material ~= nil and QcStationsV81.materialName(part) ~= e.material then
				changed = true
			end
			if changed then
				table.insert(pending, e)
			else
				already += 1
			end
		end
	end
	return { pending = pending, already = already, missing = missing }
end

function QcStationsV81.addPath(a: any): string
	return a.parent .. "." .. a.name
end

function QcStationsV81.addTargetCframe(a: any): any
	local v = Vector3.new(a.pos[1], a.pos[2], a.pos[3])
	if a.rot == "cylY" then
		return CFrame.new(v) * CFrame.Angles(0, 0, -math.pi / 2)
	end
	return CFrame.new(v)
end

function QcStationsV81.partMatchesAdd(part: any, a: any): boolean
	if part == nil or not part:IsA("BasePart") then
		return false
	end
	if part.ClassName ~= "Part" then
		return false
	end
	if tostring(part.Shape) ~= (if a.shape == "Cylinder" then "Enum.PartType.Cylinder" else "Enum.PartType.Block") then
		return false
	end
	local s = part.Size
	if not (near(s.X, a.size[1]) and near(s.Y, a.size[2]) and near(s.Z, a.size[3])) then
		return false
	end
	local want = QcStationsV81.addTargetCframe(a)
	local got = part.CFrame
	if (want.Position - got.Position).Magnitude > QcStationsV81.Tolerance then
		return false
	end
	if a.rot ~= nil and (want.RightVector - got.RightVector).Magnitude > QcStationsV81.Tolerance then
		return false
	end
	local c = QcStationsV81.rgbOf(part)
	if c[1] ~= a.rgb[1] or c[2] ~= a.rgb[2] or c[3] ~= a.rgb[3] then
		return false
	end
	if QcStationsV81.materialName(part) ~= a.material then
		return false
	end
	if part.Anchored ~= true or part.CanCollide ~= a.collide or part.CanQuery ~= a.query or part.CanTouch ~= a.touch then
		return false
	end
	if math.abs(part.Transparency - a.transparency) > QcStationsV81.Tolerance then
		return false
	end
	return true
end

function QcStationsV81.stage2AddDiff(game: any, spec: any, opts: any?): any
	local ov = if opts ~= nil and opts.stage3 then QcStationsV81.stage3Overlay(spec) else nil
	local missing: { any } = {}
	local present = 0
	for _, a0 in ipairs(spec.stage2.adds) do
		local path = QcStationsV81.addPath(a0)
		local a = a0
		if ov ~= nil then
			local o = ov.byPath[path]
			if o ~= nil then
				a = {
					parent = a0.parent,
					name = a0.name,
					shape = a0.shape,
					rot = a0.rot,
					transparency = a0.transparency,
					collide = a0.collide,
					query = a0.query,
					touch = a0.touch,
					pos = if o.pos ~= nil then o.pos else a0.pos,
					size = if o.size ~= nil then o.size else a0.size,
					rgb = if o.rgb ~= nil then o.rgb else a0.rgb,
					material = if o.material ~= nil then o.material else a0.material,
				}
			end
		end
		local part = QcStationsV81.resolve(game, path)
		if part == nil then
			table.insert(missing, a)
		elseif QcStationsV81.partMatchesAdd(part, a) then
			present += 1
		else
			table.insert(missing, a)
		end
	end
	return { missing = missing, present = present }
end

-- Create one new stage 2 part under its parent folder. Returns nil when the parent is missing.
function QcStationsV81.createAdd(game: any, a: any): any?
	local parent = QcStationsV81.resolve(game, a.parent)
	if parent == nil then
		return nil
	end
	local part = roblox.Instance.new("Part")
	part.Name = a.name
	part.Anchored = true
	part.Shape = if a.shape == "Cylinder" then roblox.Enum.PartType.Cylinder else roblox.Enum.PartType.Block
	part.Size = Vector3.new(a.size[1], a.size[2], a.size[3])
	part.CFrame = QcStationsV81.addTargetCframe(a)
	part.Color = Color3.fromRGB(a.rgb[1], a.rgb[2], a.rgb[3])
	part.Material = (roblox.Enum.Material :: any)[a.material]
	part.Transparency = a.transparency
	part.CanCollide = a.collide
	part.CanQuery = a.query
	part.CanTouch = a.touch
	part.CastShadow = false
	part.Parent = parent
	return part
end

-- ===== snapshots for the rollback manifest =====
function QcStationsV81.snapshotPart(game: any, part: any): any
	local c = QcStationsV81.rgbOf(part)
	return {
		path = QcStationsV81.fullName(game, part),
		className = part.ClassName,
		cframe = QcStationsV81.cframeOf(part),
		size = { part.Size.X, part.Size.Y, part.Size.Z },
		shape = tostring(part.Shape),
		rgb = c,
		material = QcStationsV81.materialName(part),
		transparency = part.Transparency,
		reflectance = part.Reflectance,
		anchored = part.Anchored,
		collide = part.CanCollide,
		query = part.CanQuery,
		touch = part.CanTouch,
		castShadow = part.CastShadow,
	}
end

function QcStationsV81.restorePart(game: any, rec: any): boolean
	local part = QcStationsV81.resolve(game, rec.path)
	if part == nil or not part:IsA("BasePart") then
		return false
	end
	local function close(a: number, b: number): boolean
		return math.abs(a - b) <= 1e-4
	end
	-- Write only the fields that actually differ, so an untouched field keeps its exact stored bytes.
	local s = part.Size
	if not (close(s.X, rec.size[1]) and close(s.Y, rec.size[2]) and close(s.Z, rec.size[3])) then
		part.Size = Vector3.new(rec.size[1], rec.size[2], rec.size[3])
	end
	local cur = { part.CFrame:GetComponents() }
	local sameCf = true
	for i = 1, 12 do
		if not close(cur[i], rec.cframe[i]) then
			sameCf = false
		end
	end
	if not sameCf then
		QcStationsV81.setCframe(part, rec.cframe)
	end
	local c = QcStationsV81.rgbOf(part)
	if c[1] ~= rec.rgb[1] or c[2] ~= rec.rgb[2] or c[3] ~= rec.rgb[3] then
		part.Color = Color3.fromRGB(rec.rgb[1], rec.rgb[2], rec.rgb[3])
	end
	if QcStationsV81.materialName(part) ~= rec.material then
		part.Material = (roblox.Enum.Material :: any)[rec.material]
	end
	if not close(part.Transparency, rec.transparency) then
		part.Transparency = rec.transparency
	end
	if not close(part.Reflectance, rec.reflectance) then
		part.Reflectance = rec.reflectance
	end
	if part.Anchored ~= rec.anchored then
		part.Anchored = rec.anchored
	end
	if part.CanCollide ~= rec.collide then
		part.CanCollide = rec.collide
	end
	if part.CanQuery ~= rec.query then
		part.CanQuery = rec.query
	end
	if part.CanTouch ~= rec.touch then
		part.CanTouch = rec.touch
	end
	if part.CastShadow ~= rec.castShadow then
		part.CastShadow = rec.castShadow
	end
	return true
end

-- ===== stage 3: part edits, GUI edits, anchor removals =====
QcStationsV81.Stage3Status = "built, tested and ready; planned only in the repo place (not applied)"

function QcStationsV81.stage3Plan(spec: any): any
	return spec.stage3
end

-- Returns { pending = { edit... }, already = n, missing = n } for the stage 3 part edits
-- (position / size / colour / material on existing parts; the 12 removals are checked apart).
function QcStationsV81.stage3PartDiff(game: any, spec: any): any
	local pending: { any } = {}
	local already, missing = 0, 0
	for _, e in ipairs(spec.stage3.partEdits) do
		local part = QcStationsV81.resolve(game, e.path)
		if part == nil or not part:IsA("BasePart") then
			missing += 1
		else
			local changed = false
			if e.pos ~= nil and not vec3Equal(part.CFrame.Position, e.pos) then
				changed = true
			end
			if e.size ~= nil then
				local sz = part.Size
				if not (near(sz.X, e.size[1]) and near(sz.Y, e.size[2]) and near(sz.Z, e.size[3])) then
					changed = true
				end
			end
			if e.rgb ~= nil then
				local c = QcStationsV81.rgbOf(part)
				if c[1] ~= e.rgb[1] or c[2] ~= e.rgb[2] or c[3] ~= e.rgb[3] then
					changed = true
				end
			end
			if e.material ~= nil and QcStationsV81.materialName(part) ~= e.material then
				changed = true
			end
			if changed then
				table.insert(pending, e)
			else
				already += 1
			end
		end
	end
	return { pending = pending, already = already, missing = missing }
end

-- Each removal is an invisible 1x1x1 Part anchor whose billboard now hangs off a plate.
-- diff: { pending = { rec... }, already = n }  (an absent part is "already removed").
function QcStationsV81.stage3RemoveDiff(game: any, spec: any): any
	local pending: { any } = {}
	local already = 0
	for _, r in ipairs(spec.stage3.removes) do
		if QcStationsV81.resolve(game, r.path) ~= nil then
			table.insert(pending, r)
		else
			already += 1
		end
	end
	return { pending = pending, already = already }
end

-- ===== GUI helpers =====
local function faceName(inst: any): string
	local f = tostring(inst.Face)
	if string.find(f, "Front", 1, true) then
		return "Front"
	end
	if string.find(f, "Back", 1, true) then
		return "Back"
	end
	return f
end

-- Resolve a GUI anchor. ed = { path, className, face?, text? }.
-- Names in a path can repeat under one parent: "WindowGui" is the Front and the Back SurfaceGui
-- and "Text" is used by both spawn header lines. Those are told apart by face and by the locked
-- Text word. Returns nil when the anchor does not resolve to exactly one instance.
-- ed.altPath (a string or list of strings) holds other candidate paths for the same anchor,
-- used when a gate speed billboard sits under SpeedReqAnchor before stage 3 and under the speed
-- plate after it.
function QcStationsV81.resolveGui(game: any, ed: any): any?
	local cands: { string } = { ed.path }
	if ed.altPath ~= nil then
		if type(ed.altPath) == "table" then
			for _, a in ipairs(ed.altPath) do
				table.insert(cands, a)
			end
		else
			table.insert(cands, ed.altPath)
		end
	end
	for _, path in ipairs(cands) do
		local cur: any = game
		local ok = true
		for seg in string.gmatch(path, "[^%.]+") do
			if cur == nil then
				ok = false
				break
			end
			local hits: { any } = {}
			for _, c in ipairs(cur:GetChildren()) do
				if c.Name == seg then
					table.insert(hits, c)
				end
			end
			if #hits > 1 then
				local filtered: { any } = {}
				for _, h in ipairs(hits) do
					local keep = true
					if h:IsA("SurfaceGui") and ed.face ~= nil then
						keep = faceName(h) == ed.face
					elseif ed.text ~= nil and (h:IsA("TextLabel") or h:IsA("TextButton")) then
						keep = h.Text == ed.text
					end
					if keep then
						table.insert(filtered, h)
					end
				end
				hits = filtered
			end
			if #hits ~= 1 then
				ok = false
				break
			end
			cur = hits[1]
		end
		if ok and cur ~= nil and (ed.className == nil or cur.ClassName == ed.className) then
			return cur
		end
	end
	return nil
end

function QcStationsV81.guiKind(prop: string): string
	if prop == "Size" or prop == "Position" then
		return "udim2"
	elseif prop == "StudsOffset" or prop == "StudsOffsetWorldSpace" then
		return "vec3"
	elseif prop == "BackgroundColor3" or prop == "TextColor3" then
		return "color3"
	elseif prop == "TextWrapped" or prop == "TextScaled" or prop == "Visible" then
		return "bool"
	elseif prop == "Adornee" then
		return "adornee"
	elseif prop == "Parent" then
		return "parent"
	end
	error("unsupported stage 3 GUI prop: " .. prop)
end

local guiKind = QcStationsV81.guiKind

-- Read a GUI property in the spec's encoded form.
function QcStationsV81.readGuiProp(game: any, inst: any, prop: string): any
	local kind = guiKind(prop)
	if kind == "udim2" then
		local u = inst[prop]
		return { x = { u.X.Scale, u.X.Offset }, y = { u.Y.Scale, u.Y.Offset } }
	elseif kind == "vec3" then
		local v = inst[prop]
		return { v.X, v.Y, v.Z }
	elseif kind == "color3" then
		local c = inst[prop]
		return { math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5) }
	elseif kind == "bool" then
		return inst[prop] == true
	elseif kind == "adornee" then
		local a = inst.Adornee
		return if a ~= nil then QcStationsV81.fullName(game, a) else nil
	elseif kind == "parent" then
		local p = inst.Parent
		return if p ~= nil then QcStationsV81.fullName(game, p) else nil
	end
end

-- Capture one GUI property in the spec's encoded form (used for the stage 3 rollback manifest).
function QcStationsV81.captureGuiProp(game: any, inst: any, prop: string): any
	local kind = QcStationsV81.guiKind(prop)
	local got = QcStationsV81.readGuiProp(game, inst, prop)
	if kind == "udim2" then
		return { kind = "udim2", x = got.x, y = got.y }
	end
	return { kind = kind, v = got }
end

function QcStationsV81.guiPropMatches(kind: string, actual: any, want: any): boolean
	if kind == "udim2" then
		return near(actual.x[1], want.x[1])
			and near(actual.x[2], want.x[2])
			and near(actual.y[1], want.y[1])
			and near(actual.y[2], want.y[2])
	elseif kind == "vec3" then
		return near(actual[1], want.v[1]) and near(actual[2], want.v[2]) and near(actual[3], want.v[3])
	elseif kind == "color3" then
		return actual[1] == want.v[1] and actual[2] == want.v[2] and actual[3] == want.v[3]
	elseif kind == "bool" then
		return actual == (want.v == true)
	elseif kind == "adornee" then
		return actual == want.v
	elseif kind == "parent" then
		return actual == want.v
	end
	return false
end

-- Write a GUI property from the spec's encoded form. Returns false when an Adornee cannot resolve.
function QcStationsV81.writeGuiProp(game: any, inst: any, prop: string, want: any): boolean
	local kind = guiKind(prop)
	if kind == "udim2" then
		inst[prop] = roblox.UDim2.new(want.x[1], want.x[2], want.y[1], want.y[2])
	elseif kind == "vec3" then
		inst[prop] = Vector3.new(want.v[1], want.v[2], want.v[3])
	elseif kind == "color3" then
		inst[prop] = Color3.fromRGB(want.v[1], want.v[2], want.v[3])
	elseif kind == "bool" then
		inst[prop] = want.v == true
	elseif kind == "adornee" then
		if want.v == nil then
			inst.Adornee = nil
		else
			local target = QcStationsV81.resolve(game, want.v)
			if target == nil then
				return false
			end
			inst.Adornee = target
		end
	elseif kind == "parent" then
		local target = QcStationsV81.resolve(game, want.v)
		if target == nil then
			return false
		end
		inst.Parent = target
	end
	return true
end

-- diff for the stage 3 GUI edits: { pending = { ed... }, already = n, missing = { ed... } }
function QcStationsV81.stage3GuiDiff(game: any, spec: any): any
	local pending: { any } = {}
	local missing: { any } = {}
	local already = 0
	for _, ed in ipairs(spec.stage3.guiEdits) do
		local inst = QcStationsV81.resolveGui(game, ed)
		if inst == nil or (ed.text ~= nil and (not inst:IsA("TextLabel") or inst.Text ~= ed.text)) then
			table.insert(missing, ed)
		else
			local changed = false
			for prop, want in pairs(ed.props) do
				local got = QcStationsV81.readGuiProp(game, inst, prop)
				if not QcStationsV81.guiPropMatches(want.kind, got, want) then
					changed = true
				end
			end
			if changed then
				table.insert(pending, ed)
			else
				already += 1
			end
		end
	end
	return { pending = pending, already = already, missing = missing }
end

function QcStationsV81.applyGuiEdit(game: any, ed: any): boolean
	local inst = QcStationsV81.resolveGui(game, ed)
	if inst == nil then
		return false
	end
	if ed.text ~= nil and (not inst:IsA("TextLabel") or inst.Text ~= ed.text) then
		return false
	end
	for prop, want in pairs(ed.props) do
		if not QcStationsV81.writeGuiProp(game, inst, prop, want) then
			return false
		end
	end
	return true
end

-- ===== removed anchor snapshot / recreate (rollback of the stage 3 removals) =====
function QcStationsV81.snapshotRemoved(game: any, part: any): any
	local rec = QcStationsV81.snapshotPart(game, part)
	rec.name = part.Name
	rec.parent = QcStationsV81.fullName(game, part.Parent)
	return rec
end

function QcStationsV81.recreateRemoved(game: any, rec: any): any?
	if QcStationsV81.resolve(game, rec.path) ~= nil then
		return QcStationsV81.resolve(game, rec.path)
	end
	local parent = QcStationsV81.resolve(game, rec.parent)
	if parent == nil then
		return nil
	end
	local part = roblox.Instance.new(rec.className or "Part")
	part.Name = rec.name
	if part:IsA("Part") then
		part.Shape = (roblox.Enum.PartType :: any)[(string.gsub(rec.shape or "Enum.PartType.Block", "^Enum%.PartType%.", ""))]
	end
	part.Size = Vector3.new(rec.size[1], rec.size[2], rec.size[3])
	part.CFrame = CFrame.new(rec.cframe[1], rec.cframe[2], rec.cframe[3], rec.cframe[4], rec.cframe[5], rec.cframe[6], rec.cframe[7], rec.cframe[8], rec.cframe[9], rec.cframe[10], rec.cframe[11], rec.cframe[12])
	part.Color = Color3.fromRGB(rec.rgb[1], rec.rgb[2], rec.rgb[3])
	part.Material = (roblox.Enum.Material :: any)[rec.material]
	part.Transparency = rec.transparency
	part.Reflectance = rec.reflectance
	part.Anchored = rec.anchored
	part.CanCollide = rec.collide
	part.CanQuery = rec.query
	part.CanTouch = rec.touch
	part.CastShadow = rec.castShadow
	part.Parent = parent
	return part
end

-- ===== phone legibility model =====
function QcStationsV81.wrappedLines(text: string, widthUnits: number): { string }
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

-- Largest em size (in studs) at which the text fits its box. Single line: min(height / line
-- height, width / (advance * chars)). Wrapped: bisection on the greedy word wrap.
function QcStationsV81.emOf(text: string, w: number, h: number, wrapped: boolean): number
	local n = #text
	if n == 0 or w <= 0 or h <= 0 then
		return 0
	end
	local ph = QcStationsV81.Phone
	if not wrapped then
		return math.min(h / ph.lineHeightPerEm, w / (ph.advancePerCharEm * n))
	end
	local lo, hi = 0, h / ph.lineHeightPerEm
	for _ = 1, 40 do
		local mid = (lo + hi) / 2
		if mid <= 0 then
			lo = mid
		else
			local lines = QcStationsV81.wrappedLines(text, w / (ph.advancePerCharEm * mid))
			if ph.lineHeightPerEm * mid * #lines <= h + 1e-12 then
				lo = mid
			else
				hi = mid
			end
		end
	end
	return lo
end

function QcStationsV81.capPt(text: string, w: number, h: number, wrapped: boolean, ptPerStud: number): number
	return QcStationsV81.Phone.capHeightPerEm * QcStationsV81.emOf(text, w, h, wrapped) * ptPerStud
end

function QcStationsV81.distToText(cy: number, ground: number): number
	local ph = QcStationsV81.Phone
	return math.sqrt(ph.standStuds * ph.standStuds + (cy - (ground + ph.eyeAboveGround)) ^ 2)
end

function QcStationsV81.ptPerStud(dist: number): number
	local ph = QcStationsV81.Phone
	return ph.screenHeightPt / (2 * dist * math.tan(math.rad(ph.verticalFovDeg / 2)))
end

local function chainFrom(root: any, rel: { string }, textMatch: string?): (any, { any }, boolean)
	local chain: { any } = {}
	local node = root
	for _, name in ipairs(rel) do
		local hits: { any } = {}
		for _, c in ipairs(node:GetChildren()) do
			if c.Name == name then
				table.insert(hits, c)
			end
		end
		if #hits > 1 and textMatch ~= nil then
			local f: { any } = {}
			for _, h in ipairs(hits) do
				if (h:IsA("TextLabel") or h:IsA("TextButton")) and h.Text == textMatch then
					table.insert(f, h)
				end
			end
			hits = f
		end
		if #hits ~= 1 then
			return nil, chain, false
		end
		node = hits[1]
		table.insert(chain, node)
	end
	return node, chain, true
end

local function rectOf(chain: { any }, rootW: number, rootH: number, pp: number, dpr: number): (number, number, number, number)
	local x, y, w, h = 0, 0, rootW, rootH
	for _, n in ipairs(chain) do
		local p, s = n.Position, n.Size
		x += w * p.X.Scale + (p.X.Offset / dpr) / pp
		y += h * p.Y.Scale + (p.Y.Offset / dpr) / pp
		w = w * s.X.Scale + (s.X.Offset / dpr) / pp
		h = h * s.Y.Scale + (s.Y.Offset / dpr) / pp
	end
	return x, y, w, h
end

-- Evaluate every text line in spec.stage3.legibility against the live phone model.
-- Returns { rows = { { id, text, family, threshold, need, cap, ok, wrapped, boxW, boxH, dist,
-- marginPlate, marginText, lines... }... }, below = n, total = n }.
-- A line passes when cap >= need, the text box sits >= 0.10 studs inside its plate / face, and
-- (billboards only) the billboard rectangle sits >= 0.20 studs inside the plate.
function QcStationsV81.legibility(game: any, spec: any): any
	local ph = spec.stage3.phone
	local dpr = ph.dpr
	local rows: { any } = {}
	local below = 0
	for _, r in ipairs(spec.stage3.legibility) do
		local root = QcStationsV81.resolveGui(game, { path = r.gui, altPath = r.altGui, className = r.guiClass, face = if r.kind == "billboard" then nil else r.face })
		if root == nil then
			error("legibility: GUI root missing: " .. r.gui .. " (" .. r.id .. ")")
		end
		local leaf, chain, okChain = chainFrom(root, r.rel, r.textMatch)
		if not okChain then
			error("legibility: text node missing: " .. r.id)
		end
		local text = leaf.Text
		local wrapped = leaf.TextWrapped == true
		local marginPlate, marginText, marginBox = 0, 0, 0
		local cy, cpX, cpZ, cpY, w, h, pp, dist
		if r.kind == "billboard" then
			local ad = root.Adornee
			if ad == nil or not ad:IsA("BasePart") then
				error("legibility: billboard adornee missing: " .. r.id)
			end
			local plate = QcStationsV81.resolve(game, r.plate)
			if plate == nil or not plate:IsA("BasePart") then
				error("legibility: plate missing: " .. r.id .. " -> " .. r.plate)
			end
			local off = root.StudsOffset
			if math.abs(off.X) + math.abs(off.Y) + math.abs(off.Z) < 1e-9 then
				off = root.StudsOffsetWorldSpace
			end
			local adp = ad.CFrame.Position
			cy = adp.Y + off.Y
			dist = QcStationsV81.distToText(cy, r.ground)
			pp = QcStationsV81.ptPerStud(dist)
			local rs = root.Size
			local bw = rs.X.Scale + (rs.X.Offset / dpr) / pp
			local bh = rs.Y.Scale + (rs.Y.Offset / dpr) / pp
			local x, y
			x, y, w, h = rectOf(chain, bw, bh, pp, dpr)
			local cyText = cy + (y + h / 2 - bh / 2)
			dist = QcStationsV81.distToText(cyText, r.ground)
			pp = QcStationsV81.ptPerStud(dist)
			bw = rs.X.Scale + (rs.X.Offset / dpr) / pp
			bh = rs.Y.Scale + (rs.Y.Offset / dpr) / pp
			x, y, w, h = rectOf(chain, bw, bh, pp, dpr)
			if r.trim == "gateSpeed" then
				-- PropClient V82 gate prompt: label.Position = fromOffset(28, 0), label.Size = new(1, -40, 1, 0)
				x += (28 / dpr) / pp
				w -= (40 / dpr) / pp
			end
			local bx = adp.X + off.X
			local by = cy
			local bbL, bbR = bx - bw / 2, bx + bw / 2
			local bbB, bbT = by - bh / 2, by + bh / 2
			local p = plate.CFrame.Position
			local phx, phy = plate.Size.X / 2, plate.Size.Y / 2
			marginPlate = math.min(bbL - (p.X - phx), (p.X + phx) - bbR, bbB - (p.Y - phy), (p.Y + phy) - bbT)
			marginText = math.min(bbL + x - (p.X - phx), (p.X + phx) - (bbL + x + w), bbB + y - (p.Y - phy), (p.Y + phy) - (bbB + y + h))
			marginBox = math.min(x, bw - (x + w), y, bh - (y + h))
			cpX, cpZ = bx, adp.Z + off.Z
			cpY = by
		else
			local part = root.Parent
			if part == nil or not part:IsA("BasePart") then
				error("legibility: SurfaceGui parent part missing: " .. r.id)
			end
			local p = part.CFrame.Position
			local fw, fh = part.Size.X, part.Size.Y
			dist = QcStationsV81.distToText(p.Y, r.ground)
			pp = QcStationsV81.ptPerStud(dist)
			local x, y
			x, y, w, h = rectOf(chain, fw, fh, pp, dpr)
			local cyText = p.Y + (y + h / 2 - fh / 2)
			dist = QcStationsV81.distToText(cyText, r.ground)
			pp = QcStationsV81.ptPerStud(dist)
			x, y, w, h = rectOf(chain, fw, fh, pp, dpr)
			marginText = math.min(x, fw - (x + w), y, fh - (y + h))
			marginBox = marginText
			marginPlate = nil
			cy = cyText
			cpX, cpZ, cpY = p.X, p.Z, p.Y
		end
		local cap = QcStationsV81.capPt(text, w, h, wrapped, pp)
		local need = if r.threshold == "primary" then ph.primaryPt else ph.secondaryPt
		local ok = cap >= need - 0.05
			and marginText >= ph.textMarginStuds - 0.005
			and marginBox >= -0.005
			and (marginPlate == nil or marginPlate >= ph.plateMarginStuds - 0.005)
		if not ok then
			below += 1
		end
		table.insert(rows, {
			id = r.id,
			text = text,
			family = r.family,
			kind = r.kind,
			threshold = r.threshold,
			need = need,
			cap = cap,
			ok = ok,
			wrapped = wrapped,
			boxW = w,
			boxH = h,
			dist = dist,
			marginPlate = marginPlate,
			marginText = marginText,
			lines = if wrapped then QcStationsV81.wrappedLines(text, w / (ph.advancePerCharEm * QcStationsV81.emOf(text, w, h, wrapped))) else { text },
			centreX = cpX,
			centreY = cy,
			centreZ = cpZ,
		})
	end
	return { rows = rows, below = below, total = #spec.stage3.legibility }
end

return QcStationsV81
