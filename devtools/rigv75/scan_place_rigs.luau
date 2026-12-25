--!strict
-- scan_place_rigs.luau: read-only scan of Place1.rbxl for character rigs.
-- Reads the place bytes and prints one JSON object. Never writes the place.
-- Used by devtools/rigv75/check_rigs_v75.mjs (headless, no Roblox Studio).

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local roblox = require("@lune/roblox")

local placePath = process.env.RIG_SCAN_PLACE or process.args[1] or "../Place1.rbxl"
local game = roblox.deserializePlace(fs.readFile(placePath))

local R15 = {
	HumanoidRootPart = true,
	LowerTorso = true,
	UpperTorso = true,
	Head = true,
	LeftUpperArm = true,
	LeftLowerArm = true,
	LeftHand = true,
	RightUpperArm = true,
	RightLowerArm = true,
	RightHand = true,
	LeftUpperLeg = true,
	LeftLowerLeg = true,
	LeftFoot = true,
	RightUpperLeg = true,
	RightLowerLeg = true,
	RightFoot = true,
}
local R6 = {
	Torso = true,
	["Left Arm"] = true,
	["Right Arm"] = true,
	["Left Leg"] = true,
	["Right Leg"] = true,
}
local JOINT_CLASSES = {
	Motor6D = true,
	Weld = true,
	Snap = true,
	Motor = true,
	Rotate = true,
	Glue = true,
}
local BASE_PART_CLASSES = {
	Part = true,
	MeshPart = true,
	WedgePart = true,
	CornerWedgePart = true,
	UnionOperation = true,
	Seat = true,
	VehicleSeat = true,
	SpawnLocation = true,
	TrussPart = true,
	NegateOperation = true,
	IntersectOperation = true,
}

local function rigInfo(inst: Instance)
	local hasHumanoid = false
	local rigType = "none"
	local r15Parts: { string } = {}
	local r6Parts: { string } = {}
	local joints: { { name: string, part0: string?, part1: string? } } = {}
	for _, d in ipairs(inst:GetDescendants()) do
		local class = d.ClassName
		if BASE_PART_CLASSES[class] then
			if R15[d.Name] then
				table.insert(r15Parts, d.Name)
			end
			if R6[d.Name] then
				table.insert(r6Parts, d.Name)
			end
		end
		if class == "Humanoid" then
			hasHumanoid = true
			rigType = tostring(d.RigType)
		end
		if JOINT_CLASSES[class] then
			local p0, p1 = nil, nil
			pcall(function()
				p0 = d.Part0
				p1 = d.Part1
			end)
			table.insert(joints, {
				name = d.Name,
				part0 = if p0 then p0.Name else nil,
				part1 = if p1 then p1.Name else nil,
			})
		end
	end
	return {
		path = inst:GetFullName(),
		name = inst.Name,
		hasHumanoid = hasHumanoid,
		rigType = rigType,
		r15Parts = #r15Parts,
		r6Parts = #r6Parts,
		r15PartNames = r15Parts,
		r6PartNames = r6Parts,
		joints = joints,
	}
end

local savedRigs = {}
local savedHumanoids = {}
for _, d in ipairs(game:GetDescendants()) do
	if d.ClassName == "Humanoid" then
		table.insert(savedHumanoids, { path = d:GetFullName(), rigType = tostring(d.RigType) })
	end
	if d.ClassName == "Model" then
		local info = rigInfo(d)
		if info.hasHumanoid or info.r6Parts >= 3 or info.r15Parts >= 8 or (info.joints and #info.joints > 0 and info.r6Parts > 0) then
			table.insert(savedRigs, info)
		end
	end
end

local avatarSettings = game:GetService("AvatarSettings")
local overrides = ""
pcall(function()
	overrides = tostring(avatarSettings.SerializedOverrides or "")
end)

local starterPlayer = game:GetService("StarterPlayer")
local scs = starterPlayer:FindFirstChild("StarterCharacterScripts")
local scsChildren = if scs then #scs:GetChildren() else 0
local scsRigs = {}
if scs then
	for _, d in ipairs(scs:GetDescendants()) do
		if d.ClassName == "Humanoid" then
			table.insert(scsRigs, { path = d:GetFullName(), rigType = tostring(d.RigType) })
		end
	end
end

local serverStorage = game:GetService("ServerStorage")
local legacy = serverStorage:FindFirstChild("LegacyTemplate")
local legacyNodes = 0
local legacyHumanoidsR6 = 0
local legacyHumanoidsR15 = 0
if legacy then
	for _, d in ipairs(legacy:GetDescendants()) do
		legacyNodes += 1
		if d.ClassName == "Humanoid" then
			local rt = tostring(d.RigType)
			if string.find(rt, "R6", 1, true) then
				legacyHumanoidsR6 += 1
			else
				legacyHumanoidsR15 += 1
			end
		end
	end
end

local out = {
	place = placePath,
	totalInstances = #game:GetDescendants(),
	savedRigs = savedRigs,
	savedHumanoids = savedHumanoids,
	avatarSettings = { serializedOverrides = overrides },
	starterCharacterScripts = { children = scsChildren, humanoids = scsRigs },
	legacyTemplate = {
		present = legacy ~= nil,
		descendants = legacyNodes,
		humanoidsR6 = legacyHumanoidsR6,
		humanoidsR15 = legacyHumanoidsR15,
	},
}
print(serde.encode("json", out, false))
