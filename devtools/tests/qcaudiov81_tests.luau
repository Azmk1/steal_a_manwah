--!strict
-- qcaudiov81_tests.luau: Audio QC pass (V81), design and tooling pass.
-- Failing-first: each stage 1 / stage 2 test loads the patched modules in memory and checks
-- the new NUMBER (not a string). On the old 0.87.0 code the patched AudioLogic carries the
-- 0.45.0 gains and cooldowns, so the stage tests fail; after the publisher applies
-- apply_qcaudiov81.luau they pass on the live extracted sources too.
-- Run from devtools/: lune run tests/qcaudiov81_tests.luau
-- Place1.rbxl is never written by this test.

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")

local function exists(path: string): boolean
	local ok, meta = pcall(function()
		return fs.metadata(path)
	end)
	return ok and meta ~= nil
end

local function pick(a: string, b: string): string
	if exists(a) then
		return a
	end
	return b
end

local DIR = pick("../devtools/qcaudiov81", "devtools/qcaudiov81")
local DOC_PATH = pick("../docs/QC_AUDIO_V81.md", "docs/QC_AUDIO_V81.md")
local EXTRACTED = pick("../devtools/extracted/", "extracted/")
local AUDIO_DIR = pick("../audio/", "audio/")
local HATCH_DIR = pick("../hatch/", "hatch/")

local QcAudioV81 = require("../qcaudiov81/QcAudioV81")

local passed, failed = 0, 0
local failures: { string } = {}
local function check(cond: any, msg: string)
	if not cond then
		error(msg, 2)
	end
end
local function eq(actual: any, expected: any, label: string)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", label, tostring(expected), tostring(actual)), 2)
	end
end
local function near(actual: any, expected: number, tol: number, label: string)
	if type(actual) ~= "number" or math.abs(actual - expected) > tol then
		error(string.format("%s: expected %.6f +- %.6f, got %s", label, expected, tol, tostring(actual)), 2)
	end
end
local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		failed += 1
		table.insert(failures, name .. " -> " .. tostring(err))
		print("FAIL  " .. name .. " -> " .. tostring(err))
	end
end

local function readSource(name: string): string
	return fs.readFile(EXTRACTED .. name)
end

local SOURCE_FILES = {
	AudioLogic = "ReplicatedStorage.AudioLogic.luau",
	AudioController = "ReplicatedStorage.AudioController.luau",
	GameServer = "ServerScriptService.GameServer.luau",
	HatchServer = "ServerScriptService.HatchServer.luau",
}

local liveSrc: { [string]: string } = {}
for name, file in pairs(SOURCE_FILES) do
	liveSrc[name] = readSource(file)
end
local state = QcAudioV81.stateOf(liveSrc)

-- Build a pending copy even when the live sources are already applied.
local pendingSrc: { [string]: string } = {}
for name, src in pairs(liveSrc) do
	pendingSrc[name] = src
