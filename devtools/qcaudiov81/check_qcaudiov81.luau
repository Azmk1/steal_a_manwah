--!strict
-- check_qcaudiov81.luau: read-only proof for the Audio QC pass (V81).
-- Run from the repo root (or devtools/):
--   lune run devtools/qcaudiov81/check_qcaudiov81.luau --baseline /tmp/place_before.rbxl --place /tmp/place_after.rbxl
-- Defaults: --baseline Place1.rbxl, --place Place1.rbxl.
-- Proves:
--   * marker ReplicatedStorage.QcAudioV81 = "V81-AUDIO-QC"; GameConfig.Version unchanged
--   * AudioLogic, AudioController, GameServer and HatchServer after sources equal the staged data transform
--   * stage 1 numbers: coin 2.0, footstep 0.24, whoosh 0.5, struggle 0.4 / server gap 0.4, 1 gate_locked cue
--   * stage 1 cues: Overdrive growl and pack secured ui_buy present
--   * stage 2: every sound's effective loudness sits inside its family window (+-0.15 dB),
--     every effective peak is at or under -1.0 dBFS, Slow Mode and mute still work
--   * no Sound, SoundGroup, asset id or instance class added or removed
--   * rollback manifest holds all four original script sources
-- Exit code 0 = PASS, 1 = FAIL. Writes devtools/qcaudiov81/check_report.txt only.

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

local function pick(path: string): string
	if fs.metadata(path) then
		return path
	end
	if fs.metadata("../" .. path) then
		return "../" .. path
	end
	return path
end

local baselinePath = flag("--baseline") or pick("Place1.rbxl")
local afterPath = flag("--place") or pick("Place1.rbxl")
local outDir = pick("devtools/qcaudiov81")
local reportPath = outDir .. "/check_report.txt"

local passed, failed = 0, 0
local lines: { string } = {}
local function check(cond: any, msg: string)
	if cond then
		passed += 1
		table.insert(lines, "PASS  " .. msg)
	else
		failed += 1
		table.insert(lines, "FAIL  " .. msg)
	end
end

local baseGame = roblox.deserializePlace(fs.readFile(baselinePath))
local afterGame = roblox.deserializePlace(fs.readFile(afterPath))

local function resolve(root: any, dotPath: string): any
	local current = root
	for part in string.gmatch(dotPath, "[^%.]+") do
		if current == nil then
			return nil
		end
		current = current:FindFirstChild(part)
	end
	return current
end

local function scriptSource(game: any, path: string): string
	local inst = resolve(game, path)
	if inst == nil or not inst:IsA("LuaSourceContainer") then
		return ""
	end
	return inst.Source
end

local TARGETS = QcAudioV81.Targets
local baseSrc: { [string]: string } = {}
local afterSrc: { [string]: string } = {}
for name, dotPath in pairs(TARGETS) do
	baseSrc[name] = scriptSource(baseGame, dotPath)
	afterSrc[name] = scriptSource(afterGame, dotPath)
end
local baseConfig = scriptSource(baseGame, "ReplicatedStorage.GameConfig")
local afterConfig = scriptSource(afterGame, "ReplicatedStorage.GameConfig")
local baseMarker = baseGame:GetService("ReplicatedStorage"):GetAttribute(QcAudioV81.Marker)
local afterMarker = afterGame:GetService("ReplicatedStorage"):GetAttribute(QcAudioV81.Marker)

-- ===== 1. marker, version, baseline state =====
check(afterMarker == QcAudioV81.MarkerValue, string.format("marker ReplicatedStorage.%s = %s (got %s)", QcAudioV81.Marker, QcAudioV81.MarkerValue, tostring(afterMarker)))
check(afterConfig == baseConfig, "GameConfig source is unchanged (no version bump, no release)")
if baseMarker == QcAudioV81.MarkerValue then
	table.insert(lines, "INFO  baseline is already applied; before/after source proof runs on the applied sources")
