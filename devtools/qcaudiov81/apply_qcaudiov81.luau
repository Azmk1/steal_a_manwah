--!strict
-- apply_qcaudiov81.luau: Audio QC pass (V81) apply + rollback (headless, no Studio).
-- DESIGN AND TOOLING ONLY: run this only in the publisher chat. It writes the target place
-- when --apply is given and rewrites only four script sources:
--   ReplicatedStorage.AudioLogic      (stage 1 cooldowns, stage 2 family gains)
--   ReplicatedStorage.AudioController (stage 1 single gate_locked cue, stage 2 music gain)
--   ServerScriptService.GameServer    (stage 1 Overdrive growl, pack secured cue)
--   ServerScriptService.HatchServer   (stage 1 struggle_tick server send gap 0.40 s)
-- It never bumps GameConfig.Version, never adds assets/scripts/GUIs/rigs/Sounds, never
-- uploads audio and never publishes.
--
-- Run from the REPO ROOT:
--   lune run devtools/qcaudiov81/apply_qcaudiov81.luau                  -- dry run: validates anchors, writes nothing
--   lune run devtools/qcaudiov81/apply_qcaudiov81.luau --apply          -- writes Place1.rbxl + rollback_qcaudio81.json
--   lune run devtools/qcaudiov81/apply_qcaudiov81.luau --apply --place /tmp/Place_qcaudio_test.rbxl
--   lune run devtools/qcaudiov81/apply_qcaudiov81.luau --rollback devtools/qcaudiov81/rollback_qcaudio81.json --apply
-- Options: --place <path> (default Place1.rbxl), --rollback <json> (undo), --rollback-file <json> (output).
--
-- Stage 1: 8 edits (4 cooldowns, 1 double removal, 2 missing cues, 1 server send rate).
-- Stage 2: 3 edits (family gain table, music gain target and from in the crossfade).
-- Idempotent: ReplicatedStorage gets attribute QcAudioV81 = "V81-AUDIO-QC". A second run writes nothing.
-- Rollback restores the exact old script sources and removes the marker attribute.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local QcAudioV81 = require("./QcAudioV81")

local args = process.args
local function flag(name: string): string?
	for i, a in ipairs(args) do
		if a == name then
			return args[i + 1]
		end
	end
	return nil
end

local placePath = flag("--place") or "Place1.rbxl"
if not fs.metadata(placePath) then
	if fs.metadata("../Place1.rbxl") and flag("--place") == nil then
		placePath = "../Place1.rbxl"
	end
end
local apply = table.find(args, "--apply") ~= nil
local rollbackArg = flag("--rollback")
local rollbackOut = flag("--rollback-file")
	or (if placePath == "Place1.rbxl" or placePath == "../Place1.rbxl"
		then "devtools/qcaudiov81/rollback_qcaudio81.json"
		else placePath .. ".rollback_qcaudio81.json")
if not fs.metadata("devtools") and fs.metadata("../devtools") and flag("--rollback-file") == nil then
	rollbackOut = "../devtools/qcaudiov81/rollback_qcaudio81.json"
end

local game = roblox.deserializePlace(fs.readFile(placePath))
local replicatedStorage = game:GetService("ReplicatedStorage")
local serverScriptService = game:GetService("ServerScriptService")
if replicatedStorage == nil or serverScriptService == nil then
	error("anchor missing: ReplicatedStorage or ServerScriptService")
end

local function mustFind(parent: any, name: string): any
	local child = parent:FindFirstChild(name)
	if child == nil then
		error("anchor missing: " .. tostring(parent:GetFullName()) .. "." .. name)
	end
	if not child:IsA("LuaSourceContainer") then
		error("anchor invalid: " .. child:GetFullName() .. " is not a script")
	end
	return child
end

local targets = {
	AudioLogic = mustFind(replicatedStorage, "AudioLogic"),
	AudioController = mustFind(replicatedStorage, "AudioController"),
	GameServer = mustFind(serverScriptService, "GameServer"),
	HatchServer = mustFind(serverScriptService, "HatchServer"),
}