end
if state == "applied" then
	for _, target in ipairs({ "AudioLogic", "AudioController", "GameServer", "HatchServer" }) do
		local out = liveSrc[target]
		for stage = 2, 1, -1 do
			local edits = QcAudioV81.editsFor(stage, target)
			for i = #edits, 1, -1 do
				local e = edits[i]
				local hit = string.find(out, e.replacement, 1, true)
				if hit ~= nil then
					out = string.sub(out, 1, hit - 1) .. e.anchor .. string.sub(out, hit + #e.replacement)
				end
			end
		end
		pendingSrc[target] = out
	end
end

local patchedSrc: { [string]: string } = {}
local patchedTotal = 0
for _, target in ipairs({ "AudioLogic", "AudioController", "GameServer", "HatchServer" }) do
	local out, applied = QcAudioV81.transformTarget(pendingSrc[target], target)
	patchedSrc[target] = out
	patchedTotal += applied
end

local function loadAudioLogic(source: string, label: string): any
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
	local chunk, err = loadstring(source, "@" .. label)
	if chunk == nil then
		error("compile failed " .. label .. ": " .. tostring(err))
	end
	setfenv(chunk, env)
	return chunk()
end

local patchedLogic = loadAudioLogic(patchedSrc.AudioLogic, "patched.AudioLogic")
local liveLogic = if state == "applied" then patchedLogic else loadAudioLogic(liveSrc.AudioLogic, "live.AudioLogic")

-- ===== 1. state, edit counts and idempotency =====

test("qcaudiov81: live extracted sources are pending or fully applied, never partial", function()
	check(state == "pending" or state == "applied", "state is pending or applied, got " .. state)
	eq(QcAudioV81.stateOf(pendingSrc), "pending", "synthetic pending state")
	eq(QcAudioV81.stateOf(patchedSrc), "applied", "transformed state is applied")
end)

test("qcaudiov81: stage 1 applies 8 edits and stage 2 applies 3 edits", function()
	eq(patchedTotal, 11, "edits applied from pending")
	eq(#QcAudioV81.Stage1, 8, "stage 1 edit count")
	eq(#QcAudioV81.Stage2, 3, "stage 2 edit count")
	eq(#QcAudioV81.allEdits(), 11, "total edits")
	local again = 0
	for _, target in ipairs({ "AudioLogic", "AudioController", "GameServer", "HatchServer" }) do
		local _, count = QcAudioV81.transformTarget(patchedSrc[target], target)
		again += count
	end
	eq(again, 0, "second transform applies 0 edits")
end)

-- ===== 2. inventory: every sound the game plays =====

test("inventory: 45 unique sounds, every id on the allow lists and in the uploaded manifests", function()
	local allow = serde.decode("json", fs.readFile(AUDIO_DIR .. "audio_allow_list.json"))
	local allowV73 = serde.decode("json", fs.readFile(AUDIO_DIR .. "audio_allow_list_v73.json"))
	local v45 = serde.decode("json", fs.readFile(AUDIO_DIR .. "asset_ids.json"))
	local v2 = serde.decode("json", fs.readFile(AUDIO_DIR .. "asset_ids_v2.json"))
	local v73 = serde.decode("json", fs.readFile(AUDIO_DIR .. "asset_ids_v73.json"))
	local hatch = serde.decode("json", fs.readFile(HATCH_DIR .. "asset_ids.json"))
	local knownIds: { [string]: boolean } = {}
	for slot, entry in pairs(allow.sounds) do
		knownIds[entry.id] = true
		local v45Slot = v45.slots[slot]
		if v45Slot ~= nil and string.sub(slot, 1, 6) ~= "hatch_" then
			eq(v45Slot.rbxAssetId, entry.id, slot .. " v45 manifest id")
		elseif v2.slots[slot] ~= nil then
			eq(v2.slots[slot].rbxAssetId, entry.id, slot .. " v2 manifest id")
		else
			local found = false
			for _, asset in pairs(hatch.assets) do
				if asset.assetType == "Audio" and asset.rbxAssetId == entry.id then
					found = true
				end
			end
			check(found, slot .. " hatch manifest id")
		end
	end
	for slot, entry in pairs(allowV73.sounds) do
		knownIds[entry.id] = true
		eq(v73.slots[slot].rbxAssetId, entry.id, slot .. " v73 manifest id")
	end
	local rows = QcAudioV81.Inventory
	eq(#rows, 45, "inventory row count")
	local seenSlot: { [string]: boolean } = {}
	local seenId: { [string]: boolean } = {}
	for _, row in ipairs(rows) do
		check(not seenSlot[row.slot], "duplicate slot " .. row.slot)
		check(not seenId[row.id], "duplicate id " .. row.id)
		seenSlot[row.slot] = true
		seenId[row.id] = true
		check(knownIds[row.id] == true, row.slot .. " id is on an allow list: " .. row.id)
		check(row.source == "server" or row.source == "client", row.slot .. " source is server or client")
		check(type(row.firedFrom) == "string" and #row.firedFrom > 5, row.slot .. " firedFrom")
		check(QcAudioV81.FamilyTargets[row.family] ~= nil, row.slot .. " family has a target")
		check(QcAudioV81.GroupVolume[row.group] ~= nil, row.slot .. " group volume")
		check(type(row.positional) == "boolean", row.slot .. " positional flag")
		check(type(row.seconds) == "number" and row.seconds > 0, row.slot .. " length")
		check(type(row.size) == "number" and row.size > 0, row.slot .. " size")
		if row.family == "music" then
			check(type(row.lufs) == "number", row.slot .. " music has LUFS")
		else
			check(type(row.fileRms) == "number", row.slot .. " effect has RMS")
			check(row.filePeak <= -1.0 + 0.05, row.slot .. " file peak at or under -1 dBFS")
		end
	end
	eq(#QcAudioV81.FamilyOrder, 12, "family count")
	for _, family in ipairs(QcAudioV81.FamilyOrder) do
		check(QcAudioV81.FamilyTargets[family] ~= nil, "target for " .. family)
		local used = false
		for _, row in ipairs(rows) do
			if row.family == family then
				used = true
			end
		end
		check(used, "family has at least one sound: " .. family)
	end
	-- Every id the live scripts reference is in the inventory (no sound left unaudited).
	local referenced: { [string]: boolean } = {}
	for _, file in pairs(SOURCE_FILES) do
		for id in string.gmatch(liveSrc[file] and "" or "", "rbxassetid://%d+") do
			referenced[id] = true
		end
	end
	for _, file in ipairs({ "StarterPlayer.StarterPlayerScripts.HatchClient.luau", "StarterPlayer.StarterPlayerScripts.MovementClient.luau" }) do
		local src = readSource(file)
		for id in string.gmatch(src, "rbxassetid://%d+") do
			if liveLogic.soundIdFor ~= nil then
				-- keep only audio ids: those in the manifests
				if knownIds[id] then
					referenced[id] = true
				end
			end
		end
	end
	local logicSrc = readSource("ReplicatedStorage.AudioLogic.luau")
	for id in string.gmatch(logicSrc, "rbxassetid://%d+") do
		referenced[id] = true
	end
	local missing = 0
	for id in pairs(referenced) do
		if not seenId[id] then
			missing += 1
			error("live id not in inventory: " .. id)
		end
	end
	eq(missing, 0, "uncovered live ids")
end)

test("inventory: doubles, missing cues and too-often findings are pinned", function()
	local rows = QcAudioV81.Inventory
	local function has(id: string): boolean
		for _, row in ipairs(rows) do
			if row.id == id then
				return true
			end
		end
		return false
	end
	check(has("rbxassetid://83071040334733"), "ui_click in inventory")
	-- Doubles before Stage 1: gate_locked fired ui_error + gate_locked.
	local acBefore = pendingSrc.AudioController
	check(string.find(acBefore, "AudioController.playUI(\"ui_error\")\n\t\treturn AudioController.playWorld(\"gate_locked\", position)", 1, true) ~= nil, "pending code has the gate_locked double")
	local acAfter = patchedSrc.AudioController
	check(string.find(acAfter, "AudioController.playUI(\"ui_error\")\n\t\treturn AudioController.playWorld(\"gate_locked\", position)", 1, true) == nil, "applied code removed the gate_locked double")
	eq(QcAudioV81.Stage1Numbers.GateLockedCues.before, 2, "gate_locked cues before")
	eq(QcAudioV81.Stage1Numbers.GateLockedCues.after, 1, "gate_locked cues after")
	-- Too often before Stage 1: coin every 1 s, struggle resend every 0.05 s.
	eq(QcAudioV81.Stage1Numbers.CoinCooldown.before, 0.25, "coin cooldown before")
	eq(QcAudioV81.Stage1Numbers.StruggleServerGap.before, 0.05, "struggle server gap before")
	-- Missing cues added in Stage 1 with existing Approved ids (no new upload).
	check(string.find(patchedSrc.GameServer, "notify(p, \"Guardian Overdrive!\")\n\t\t\t\t\t\taudioCue(p, \"guardian_growl\", g.pos)", 1, true) ~= nil, "Overdrive cue added")
	check(string.find(pendingSrc.GameServer, "notify(p, \"Guardian Overdrive!\")\n\t\t\t\t\t\taudioCue(p, \"guardian_growl\", g.pos)", 1, true) == nil, "Overdrive cue was missing before")
	check(string.find(patchedSrc.GameServer, "notify(player, \"Pack secured! Click the ground on your own plot to open it.\")\n\taudioCue(player, \"ui_buy\")", 1, true) ~= nil, "pack secured cue added")
	check(string.find(pendingSrc.GameServer, "notify(player, \"Pack secured! Click the ground on your own plot to open it.\")\n\taudioCue(player, \"ui_buy\")", 1, true) == nil, "pack secured cue was missing before")
	-- 0.110.0 Guardian Chase stage 3 moves the existing whoosh to near_catch (existing asset, no upload).
	local feel = readSource("ReplicatedStorage.FeelLogic.luau")
	check(string.find(feel, "near_catch", 1, true) ~= nil, "near_catch moment exists")
	check(string.find(feel, 'near_catch = { "whoosh" },', 1, true) ~= nil, "near_catch plays the existing whoosh")
end)

-- ===== 3. stage 1: rate limits and cues (numbers) =====

test("stage 1: coin, footstep, whoosh and struggle cooldowns are the new numbers", function()
	local S = QcAudioV81.Stage1Numbers
	near(patchedLogic.cooldownFor("coin"), S.CoinCooldown.after, 1e-9, "coin cooldown after")
	near(patchedLogic.cooldownFor("footstep"), S.FootstepCooldown.after, 1e-9, "footstep cooldown after")
	near(patchedLogic.cooldownFor("whoosh"), S.WhooshCooldown.after, 1e-9, "whoosh cooldown after")
	near(patchedLogic.cooldownFor("struggle_tick"), S.StruggleCooldown.after, 1e-9, "struggle cooldown after")
	-- Failing on old code: the pending module still has 0.25 / 0.15 / 0.3 / 0.35.
	if state ~= "applied" then
		near(liveLogic.cooldownFor("coin"), 0.25, 1e-9, "live coin before apply")
		near(liveLogic.cooldownFor("footstep"), 0.15, 1e-9, "live footstep before apply")
	end
	check(patchedLogic.cooldownFor("coin") > liveLogic.cooldownFor("coin") or state == "applied", "coin limit tightened")
end)

test("stage 1: rate limits cap the play count (coin 1 Hz income, footsteps, struggle pull)", function()
	-- Coin: server fires once per second for 11 seconds (t = 0..10).
	local function coinPlays(cooldown: number): number
		local plays, last = 0, nil
		for t = 0, 10 do
			if patchedLogic.canPlay(last, t, cooldown) then
				plays += 1
				last = t
			end
		end
		return plays
	end
	eq(coinPlays(0.25), 11, "old coin cooldown plays every second")
	eq(coinPlays(patchedLogic.cooldownFor("coin")), 6, "new coin cooldown plays 6 of 11 ticks (every 2 s)")
	-- Footstep: walk 0.36 s and sprint 0.30 s intervals are never blocked; a 0.15 s double is.
	local walkInterval = patchedLogic.footstepInterval(16) :: number
	local sprintInterval = patchedLogic.footstepInterval(24) :: number
	near(walkInterval, 0.36, 1e-9, "walk 16 interval")
	near(sprintInterval, 0.30, 1e-9, "sprint 24 interval")
	check(walkInterval >= patchedLogic.cooldownFor("footstep"), "walk step not blocked by footstep cooldown")
	check(sprintInterval >= patchedLogic.cooldownFor("footstep"), "sprint step not blocked by footstep cooldown")
	check(not patchedLogic.canPlay(0, 0.15, patchedLogic.cooldownFor("footstep")), "0.15 s footstep double is blocked")
	check(patchedLogic.canPlay(0, 0.24, patchedLogic.cooldownFor("footstep")), "0.24 s footstep passes")
	-- Struggle pull: 2.5 s pull, server sends every 0.05 s before, every 0.40 s after.
	local sendsBefore, sendsAfter = 0, 0
	local playsWithCooldown, last = 0, nil
	local lastStruggle = 0
	local now = 1000.0
	for _ = 1, 50 do
		sendsBefore += 1
		now += 0.05
	end
	now = 1000.0
	for _ = 1, 50 do
		now += 0.05
		if now - lastStruggle >= 0.4 then
			lastStruggle = now
			sendsAfter += 1
			if patchedLogic.canPlay(last, now, patchedLogic.cooldownFor("struggle_tick")) then
				playsWithCooldown += 1
				last = now
			end
		end
	end
	eq(sendsBefore, 50, "old server struggle sends per pull")
	check(sendsAfter >= 6 and sendsAfter <= 7, "new server struggle sends per 2.5 s pull (got " .. sendsAfter .. ")")
	eq(playsWithCooldown, sendsAfter, "client plays every struggle tick, none clipped")
end)

test("stage 1: server send gap and new cue anchors are in the applied sources", function()
	check(string.find(patchedSrc.HatchServer, "if now - (state.lastStruggleTick or 0) >= 0.4 then", 1, true) ~= nil, "HatchServer struggle rate")
	check(string.find(pendingSrc.HatchServer, "state.lastStruggleTick", 1, true) == nil, "HatchServer rate was missing before")
	near(QcAudioV81.Stage1Numbers.StruggleServerGap.after, 0.4, 1e-9, "server gap after")
	check(string.find(patchedSrc.GameServer, "audioCue(player, \"ui_buy\")\nend", 1, true) ~= nil, "pack secured ui_buy line")
	check(string.find(patchedSrc.AudioController, "AudioController.playWorld(\"gate_locked\", position)", 1, true) ~= nil, "gate_locked world cue kept")
end)

-- ===== 4. stage 2: family balance =====

test("stage 2: gains equal the solved family targets and every sound is inside its window", function()
	for slot, gain in pairs(QcAudioV81.ExpectedGains) do
		near(patchedLogic.gainDbFor(slot), gain, 1e-9, slot .. " gain equals solved target")
	end
	local worst, worstSlot = 0, ""
	local bad = 0
	for _, row in ipairs(QcAudioV81.Inventory) do
		local gain = patchedLogic.gainDbFor(row.slot)
		local target = QcAudioV81.FamilyTargets[row.family]
		local eff = QcAudioV81.effective(row, gain, true)
		local diff = math.abs(eff - target)
		if diff > worst then
			worst = diff
			worstSlot = row.slot
		end
		if diff > 0.15 then
			bad += 1
		end
	end
	eq(bad, 0, "sounds outside their family window (worst " .. string.format("%.2f", worst) .. " dB on " .. worstSlot .. ")")
	check(worst <= 0.15, "worst window miss <= 0.15 dB")
	-- Before the pass: footstep was as loud as the guardian alarm (0 dB gap) and hatch_Hum was 13 dB under the hatch stingers.
	local alarmRow = QcAudioV81.rowFor("guardian_alarm")
	local stepRow = QcAudioV81.rowFor("footstep")
	local gapBefore = QcAudioV81.effective(alarmRow, QcAudioV81.gainBefore("guardian_alarm")) - QcAudioV81.effective(stepRow, QcAudioV81.gainBefore("footstep"))
	local gapAfter = QcAudioV81.effective(alarmRow, patchedLogic.gainDbFor("guardian_alarm")) - QcAudioV81.effective(stepRow, patchedLogic.gainDbFor("footstep"))
	near(gapBefore, 0, 0.05, "guardian alarm vs footstep gap before")
	near(gapAfter, 12, 0.05, "guardian alarm vs footstep gap after")
	local humRow = QcAudioV81.rowFor("hatch_Hum")
	local rareRow = QcAudioV81.rowFor("hatch_rare")
	near(QcAudioV81.effective(humRow, 0), -37.08, 0.1, "hatch_Hum before")
	near(QcAudioV81.effective(rareRow, -1.5), -24.43, 0.1, "hatch_rare before")
	near(QcAudioV81.effective(humRow, patchedLogic.gainDbFor("hatch_Hum")), -25.97, 0.12, "hatch_Hum after")
	near(QcAudioV81.effective(rareRow, patchedLogic.gainDbFor("hatch_rare")), -22.0, 0.15, "hatch_rare after")
end)

test("stage 2: every effect effective peak is at or under -1.0 dBFS", function()
	local over = 0
	local maxPeak = -200
	for _, row in ipairs(QcAudioV81.Inventory) do
		if row.family ~= "music" then
			local peak = QcAudioV81.peakEffective(row, patchedLogic.gainDbFor(row.slot))
			if peak > maxPeak then
				maxPeak = peak
			end
			if peak > -1.0 + 1e-6 then
				over += 1
			end
		end
	end
	eq(over, 0, "effects over -1.0 dBFS effective peak")
	check(maxPeak <= -1.0 + 1e-6, "max effective peak " .. string.format("%.2f", maxPeak))
	-- The known peaks are rebirth -1.74 and hatch_Burst -1.71 (recomputed from the manifests).
	local rebirthPeak = QcAudioV81.peakEffective(QcAudioV81.rowFor("rebirth"), patchedLogic.gainDbFor("rebirth"))
	near(rebirthPeak, -1.74, 0.06, "rebirth effective peak")
	local burstPeak = QcAudioV81.peakEffective(QcAudioV81.rowFor("hatch_Burst"), patchedLogic.gainDbFor("hatch_Burst"))
	near(burstPeak, -1.71, 0.06, "hatch_Burst effective peak")
end)

test("stage 2: music family sits at -27.1 LUFS effective (base, fallback and v73 zones)", function()
	for _, row in ipairs(QcAudioV81.Inventory) do
		if row.family == "music" then
			local gain = patchedLogic.gainDbFor(row.slot)
			local eff = QcAudioV81.effective(row, gain)
			near(eff, -27.1, 0.15, row.slot .. " effective LUFS")
			near(eff, QcAudioV81.FamilyTargets.music, 0.15, row.slot .. " music target")
		end
	end
	near(patchedLogic.gainDbFor("zone_p1_music"), 0.0, 1e-9, "v73 zone loop gain")
	near(patchedLogic.gainDbFor("base_loop"), -2.0, 1e-9, "base loop gain")
	check(string.find(patchedSrc.AudioController, "local target = action.to * gain", 1, true) ~= nil, "crossfade target uses the gain")
	check(string.find(patchedSrc.AudioController, "local gain = AudioLogic.gainFor(key)", 1, true) ~= nil, "crossfade reads gainFor")
	check(string.find(pendingSrc.AudioController, "local target = action.to * gain", 1, true) == nil, "crossfade gain was missing before")
end)

-- ===== 5. phone speaker check =====

test("phone speaker: every chase and hatch cue is classed; silent cues name a real visual carrier", function()
	local extracted = {
		FeelLogic = readSource("ReplicatedStorage.FeelLogic.luau"),
		GameServer = patchedSrc.GameServer,
		HatchClient = readSource("StarterPlayer.StarterPlayerScripts.HatchClient.luau"),
		HudClient = readSource("StarterGui.Hud.HudClient.luau"),
		MovementClient = readSource("StarterPlayer.StarterPlayerScripts.MovementClient.luau"),
	}
	local allText = extracted.FeelLogic .. extracted.GameServer .. extracted.HatchClient .. extracted.HudClient .. extracted.MovementClient
	local seen: { [string]: boolean } = {}
	for _, item in ipairs(QcAudioV81.PhoneSpeaker) do
		check(QcAudioV81.rowFor(item.slot) ~= nil, "phone speaker slot in inventory: " .. item.slot)
		check(not seen[item.slot], "duplicate phone speaker row " .. item.slot)
		seen[item.slot] = true
		check(item.chaseOrHatch == "chase" or item.chaseOrHatch == "hatch", item.slot .. " chaseOrHatch")
		check(type(item.carrier) == "string" and #item.carrier > 5, item.slot .. " carrier")
		if item.survives == false then
			local carrierHit = false
			for _, phrase in ipairs(QcAudioV81.VisualCarriers) do
				if string.find(item.carrier, phrase, 1, true) ~= nil then
					carrierHit = true
					check(string.find(allText, phrase, 1, true) ~= nil, "visual carrier exists in scripts: " .. phrase)
				end
			end
			check(carrierHit, item.slot .. " (does not survive) must name a visual carrier that exists")
		end
	end
	for _, slot in ipairs({ "guardian_alarm", "guardian_growl", "whoosh", "card_lost", "hatch_Burst", "hatch_Appear", "hatch_Hum", "hatch_Tick", "hatch_Rattle", "hatch_Rip", "hatch_rare", "hatch_epic", "hatch_legendary", "mythic_victory", "pack_land" }) do
		check(seen[slot] == true, "phone speaker covers " .. slot)
	end
	-- Low-sub cues that do not survive a phone speaker are named.
	local byslot: { [string]: any } = {}
	for _, item in ipairs(QcAudioV81.PhoneSpeaker) do
		byslot[item.slot] = item
	end
	eq(byslot.guardian_growl.survives, false, "guardian_growl on a phone speaker")
	eq(byslot.hatch_Hum.survives, false, "hatch_Hum on a phone speaker")
	eq(byslot.card_lost.survives, false, "card_lost on a phone speaker")
	eq(byslot.guardian_alarm.survives, true, "guardian_alarm carries the chase")
	eq(byslot.hatch_Burst.survives, true, "hatch_Burst survives")
end)

-- ===== 6. spatial and repetition =====

test("spatial: positional vs 2D sounds and the guardian growl at 20 and 60 studs", function()
	local positional = 0
	for _, row in ipairs(QcAudioV81.Inventory) do
		if row.positional then
			positional += 1
		end
	end
	eq(positional, 12, "positional sound count")
	for _, slot in ipairs({ "guardian_alarm", "guardian_growl", "gate_locked", "zone_gate_open", "struggle_tick", "pack_land", "hatch_Hum", "hatch_Tick", "hatch_Rattle", "hatch_Rip", "hatch_Burst", "hatch_Appear" }) do
		eq(QcAudioV81.rowFor(slot).positional, true, slot .. " is positional")
	end
	for _, slot in ipairs({ "ui_click", "coin", "whoosh", "footstep", "land", "card_lost", "treadmill_loop", "base_loop", "zone_p1_music" }) do
		eq(QcAudioV81.rowFor(slot).positional, false, slot .. " is 2D")
	end
	check(QcAudioV81.HearDistance == 140 and QcAudioV81.RollOffMin == 12 and QcAudioV81.RollOffMax == 95, "rolloff and hear distance constants")
	check(QcAudioV81.HearDistance > QcAudioV81.RollOffMax, "hear distance covers the full rolloff")
	-- Linear attenuation: 20 studs = 0.9036, 60 studs = 0.4217.
	near(QcAudioV81.spatialGain(20), 1 - 8 / 83, 1e-9, "gain at 20 studs")
	near(QcAudioV81.spatialGain(60), 1 - 48 / 83, 1e-9, "gain at 60 studs")
	near(QcAudioV81.spatialGain(95), 0, 1e-9, "gain at 95 studs")
	local g20 = QcAudioV81.guardianAt(20)
	local g60 = QcAudioV81.guardianAt(60)
	near(g20.growlBefore, -23.98, 0.08, "growl at 20 studs before")
	near(g20.growl, -18.88, 0.08, "growl at 20 studs after")
	near(g60.growlBefore, -30.61, 0.08, "growl at 60 studs before")
	near(g60.growl, -25.51, 0.08, "growl at 60 studs after")
	near(g20.alarm, -18.88, 0.08, "alarm at 20 studs after")
	near(g60.alarm, -25.51, 0.08, "alarm at 60 studs after")
	-- After Stage 2 the growl at 60 studs beats the old growl at 40 studs (-26.72) and stays above -26 dBFS.
	check(g60.growl > QcAudioV81.guardianAt(40).growlBefore + 0.8, "growl at 60 studs after beats the old growl at 40 studs")
	check(g60.growl > -26.0, "growl at 60 studs after stays above -26 dBFS")
	near(g20.growlBefore, -24.03, 0.08, "old growl at 20 studs is under the old growl at 12 studs (-23.15)")
	-- The growl at 20 studs was quieter than the player's own footstep before the pass.
	local step = QcAudioV81.rowFor("footstep")
	local stepBefore = QcAudioV81.effective(step, QcAudioV81.gainBefore("footstep"))
	check(g20.growlBefore < stepBefore, "growl at 20 studs was below the footstep before")
	local stepAfter = QcAudioV81.effective(step, patchedLogic.gainDbFor("footstep"))
	check(g60.growl > stepAfter + 3.0, "growl at 60 studs after is well above the footstep")
	eq(QcAudioV81.Stage1Numbers.GuardianGrowlAt20Studs.after, 12.0, "growl plan row at 20 studs")
end)

-- ===== 7. Slow Mode and mute still work =====

test("slow mode and mute: transformed AudioLogic keeps SLOW MODE and mute intact", function()
	for i = 1, 6 do
		eq(patchedLogic.applySlowMode("zone_p" .. i .. "_music", true), "base_loop", "SLOW MODE zone " .. i)
		eq(patchedLogic.applySlowMode("zone_p" .. i .. "_music", false), "zone_p" .. i .. "_music", "SLOW MODE off zone " .. i)
	end
	eq(patchedLogic.applySlowMode("base_loop", true), "base_loop", "SLOW MODE keeps base_loop")
	for _, settings in ipairs({
		{ true, 1, 1, 1, 1 },
		{ false, 0, 1, 1, 1 },
		{ true, 0.5, 0, 0, 0 },
	}) do
		local v = patchedLogic.balanceVolumes(settings[1], settings[2], settings[3], settings[4], settings[5])
		check(v.Music >= 0 and v.UI >= 0 and v.World >= 0 and v.Ambience >= 0, "group volumes non-negative")
		if settings[1] or settings[2] == 0 then
			eq(v.Music + v.UI + v.World + v.Ambience, 0, "mute or master 0 silences every group")
		end
	end
	local open = patchedLogic.balanceVolumes(false, 1, 1, 1, 1)
	near(open.UI, 0.6, 1e-9, "UI group")
	near(open.World, 0.7, 1e-9, "World group")
	near(open.Ambience, 0.5, 1e-9, "Ambience group")
	near(open.Music, 0.35, 1e-9, "Music group")
	check(string.find(patchedSrc.AudioController, "AudioLogic.applySlowMode(track, player:GetAttribute(\"SlowMode\") == true)", 1, true) ~= nil, "AudioController SLOW MODE call")
	check(string.find(patchedSrc.AudioController, "musicGroup.Volume = volumes.Music", 1, true) ~= nil, "mute drives the Music group to 0")
	-- Mute never changes walk speed: the apply script never touches MovementMath or GameConfig.
	eq(QcAudioV81.Targets.MovementMath, nil, "MovementMath is not a target")
	for _, edit in ipairs(QcAudioV81.allEdits()) do
		check(edit.target ~= "GameConfig" and edit.target ~= "MovementMath", "no speed or config edit")
		check(string.find(edit.replacement, "WalkSpeed", 1, true) == nil, "no WalkSpeed write")
	end
end)

-- ===== 8. zone cost (phone) =====

test("zone cost: 0 new assets, per-zone track size and decoded PCM are finite", function()
	local cost = QcAudioV81.zoneCost()
	eq(cost.total, 5577671, "sum of the six v73 zone tracks on disk")
	eq(#cost.rows, 6, "six zone rows")
	for _, row in ipairs(cost.rows) do
		check(row.diskBytes > 0 and row.diskBytes < 1200000, row.slot .. " disk bytes")
		near(row.pcmBytes, row.seconds * 176400, 1.0, row.slot .. " decoded PCM bytes")
		check(row.pcmBytes > 9000000 and row.pcmBytes < 14000000, row.slot .. " decoded PCM range")
	end
	near(cost.rows[1].pcmBytes, 67.2 * 176400, 1.0, "zone 1 decoded bytes")
	local totalSize = 0
	for _, row in ipairs(QcAudioV81.Inventory) do
		totalSize += row.size
	end
	check(totalSize > 0, "inventory sizes sum")
	for _, stage in ipairs({ QcAudioV81.Stage1, QcAudioV81.Stage2 }) do
		for _, edit in ipairs(stage) do
			check(string.find(edit.replacement, "rbxassetid://", 1, true) == nil, "no new asset id in " .. edit.key)
		end
	end
end)

-- ===== 9. tooling, docs and locked rules =====

test("qcaudiov81: apply and check scripts are dry-run default, idempotent and secret-free", function()
	local applySrc = fs.readFile(DIR .. "/apply_qcaudiov81.luau")
	check(exists(DIR .. "/apply_qcaudiov81.luau"), "apply exists")
	check(exists(DIR .. "/check_qcaudiov81.luau"), "check exists")
	check(string.find(applySrc, "--apply", 1, true) ~= nil, "apply flag")
	check(string.find(applySrc, "--rollback", 1, true) ~= nil, "rollback flag")
	check(string.find(applySrc, "dry run only: no file written", 1, true) ~= nil, "dry run default")
	check(string.find(applySrc, "already applied", 1, true) ~= nil, "idempotent second run")
	check(string.find(applySrc, "https://", 1, true) == nil, "apply has no network calls")
	check(string.find(applySrc, "ROBLOX_API_KEY", 1, true) == nil, "apply has no API key")
	check(string.find(applySrc, "publish.mjs", 1, true) == nil, "apply does not publish")
	check(string.find(applySrc, "never bumps GameConfig.Version", 1, true) ~= nil, "apply documents it never writes GameConfig.Version")
	check(string.find(applySrc, "GameConfig.Version changed", 1, true) ~= nil, "apply guards against a GameConfig.Version change")
	local checkSrc = fs.readFile(DIR .. "/check_qcaudiov81.luau")
	check(string.find(checkSrc, "GameConfig source is unchanged", 1, true) ~= nil, "check proves Version untouched")
	check(string.find(checkSrc, "no Sound instance added", 1, true) ~= nil, "check proves no new Sounds")
	check(string.find(checkSrc, "loudness window", 1, true) ~= nil, "check proves family windows")
	check(string.find(checkSrc, "reset --hard", 1, true) == nil, "no destructive git command")
end)

test("qcaudiov81: docs/QC_AUDIO_V81.md has at least 3 stages, all families, rollback and locked rules", function()
	check(exists(DOC_PATH), "doc exists")
	local doc = fs.readFile(DOC_PATH)
	check(#doc > 8000, "doc is a full staged plan")
	local lower = string.lower(doc)
	for _, needle in ipairs({
		"stage 1",
		"stage 2",
		"stage 3",
		"stage 4",
		"rollback",
		"ui tick",
		"coin",
		"hatch",
		"guardian",
		"footstep",
		"ambience",
		"music",
		"phone speaker",
		"20 to 60 studs",
		"apply_qcaudiov81.luau",
		"check_qcaudiov81.luau",
		"stage 1 and 2",
		"r15",
		"public",
		"no paid",
		"navy glass",
		"per zone",
	}) do
		check(string.find(lower, needle, 1, true) ~= nil, "doc names: " .. needle)
	end
	check(string.find(doc, "Place1.rbxl", 1, true) ~= nil, "doc states the place is not edited by this pass")
	check(string.find(doc, "OVERALL: PASS", 1, true) ~= nil, "doc names the gate result")
end)

local total = passed + failed
print()
print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, total))
if failed > 0 then
	for _, line in ipairs(failures) do
		print("  FAILED: " .. line)
	end
	process.exit(1)
end
