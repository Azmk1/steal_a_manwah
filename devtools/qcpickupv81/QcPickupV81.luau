--!strict
-- QcPickupV81: pure plan + edit helpers for the QC Pickup V81 pass (design and tooling only).
-- Used by apply_qcpickupv81.luau, check_qcpickupv81.luau and the Lune tests.
-- Reads devtools/qcpickupv81/qcpickup_v81.json (written by build_qcpickupv81.py from the read-only
-- audit_v81.json and the 0.105.0 place sources). No place write happens here.
--
--   Stage 1: 3 added scripts... 2 added scripts (ReplicatedStorage.PackCarryV81, PackCarryClient) and
--            13 anchored GameServer edits: the carrying state goes through PackCarryV81.
--            Marker QcPickupV81 = "V81-QC-PK1".
--   Stage 2: 2 anchored GameServer edits: pickup whoosh + hatch_land_ring_v81 cue in takePack,
--            and setPedestalTaken hides the prompt first, then the pack box and PackSign together.
--            Marker QcPickupV81S2 = "V81-QC-PK2".
--   Stage 3: 1 anchored GameServer edit (plot hatch pad loop + HatchPadState attribute) and 1 added
--            script (HatchPadClient paints the pad state with the plot palette).
--            Marker QcPickupV81S3 = "V81-QC-PK3".
-- Nothing bumps GameConfig.Version (stays 0.105.0), adds a part in Workspace or adds an asset id.

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local QcPickupV81: any = {}

QcPickupV81.Pass = "QC Pickup V81"
QcPickupV81.Id = "qc_pickup_v81"
QcPickupV81.Marker = "QcPickupV81"
QcPickupV81.MarkerValue = "V81-QC-PK1"
QcPickupV81.MarkerS2 = "QcPickupV81S2"
QcPickupV81.MarkerS2Value = "V81-QC-PK2"
QcPickupV81.MarkerS3 = "QcPickupV81S3"
QcPickupV81.MarkerS3Value = "V81-QC-PK3"
QcPickupV81.Tolerance = 1e-3

function QcPickupV81.specPath(): string
	for _, p in ipairs({ "qcpickupv81/qcpickup_v81.json", "devtools/qcpickupv81/qcpickup_v81.json", "../devtools/qcpickupv81/qcpickup_v81.json" }) do
		if fs.isFile(p) then
			return p
		end
	end
	return "devtools/qcpickupv81/qcpickup_v81.json"
end

function QcPickupV81.loadSpec(path: string?): any
	local p = path or QcPickupV81.specPath()
	if not fs.isFile(p) then
		error("spec missing: " .. p .. " (run python3 devtools/qcpickupv81/build_qcpickupv81.py)")
	end
	return serde.decode("json", fs.readFile(p))
end

function QcPickupV81.resolve(game: any, path: string): any?
	local cur: any = game
	for seg in string.gmatch(path, "[^%.]+") do
		if cur == nil then
			return nil
		end
		cur = cur:FindFirstChild(seg)
	end
	return cur
end

function QcPickupV81.fullName(game: any, inst: any): string
	local segs: { string } = {}
	local cur: any = inst
	while cur ~= nil and cur ~= game do
		table.insert(segs, 1, cur.Name)
		cur = cur.Parent
	end
	return table.concat(segs, ".")
end

-- ===== state =====
function QcPickupV81.stateOf(game: any): string
	local rs = game:GetService("ReplicatedStorage")
	local m1 = rs:GetAttribute(QcPickupV81.Marker)
	local m2 = rs:GetAttribute(QcPickupV81.MarkerS2)
	local m3 = rs:GetAttribute(QcPickupV81.MarkerS3)
	if m1 == nil and m2 == nil and m3 == nil then
		return "pending"
	end
	if m1 ~= QcPickupV81.MarkerValue then
		return "invalid"
	end
	if m2 == nil and m3 == nil then
		return "stage1"
	end
	if m2 ~= QcPickupV81.MarkerS2Value then
		return "invalid"
	end
	if m3 == nil then
		return "stage2"
	end
	if m3 == QcPickupV81.MarkerS3Value then
		return "applied"
	end
	return "invalid"
end

-- ===== counts =====
function QcPickupV81.totalEdits(spec: any): number
	return #spec.stage1.scripts + #spec.stage2.scripts + #spec.stage3.scripts
end

function QcPickupV81.totalAdds(spec: any): number
	return #spec.stage1.adds + #(spec.stage2.adds or {}) + #spec.stage3.adds
end

-- ===== anchored script edits =====
-- diff: { pending = { edit... }, already = n, missing = { edit... } }
function QcPickupV81.scriptDiff(game: any, edits: { any }): any
	local pending: { any } = {}
	local missing: { any } = {}
	local already = 0
	for _, ed in ipairs(edits) do
		local inst = QcPickupV81.resolve(game, ed.path)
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

function QcPickupV81.countOccurrences(src: string, needle: string): number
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

function QcPickupV81.applyScript(game: any, ed: any): boolean
	local inst = QcPickupV81.resolve(game, ed.path)
	if inst == nil or not inst:IsA("LuaSourceContainer") then
		return false
	end
	local src: string = (inst :: any).Source
	if string.find(src, ed.new, 1, true) ~= nil then
		return false
	end
	local a, b = string.find(src, ed.old, 1, true)
	if a == nil then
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

function QcPickupV81.restoreScript(game: any, rec: any): boolean
	local inst = QcPickupV81.resolve(game, rec.path)
	if inst == nil or not inst:IsA("LuaSourceContainer") then
		return false
	end
	;(inst :: any).Source = rec.source
	return true
end

-- ===== added scripts =====
function QcPickupV81.addPath(a: any): string
	return a.parent .. "." .. a.name
end

function QcPickupV81.addDiff(game: any, adds: { any }): any
	local missing: { any } = {}
	local present = 0
	for _, a in ipairs(adds) do
		local inst = QcPickupV81.resolve(game, QcPickupV81.addPath(a))
		if inst ~= nil and inst.ClassName == a.className and inst:IsA("LuaSourceContainer") and (inst :: any).Source == a.source then
			present += 1
		else
			table.insert(missing, a)
		end
	end
	return { missing = missing, present = present }
end

-- Refuse to overwrite an existing script with different content.
function QcPickupV81.addConflict(game: any, a: any): boolean
	local inst = QcPickupV81.resolve(game, QcPickupV81.addPath(a))
	if inst == nil then
		return false
	end
	return not (inst.ClassName == a.className and inst:IsA("LuaSourceContainer") and (inst :: any).Source == a.source)
end

function QcPickupV81.applyAdd(game: any, a: any): any?
	local parent = QcPickupV81.resolve(game, a.parent)
	if parent == nil then
		return nil
	end
	if QcPickupV81.addConflict(game, a) then
		return nil
	end
	local inst = roblox.Instance.new(a.className)
	inst.Name = a.name
	inst:SetAttribute("QcPickupV81", QcPickupV81.MarkerValue)
	if inst:IsA("LuaSourceContainer") then
		(inst :: any).Source = a.source
	end
	inst.Parent = parent
	return inst
end

function QcPickupV81.removeAdd(game: any, path: string): boolean
	local inst = QcPickupV81.resolve(game, path)
	if inst == nil then
		return false
	end
	inst:Destroy()
	return true
end

return QcPickupV81
