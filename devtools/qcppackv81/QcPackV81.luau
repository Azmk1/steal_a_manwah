--!strict
-- QcPackV81: pure plan + edit helpers for the Pack Loop Furniture QC pass V81.
-- Used by apply_qcppackv81.luau, check_qcppackv81.luau and the Lune tests.
-- Reads devtools/qcppackv81/qcppack_v81.json (written by build_qcppackv81.py from the read-only
-- audit_v81.json and the extracted GameServer source). No place write happens here.
--
--   Stage 1: 59 anchored position / size edits on existing parts + 20 stale
--            PerfV81_HatchPadMark parts removed. 0 parts added, 0 scripts edited.
--            Marker QcPackV81 = "V81-QC-P".
--   Stage 2: 60 colour / material edits + 12 new trim / beacon parts + 1 anchored GameServer edit
--            (PEDESTAL_ACCENTS). Marker QcPackV81S2 = "V81-QC-P2".
--   Stage 3: 3 anchored GameServer edits (pack box label removed, PackSign billboard added,
--            PackSign toggled with the prompt). 0 parts added or removed.
--            Marker QcPackV81S3 = "V81-QC-P3".
-- Nothing bumps GameConfig.Version (stays 0.104.0) and no gameplay number is read or written.

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local Vector3 = roblox.Vector3
local CFrame = roblox.CFrame
local Color3 = roblox.Color3

local QcPackV81: any = {}

QcPackV81.Pass = "QC Pack V81"
QcPackV81.Id = "qc_pack_v81"
QcPackV81.Marker = "QcPackV81"
QcPackV81.MarkerValue = "V81-QC-P"
QcPackV81.MarkerS2 = "QcPackV81S2"
QcPackV81.MarkerS2Value = "V81-QC-P2"
QcPackV81.MarkerS3 = "QcPackV81S3"
QcPackV81.MarkerS3Value = "V81-QC-P3"
QcPackV81.Tolerance = 1e-3

-- Phone legibility model: same numbers as the stations pass and build_qcppackv81.py.
QcPackV81.Phone = {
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

function QcPackV81.specPath(): string
	for _, p in ipairs({ "qcppackv81/qcppack_v81.json", "devtools/qcppackv81/qcppack_v81.json", "../devtools/qcppackv81/qcppack_v81.json" }) do
		if fs.isFile(p) then
			return p
		end
	end
	return "devtools/qcppackv81/qcppack_v81.json"
end

function QcPackV81.loadSpec(path: string?): any
	local p = path or QcPackV81.specPath()
	if not fs.isFile(p) then
		error("spec missing: " .. p .. " (run python3 devtools/qcppackv81/build_qcppackv81.py)")
	end
	return serde.decode("json", fs.readFile(p))
end

function QcPackV81.resolve(game: any, path: string): any?
	local cur: any = game
	for seg in string.gmatch(path, "[^%.]+") do
		if cur == nil then
			return nil
		end
		cur = cur:FindFirstChild(seg)
	end
	return cur
end

function QcPackV81.fullName(game: any, inst: any): string
	local segs: { string } = {}
	local cur: any = inst
	while cur ~= nil and cur ~= game do
		table.insert(segs, 1, cur.Name)
		cur = cur.Parent
	end
	return table.concat(segs, ".")
end

-- ===== state =====
function QcPackV81.stateOf(game: any): string
	local rs = game:GetService("ReplicatedStorage")
	local m1 = rs:GetAttribute(QcPackV81.Marker)
	local m2 = rs:GetAttribute(QcPackV81.MarkerS2)
	local m3 = rs:GetAttribute(QcPackV81.MarkerS3)
	if m1 == nil and m2 == nil and m3 == nil then
		return "pending"
	end
	if m1 ~= QcPackV81.MarkerValue then
		return "invalid"
	end
	if m2 == nil and m3 == nil then
		return "stage1"
	end
	if m2 ~= QcPackV81.MarkerS2Value then
		return "invalid"
	end
	if m3 == nil then
		return "stage2"
	end
	if m3 == QcPackV81.MarkerS3Value then
		return "applied"
	end
	return "invalid"
end

-- ===== geometry helpers =====
local function near(a: number, b: number): boolean
	return math.abs(a - b) <= QcPackV81.Tolerance
end

local function vec3Equal(v: any, t: { number }): boolean
	return near(v.X, t[1]) and near(v.Y, t[2]) and near(v.Z, t[3])
end

function QcPackV81.position(part: any, pos: { number }): any
	local cf = part.CFrame
	return cf.Rotation + Vector3.new(pos[1], pos[2], pos[3])
end

function QcPackV81.rgbOf(part: any): { number }
	local c = part.Color
	return { math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5) }
