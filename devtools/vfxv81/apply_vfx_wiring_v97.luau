--!strict
-- apply_vfx_wiring_v97.luau: 0.97.0 Effects wiring for the VFX V81 modules, plus the
-- guardian gantry sign copy fix (1.5 s, 2.5 studs).
-- Anchored edits only: each anchor must occur exactly once. Idempotent.
-- Run from devtools/:
--   lune run vfxv81/apply_vfx_wiring_v97.luau             dry run (default, reads ../Place1.rbxl)
--   lune run vfxv81/apply_vfx_wiring_v97.luau --apply     write ../Place1.rbxl + rollback manifest
--   lune run vfxv81/apply_vfx_wiring_v97.luau --rollback  restore from rollback manifest
-- Wiring follows docs/VFX_V81.md section 5.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local placePath = "../Place1.rbxl"
local mode = "dry"
for _, arg in ipairs(process.args) do
	if arg == "--apply" then
		mode = "apply"
	elseif arg == "--rollback" then
		mode = "rollback"
	elseif not string.find(arg, "^%-") then
		placePath = arg
	end
end

local ROLLBACK_PATH = "vfxv81/rollback_vfx_wiring_v97.json"
local MARKER_NAME = "VfxWiringV97"
local MARKER_VALUE = "V97"
local SIGN_OLD = "PAST THE SAFE LINE · GUARDIANS WAKE IN 1s · CATCH AT 3.5 STUDS"
local SIGN_NEW = "PAST THE SAFE LINE · GUARDIANS WAKE IN 1.5s · CATCH AT 2.5 STUDS"
local SIGN_PATH = "Workspace/MapAdditions/SectionsV78/SafeZone/GuardianGantry/GuardianGantry_Header/V78GuardianWarn"

type Edit = { old: string, new: string }
type ScriptPlan = { path: string, edits: { Edit } }

