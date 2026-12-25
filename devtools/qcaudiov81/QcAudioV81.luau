--!strict
-- QcAudioV81: pure data tables for the Audio QC pass (V81, design and tooling only).
-- No Roblox APIs here, so the Lune tests load it directly. The apply script writes the
-- stage 1 (rate limits, doubles, missing cues) and stage 2 (family loudness) source
-- edits into a place copy; Place1.rbxl is never edited by this pass.

local QcAudioV81 = {}

QcAudioV81.Marker = "QcAudioV81"
QcAudioV81.MarkerValue = "V81-AUDIO-QC"

QcAudioV81.Targets = {
	AudioLogic = "ReplicatedStorage.AudioLogic",
	AudioController = "ReplicatedStorage.AudioController",
	GameServer = "ServerScriptService.GameServer",
	HatchServer = "ServerScriptService.HatchServer",
}

-- Default SoundGroup volume (master volume 1, sliders 1). Music loops are LUFS; effects are
-- RMS dBFS. Effective = file loudness + gainDb + groupDb + cue multiplier dB.
QcAudioV81.GroupVolume = { UI = 0.6, World = 0.7, Ambience = 0.5, Music = 0.35 }
QcAudioV81.HearDistance = 140
QcAudioV81.RollOffMin = 12
QcAudioV81.RollOffMax = 95

-- ===== Families and targets (effective RMS dBFS at default sliders, master 1.0) =====
-- One target per family. Music is effective LUFS on the Music group (0.35 = -9.12 dB).
QcAudioV81.FamilyTargets = {
	ui_tick = -28.0, -- ui_click, ui_open, ui_close, ui_toggle (UI group)
	ui_result = -26.0, -- ui_buy, ui_error (UI group)
	coin = -28.0, -- coin (UI group)
	hatch = -22.0, -- reveal: hatch_Burst, hatch_Appear, hatch_rare, hatch_epic, hatch_legendary, mythic_victory, pack_land
	hatch_windup = -26.0, -- wind-up: hatch_Hum, hatch_Tick, hatch_Rattle (end of ramp), hatch_Rip
	guardian = -18.0, -- guardian_alarm, guardian_growl (World group, positional)
	footstep = -30.0, -- footstep (World group, 2D)
	movement = -24.0, -- whoosh, land (World group, 2D)
	world_cue = -24.0, -- gate_locked, zone_gate_open, card_lost, struggle_tick (World group)
	stinger = -22.0, -- level_up, rebirth (UI group)
	ambience = -28.0, -- treadmill_loop (Ambience group, 2D loop)
	music = -27.1, -- every music loop (Music group, LUFS)
}

QcAudioV81.FamilyOrder = {
	"ui_tick",
	"ui_result",
	"coin",
	"hatch",
	"hatch_windup",
	"guardian",
	"footstep",
	"movement",
	"world_cue",
	"stinger",
	"ambience",
	"music",
}