end

function QcPackV81.materialName(part: any): string
	return (string.gsub(tostring(part.Material), "^Enum%.Material%.", ""))
end

function QcPackV81.cframeOf(part: any): { number }
	return { part.CFrame:GetComponents() }
end

function QcPackV81.setCframe(part: any, raw: { number }): ()
	part.CFrame = CFrame.new(raw[1], raw[2], raw[3], raw[4], raw[5], raw[6], raw[7], raw[8], raw[9], raw[10], raw[11], raw[12])
end

-- ===== stage 1: position / size edits + removes =====
function QcPackV81.stage1Diff(game: any, spec: any): any
	local pending: { any } = {}
	local already, missing, removed = 0, 0, 0
	for _, e in ipairs(spec.stage1.partEdits) do
		local part = QcPackV81.resolve(game, e.path)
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
	local removePending: { any } = {}
	local removeAlready = 0
	for _, r in ipairs(spec.stage1.removes) do
		if QcPackV81.resolve(game, r.path) ~= nil then
			table.insert(removePending, r)
		else
			removeAlready += 1
		end
	end
	removed = removeAlready
	return { pending = pending, already = already, missing = missing, removePending = removePending, removeAlready = removed }
end

-- ===== stage 2: colour / material edits + added parts =====
function QcPackV81.stage2EditDiff(game: any, spec: any): any
	local pending: { any } = {}
	local already, missing = 0, 0
	for _, e in ipairs(spec.stage2.partEdits) do
		local part = QcPackV81.resolve(game, e.path)
		if part == nil or not part:IsA("BasePart") then
			missing += 1
		else
			local changed = false
			if e.rgb ~= nil then
				local c = QcPackV81.rgbOf(part)
				if c[1] ~= e.rgb[1] or c[2] ~= e.rgb[2] or c[3] ~= e.rgb[3] then
					changed = true
				end
			end
			if e.material ~= nil and QcPackV81.materialName(part) ~= e.material then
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

function QcPackV81.addPath(a: any): string
	return a.parent .. "." .. a.name
end

function QcPackV81.partMatchesAdd(part: any, a: any): boolean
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
	if (Vector3.new(a.pos[1], a.pos[2], a.pos[3]) - part.CFrame.Position).Magnitude > QcPackV81.Tolerance then
		return false
	end
	local c = QcPackV81.rgbOf(part)
	if c[1] ~= a.rgb[1] or c[2] ~= a.rgb[2] or c[3] ~= a.rgb[3] then
		return false
	end
	if QcPackV81.materialName(part) ~= a.material then
		return false
	end
	if part.Anchored ~= true or part.CanCollide ~= a.collide or part.CanQuery ~= a.query or part.CanTouch ~= a.touch then
		return false
	end
	if math.abs(part.Transparency - a.transparency) > QcPackV81.Tolerance then
		return false
	end
	return true
end

function QcPackV81.stage2AddDiff(game: any, spec: any): any
	local missing: { any } = {}
	local present = 0
	for _, a in ipairs(spec.stage2.adds) do
		local part = QcPackV81.resolve(game, QcPackV81.addPath(a))
		if part == nil then
			table.insert(missing, a)
		elseif QcPackV81.partMatchesAdd(part, a) then
			present += 1
		else
			table.insert(missing, a)
		end
	end
	return { missing = missing, present = present }
end

function QcPackV81.createAdd(game: any, a: any): any?
	local parent = QcPackV81.resolve(game, a.parent)
	if parent == nil then
		return nil
	end
	local part = roblox.Instance.new("Part")
	part.Name = a.name
	part.Anchored = true
	part.Shape = roblox.Enum.PartType.Block
	part.Size = Vector3.new(a.size[1], a.size[2], a.size[3])
	part.CFrame = CFrame.new(a.pos[1], a.pos[2], a.pos[3])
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
function QcPackV81.snapshotPart(game: any, part: any): any
	return {
		path = QcPackV81.fullName(game, part),
		className = part.ClassName,
		cframe = QcPackV81.cframeOf(part),
		size = { part.Size.X, part.Size.Y, part.Size.Z },
		shape = tostring(part.Shape),
		rgb = QcPackV81.rgbOf(part),
		material = QcPackV81.materialName(part),
		transparency = part.Transparency,
		reflectance = part.Reflectance,
		anchored = part.Anchored,
		collide = part.CanCollide,
		query = part.CanQuery,
		touch = part.CanTouch,
		castShadow = part.CastShadow,
	}