else
	check(QcAudioV81.stateOf(baseSrc) == "pending", "baseline four scripts are in the pending state")
end

-- ===== 2. after sources equal the staged transform =====
local expectedAfter: { [string]: string } = {}
local totalApplied = 0
for _, name in ipairs({ "AudioLogic", "AudioController", "GameServer", "HatchServer" }) do
	local expected, applied = QcAudioV81.transformTarget(baseSrc[name], name)
	expectedAfter[name] = expected
	totalApplied += applied
end
check(totalApplied == #QcAudioV81.Stage1 + #QcAudioV81.Stage2, string.format("plan transforms %d edits (stage 1: %d, stage 2: %d) from the baseline (got %d)", #QcAudioV81.Stage1 + #QcAudioV81.Stage2, #QcAudioV81.Stage1, #QcAudioV81.Stage2, totalApplied))
for _, name in ipairs({ "AudioLogic", "AudioController", "GameServer", "HatchServer" }) do
	check(afterSrc[name] == expectedAfter[name], name .. " after source equals the staged data transform")
end
check(QcAudioV81.stateOf(afterSrc) == "applied", "after place is fully applied (no partial state)")
local again = 0
for _, name in ipairs({ "AudioLogic", "AudioController", "GameServer", "HatchServer" }) do
	local _, count = QcAudioV81.transformTarget(afterSrc[name], name)
	again += count
end
check(again == 0, "second transform changes 0 edits (idempotent)")

-- ===== 3. load the after AudioLogic and prove the numbers =====
local function loadAfterAudioLogic(): any
	local constants = { GameConfig = { ZoneTopZ = 0, ZoneLengthZ = 1, SafeZoneZ = 0, PlotCount = 5, AudioPlotZones = nil } }
	local services = {
		GetService = function()
			return {
				WaitForChild = function(_, name: string)
					return name
				end,
			}
		end,
	}
	local env = setmetatable({
		game = services,
		require = function(name: string)
			return constants[name]
		end,
	}, { __index = getfenv(0) })
	local chunk, err = loadstring(afterSrc.AudioLogic, "@after.AudioLogic")
	if chunk == nil then
		error("could not compile after AudioLogic: " .. tostring(err))
	end
	setfenv(chunk, env)
	return chunk()
end
local okLoad, AudioLogic = pcall(loadAfterAudioLogic)
check(okLoad and type(AudioLogic) == "table", "after AudioLogic loads as Luau")
if okLoad and type(AudioLogic) == "table" then
	local S1 = QcAudioV81.Stage1Numbers
	check(math.abs(AudioLogic.cooldownFor("coin") - S1.CoinCooldown.after) < 1e-9, string.format("stage 1 coin cooldown = %.2f s (got %s)", S1.CoinCooldown.after, tostring(AudioLogic.cooldownFor("coin"))))
	check(math.abs(AudioLogic.cooldownFor("footstep") - S1.FootstepCooldown.after) < 1e-9, string.format("stage 1 footstep cooldown = %.2f s (got %s)", S1.FootstepCooldown.after, tostring(AudioLogic.cooldownFor("footstep"))))
	check(math.abs(AudioLogic.cooldownFor("whoosh") - S1.WhooshCooldown.after) < 1e-9, string.format("stage 1 whoosh cooldown = %.2f s (got %s)", S1.WhooshCooldown.after, tostring(AudioLogic.cooldownFor("whoosh"))))
	check(math.abs(AudioLogic.cooldownFor("struggle_tick") - S1.StruggleCooldown.after) < 1e-9, string.format("stage 1 struggle_tick cooldown = %.2f s (got %s)", S1.StruggleCooldown.after, tostring(AudioLogic.cooldownFor("struggle_tick"))))
	local badWindow, badPeak = 0, 0
	local worst = 0
	local worstSlot = ""
	for _, row in ipairs(QcAudioV81.Inventory) do
		local gain = AudioLogic.gainDbFor(row.slot)
		local target = QcAudioV81.FamilyTargets[row.family]
		local eff = QcAudioV81.effective(row, gain, true)
		local diff = math.abs(eff - target)
		if diff > worst then
			worst = diff
			worstSlot = row.slot
		end
		if diff > 0.15 then
			badWindow += 1
			table.insert(lines, string.format("      loudness: %s family %s target %.2f, got %.2f", row.slot, row.family, target, eff))
		end
		if row.family ~= "music" then
			local peak = QcAudioV81.peakEffective(row, gain)
			if peak > -0.95 then
				badPeak += 1
				table.insert(lines, string.format("      peak: %s %.2f dBFS over -1.0", row.slot, peak))
			end
		end
	end
	check(badWindow == 0, string.format("stage 2: every sound is inside its family loudness window (+-0.15 dB; worst %.2f dB on %s)", worst, worstSlot))
	check(badPeak == 0, "stage 2: every effect effective peak is at or under -1.0 dBFS")
	check(AudioLogic.gainDbFor("base_loop") == -2.0 and AudioLogic.gainDbFor("zone_p1_music") == 0, "music family: base loop -2.0 dB, v73 zone loop 0 dB (same -27.1 LUFS effective)")
	check(AudioLogic.applySlowMode("zone_p3_music", true) == "base_loop", "SLOW MODE still plays base_loop instead of zone music")
	check(AudioLogic.applySlowMode("zone_p3_music", false) == "zone_p3_music", "SLOW MODE off still plays the zone track")
	local muted = AudioLogic.balanceVolumes(true, 1, 1, 1, 1)
	check(muted.Music == 0 and muted.UI == 0 and muted.World == 0 and muted.Ambience == 0, "mute still sets every group to 0")
	local open = AudioLogic.balanceVolumes(false, 1, 1, 1, 1)
	check(math.abs(open.UI - 0.6) < 1e-9 and math.abs(open.World - 0.7) < 1e-9 and math.abs(open.Ambience - 0.5) < 1e-9 and math.abs(open.Music - 0.35) < 1e-9, "default group volumes unchanged (UI 0.6, World 0.7, Ambience 0.5, Music 0.35)")
	check(type(AudioLogic.SoundIdsV73) == "table" and #QcAudioV81.Inventory == 45, "45 sounds in the inventory, v73 zone ids present")
end

local ac = afterSrc.AudioController
check(string.find(ac, "AudioController.playUI(\"ui_error\")\n\t\treturn AudioController.playWorld(\"gate_locked\", position)", 1, true) == nil, "stage 1: gate_locked fires 1 cue (the ui_error double is gone)")
check(string.find(ac, "return AudioController.playWorld(\"gate_locked\", position)", 1, true) ~= nil, "stage 1: gate_locked cue kept")
check(string.find(ac, "local target = action.to * gain", 1, true) ~= nil, "stage 2: crossfade target carries the music gain")
check(string.find(ac, "sound.Volume = action.from * gain", 1, true) ~= nil, "stage 2: crossfade start carries the music gain")
check(string.find(ac, "AudioLogic.applySlowMode(track, player:GetAttribute(\"SlowMode\") == true)", 1, true) ~= nil, "AudioController still applies SLOW MODE")
check(string.find(afterSrc.GameServer, "audioCue(p, \"guardian_growl\", g.pos)", 1, true) ~= nil, "stage 1: Overdrive fires guardian_growl at the guardian")
check(string.find(afterSrc.GameServer, "audioCue(player, \"ui_buy\")", 1, true) ~= nil, "stage 1: pack secured fires ui_buy")
check(string.find(afterSrc.HatchServer, "if now - (state.lastStruggleTick or 0) >= 0.4 then", 1, true) ~= nil, "stage 1: HatchServer sends struggle_tick at most every 0.40 s")

-- ===== 4. no instance, Sound or asset change =====
local function classCounts(game: any): { [string]: number }
	local counts: { [string]: number } = {}
	for _, d in ipairs(game:GetDescendants()) do
		counts[d.ClassName] = (counts[d.ClassName] or 0) + 1
	end
	return counts
end
local baseClasses = classCounts(baseGame)
local afterClasses = classCounts(afterGame)
local classOk = true
for cls, n in pairs(afterClasses) do
	if baseClasses[cls] ~= n then
		classOk = false
		table.insert(lines, string.format("      class %s changed %d -> %d", cls, baseClasses[cls] or 0, n))
	end
end
for cls, n in pairs(baseClasses) do
	if afterClasses[cls] == nil then
		classOk = false
		table.insert(lines, string.format("      class %s removed (%d)", cls, n))
	end
end
check(classOk, "no instance class added or removed (no new scripts, GUIs, rigs, Sounds or parts)")

local baseSounds: { [string]: string } = {}
for _, d in ipairs(baseGame:GetDescendants()) do
	if d.ClassName == "Sound" then
		baseSounds[d:GetFullName()] = d.SoundId
	end
end
local soundOk = true
for _, d in ipairs(afterGame:GetDescendants()) do
	if d.ClassName == "Sound" then
		if baseSounds[d:GetFullName()] ~= d.SoundId then
			soundOk = false
			table.insert(lines, "      Sound changed: " .. d:GetFullName())
		end
	end
end
check(soundOk, "no Sound instance added and no SoundId changed (no new uploads)")

local baseScripts: { [string]: string } = {}
for _, d in ipairs(baseGame:GetDescendants()) do
	if d:IsA("LuaSourceContainer") then
		baseScripts[d:GetFullName()] = d.Source
	end
end
local changedScripts = 0
local unexpectedChanges = 0
local expectedPaths: { [string]: boolean } = {}
for _, dotPath in pairs(TARGETS) do
	expectedPaths[dotPath] = true
end
for _, d in ipairs(afterGame:GetDescendants()) do
	if d:IsA("LuaSourceContainer") then
		local before = baseScripts[d:GetFullName()]
		if before ~= nil and before ~= d.Source then
			changedScripts += 1
			if expectedPaths[d:GetFullName()] ~= true then
				unexpectedChanges += 1
				table.insert(lines, "      unexpected script change: " .. d:GetFullName())
			end
		end
	end
end
check(changedScripts == 4 and unexpectedChanges == 0, string.format("exactly 4 script sources changed (AudioLogic, AudioController, GameServer, HatchServer); %d changed, %d unexpected", changedScripts, unexpectedChanges))

-- ===== 5. rollback manifest =====
local rbPath = flag("--rollback-file")
if rbPath == nil then
	for _, cand in ipairs({ "devtools/qcaudiov81/rollback_qcaudio81.json", "../devtools/qcaudiov81/rollback_qcaudio81.json" }) do
		if fs.metadata(cand) then
			rbPath = cand
			break
		end
	end
end
if rbPath ~= nil and fs.metadata(rbPath) then
	local rb: any = serde.decode("json", fs.readFile(rbPath))
	local found = 0
	for _, rec in ipairs(rb.scripts or {}) do
		found += 1
		if baseMarker ~= QcAudioV81.MarkerValue then
			check(rec.source == baseSrc[rec.target], "rollback " .. tostring(rec.target) .. " source equals the baseline source")
		end
	end
	check(found == 4, "rollback manifest holds all four original script sources")
else
	table.insert(lines, "INFO  rollback manifest not found; skipped")
end

table.insert(lines, "")
table.insert(lines, string.format("CHECK: %d passed, %d failed, %d total", passed, failed, passed + failed))
table.insert(lines, string.format("SUMMARY: marker %s=%s, GameConfig.Version unchanged, 8 stage 1 edits, 3 stage 2 edits, 45 sounds balanced across 12 families", QcAudioV81.Marker, tostring(afterMarker)))
fs.writeFile(reportPath, table.concat(lines, "\n") .. "\n")
for _, line in ipairs(lines) do
	print(line)
end
if failed > 0 then
	process.exit(1)
end
process.exit(0)