-- ===== ROLLBACK MODE =====
if rollbackArg ~= nil then
	if not fs.metadata(rollbackArg) then
		error("rollback file missing: " .. rollbackArg)
	end
	local rb = serde.decode("json", fs.readFile(rollbackArg))
	local marker = replicatedStorage:GetAttribute(QcAudioV81.Marker)
	if marker == nil then
		print(string.format("[qcaudiov81] already rolled back: ReplicatedStorage has no %s marker. No changes written.", QcAudioV81.Marker))
		process.exit(0)
	end
	if marker ~= QcAudioV81.MarkerValue then
		error(string.format("marker mismatch: place has %s=%s, rollback file is %s", QcAudioV81.Marker, tostring(marker), tostring(QcAudioV81.MarkerValue)))
	end
	for _, rec in ipairs(rb.scripts) do
		local inst = targets[rec.target]
		if inst == nil or inst:GetFullName() ~= rec.path then
			error("rollback anchor missing: " .. tostring(rec.path))
		end
		if type(rec.source) ~= "string" then
			error("rollback file invalid: missing source for " .. tostring(rec.path))
		end
	end
	print(string.format("[qcaudiov81] %s ROLLBACK %s", QcAudioV81.MarkerValue, if apply then "" else "DRY RUN "))
	for _, rec in ipairs(rb.scripts) do
		print(string.format("  restore %s (%d chars)", rec.path, #rec.source))
	end
	if apply then
		for _, rec in ipairs(rb.scripts) do
			targets[rec.target].Source = rec.source
		end
		replicatedStorage:SetAttribute(QcAudioV81.Marker, nil)
		fs.writeFile(placePath, roblox.serializePlace(game))
		print(string.format("  WROTE %s (rolled back, marker cleared)", placePath))
	else
		print("  dry run only: no file written. Re-run with --rollback <json> --apply to restore.")
	end
	process.exit(0)
end

-- ===== APPLY MODE =====
local marker = replicatedStorage:GetAttribute(QcAudioV81.Marker)
if marker ~= nil then
	if marker ~= QcAudioV81.MarkerValue then
		error(string.format("ReplicatedStorage has %s=%s but this script is %s; refusing to mix versions", QcAudioV81.Marker, tostring(marker), QcAudioV81.MarkerValue))
	end
	print(string.format("[qcaudiov81] already applied (%s): marker %s=%s. No changes written.", QcAudioV81.MarkerValue, QcAudioV81.Marker, tostring(marker)))
	process.exit(0)
end

local configInst = mustFind(replicatedStorage, "GameConfig")
local function versionLine(source: string): string
	local line = string.match(source, "GameConfig%.Version%s*=%s*\"[^\"]*\"")
	return line or "GameConfig.Version = (not found)"
end
local versionBefore = versionLine(configInst.Source)

print(string.format("[qcaudiov81] %s APPLY %s", QcAudioV81.MarkerValue, if apply then "" else "DRY RUN "))
print(string.format("  place        : %s", placePath))
print(string.format("  version      : %s (unchanged)", versionBefore))

local originals: { [string]: string } = {}
local transformed: { [string]: string } = {}
local totalApply = 0
local totalSkip = 0
for _, target in ipairs({ "AudioLogic", "AudioController", "GameServer", "HatchServer" }) do
	local inst = targets[target]
	local source = inst.Source
	originals[target] = source
	local ok, newSource, applied, skipped, perEdit = pcall(QcAudioV81.transformTarget, source, target)
	if not ok then
		error(string.format("anchor failure on %s: %s", inst:GetFullName(), tostring(newSource)))
	end
	transformed[target] = newSource :: string
	totalApply += applied :: number
	totalSkip += skipped :: number
	for _, item in ipairs(perEdit :: { any }) do
		print(string.format("  %-6s %-24s stage %d  %s", tostring(item.status), tostring(item.key), item.stage, inst:GetFullName()))
	end
end

local expectedTotal = #QcAudioV81.Stage1 + #QcAudioV81.Stage2
if totalApply + totalSkip ~= expectedTotal then
	error(string.format("edit count mismatch: %d apply + %d already = %d, expected %d", totalApply, totalSkip, totalApply + totalSkip, expectedTotal))
end

print(string.format("  edits        : %d to apply, %d already present, %d total (stage 1: %d, stage 2: %d)", totalApply, totalSkip, expectedTotal, #QcAudioV81.Stage1, #QcAudioV81.Stage2))
local S = QcAudioV81.Stage1Numbers
print(string.format("  stage 1      : coin cooldown %.2f -> %.2f s; footstep %.2f -> %.2f s; whoosh %.2f -> %.2f s; struggle client %.2f -> %.2f s, server gap %.2f -> %.2f s", S.CoinCooldown.before, S.CoinCooldown.after, S.FootstepCooldown.before, S.FootstepCooldown.after, S.WhooshCooldown.before, S.WhooshCooldown.after, S.StruggleCooldown.before, S.StruggleCooldown.after, S.StruggleServerGap.before, S.StruggleServerGap.after))
print(string.format("  stage 1      : gate_locked %d cue -> %d cue; Overdrive growl cue added; pack secured cue added", S.GateLockedCues.before, S.GateLockedCues.after))
print("  stage 2      : family targets effective dBFS RMS at default sliders: ui_tick -28, ui_result -26, coin -28, hatch -22, hatch_windup -26, guardian -18, footstep -30, movement -24, world_cue -24, stinger -22, ambience -28, music -27.1 LUFS")

-- Refuse to write if a guard fails.
local afterLogic = transformed.AudioLogic
for _, needle in ipairs({
	"coin = 2.0,",
	"footstep = 0.24,",
	"whoosh = 0.5,",
	"struggle_tick = 0.4,",
	"ui_toggle = -11.4,",
	"guardian_alarm = 5.1,",
	"guardian_growl = -2.4,",
	"footstep = -6.9,",
	"hatch_Burst = 3.8,",
	"treadmill_loop = -2.0,",
	"base_loop = -2.0,",
	"zone_p6_loop = -2.0,",
}) do
	if string.find(afterLogic, needle, 1, true) == nil then
		error("guard failed: AudioLogic after transform missing " .. needle)
	end
end
local afterController = transformed.AudioController
if string.find(afterController, "AudioController.playUI(\"ui_error\")\n\t\treturn AudioController.playWorld(\"gate_locked\", position)", 1, true) ~= nil then
	error("guard failed: gate_locked double cue still present")
end
for _, needle in ipairs({
	"local gain = AudioLogic.gainFor(key)",
	"local target = action.to * gain",
	"sound.Volume = action.from * gain",
}) do
	if string.find(afterController, needle, 1, true) == nil then
		error("guard failed: AudioController after transform missing " .. needle)
	end
end
for _, needle in ipairs({
	"audioCue(p, \"guardian_growl\", g.pos)",
	"audioCue(player, \"ui_buy\")",
}) do
	if string.find(transformed.GameServer, needle, 1, true) == nil then
		error("guard failed: GameServer after transform missing " .. needle)
	end
end
for _, needle in ipairs({
	"state.lastStruggleTick",
	">= 0.4 then",
}) do
	if string.find(transformed.HatchServer, needle, 1, true) == nil then
		error("guard failed: HatchServer after transform missing " .. needle)
	end
end
if versionLine(configInst.Source) ~= versionBefore then
	error("guard failed: GameConfig.Version changed")
end

if apply and totalApply > 0 then
	targets.AudioLogic.Source = transformed.AudioLogic
	targets.AudioController.Source = transformed.AudioController
	targets.GameServer.Source = transformed.GameServer
	targets.HatchServer.Source = transformed.HatchServer
	replicatedStorage:SetAttribute(QcAudioV81.Marker, QcAudioV81.MarkerValue)
	local rb = {
		version = QcAudioV81.MarkerValue,
		marker = QcAudioV81.Marker,
		gameConfigVersionAtApply = versionBefore,
		scripts = {
			{ target = "AudioLogic", path = targets.AudioLogic:GetFullName(), source = originals.AudioLogic },
			{ target = "AudioController", path = targets.AudioController:GetFullName(), source = originals.AudioController },
			{ target = "GameServer", path = targets.GameServer:GetFullName(), source = originals.GameServer },
			{ target = "HatchServer", path = targets.HatchServer:GetFullName(), source = originals.HatchServer },
		},
	}
	fs.writeFile(rollbackOut, serde.encode("json", rb, true))
	fs.writeFile(placePath, roblox.serializePlace(game))
	print(string.format("  WROTE %s", placePath))
	print(string.format("  WROTE %s", rollbackOut))
else
	print("  dry run only: no file written. Re-run with --apply to write the place.")
end
process.exit(0)