end

function QcPackV81.restorePart(game: any, rec: any): boolean
	local part = QcPackV81.resolve(game, rec.path)
	if part == nil or not part:IsA("BasePart") then
		return false
	end
	local function close(a: number, b: number): boolean
		return math.abs(a - b) <= 1e-4
	end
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
		QcPackV81.setCframe(part, rec.cframe)
	end
	local c = QcPackV81.rgbOf(part)
	if c[1] ~= rec.rgb[1] or c[2] ~= rec.rgb[2] or c[3] ~= rec.rgb[3] then
		part.Color = Color3.fromRGB(rec.rgb[1], rec.rgb[2], rec.rgb[3])
	end
	if QcPackV81.materialName(part) ~= rec.material then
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

function QcPackV81.snapshotRemoved(game: any, part: any): any
	local rec = QcPackV81.snapshotPart(game, part)
	rec.name = part.Name
	rec.parent = QcPackV81.fullName(game, part.Parent)
	return rec
end

function QcPackV81.recreateRemoved(game: any, rec: any): any?
	if QcPackV81.resolve(game, rec.path) ~= nil then
		return QcPackV81.resolve(game, rec.path)
	end
	local parent = QcPackV81.resolve(game, rec.parent)
	if parent == nil then
		return nil
	end
	local part = roblox.Instance.new("Part")
	part.Name = rec.name
	part.Shape = roblox.Enum.PartType.Block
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

-- ===== anchored script edits =====
-- diff: { pending = { edit... }, already = n, missing = { edit... } }
function QcPackV81.scriptDiff(game: any, edits: { any }): any
	local pending: { any } = {}
	local missing: { any } = {}
	local already = 0
	for _, ed in ipairs(edits) do
		local inst = QcPackV81.resolve(game, ed.path)
		if inst == nil or not inst:IsA("LuaSourceContainer") then
			table.insert(missing, ed)
		else
			local src: string = (inst :: any).Source
			if string.find(src, ed.new, 1, true) ~= nil then
				already += 1
			elseif string.find(src, ed.old, 1, true) ~= nil then
				table.insert(pending, ed)
			else
				table.insert(missing, ed)
			end
		end
	end
	return { pending = pending, already = already, missing = missing }
end

function QcPackV81.applyScript(game: any, ed: any): boolean
	local inst = QcPackV81.resolve(game, ed.path)
	if inst == nil or not inst:IsA("LuaSourceContainer") then
		return false
	end
	local src: string = (inst :: any).Source
	local a, b = string.find(src, ed.old, 1, true)
	if a == nil then
		return false
	end
	if string.find(src, ed.new, 1, true) ~= nil then
		return false
	end
	-- anchored: the old block must occur exactly once
	local second = string.find(src, ed.old, b + 1, true)
	if second ~= nil then
		return false
	end
	;(inst :: any).Source = string.sub(src, 1, a - 1) .. ed.new .. string.sub(src, b + 1)
	return true
end

function QcPackV81.restoreScript(game: any, rec: any): boolean
	local inst = QcPackV81.resolve(game, rec.path)
	if inst == nil or not inst:IsA("LuaSourceContainer") then
		return false
	end
	;(inst :: any).Source = rec.source
	return true
end

-- ===== phone legibility model =====
function QcPackV81.wrappedLines(text: string, widthUnits: number): { string }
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

function QcPackV81.emOf(text: string, w: number, h: number, wrapped: boolean): number
	local n = #text
	if n == 0 or w <= 0 or h <= 0 then
		return 0
	end
	local ph = QcPackV81.Phone
	if not wrapped then
		return math.min(h / ph.lineHeightPerEm, w / (ph.advancePerCharEm * n))
	end
	local lo, hi = 0, h / ph.lineHeightPerEm
	for _ = 1, 40 do
		local mid = (lo + hi) / 2
		if mid <= 0 then
			lo = mid
		else
			local lines = QcPackV81.wrappedLines(text, w / (ph.advancePerCharEm * mid))
			if ph.lineHeightPerEm * mid * #lines <= h + 1e-12 then
				lo = mid
			else
				hi = mid
			end
		end
	end
	return lo