local PLANS: { ScriptPlan } = {
	{
		path = "StarterPlayer/StarterPlayerScripts/HatchClient",
		edits = {
			{
				old = [=[
local AudioController = require(ReplicatedStorage:WaitForChild("AudioController"))
local AudioLogic = require(ReplicatedStorage:WaitForChild("AudioLogic"))]=],
				new = [=[
local AudioController = require(ReplicatedStorage:WaitForChild("AudioController"))
local AudioLogic = require(ReplicatedStorage:WaitForChild("AudioLogic"))
local VfxV81 = ReplicatedStorage:WaitForChild("VfxV81")
local VfxV81Player = require(VfxV81:WaitForChild("VfxV81Player"))]=],
			},
			{
				old = [=[
local plotYard = mapAdditions:WaitForChild("PlotYard")

local isTouchDevice = MovementMath.useTouchControls(UserInputService.TouchEnabled, UserInputService.KeyboardEnabled)]=],
				new = [=[
local plotYard = mapAdditions:WaitForChild("PlotYard")

local vfxFolder = Instance.new("Folder")
vfxFolder.Name = "VfxV81HatchLocal"
vfxFolder.Parent = Workspace
local vfx = VfxV81Player.new(vfxFolder, player)

local isTouchDevice = MovementMath.useTouchControls(UserInputService.TouchEnabled, UserInputService.KeyboardEnabled)]=],
			},
			{
				old = [=[local function makeBurstEmitter(parent, texture, speedMin, speedMax, lifeMin, lifeMax, peakSize, gravity)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = texture
	emitter.Color = solidSequence(Color3.new(1, 1, 1))
	emitter.Enabled = false
	emitter.Rate = 0
	emitter.Shape = Enum.ParticleEmitterShape.Sphere
	emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	emitter.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Speed = NumberRange.new(speedMin, speedMax)
	emitter.Lifetime = NumberRange.new(lifeMin, lifeMax)
	emitter.Acceleration = Vector3.new(0, gravity, 0)
	emitter.Drag = 2.2
	emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, peakSize * 0.35),
		NumberSequenceKeypoint.new(0.25, peakSize),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.65, 0.15),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.LightEmission = 1
	emitter.LightInfluence = 0
	emitter.Parent = parent
	return emitter
end

]=],
				new = "",
			},
			{
				old = [=[	local streakBurst = makeBurstEmitter(anchor, HATCH_IDS.Streak, 16, 32, 0.28, 0.62, 1.6, 0)
	local shardBurstCyan = makeBurstEmitter(anchor, HATCH_IDS.ShardCyan, 14, 26, 0.45, 0.90, 1.1, -22)
	local shardBurstBlue = makeBurstEmitter(anchor, HATCH_IDS.ShardBlue, 14, 26, 0.45, 0.90, 1.25, -22)
	local shardBurstViolet = makeBurstEmitter(anchor, HATCH_IDS.ShardViolet, 14, 26, 0.45, 0.90, 1.0, -22)
	for _, shard in ipairs({ shardBurstCyan, shardBurstBlue, shardBurstViolet }) do
		shard.Orientation = Enum.ParticleOrientation.FacingCamera
		shard.Rotation = NumberRange.new(0, 360)
		shard.RotSpeed = NumberRange.new(-240, 240)
	end

]=],
				new = "",
			},
			{
				old = [=[		streakBurst = streakBurst,
		shardBurstCyan = shardBurstCyan,
		shardBurstBlue = shardBurstBlue,
		shardBurstViolet = shardBurstViolet,
]=],
				new = "",
			},
			{
				old = [=[	ui.streakBurst:Emit(44)
	ui.shardBurstCyan:Emit(10)
	ui.shardBurstBlue:Emit(8)
	ui.shardBurstViolet:Emit(8)]=],
				new = [=[	local anchorPos = anchor.Position
	vfx.play("hatch_burst_v81", anchorPos + Vector3.new(0, 3, 0))
	vfx.play("hatch_land_ring_v81", anchorPos + Vector3.new(0, 0.3, 0))]=],
			},
		},
	},
	{
		path = "ReplicatedStorage/FeelLogic",
		edits = {
			{
				old = [=[		vfx = {
			name = "shadow_smoke",
			assetId = "rbxassetid://113742582237702",
			kind = "ParticleEmitter",
			seconds = 0.7,
			emit = 8,
		},]=],
				new = [=[		vfx = {
			name = "guardian_wake_smoke_v81",
			kind = "VfxV81",
		},]=],
			},
			{
				old = [=[		shake = { degrees = 4.0, seconds = 0.32 },
		vfx = nil,]=],
				new = [=[		shake = { degrees = 4.0, seconds = 0.32 },
		vfx = {
			name = "guardian_catch_snatch_v81",
			kind = "VfxV81",
		},]=],
			},
			{
				old = [=[		shake = { degrees = 2.6, seconds = 0.2 },
		vfx = nil,]=],
				new = [=[		shake = { degrees = 2.6, seconds = 0.2 },
		vfx = {
			name = "guardian_catch_snatch_v81",
			kind = "VfxV81",
		},]=],
			},
			{
				old = [=[		vfx = {
			name = "hatch_burst_2",
			assetId = "rbxassetid://88951453941824",
			kind = "ParticleEmitter",
			seconds = 0.45,
			emit = 24,
		},]=],
				new = [=[		vfx = {
			name = "rare_flare_v81",
			kind = "VfxV81",
			rarityAware = true,
		},]=],
			},
		},
	},
	{
		path = "ReplicatedStorage/FeelController",
		edits = {
			{
				old = [=[local FeelLogic = require(ReplicatedStorage:WaitForChild("FeelLogic"))

local player = Players.LocalPlayer]=],
				new = [=[local FeelLogic = require(ReplicatedStorage:WaitForChild("FeelLogic"))
local VfxV81 = ReplicatedStorage:WaitForChild("VfxV81")
local VfxV81Player = require(VfxV81:WaitForChild("VfxV81Player"))

local player = Players.LocalPlayer]=],
			},
			{
				old = [=[	folder.Name = "FeelVfx"
	folder.Parent = Workspace
	return folder
end

local function newAnchor]=],
				new = [=[	folder.Name = "FeelVfx"
	folder.Parent = Workspace
	return folder
end

local vfx81 = VfxV81Player.new(vfxFolder(), player)

local function newAnchor]=],
			},
			{
				old = [=[	-- Existing VFX ids (off in SLOW MODE: no particle emitters, no beams).
	if effects.vfx and not slow then
		local pos = payload.position
		local position = if typeof(pos) == "Vector3" then pos else playerPosition()
		spawnMomentVfx(
			effects.vfx.name,
			effects.vfx.assetId,
			effects.vfx.kind,
			position,
			effects.vfx.seconds,
			effects.vfx.emit,
			color
		)
	end]=],
				new = [=[	-- VFX V81 effects and existing VFX ids (off in SLOW MODE: no particle emitters, no beams).
	if effects.vfx and not slow then
		local pos = payload.position
		local position = if typeof(pos) == "Vector3" then pos else playerPosition()
		if effects.vfx.kind == "VfxV81" then
			if effects.vfx.name == "rare_flare_v81" then
				vfx81.play("rare_flare_v81", position + Vector3.new(0, 3, 0), { rarity = rarity })
				vfx81.play("rare_sheen_v81", position + Vector3.new(0, 3, 0), { rarity = rarity })
			elseif effects.vfx.name == "guardian_wake_smoke_v81" then
				vfx81.play("guardian_wake_smoke_v81", position + Vector3.new(0, 2.5, 0))
				vfx81.play("guardian_wake_ring_v81", position + Vector3.new(0, 0.2, 0))
			elseif effects.vfx.name == "guardian_catch_snatch_v81" then
				vfx81.play("guardian_catch_snatch_v81", position + Vector3.new(0, 2, 0))
			end
		else
			spawnMomentVfx(
				effects.vfx.name,
				effects.vfx.assetId,
				effects.vfx.kind,
				position,
				effects.vfx.seconds,
				effects.vfx.emit,
				color
			)
		end
	end]=],
			},
		},
	},
	{
		path = "StarterPlayer/StarterPlayerScripts/MovementVfx/MovementVfx",
		edits = {
			{
				old = [=[local VfxMath = require(script.Parent:WaitForChild("MovementVfxMath"))
local TrailsLogic = require(ReplicatedStorage:WaitForChild("TrailsLogic"))]=],
				new = [=[local VfxMath = require(script.Parent:WaitForChild("MovementVfxMath"))
local TrailsLogic = require(ReplicatedStorage:WaitForChild("TrailsLogic"))
local VfxV81 = ReplicatedStorage:WaitForChild("VfxV81")
local VfxV81Player = require(VfxV81:WaitForChild("VfxV81Player"))]=],
			},
			{
				old = [=[local fxFolder = Instance.new("Folder")
fxFolder.Name = "MovementVfxLocal"
fxFolder.Parent = Workspace
]=],
				new = [=[local fxFolder = Instance.new("Folder")
fxFolder.Name = "MovementVfxLocal"
fxFolder.Parent = Workspace
local vfx81 = VfxV81Player.new(fxFolder, localPlayer)
]=],
			},
			{
				old = [=[	state.dashTrailUntil = now + 0.24
	state.dashReadyAt = now + DASH_COOLDOWN]=],
				new = [=[	vfx81.play("dash_whip_v81", root.Position, { cframe = root.CFrame })
	state.dashTrailUntil = now + 0.24
	state.dashReadyAt = now + DASH_COOLDOWN]=],
			},
		},
	},
	{
		path = "StarterPlayer/StarterPlayerScripts/FeelRunner",
		edits = {
			{
				old = [=[local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FeelController = require(ReplicatedStorage:WaitForChild("FeelController"))
local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))

local player = Players.LocalPlayer]=],
				new = [=[local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local FeelController = require(ReplicatedStorage:WaitForChild("FeelController"))
local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local VfxV81 = ReplicatedStorage:WaitForChild("VfxV81")
local VfxV81Player = require(VfxV81:WaitForChild("VfxV81Player"))

local player = Players.LocalPlayer
local vfxFolder = Instance.new("Folder")
vfxFolder.Name = "VfxV81CueLocal"
vfxFolder.Parent = Workspace
local vfx = VfxV81Player.new(vfxFolder, player)]=],
			},
			{
				old = [=[	elseif name == "rebirth" then
		FeelController.trigger("rebirth", { multiplier = rebirthMultiplier() })
	end
end)]=],
				new = [=[	elseif name == "rebirth" then
		FeelController.trigger("rebirth", { multiplier = rebirthMultiplier() })
	elseif name == "vfx81" and type(payload) == "table" then
		if type(payload.effect) == "string" and typeof(payload.position) == "Vector3" then
			vfx.play(payload.effect, payload.position)
		end
		if type(payload.second) == "string" and typeof(payload.secondPosition) == "Vector3" then
			vfx.play(payload.second, payload.secondPosition)
		end
	end
end)]=],
			},
		},
	},
	{
		path = "ServerScriptService/HatchServer",
		edits = {
			{
				old = [=[	local function feelCue(player, moment, data)
		if not player or not audioCueRemote or not audioCueRemote:IsA("RemoteEvent") then
			return
		end
		local payload = data or {}
		payload.moment = moment
		pcall(function()
			audioCueRemote:FireClient(player, "feel", payload)
		end)
	end]=],
				new = [=[	local function feelCue(player, moment, data)
		if not player or not audioCueRemote or not audioCueRemote:IsA("RemoteEvent") then
			return
		end
		local payload = data or {}
		payload.moment = moment
		pcall(function()
			audioCueRemote:FireClient(player, "feel", payload)
		end)
	end

	local function vfxCue(player, payload)
		if not player or not audioCueRemote or not audioCueRemote:IsA("RemoteEvent") then
			return
		end
		pcall(function()
			audioCueRemote:FireClient(player, "vfx81", payload)
		end)
	end]=],
			},
			{
				old = [=[		local actor = findActorForRecord(player, record)
		if actor then
			destroyActor(actor)
		end
		table.remove(data.units, index)]=],
				new = [=[		local actor = findActorForRecord(player, record)
		local sprayPos = (actor and actor.root) and actor.root.Position or nil
		if actor then
			destroyActor(actor)
		end
		table.remove(data.units, index)]=],
			},
			{
				old = [=[		task.spawn(function()
			saveData(player, { critical = true, reason = "sell" })
		end)
		return true, text]=],
				new = [=[		task.spawn(function()
			saveData(player, { critical = true, reason = "sell" })
		end)
		if sprayPos then
			vfxCue(player, { effect = "sale_coin_spray_v81", position = sprayPos + Vector3.new(0, 1.5, 0) })
		end
		return true, text]=],
			},
		},
	},
	{
		path = "ServerScriptService/GameServer",
		edits = {
			{
				old = [=[	audioCue(player, "rebirth")
	local text = "Rebirth " .. data.rebirths .. " - income x" .. formatMult(GameLogic.rebirthMultiplier(data))]=],
				new = [=[	audioCue(player, "rebirth")
	if orb then
		pcall(function()
			AudioCue:FireClient(player, "vfx81", {
				effect = "rebirth_pillar_v81",
				position = orb.Position + Vector3.new(0, 4, 0),
				second = "rebirth_ring_v81",
				secondPosition = Vector3.new(orb.Position.X, orb.Position.Y - orb.Size.Y * 0.5 + 0.25, orb.Position.Z),
			})
		end)
	end
	local text = "Rebirth " .. data.rebirths .. " - income x" .. formatMult(GameLogic.rebirthMultiplier(data))]=],
			},
		},
	},
	{
		path = "ServerScriptService/TreadmillServer",
		edits = {
			{
				old = [=[	local function fireAudioCue(player, name)
		pcall(function()
			audioCueRemote:FireClient(player, name)
		end)
	end]=],
				new = [=[	local function fireAudioCue(player, name, payload)
		pcall(function()
			audioCueRemote:FireClient(player, name, payload)
		end)
	end]=],
			},
			{
				old = [=[		task.spawn(function()
			saveData(player, { critical = true, reason = "treadmill" })
		end)
		return true, text]=],
				new = [=[		task.spawn(function()
			saveData(player, { critical = true, reason = "treadmill" })
		end)
		local treadmill = plotTreadmill(data.plot or 0)
		local deck = treadmill
			and (treadmill:FindFirstChild("TreadmillDeck")
				or treadmill:FindFirstChild("Belt")
				or treadmill:FindFirstChild("DeckFrame"))
		if deck then
			fireAudioCue(player, "vfx81", { effect = "station_train_spark_v81", position = deck.Position + Vector3.new(0, 0.4, 0) })
		end
		return true, text]=],
			},
			{
				old = [=[									notify(player, "+" .. gained .. " Speed")
									treadmill:SetAttribute("TrainRate", GameLogic.speedPerSecond(data))]=],
				new = [=[									notify(player, "+" .. gained .. " Speed")
									local deck = treadmill:FindFirstChild("TreadmillDeck")
										or treadmill:FindFirstChild("Belt")
										or treadmill:FindFirstChild("DeckFrame")
									if deck then
										fireAudioCue(player, "vfx81", { effect = "station_train_spark_v81", position = deck.Position + Vector3.new(0, 0.4, 0) })
									end
									treadmill:SetAttribute("TrainRate", GameLogic.speedPerSecond(data))]=],
			},
		},
	},
}