-- ===== Every sound the live build (0.87.0, Roblox v82) plays =====
-- 45 ids: 39 from the 0.45.0 audit (audio/audit_v45.json) plus the 6 v73 zone music loops.
-- fileRms/filePeak/lufs/size/seconds come from the uploaded-file manifests:
--   audio/asset_ids.json (v45), audio/asset_ids_v2.json (v2), hatch/asset_ids.json (v45 hatch),
--   audio/asset_ids_v73.json (v73 OGG).
-- source: "server" = the server fires AudioCue / a server script owns the Sound;
--         "client" = a client script plays it through AudioController / HatchClient.
-- group: SoundGroup the Sound belongs to. positional: true = played at a world position.
-- multDb: fixed playback multiplier in HatchClient (0 = no multiplier, gain only).
-- multEndDb: end of the hatch_Rattle volume ramp (0.70); the start is multDb (0.25).
-- cooldown: AudioController cooldown before (Stage1Cooldowns holds the after value).
QcAudioV81.Inventory = {
	-- Music (Music group, 2D, crossfaded 1.5 s, looped)
	{ slot = "base_loop", id = "rbxassetid://124167503256989", family = "music", source = "server", firedFrom = "AudioController.setMusicTrack (safe yard, plots, SLOW MODE)", group = "Music", positional = false, seconds = 33.0, size = 2910644, fileRms = -14.8, filePeak = -5.9, lufs = -16.0, multDb = 0 },
	{ slot = "zone_loop", id = "rbxassetid://121386713840481", family = "music", source = "server", firedFrom = "AudioController fallback when a zone loop fails", group = "Music", positional = false, seconds = 33.0, size = 2910644, fileRms = -14.1, filePeak = -5.9, lufs = -16.0, multDb = 0 },
	{ slot = "pack_open_loop", id = "rbxassetid://125586466564693", family = "music", source = "client", firedFrom = "HudClient.playMusicMoment on pack open / rebirth (4.5 s)", group = "Music", positional = false, seconds = 30.0, size = 2646044, fileRms = -15.1, filePeak = -5.9, lufs = -15.9, multDb = 0 },
	{ slot = "zone_p1_loop", id = "rbxassetid://73515183282614", family = "music", source = "server", firedFrom = "AudioController fallback for zone 1 (old 29 s loop)", group = "Music", positional = false, seconds = 29.091, size = 2565862, fileRms = -14.0, filePeak = -5.9, lufs = -16.02, multDb = 0 },
	{ slot = "zone_p2_loop", id = "rbxassetid://120013562110208", family = "music", source = "server", firedFrom = "AudioController fallback for zone 2 (old 29 s loop)", group = "Music", positional = false, seconds = 29.388, size = 2592044, fileRms = -14.0, filePeak = -5.9, lufs = -16.01, multDb = 0 },
	{ slot = "zone_p3_loop", id = "rbxassetid://72463393497041", family = "music", source = "server", firedFrom = "AudioController fallback for zone 3 (old 29 s loop)", group = "Music", positional = false, seconds = 28.966, size = 2554802, fileRms = -13.5, filePeak = -5.9, lufs = -16.01, multDb = 0 },
	{ slot = "zone_p4_loop", id = "rbxassetid://117632118765371", family = "music", source = "server", firedFrom = "AudioController fallback for zone 4 (old 28 s loop)", group = "Music", positional = false, seconds = 28.235, size = 2490396, fileRms = -14.1, filePeak = -5.9, lufs = -16.02, multDb = 0 },
	{ slot = "zone_p5_loop", id = "rbxassetid://139123166328193", family = "music", source = "server", firedFrom = "AudioController fallback for zone 5 (old 29 s loop)", group = "Music", positional = false, seconds = 28.8, size = 2540204, fileRms = -14.6, filePeak = -5.9, lufs = -16.01, multDb = 0 },
	{ slot = "zone_p6_loop", id = "rbxassetid://85143639472695", family = "music", source = "server", firedFrom = "AudioController fallback for zone 6 (old 27 s loop)", group = "Music", positional = false, seconds = 27.429, size = 2419244, fileRms = -13.2, filePeak = -5.9, lufs = -16.02, multDb = 0 },
	{ slot = "zone_p1_music", id = "rbxassetid://104537834845125", family = "music", source = "server", firedFrom = "AudioController zone 1 lane (SoundService.SamMusic_zone_p1_music)", group = "Music", positional = false, seconds = 67.2, size = 1160321, fileRms = -19.6, filePeak = -2.35, lufs = -18.0, multDb = 0 },
	{ slot = "zone_p2_music", id = "rbxassetid://115508008193717", family = "music", source = "server", firedFrom = "AudioController zone 2 lane (SoundService.SamMusic_zone_p2_music)", group = "Music", positional = false, seconds = 62.222, size = 688657, fileRms = -18.63, filePeak = -8.26, lufs = -18.0, multDb = 0 },
	{ slot = "zone_p3_music", id = "rbxassetid://79910980256158", family = "music", source = "server", firedFrom = "AudioController zone 3 lane (SoundService.SamMusic_zone_p3_music)", group = "Music", positional = false, seconds = 65.143, size = 1061282, fileRms = -18.9, filePeak = -3.07, lufs = -18.0, multDb = 0 },
	{ slot = "zone_p4_music", id = "rbxassetid://113075457265938", family = "music", source = "server", firedFrom = "AudioController zone 4 lane (SoundService.SamMusic_zone_p4_music)", group = "Music", positional = false, seconds = 74.667, size = 788793, fileRms = -18.15, filePeak = -4.65, lufs = -18.0, multDb = 0 },
	{ slot = "zone_p5_music", id = "rbxassetid://129948968344177", family = "music", source = "server", firedFrom = "AudioController zone 5 lane (SoundService.SamMusic_zone_p5_music)", group = "Music", positional = false, seconds = 77.143, size = 868474, fileRms = -17.66, filePeak = -5.89, lufs = -18.0, multDb = 0 },
	{ slot = "zone_p6_music", id = "rbxassetid://97635287825546", family = "music", source = "server", firedFrom = "AudioController zone 6 lane (SoundService.SamMusic_zone_p6_music)", group = "Music", positional = false, seconds = 66.462, size = 1010144, fileRms = -17.69, filePeak = -1.81, lufs = -18.0, multDb = 0 },

	-- UI (UI group, 2D)
	{ slot = "ui_click", id = "rbxassetid://83071040334733", family = "ui_tick", source = "client", firedFrom = "HudClient buttons; MovementClient touch buttons; HatchClient steal button; TreadmillClient button", group = "UI", positional = false, seconds = 0.148, size = 13098, fileRms = -20.0, filePeak = -10.7, lufs = nil, multDb = 0, cooldown = 0.05 },
	{ slot = "ui_open", id = "rbxassetid://73643115087318", family = "ui_tick", source = "client", firedFrom = "HudClient.openPanel", group = "UI", positional = false, seconds = 0.47, size = 41498, fileRms = -20.0, filePeak = -9.3, lufs = -19.2, multDb = 0, cooldown = 0.12 },
	{ slot = "ui_close", id = "rbxassetid://81934629983940", family = "ui_tick", source = "client", firedFrom = "HudClient.closePanel", group = "UI", positional = false, seconds = 0.37, size = 32678, fileRms = -20.0, filePeak = -8.5, lufs = nil, multDb = 0, cooldown = 0.12 },
	{ slot = "ui_toggle", id = "rbxassetid://83617196210951", family = "ui_tick", source = "client", firedFrom = "HudClient SETTINGS toggles and sliders", group = "UI", positional = false, seconds = 0.11, size = 9746, fileRms = -12.14, filePeak = -4.0, lufs = -12.49, multDb = 0, cooldown = 0.05 },
	{ slot = "ui_buy", id = "rbxassetid://128119841648721", family = "ui_result", source = "client", firedFrom = "HudClient buy success (Stage 1 also fires it on pack secured)", group = "UI", positional = false, seconds = 0.81, size = 71486, fileRms = -20.0, filePeak = -6.5, lufs = -19.1, multDb = 0, cooldown = 0.12 },
	{ slot = "ui_error", id = "rbxassetid://135907174389361", family = "ui_result", source = "client", firedFrom = "HudClient denied actions; TreadmillServer/GameServer ui_error cues", group = "UI", positional = false, seconds = 0.46, size = 40616, fileRms = -20.0, filePeak = -11.9, lufs = -20.6, multDb = 0, cooldown = 0.15 },
	{ slot = "coin", id = "rbxassetid://102556437726392", family = "coin", source = "server", firedFrom = "GameServer income tick every 1 s (AudioCue coin); HudClient sell sfx", group = "UI", positional = false, seconds = 0.56, size = 49436, fileRms = -20.0, filePeak = -6.3, lufs = -18.5, multDb = 0, cooldown = 0.25 },

	-- Movement (World group, 2D)
	{ slot = "whoosh", id = "rbxassetid://114293279859922", family = "movement", source = "client", firedFrom = "MovementClient sprint start and dash; GameServer chase_start cue", group = "World", positional = false, seconds = 0.63, size = 55610, fileRms = -20.0, filePeak = -4.6, lufs = -17.9, multDb = 0, cooldown = 0.3 },
	{ slot = "footstep", id = "rbxassetid://102526574661641", family = "footstep", source = "client", firedFrom = "MovementClient AudioLogic.nextFootstep (walk 0.42 s, sprint 0.30 s)", group = "World", positional = false, seconds = 0.18, size = 15920, fileRms = -20.0, filePeak = -7.2, lufs = nil, multDb = 0, cooldown = 0.15 },
	{ slot = "land", id = "rbxassetid://137164786551434", family = "movement", source = "client", firedFrom = "MovementClient landing after a jump or fall", group = "World", positional = false, seconds = 0.43, size = 37970, fileRms = -20.0, filePeak = -4.4, lufs = -22.2, multDb = 0, cooldown = 0.2 },

	-- Chase (World group, positional)
	{ slot = "guardian_alarm", id = "rbxassetid://135109421614413", family = "guardian", source = "server", firedFrom = "GameServer.guardianOnTake / guardianOnCardTake (audioCueAll at the guardian)", group = "World", positional = true, seconds = 1.93, size = 170270, fileRms = -20.0, filePeak = -7.0, lufs = -21.8, multDb = 0, cooldown = 0.5 },
	{ slot = "guardian_growl", id = "rbxassetid://115947976559526", family = "guardian", source = "server", firedFrom = "GameServer wake (audioCueAll under guardian_alarm); Stage 1 also at Overdrive", group = "World", positional = true, seconds = 3.0, size = 264644, fileRms = -12.55, filePeak = -2.6, lufs = -15.78, multDb = 0, cooldown = 1.0 },
	{ slot = "card_lost", id = "rbxassetid://82976269865078", family = "world_cue", source = "server", firedFrom = "GameServer.guardianCatch 0.15 s after respawn (2D so the caught player hears it)", group = "World", positional = false, seconds = 1.06, size = 93536, fileRms = -20.0, filePeak = -6.2, lufs = -22.8, multDb = 0, cooldown = 0.5 },

	-- Gates and pull (World group, positional except gate_locked's ui_error which Stage 1 removes)
	{ slot = "gate_locked", id = "rbxassetid://103976142338017", family = "world_cue", source = "server", firedFrom = "GameServer blocked gate (audioCue player, gate position)", group = "World", positional = true, seconds = 0.61, size = 53846, fileRms = -20.0, filePeak = -4.1, lufs = -21.2, multDb = 0, cooldown = 0.5 },
	{ slot = "zone_gate_open", id = "rbxassetid://105854041508846", family = "world_cue", source = "server", firedFrom = "GameServer gate pass (audioCue player, gate position)", group = "World", positional = true, seconds = 1.6, size = 141164, fileRms = -14.83, filePeak = -2.2, lufs = -17.9, multDb = 0, cooldown = 0.4 },
	{ slot = "struggle_tick", id = "rbxassetid://138965277715231", family = "world_cue", source = "server", firedFrom = "HatchServer pull sync (every 0.05 s before Stage 1; 0.40 s after) at the buried pack", group = "World", positional = true, seconds = 0.17, size = 15038, fileRms = -15.45, filePeak = -3.2, lufs = -16.22, multDb = 0, cooldown = 0.35 },
	{ slot = "pack_land", id = "rbxassetid://80925751424332", family = "hatch", source = "server", firedFrom = "HatchServer card placed (player) and buried pack restock every 15 s (all clients, at the pack)", group = "World", positional = true, seconds = 0.52, size = 45908, fileRms = -16.4, filePeak = -2.4, lufs = -16.8, multDb = 0, cooldown = 0.3 },

	-- Stingers (UI group, 2D)
	{ slot = "hatch_rare", id = "rbxassetid://108316443233782", family = "hatch", source = "server", firedFrom = "HatchServer hatch result, Rare", group = "UI", positional = false, seconds = 2.2, size = 194084, fileRms = -18.49, filePeak = -2.0, lufs = -17.26, multDb = 0, cooldown = 0.3 },
	{ slot = "hatch_epic", id = "rbxassetid://126341345083039", family = "hatch", source = "server", firedFrom = "HatchServer hatch result, Epic", group = "UI", positional = false, seconds = 3.0, size = 264644, fileRms = -15.61, filePeak = -1.8, lufs = -16.16, multDb = 0, cooldown = 0.3 },
	{ slot = "hatch_legendary", id = "rbxassetid://73938070713857", family = "hatch", source = "server", firedFrom = "HatchServer hatch result, Legendary", group = "UI", positional = false, seconds = 3.6, size = 317564, fileRms = -18.88, filePeak = -1.5, lufs = -18.23, multDb = 0, cooldown = 0.3 },
	{ slot = "mythic_victory", id = "rbxassetid://96998423263907", family = "hatch", source = "server", firedFrom = "HatchServer hatch result, Mythic", group = "UI", positional = false, seconds = 6.0, size = 529244, fileRms = -16.77, filePeak = -4.5, lufs = -16.8, multDb = 0, cooldown = 1.0 },
	{ slot = "rebirth", id = "rbxassetid://123094375600858", family = "stinger", source = "server", firedFrom = "GameServer.doRebirth (audioCue player)", group = "UI", positional = false, seconds = 3.8, size = 335204, fileRms = -21.87, filePeak = -1.6, lufs = -20.97, multDb = 0, cooldown = 0.5 },
	{ slot = "level_up", id = "rbxassetid://84177179195001", family = "stinger", source = "server", firedFrom = "GameServer upgrade / helper buy; TreadmillServer speed ring buy", group = "UI", positional = false, seconds = 2.1, size = 185264, fileRms = -17.98, filePeak = -2.0, lufs = -15.59, multDb = 0, cooldown = 0.5 },

	-- Hatch client set (HatchClient.makeSound: positional at the hatch anchor, RollOff 6..85)
	{ slot = "hatch_Hum", id = "rbxassetid://140154812867827", family = "hatch_windup", source = "client", firedFrom = "HatchClient.runHatch loop while the card shakes (looped, Ambience group)", group = "Ambience", positional = true, seconds = 2.0, size = 176444, fileRms = -20.0, filePeak = -15.3, lufs = -23.0, multDb = -11.06, cooldown = 0 },
	{ slot = "hatch_Tick", id = "rbxassetid://97874412510930", family = "hatch_windup", source = "client", firedFrom = "HatchClient once per second (countdown)", group = "World", positional = true, seconds = 0.24, size = 21212, fileRms = -20.0, filePeak = -8.5, lufs = nil, multDb = -9.12, cooldown = 0 },
	{ slot = "hatch_Rattle", id = "rbxassetid://102010471451614", family = "hatch_windup", source = "client", firedFrom = "HatchClient once per second, volume rises 0.25 -> 0.70 with progress", group = "World", positional = true, seconds = 0.55, size = 48554, fileRms = -20.0, filePeak = -2.7, lufs = -17.3, multDb = -12.04, multEndDb = -3.098, cooldown = 0 },
	{ slot = "hatch_Rip", id = "rbxassetid://77367033604365", family = "hatch_windup", source = "client", firedFrom = "HatchClient when the top rip starts (28.4 s)", group = "World", positional = true, seconds = 1.2, size = 105884, fileRms = -20.0, filePeak = -1.6, lufs = -16.5, multDb = -3.74, cooldown = 0 },
	{ slot = "hatch_Burst", id = "rbxassetid://128683805480339", family = "hatch", source = "client", firedFrom = "HatchClient at 30.0 s (burst frame)", group = "World", positional = true, seconds = 2.2, size = 194084, fileRms = -21.3, filePeak = -1.0, lufs = -21.2, multDb = -1.41, cooldown = 0 },
	{ slot = "hatch_Appear", id = "rbxassetid://103634509110748", family = "hatch", source = "client", firedFrom = "HatchClient 0.12 s after burst", group = "World", positional = true, seconds = 1.5, size = 132344, fileRms = -20.0, filePeak = -2.6, lufs = -19.9, multDb = -3.10, cooldown = 0 },

	-- Ambience loop (Ambience group, 2D)
	{ slot = "treadmill_loop", id = "rbxassetid://82473455706804", family = "ambience", source = "client", firedFrom = "AudioController.setTreadmillLoop via player attribute TreadmillTraining", group = "Ambience", positional = false, seconds = 2.0, size = 176444, fileRms = -20.0, filePeak = -9.8, lufs = -23.3, multDb = 0, cooldown = 0 },
}

-- Cue multiplier dB for hatch_Rattle at the end of its ramp (0.70).
QcAudioV81.RattleRamp = { start = 0.25, finish = 0.70 }

function QcAudioV81.db(linear: number): number
	if linear <= 0 then
		return -200
	end
	return 20 * math.log10(linear)
end

function QcAudioV81.round1(value: number): number
	return math.floor(value * 10 + 0.5) / 10
end

function QcAudioV81.rowFor(slot: string): any
	for _, row in ipairs(QcAudioV81.Inventory) do
		if row.slot == slot then
			return row
		end
	end
	return nil
end

-- Effective loudness of a cue before Stage 2 (0.45.0 gains, AudioLogic.EffectGainDb as shipped).
QcAudioV81.GainsBefore = {
	hatch_rare = -1.5,
	hatch_epic = -4.4,
	hatch_legendary = -1.1,
	rebirth = 0.6,
	level_up = -2.0,
	guardian_growl = -7.5,
	pack_land = -3.6,
	struggle_tick = -4.6,
	ui_toggle = -7.9,
	zone_gate_open = -5.2,
	mythic_victory = -3.2,
}

function QcAudioV81.gainBefore(slot: string): number
	return QcAudioV81.GainsBefore[slot] or 0
end

-- Effective loudness: file loudness + gain + group dB + cue multiplier dB. Music uses LUFS.
function QcAudioV81.effective(row: any, gainDb: number, useEndRamp: boolean?): number
	local fileValue = if row.family == "music" then row.lufs else row.fileRms
	local groupDb = QcAudioV81.db(QcAudioV81.GroupVolume[row.group])
	local mult = row.multDb or 0
	if useEndRamp and row.multEndDb ~= nil then
		mult = row.multEndDb
	end
	return fileValue + gainDb + groupDb + mult
end

function QcAudioV81.peakEffective(row: any, gainDb: number): number
	local groupDb = QcAudioV81.db(QcAudioV81.GroupVolume[row.group])
	return row.filePeak + gainDb + groupDb + (row.multDb or 0)
end

-- Stage 2 gains solved from the family targets, rounded to 0.1 dB. Music loops use the
-- effective LUFS target on the Music group; hatch_Rattle is solved at the end of its ramp.
function QcAudioV81.solvedGains(): { [string]: number }
	local out: { [string]: number } = {}
	for _, row in ipairs(QcAudioV81.Inventory) do
		local target = QcAudioV81.FamilyTargets[row.family]
		local fileValue = if row.family == "music" then row.lufs else row.fileRms
		local groupDb = QcAudioV81.db(QcAudioV81.GroupVolume[row.group])
		local mult = row.multDb or 0
		if row.multEndDb ~= nil then
			mult = row.multEndDb
		end
		out[row.slot] = QcAudioV81.round1(target - fileValue - groupDb - mult)
	end
	return out
end

-- Stage 2: the exact AudioLogic.EffectGainDb table written by the apply script (solved gains).
QcAudioV81.ExpectedGains = QcAudioV81.solvedGains()

-- ===== Stage 1: rate limits, doubles and missing cues =====
-- Before/after numbers (AudioLogic.Cooldowns and the server struggle resend gap).
QcAudioV81.Stage1Numbers = {
	CoinCooldown = { before = 0.25, after = 2.0, unit = "s" },
	FootstepCooldown = { before = 0.15, after = 0.24, unit = "s" },
	WhooshCooldown = { before = 0.3, after = 0.5, unit = "s" },
	StruggleCooldown = { before = 0.35, after = 0.4, unit = "s" },
	StruggleServerGap = { before = 0.05, after = 0.4, unit = "s" },
	GateLockedCues = { before = 2, after = 1, unit = "cues" },
	GuardianGrowlAt20Studs = { before = 6.9, after = 12.0, unit = "dB" },
}

local GATE_LOCKED_BEFORE = "\tif name == \"gate_locked\" then\n\t\tAudioController.playUI(\"ui_error\")\n\t\treturn AudioController.playWorld(\"gate_locked\", position)\n"
local GATE_LOCKED_AFTER = "\tif name == \"gate_locked\" then\n\t\treturn AudioController.playWorld(\"gate_locked\", position)\n"

local OVERDRIVE_ANCHOR = "\t\t\t\t\t\tplayGuardianStateClip(g, \"overdrive\")\n\t\t\t\t\t\tnotify(p, \"Guardian Overdrive!\")\n"
local OVERDRIVE_REPLACEMENT = "\t\t\t\t\t\tplayGuardianStateClip(g, \"overdrive\")\n\t\t\t\t\t\tnotify(p, \"Guardian Overdrive!\")\n\t\t\t\t\t\taudioCue(p, \"guardian_growl\", g.pos)\n"

local PACK_SECURE_ANCHOR = "\tnotify(player, \"Pack secured! Click the ground on your own plot to open it.\")\nend\n"
local PACK_SECURE_REPLACEMENT = "\tnotify(player, \"Pack secured! Click the ground on your own plot to open it.\")\n\taudioCue(player, \"ui_buy\")\nend\n"

local STRUGGLE_ANCHOR = "\t\t\t\t\t\t\telseif syncNow then\n\t\t\t\t\t\t\t\tplayer:SetAttribute(\"PullProgress\", state.progress)\n\t\t\t\t\t\t\t\ttarget.part:SetAttribute(\"PullProgress\", state.progress)\n\t\t\t\t\t\t\t\taudioCue(player, \"struggle_tick\", target.part.Position)\n\t\t\t\t\t\t\tend\n"
local STRUGGLE_REPLACEMENT = "\t\t\t\t\t\t\telseif syncNow then\n\t\t\t\t\t\t\t\tplayer:SetAttribute(\"PullProgress\", state.progress)\n\t\t\t\t\t\t\t\ttarget.part:SetAttribute(\"PullProgress\", state.progress)\n\t\t\t\t\t\t\t\tif now - (state.lastStruggleTick or 0) >= 0.4 then\n\t\t\t\t\t\t\t\t\tstate.lastStruggleTick = now\n\t\t\t\t\t\t\t\t\taudioCue(player, \"struggle_tick\", target.part.Position)\n\t\t\t\t\t\t\t\tend\n\t\t\t\t\t\t\tend\n"

local EFFECT_GAIN_BEFORE = "AudioLogic.EffectGainDb = {\n\thatch_rare = -1.5,\n\thatch_epic = -4.4,\n\thatch_legendary = -1.1,\n\trebirth = 0.6,\n\tlevel_up = -2.0,\n\tguardian_growl = -7.5,\n\tpack_land = -3.6,\n\tstruggle_tick = -4.6,\n\tui_toggle = -7.9,\n\tzone_gate_open = -5.2,\n\tmythic_victory = -3.2,\n}\n"

local function effectGainAfter(): string
	local G = QcAudioV81.ExpectedGains
	local lines = {
		"-- 0.81.0 (V81 audio QC) family balance: one target loudness per family, solved from the",
		"-- file loudness, the group volume (UI 0.6, World 0.7, Ambience 0.5, Music 0.35) and the",
		"-- HatchClient multiplier. Effective RMS dBFS at default sliders, master 1.0:",
		"--   ui_tick -28, ui_result -26, coin -28, hatch -22, hatch_windup -26, guardian -18,",
		"--   footstep -30, movement -24, world_cue -24, stinger -22, ambience -28, music -27.1 LUFS.",
		"-- Music keys are applied to the crossfade volume in AudioController. Hatch keys are",
		"-- applied to the HatchClient base volumes (hatch_Rattle is solved at 0.70, ramp end).",
		"-- Numbers and peaks: docs/QC_AUDIO_V81.md and devtools/qcaudiov81/QcAudioV81.luau.",
		"AudioLogic.EffectGainDb = {",
	}
	local order = {
		"ui_click",
		"ui_open",
		"ui_close",
		"ui_toggle",
		"ui_buy",
		"ui_error",
		"coin",
		"whoosh",
		"land",
		"footstep",
		"guardian_alarm",
		"guardian_growl",
		"card_lost",
		"gate_locked",
		"zone_gate_open",
		"struggle_tick",
		"pack_land",
		"hatch_rare",
		"hatch_epic",
		"hatch_legendary",
		"mythic_victory",
		"rebirth",
		"level_up",
		"hatch_Hum",
		"hatch_Tick",
		"hatch_Rattle",
		"hatch_Rip",
		"hatch_Burst",
		"hatch_Appear",
		"treadmill_loop",
		"base_loop",
		"zone_loop",
		"pack_open_loop",
		"zone_p1_loop",
		"zone_p2_loop",
		"zone_p3_loop",
		"zone_p4_loop",
		"zone_p5_loop",
		"zone_p6_loop",
	}
	for _, key in ipairs(order) do
		table.insert(lines, string.format("\t%s = %.1f,", key, G[key]))
	end
	table.insert(lines, "}")
	return table.concat(lines, "\n") .. "\n"
end

QcAudioV81.EffectGainBefore = EFFECT_GAIN_BEFORE
QcAudioV81.EffectGainAfter = effectGainAfter()

local MUSIC_TARGET_ANCHOR = "\tstopTween(key)\n\tlocal target = action.to\n\tlocal info = TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)\n"
local MUSIC_TARGET_REPLACEMENT = "\tstopTween(key)\n\t-- V81 audio QC: the crossfade target carries the music family gain (AudioLogic.gainFor).\n\tlocal gain = AudioLogic.gainFor(key)\n\tlocal target = action.to * gain\n\tlocal info = TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)\n"
local MUSIC_FROM_ANCHOR = "\t\tsound.Volume = action.from\n\t\tlocal tween = TweenService:Create(sound, info, { Volume = target })\n"
local MUSIC_FROM_REPLACEMENT = "\t\tsound.Volume = action.from * gain\n\t\tlocal tween = TweenService:Create(sound, info, { Volume = target })\n"

-- QcAudioV81.Stage1 / Stage2 edits. Each edit: target, key, stage, anchor, replacement.
-- transformTarget() replaces anchor once (error if missing or found more than once) or,
-- when the replacement is already present, counts the edit as already applied.
QcAudioV81.Stage1 = {
	{ target = "AudioLogic", key = "CoinCooldown", anchor = "\tcoin = 0.25,\n", replacement = "\tcoin = 2.0,\n" },
	{ target = "AudioLogic", key = "FootstepCooldown", anchor = "\tfootstep = 0.15,\n", replacement = "\tfootstep = 0.24,\n" },
	{ target = "AudioLogic", key = "WhooshCooldown", anchor = "\twhoosh = 0.3,\n", replacement = "\twhoosh = 0.5,\n" },
	{ target = "AudioLogic", key = "StruggleCooldown", anchor = "\tstruggle_tick = 0.35,\n", replacement = "\tstruggle_tick = 0.4,\n" },
	{ target = "AudioController", key = "GateLockedSingleCue", anchor = GATE_LOCKED_BEFORE, replacement = GATE_LOCKED_AFTER },
	{ target = "GameServer", key = "OverdriveGrowl", anchor = OVERDRIVE_ANCHOR, replacement = OVERDRIVE_REPLACEMENT },
	{ target = "GameServer", key = "PackSecuredCue", anchor = PACK_SECURE_ANCHOR, replacement = PACK_SECURE_REPLACEMENT },
	{ target = "HatchServer", key = "StruggleServerRate", anchor = STRUGGLE_ANCHOR, replacement = STRUGGLE_REPLACEMENT },
}

QcAudioV81.Stage2 = {
	{ target = "AudioLogic", key = "FamilyBalanceGains", anchor = EFFECT_GAIN_BEFORE, replacement = effectGainAfter() },
	{ target = "AudioController", key = "MusicGainTarget", anchor = MUSIC_TARGET_ANCHOR, replacement = MUSIC_TARGET_REPLACEMENT },
	{ target = "AudioController", key = "MusicGainFrom", anchor = MUSIC_FROM_ANCHOR, replacement = MUSIC_FROM_REPLACEMENT },
}

function QcAudioV81.editsFor(stage: number, target: string?): { any }
	local list = if stage == 1 then QcAudioV81.Stage1 else QcAudioV81.Stage2
	local out = {}
	for _, edit in ipairs(list) do
		if target == nil or edit.target == target then
			local copy = { target = edit.target, key = edit.key, stage = stage, anchor = edit.anchor, replacement = edit.replacement }
			table.insert(out, copy)
		end
	end
	return out
end

function QcAudioV81.allEdits(): { any }
	local out = {}
	for _, edit in ipairs(QcAudioV81.editsFor(1)) do
		table.insert(out, edit)
	end
	for _, edit in ipairs(QcAudioV81.editsFor(2)) do
		table.insert(out, edit)
	end
	return out
end

-- Apply the stage 1 and stage 2 edits for one target source.
-- Returns newSource, appliedCount, skippedCount, perEdit.
function QcAudioV81.transformTarget(source: string, target: string): (string, number, number, { any })
	local out = source
	local applied = 0
	local skipped = 0
	local perEdit: { any } = {}
	for _, edit in ipairs(QcAudioV81.allEdits()) do
		if edit.target == target then
			local stage = edit.stage
			local hasReplacement = string.find(out, edit.replacement, 1, true) ~= nil
			if hasReplacement then
				skipped += 1
				table.insert(perEdit, { status = "already", key = edit.key, stage = stage })
			else
				local startAt, endAt = string.find(out, edit.anchor, 1, true)
				if startAt == nil then
					error(string.format("anchor missing on %s: %s (stage %d)", target, edit.key, stage))
				end
				local _, second = string.find(out, edit.anchor, endAt + 1, true)
				if second ~= nil then
					error(string.format("anchor found twice on %s: %s (stage %d)", target, edit.key, stage))
				end
				out = string.sub(out, 1, startAt - 1) .. edit.replacement .. string.sub(out, endAt + 1)
				applied += 1
				table.insert(perEdit, { status = "apply", key = edit.key, stage = stage })
			end
		end
	end
	return out, applied, skipped, perEdit
end

-- "applied" when every replacement is present, "pending" when none is, otherwise "partial".
function QcAudioV81.stateOf(sources: { [string]: string }): string
	local present, missing = 0, 0
	for _, edit in ipairs(QcAudioV81.allEdits()) do
		local src = sources[edit.target] or ""
		if string.find(src, edit.replacement, 1, true) ~= nil then
			present += 1
		else
			missing += 1
		end
	end
	if present == 0 then
		return "pending"
	elseif missing == 0 then
		return "applied"
	end
	return "partial"
end

-- ===== Phone speaker check =====
-- Survives = the cue has enough energy above ~500 Hz to be heard on an iPhone speaker.
-- carrier = what tells the player the same thing if the cue does not survive.
-- Every chase and hatch cue has a row; a "no" row must name a visual carrier that exists.
QcAudioV81.PhoneSpeaker = {
	{ slot = "guardian_alarm", survives = true, carrier = "Rising mid siren stabs (audible on a phone speaker)", chaseOrHatch = "chase" },
	{ slot = "guardian_growl", survives = false, carrier = "guardian_alarm plays with it; red edge pulse, 2.2 deg shake, Watch out — guardian! banner, and the guardian model wakes in front of the player", chaseOrHatch = "chase" },
	{ slot = "whoosh", survives = true, carrier = "Noise burst above 1 kHz; sprint and dash FOV/roll change", chaseOrHatch = "chase" },
	{ slot = "card_lost", survives = false, carrier = "Caught — card lost. banner (red, 4 deg shake, 1.6 s), respawn at the base yard, card removed from the hand", chaseOrHatch = "chase" },
	{ slot = "gate_locked", survives = true, carrier = "Metallic clunk in the mids; Needs N Speed toast and pushback", chaseOrHatch = "chase" },
	{ slot = "footstep", survives = false, carrier = "Third-person walk cycle (PlayerAnimLogic) and camera follow; no HUD beat is needed while walking", chaseOrHatch = "chase" },
	{ slot = "hatch_rare", survives = true, carrier = "Crystalline three-note rise; hatch card flash and RARE banner", chaseOrHatch = "hatch" },
	{ slot = "hatch_epic", survives = true, carrier = "Rising pluck arpeggio; EPIC banner and burst flash", chaseOrHatch = "hatch" },
	{ slot = "hatch_legendary", survives = true, carrier = "Brass fanfare and bell cascade; LEGENDARY banner", chaseOrHatch = "hatch" },
	{ slot = "mythic_victory", survives = true, carrier = "Harp and bell melody; MYTHIC banner", chaseOrHatch = "hatch" },
	{ slot = "hatch_Burst", survives = true, carrier = "Bright reveal chime; 0.45 s white burst flash", chaseOrHatch = "hatch" },
	{ slot = "hatch_Appear", survives = true, carrier = "Appear sting; unit model lands on the plot", chaseOrHatch = "hatch" },
	{ slot = "hatch_Hum", survives = false, carrier = "Card shake, halo glow and the second countdown on the timerPanel", chaseOrHatch = "hatch" },
	{ slot = "hatch_Tick", survives = true, carrier = "Short mid click; countdown number changes every second", chaseOrHatch = "hatch" },
	{ slot = "hatch_Rattle", survives = true, carrier = "Paper rattle in the mids; card shakes harder each second", chaseOrHatch = "hatch" },
	{ slot = "hatch_Rip", survives = true, carrier = "Tear noise up top; card cracks and crops from the top", chaseOrHatch = "hatch" },
	{ slot = "pack_land", survives = true, carrier = "Paper slap; card or pack appears on the ground", chaseOrHatch = "hatch" },
	{ slot = "level_up", survives = true, carrier = "Bright arpeggio; upgrade toast and coin count change", chaseOrHatch = "hatch" },
	{ slot = "ui_error", survives = true, carrier = "Low buzz with mid edge; error toast", chaseOrHatch = "chase" },
}

-- Visually carried cues that do not survive a phone speaker must name one of these carriers,
-- and that text must exist in the scripts (checked by the tests).
QcAudioV81.VisualCarriers = {
	"Watch out — guardian!",
	"Caught — card lost.",
	"Too close!",
	"Guardian Overdrive!",
	"Needs ",
	"hatch_burst_2",
	"BurstFlash",
	"timerPanel",
	"PlayerAnimLogic",
}

-- ===== Spatial model =====
-- Roblox Sound with RollOffMinDistance 12, RollOffMaxDistance 95, RollOffMode Linear (set by
-- Stage 3 plan). Linear attenuation: gain = clamp(1 - (d - min) / (max - min), 0, 1).
-- hearPosition() in AudioController drops cues beyond WorldHearDistance 140 studs completely.
function QcAudioV81.spatialGain(distance: number, minD: number?, maxD: number?): number
	local lo = minD or QcAudioV81.RollOffMin
	local hi = maxD or QcAudioV81.RollOffMax
	if distance <= lo then
		return 1
	end
	if distance >= hi then
		return 0
	end
	return 1 - (distance - lo) / (hi - lo)
end

-- Effective dBFS of a positional cue at a distance (default sliders, master 1.0).
function QcAudioV81.effectiveAt(slot: string, distance: number, gainDb: number): number
	local row = QcAudioV81.rowFor(slot)
	if row == nil then
		return -200
	end
	local g = QcAudioV81.spatialGain(distance)
	return QcAudioV81.effective(row, gainDb) + QcAudioV81.db(g)
end

-- Guardian growl and alarm at 20 and 60 studs with the Stage 2 gains (audible on a phone:
-- alarm carries the mid siren; growl carries the low layer).
function QcAudioV81.guardianAt(distance: number): { alarm: number, growl: number, alarmBefore: number, growlBefore: number }
	local G = QcAudioV81.ExpectedGains
	return {
		alarm = QcAudioV81.effectiveAt("guardian_alarm", distance, G.guardian_alarm),
		growl = QcAudioV81.effectiveAt("guardian_growl", distance, G.guardian_growl),
		alarmBefore = QcAudioV81.effectiveAt("guardian_alarm", distance, QcAudioV81.gainBefore("guardian_alarm")),
		growlBefore = QcAudioV81.effectiveAt("guardian_growl", distance, QcAudioV81.gainBefore("guardian_growl")),
	}
end

-- ===== Zone cost (sounds loaded per zone, memory) =====
-- No new asset and no new Sound instance in this pass. Per zone, Roblox decodes the one
-- current zone track (44.1 kHz stereo 16-bit PCM = 176,400 B/s). The six zone tracks are
-- placed under SoundService (disk size sum in Inventory).
function QcAudioV81.pcmBytes(seconds: number): number
	return math.floor(seconds * 176400 + 0.5)
end

function QcAudioV81.zoneCost(): { total: number, rows: { any } }
	local rows = {}
	local total = 0
	for i = 1, 6 do
		local slot = "zone_p" .. i .. "_music"
		local row = QcAudioV81.rowFor(slot)
		total += row.size
		table.insert(rows, {
			slot = slot,
			diskBytes = row.size,
			seconds = row.seconds,
			pcmBytes = QcAudioV81.pcmBytes(row.seconds),
		})
	end
	return { total = total, rows = rows }
end

-- ===== Stage 3 plan (not applied by the apply script) =====
QcAudioV81.Stage3Plan = {
	{ key = "RollOffMode", before = "default (InverseTapered)", after = "Linear", where = "AudioController.playWorldAt and HatchClient.makeSound" },
	{ key = "OverdriveToast", before = "toast only", after = "guardian_growl at the guardian + HUD flash", where = "GameServer (applied in Stage 1 already)" },
	{ key = "NearCatchCarrier", before = "banner + 3 deg shake, no sound", after = "keep visual only; add a red HUD edge double-pulse 2 x 0.15 s", where = "FeelController/FeelRunner" },
	{ key = "HatchCancelCue", before = "silent (player left the plot)", after = "keep silent; player is already away from the hatch", where = "HatchServer" },
	{ key = "SummonCallCue", before = "silent", after = "reuse ui_buy at 0.5 s after CALL (no new asset)", where = "HudClient summons panel" },
	{ key = "TrailEquipCue", before = "silent", after = "reuse ui_toggle on EQUIP (no new asset)", where = "HudClient trails panel" },
}

return QcAudioV81