end

function QcPackV81.distToText(cy: number, ground: number): number
	local ph = QcPackV81.Phone
	return math.sqrt(ph.standStuds * ph.standStuds + (cy - (ground + ph.eyeAboveGround)) ^ 2)
end

function QcPackV81.ptPerStud(dist: number): number
	local ph = QcPackV81.Phone
	return ph.screenHeightPt / (2 * dist * math.tan(math.rad(ph.verticalFovDeg / 2)))
end

-- Recompute one spec row (before or after) with the live phone model.
function QcPackV81.measureRow(row: any): any
	local ph = QcPackV81.Phone
	local dist = QcPackV81.distToText(row.cy, row.ground)
	local pp = QcPackV81.ptPerStud(dist)
	local cap = ph.capHeightPerEm * QcPackV81.emOf(row.text, row.boxW, row.boxH, row.wrapped) * pp
	local marginText = math.min((row.plateW - row.boxW) / 2, (row.plateH - row.boxH) / 2)
	local need = if row.threshold == "primary" then ph.primaryPt else ph.secondaryPt
	local ok = cap >= need - 0.05 and marginText >= ph.textMarginStuds - 0.005
	return { cap = cap, dist = dist, pp = pp, need = need, marginText = marginText, ok = ok }
end

-- Evaluate the spec rows in the live phone model for "before" or "after".
-- Returns { rows = { row + cap, need, ok, marginText... }, below = n, total = n }.
function QcPackV81.legibility(spec: any, which: string): any
	local src = spec.stage3.legibility
	local rowsIn = if which == "before" then src.before else src.after
	local rows: { any } = {}
	local below = 0
	for _, r in ipairs(rowsIn) do
		local m = QcPackV81.measureRow(r)
		if not m.ok then
			below += 1
		end
		table.insert(rows, {
			id = r.id,
			text = r.text,
			family = r.family,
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
	return { rows = rows, below = below, total = #rowsIn }
end

-- Rebuild the geometry of every row from the live game (pedestal positions + dais top + road).
-- Returns { mismatches = { string }, checked = n } so the check proves the spec was not hand-edited.
function QcPackV81.legibilityGeometry(game: any, spec: any): any
	local mismatches: { string } = {}
	local checked = 0
	local ground = spec.audit.groundProbe.podium1Road
	local byZone: { [number]: any } = {}
	for _, p in ipairs(spec.pedestals) do
		byZone[p.zone] = p
	end
	for _, which in ipairs({ "before", "after" }) do
		local rowsIn = if which == "before" then spec.stage3.legibility.before else spec.stage3.legibility.after
		for _, r in ipairs(rowsIn) do
			local z = tonumber(string.match(r.id, "^P(%d+)%.") or "") or 0
			local ped = byZone[z]
			if ped == nil then
				table.insert(mismatches, r.id .. ": no pedestal in spec")
			else
				local part = QcPackV81.resolve(game, ped.path)
				local zonesRoot = QcPackV81.resolve(game, "Workspace.MapAdditions.Zones.ZoneDeco_p" .. tostring(z) .. ".PedestalDais")
				if part == nil or not part:IsA("BasePart") or zonesRoot == nil or not zonesRoot:IsA("BasePart") then
					table.insert(mismatches, r.id .. ": pedestal or dais missing in place")
				else
					local pos = part.CFrame.Position
					local daisTop = zonesRoot.CFrame.Position.Y + zonesRoot.Size.X / 2
					local cy = if r.family == "pack_box_surface" then daisTop + 0.5 + 1.0 else daisTop + 0.5 + 5.2
					checked += 1
					if math.abs(r.cx - pos.X) > 0.01 or math.abs(r.cz - pos.Z) > 0.01 then
						table.insert(mismatches, string.format("%s: row x/z %.2f,%.2f != pedestal %.2f,%.2f", r.id, r.cx, r.cz, pos.X, pos.Z))
					end
					if math.abs(r.cy - cy) > 0.02 then
						table.insert(mismatches, string.format("%s: row cy %.2f != live %.2f", r.id, r.cy, cy))
					end
					if math.abs(r.ground - ground) > 0.05 then
						table.insert(mismatches, string.format("%s: row ground %.2f != road %.2f", r.id, r.ground, ground))
					end
				end
			end
		end
	end
	return { mismatches = mismatches, checked = checked }
end

return QcPackV81