local function countPlain(src: string, needle: string): number
	if needle == "" then
		return 0
	end
	local n = 0
	local at = 1
	while true do
		local found = string.find(src, needle, at, true)
		if not found then
			break
		end
		n += 1
		at = found + #needle
	end
	return n
end

local function replaceAnchored(src: string, old: string, new: string, label: string, checkNewFirst: boolean?): (string, boolean)
	if checkNewFirst == true and new ~= "" and countPlain(src, new) > 0 then
		return src, false
	end
	local oldCount = countPlain(src, old)
	if oldCount == 0 then
		if new == "" or countPlain(src, new) > 0 then
			return src, false
		end
		error(label .. ": anchor missing and replacement not present")
	end
	if oldCount > 1 then
		error(label .. ": anchor found " .. oldCount .. " times")
	end
	local at = string.find(src, old, 1, true) :: number
	return string.sub(src, 1, at - 1) .. new .. string.sub(src, at + #old), true
end

local function resolvePath(root: any, path: string): any
	local parts = string.split(path, "/")
	local node = root:GetService(parts[1])
	if node == nil then
		error("Missing service " .. parts[1])
	end
	for i = 2, #parts do
		node = node:FindFirstChild(parts[i])
		if node == nil then
			error("Missing path " .. path .. " at " .. parts[i])
		end
	end
	return node
end

local game = roblox.deserializePlace(fs.readFile(placePath))
local replicated = game:GetService("ReplicatedStorage") :: any

if mode == "rollback" then
	if not fs.isFile(ROLLBACK_PATH) then
		error("Rollback manifest missing: " .. ROLLBACK_PATH)
	end
	local manifest: any = serde.decode("json", fs.readFile(ROLLBACK_PATH))
	local changes = 0
	for _, plan in ipairs(manifest.scripts) do
		local script = resolvePath(game, plan.path)
		local src: string = script.Source
		for i = #plan.edits, 1, -1 do
			local edit = plan.edits[i]
			local updated, changed = replaceAnchored(src, edit.new, edit.old, plan.path .. " rollback")
			if changed then
				src = updated
				changes += 1
			end
		end
		script.Source = src
	end
	local signGui = resolvePath(game, manifest.sign.path)
	local label = nil
	for _, d in ipairs(signGui:GetDescendants()) do
		if d:IsA("TextLabel") and (d.Text == manifest.sign.new or d.Text == manifest.sign.old) then
			label = d
			break
		end
	end
	if label == nil then
		error("No warning TextLabel with old or new copy under " .. manifest.sign.path)
	end
	local signChanged = false
	if label.Text == manifest.sign.new then
		label.Text = manifest.sign.old
		changes += 1
		signChanged = true
	end
	if replicated:GetAttribute(MARKER_NAME) == MARKER_VALUE then
		replicated:SetAttribute(MARKER_NAME, nil)
	end
	if changes > 0 then
		fs.writeFile(placePath, roblox.serializePlace(game))
	end
	print(string.format("rollback: %d change(s) restored (sign %s)", changes, if signChanged then "restored" else "already old"))
	print("no changes written to place scripts; manifest kept at " .. ROLLBACK_PATH)
	return
end

local manifestScripts = {}
local totalEdits = 0
local pending = 0

for _, plan in ipairs(PLANS) do
	local script = resolvePath(game, plan.path)
	if not script:IsA("LuaSourceContainer") then
		error(plan.path .. " is not a script")
	end
	local src: string = script.Source
	local appliedEdits = {}
	for index, edit in ipairs(plan.edits) do
		local label = plan.path .. " edit " .. index
		local updated, changed = replaceAnchored(src, edit.old, edit.new, label, true)
		if changed then
			src = updated
			pending += 1
		elseif edit.new ~= "" and countPlain(src, edit.new) == 0 then
			error(label .. ": neither anchor nor replacement present")
		end
		table.insert(appliedEdits, { old = edit.old, new = edit.new })
		totalEdits += 1
	end
	script.Source = src
	table.insert(manifestScripts, { path = plan.path, edits = appliedEdits })
end

local signGui = resolvePath(game, SIGN_PATH)
local signLabel = nil
local signNeeds = false
for _, d in ipairs(signGui:GetDescendants()) do
	if d:IsA("TextLabel") and (d.Text == SIGN_OLD or d.Text == SIGN_NEW) then
		signLabel = d
		break
	end
end
if signLabel == nil then
	error("Guardian warning TextLabel with old or new copy missing under " .. SIGN_PATH)
end
if signLabel.Text == SIGN_OLD then
	signNeeds = true
	pending += 1
end
signLabel.Text = SIGN_NEW

if mode == "dry" then
	print(string.format("dry run: %d anchor edit(s) pending across %d scripts, sign %s", pending, #PLANS, if signNeeds then "would update" else "already current"))
	return
end

local markerAlready = replicated:GetAttribute(MARKER_NAME) == MARKER_VALUE
if pending == 0 and markerAlready then
	print("no changes: VFX wiring " .. MARKER_VALUE .. " and sign copy already applied")
	print("place file untouched: " .. placePath)
	return
end

replicated:SetAttribute(MARKER_NAME, MARKER_VALUE)
fs.writeFile(placePath, roblox.serializePlace(game))

local manifest = {
	version = "0.97.0",
	tool = "vfxv81/apply_vfx_wiring_v97.luau",
	place = placePath,
	marker = { name = MARKER_NAME, value = MARKER_VALUE },
	scripts = manifestScripts,
	sign = { path = SIGN_PATH, old = SIGN_OLD, new = SIGN_NEW },
	editCount = totalEdits,
}
fs.writeFile(ROLLBACK_PATH, serde.encode("json", manifest))

print(string.format("applied %d change(s): %d wiring edits across %d scripts + guardian sign copy", pending, totalEdits, #PLANS))
print("wrote " .. placePath)
print("wrote " .. ROLLBACK_PATH)
