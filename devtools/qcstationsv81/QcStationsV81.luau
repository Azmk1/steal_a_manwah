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
--   Stage 3: plan only (text and icon polish, merge candidates); not applied.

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
	if m1 == nil and m2 == nil then
		return "pending"
	end
	if m1 == QcStationsV81.MarkerValue and m2 == nil then
		return "stage1"
	end
	if m1 == QcStationsV81.MarkerValue and m2 == QcStationsV81.MarkerS2Value then
		return "applied"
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

-- ===== stage 1: position / size edits on existing parts (absolute, idempotent) =====
-- Returns { pending = { edit... }, already = n, missing = { path... } }
function QcStationsV81.stage1Diff(game: any, spec: any): any
	local pending: { any } = {}
	local already, missing = 0, 0
	for _, e in ipairs(spec.stage1.partEdits) do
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

function QcStationsV81.stage2AddDiff(game: any, spec: any): any
	local missing: { any } = {}
	local present = 0
	for _, a in ipairs(spec.stage2.adds) do
		local part = QcStationsV81.resolve(game, QcStationsV81.addPath(a))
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

-- ===== stage 3: plan only =====
QcStationsV81.Stage3Status = "stretch - planned only, not built or applied by this pass"

function QcStationsV81.stage3Plan(spec: any): any
	return spec.stage3
end

return QcStationsV81
