-- wireart_tests.luau: tests for the 0.32.0 art wiring.
-- Loads the placed pure modules from extracted/ and checks the saved place with @lune/roblox.
-- Run from devtools/:  lune run tests/wireart_tests.luau
--
-- Covers:
--   * clip choice per state (unit, guardian, player), priorities, fade times and stock fallback
--   * zone music loop per zone, the old zone_loop fallback and all v2 sound ids from audio/asset_ids_v2.json
--   * zone landmark and zone prop placement clearance and facing, sign titles
--   * rebirth altar sign and prompt text (1,000 Speed) and the helper stand prompts
--   * phone layout: panels clear the jump button, hatch / treadmill prompt layers above the HUD,
--     and SpeedPlus, settings, close and UNITS HIDE / SELL at 44 px or more

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local BASE = getfenv(0)
local OUT_DIR = "extracted/"

local function sandbox(extra)
	return setmetatable(extra or {}, { __index = BASE })
end

local function loadModule(path, env)
	local src = fs.readFile(path)
	local chunk, err = loadstring(src, "@" .. path)
	if not chunk then
		error("Could not compile " .. path .. ": " .. tostring(err))
	end
	setfenv(chunk, env)
	return chunk()
end

local function readExtracted(rel)
	return fs.readFile(OUT_DIR .. rel)
end

local passed, failed = 0, 0
local failures = {}

local function check(cond, msg)
	if not cond then
		error(msg or "check failed", 2)
	end
end

local function eq(actual, expected, label)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", label or "value", tostring(expected), tostring(actual)), 2)
	end
end

local function near(actual, expected, eps, label)
	if type(actual) ~= "number" or math.abs(actual - expected) > eps then
		error(string.format("%s: expected %.4f +- %.4f, got %s", label or "value", expected, eps, tostring(actual)), 2)
	end
end

local function contains(src, needle, label)
	check(string.find(src, needle, 1, true) ~= nil, (label or "source") .. " missing: " .. needle)
end

local function test(name, fn)
	local ok, err = pcall(fn)
	if ok then
		passed += 1
	else
		failed += 1
		table.insert(failures, name .. ": " .. tostring(err))
		print("FAIL " .. name .. ": " .. tostring(err))
	end
end

-- ===== Modules =====
local ZoneArtCatalog = loadModule(OUT_DIR .. "ReplicatedStorage.ZoneArtCatalog.luau", sandbox({}))
local AnimCatalog = loadModule(OUT_DIR .. "ServerStorage.AnimCatalog.luau", sandbox({}))
local GuiLayout = loadModule(OUT_DIR .. "ReplicatedStorage.GuiLayout.luau", sandbox({}))
local GuiTheme = loadModule(
	OUT_DIR .. "ReplicatedStorage.GuiTheme.luau",
	sandbox({
		Color3 = {
			fromRGB = function(r, g, b)
				return { r, g, b }
			end,
		},
	})
)

local modules = {}
modules.GameConfig = loadModule(
	OUT_DIR .. "ReplicatedStorage.GameConfig.luau",
	sandbox({
		Color3 = {
			fromRGB = function(r, g, b)
				return { r, g, b }
			end,
		},
	})
)
local function sharedRequire(name)
	return modules[name]
end
local serviceStub = {
	GetService = function()
		return {
			WaitForChild = function(_, name)
				return name
			end,
		}
	end,
}
modules.AudioLogic = loadModule(
	OUT_DIR .. "ReplicatedStorage.AudioLogic.luau",
	sandbox({
		game = serviceStub,
		require = sharedRequire,
	})
)
local AudioLogic = modules.AudioLogic
local GameConfig = modules.GameConfig

-- The saved place (read once; all place checks share it).
local place = roblox.deserializePlace(fs.readFile("../Place1.rbxl"))
local MapAdditions = place:FindFirstChild("Workspace"):FindFirstChild("MapAdditions")
local StarterGui = place:FindFirstChild("StarterGui")

-- ===== 1. Clip choice per state =====
test("clips: unit idle uses idle_heavy_v81, walk uses walk_heavy_v81 (ANIM_V81), run uses run_fast", function()
	local name, custom = AnimCatalog.unitClipFor("idle", false, false)
	eq(name, "idle_heavy_v81", "idle (even)")
	eq(custom, true, "idle is custom")
	eq(AnimCatalog.unitClipFor("idle", false, true), "idle_heavy_v81", "idle (odd) uses the same heavy idle")
	eq(AnimCatalog.unitClipFor("walk", false, false), "walk_heavy_v81", "unit walk")
	eq(AnimCatalog.unitClipFor("walk", true, false), "walk_heavy_v81", "unit walk ignores run flag")
	eq(AnimCatalog.unitClipFor("run", true, false), "run_fast", "unit run")
	eq(AnimCatalog.unitClipFor("hatch", false, false), "hatch_pop_v81", "unit hatch")
	eq(AnimCatalog.unitClipFor("celebrate", false, false), "celebrate_v81", "unit celebrate")
	eq(AnimCatalog.unitClipFor("carry", false, false), "carry_card_v81", "unit carry")
	eq(AnimCatalog.unitClipFor("pull", false, false), "struggle_pull", "unit pull")
	local stock, isCustom = AnimCatalog.unitClipFor("unknown_state", false, false)
	eq(stock, "idle", "unknown state falls back to stock idle")
	eq(isCustom, false, "unknown state is stock")
end)

test("clips: guardian waking plays the wake chain, chase runs heavy, catch grabs, returning with a card carries, other states use stock", function()
	eq(AnimCatalog.guardianClipFor("waking", false), "guardian_wake_v81", "guardian wake")
	eq(AnimCatalog.guardianClipFor("waking", true), "guardian_wake_v81", "guardian wake with card")
	local _, wakeCustom = AnimCatalog.guardianClipFor("waking", false)
	eq(wakeCustom, true, "guardian wake is a custom clip")
	eq(table.concat(AnimCatalog.GuardianWakeChain, ","), "guardian_wake_v81,guardian_roar_v81", "guardian wake chain")
	eq(AnimCatalog.guardianClipFor("chasing", false), "guardian_chase_v81", "guardian chase")
	eq(AnimCatalog.guardianClipFor("overdrive", false), "guardian_chase_v81", "guardian overdrive")
	eq(AnimCatalog.guardianClipFor("catch", false), "guardian_catch_v81", "guardian catch")
	eq(AnimCatalog.guardianClipFor("returning", true), "guardian_carry", "guardian returning with card")
	local name, custom = AnimCatalog.guardianClipFor("returning", false)
	eq(name, "walk", "guardian returning empty is stock walk")
	eq(custom, false, "stock fallback flag")
	eq(AnimCatalog.guardianClipFor("sleeping", false), "idle", "guardian sleeping is stock idle")
	eq(AnimCatalog.playerClipFor("pull"), "struggle_pull", "player pulling")
	eq(AnimCatalog.playerClipFor("carry"), "carry_card", "player carrying")
	eq(AnimCatalog.playerClipFor("idle"), nil, "player idle is stock")
end)

test("clips: priorities, loop flags, fade times and rig clip lists match the catalog", function()
	eq(AnimCatalog.Clips.idle_breathe.priority, "Idle", "idle_breathe priority")
	eq(AnimCatalog.Clips.idle_look.priority, "Idle", "idle_look priority")
	eq(AnimCatalog.Clips.walk_bouncy.priority, "Movement", "walk_bouncy priority")
	eq(AnimCatalog.Clips.run_fast.priority, "Movement", "run_fast priority")
	eq(AnimCatalog.Clips.celebrate.priority, "Action", "celebrate priority")
	eq(AnimCatalog.Clips.carry_card.priority, "Movement", "carry_card priority")
	eq(AnimCatalog.Clips.struggle_pull.priority, "Action", "struggle_pull priority")
	eq(AnimCatalog.Clips.guardian_roar.priority, "Action", "guardian_roar priority")
	eq(AnimCatalog.Clips.guardian_carry.priority, "Movement", "guardian_carry priority")
	eq(AnimCatalog.isLoop("celebrate"), false, "celebrate is a one-shot")
	eq(AnimCatalog.isLoop("guardian_roar"), false, "guardian_roar is a one-shot")
	eq(AnimCatalog.isLoop("struggle_pull"), true, "struggle_pull loops")
	eq(AnimCatalog.isLoop("guardian_carry"), true, "guardian_carry loops")
	eq(AnimCatalog.isLoop("idle_look"), true, "idle_look loops")
	check(AnimCatalog.FadeLoop > 0 and AnimCatalog.FadeAction > 0, "fade times are positive")
	check(AnimCatalog.FadeAction <= AnimCatalog.FadeLoop, "action fade is short")
	eq(#AnimCatalog.UnitClips, 13, "13 unit clips (7 original plus 2 stage 1 and 4 stage 2 ANIM_V81 clips)")
	for _, name in ipairs(AnimCatalog.UnitClips) do
		check(AnimCatalog.Clips[name] ~= nil, "unit clip " .. name .. " exists")
	end
	check(table.find(AnimCatalog.UnitClips, "idle_heavy_v81") ~= nil, "idle_heavy_v81 loaded on units")
	check(table.find(AnimCatalog.UnitClips, "walk_heavy_v81") ~= nil, "walk_heavy_v81 loaded on units")
	for _, extra in ipairs({ "hatch_pop_v81", "hatch_land_v81", "celebrate_v81", "carry_card_v81" }) do
		check(table.find(AnimCatalog.UnitClips, extra) ~= nil, extra .. " loaded on units")
	end
	-- ANIM_V81 stage 1 clips: metadata, approved upload ids from asset_ids.json and old clips kept.
	local heavyIds = serde.decode("json", fs.readFile("animv81/asset_ids.json"))
	local heavyById = {}
	for _, entry in ipairs(heavyIds.clips) do
		heavyById[entry.name] = entry
	end
	for _, name in ipairs({ "idle_heavy_v81", "walk_heavy_v81" }) do
		local entry = heavyById[name]
		check(entry ~= nil, "asset_ids.json missing " .. name)
		eq(entry.moderationState, "Approved", name .. " approved")
		eq(entry.groupId, "5809182", name .. " group")
		check(string.match(entry.id, "^%d+$") ~= nil, name .. " numeric id")
		eq(AnimCatalog.Clips[name].assetId, entry.assetId, name .. " catalog assetId")
		eq(AnimCatalog.assetId(name), entry.assetId, name .. " assetId helper")
		eq(AnimCatalog.Clips[name].id, tonumber(entry.id), name .. " catalog id")
		eq(AnimCatalog.Clips[name].frames, entry.frames, name .. " frames")
		near(AnimCatalog.Clips[name].length, entry.length, 1e-9, name .. " length")
		eq(AnimCatalog.Clips[name].loop, entry.loop, name .. " loop")
		eq(AnimCatalog.Clips[name].priority, entry.priority, name .. " priority")
		eq(AnimCatalog.Clips[name].rig, "unit", name .. " rig")
	end
	eq(AnimCatalog.Clips.idle_heavy_v81.priority, "Idle", "idle_heavy_v81 priority")
	eq(AnimCatalog.Clips.walk_heavy_v81.priority, "Movement", "walk_heavy_v81 priority")
	eq(AnimCatalog.Clips.walk_heavy_v81.naturalSpeed, 2.6, "walk_heavy_v81 natural speed")
	eq(AnimCatalog.Clips.idle_heavy_v81.naturalSpeed, nil, "idle_heavy_v81 has no natural speed")
	eq(AnimCatalog.isLoop("idle_heavy_v81"), true, "idle_heavy_v81 loops")
	eq(AnimCatalog.isLoop("walk_heavy_v81"), true, "walk_heavy_v81 loops")
	near(AnimCatalog.animationSpeed("walk_heavy_v81", 5.2, 1), 2, 1e-6, "walk_heavy_v81 speed sync")
	check(AnimCatalog.Clips.idle_breathe ~= nil and AnimCatalog.Clips.idle_look ~= nil, "old idle clips stay for old references")
	check(AnimCatalog.Clips.walk_bouncy ~= nil, "old walk_bouncy stays for old references")
	eq(AnimCatalog.StockFallback.idle, "idle", "stock idle fallback kept")
	eq(AnimCatalog.StockFallback.walk, "walk", "stock walk fallback kept")
	contains(readExtracted("ServerScriptService.HatchServer.luau"), 'actor.currentClip ~= "idle_heavy_v81"', "HatchServer idle guard knows idle_heavy_v81")
	eq(#AnimCatalog.GuardianClips, 7, "7 guardian clips (3 old fallback plus 4 stage 3 ANIM_V81 clips)")
	for _, name in ipairs(AnimCatalog.GuardianClips) do
		check(AnimCatalog.Clips[name] ~= nil, "guardian clip " .. name .. " exists")
	end
	for _, name in ipairs({ "guardian_wake_v81", "guardian_roar_v81", "guardian_chase_v81", "guardian_catch_v81" }) do
		check(table.find(AnimCatalog.GuardianClips, name) ~= nil, name .. " loaded on guardians")
	end
	for _, name in ipairs({ "run_fast", "guardian_roar", "guardian_carry" }) do
		check(table.find(AnimCatalog.GuardianClips, name) ~= nil, name .. " kept as fallback")
	end
	eq(#AnimCatalog.PlayerMovementClips, 12, "12 player movement clips (6 old fallback plus 6 heavy)")
	for _, name in ipairs({ "player_sprint", "player_slide", "player_dodge_roll", "player_wall_run", "player_double_jump", "player_land" }) do
		check(table.find(AnimCatalog.PlayerMovementClips, name) ~= nil, name .. " kept as fallback")
	end
	for _, name in ipairs({ "player_sprint_heavy_v81", "player_slide_heavy_v81", "player_dodge_heavy_v81", "player_wall_run_v81", "player_land_heavy_v81", "player_double_jump_v81" }) do
		check(table.find(AnimCatalog.PlayerMovementClips, name) ~= nil, name .. " loaded for players")
	end
	eq(AnimCatalog.rigForClip("guardian_roar"), "guardian", "guardian_roar is a guardian clip")
	eq(AnimCatalog.rigForClip("guardian_carry"), "guardian", "guardian_carry is a guardian clip")
	check(AnimCatalog.Clips.guardian_carry.naturalSpeed ~= nil, "guardian_carry has a natural speed")
	eq(#AnimCatalog.PlayerClips, 2, "2 player clips")
	-- Gait speed sync: walk_bouncy natural 3.2 at 5 studs/s, run_fast natural 8 at 8, guardian_carry at 1.4 scale.
	near(AnimCatalog.animationSpeed("walk_bouncy", 5, 1), 5 / 3.2, 1e-6, "walk_bouncy speed")
	near(AnimCatalog.animationSpeed("run_fast", 8, 1), 1, 1e-6, "run_fast speed")
	near(AnimCatalog.animationSpeed("guardian_carry", 4.312, 1.4), 1, 1e-6, "guardian_carry speed")
	eq(AnimCatalog.animationSpeed("celebrate", 5, 1), nil, "non-gait clip has no speed scale")
end)

test("clips: loader and servers use Animator:LoadAnimation, priorities, fade and stock fallback", function()
	local loader = readExtracted("ReplicatedStorage.R15AnimClips.luau")
	contains(loader, "animator:LoadAnimation(anim)", "R15AnimClips LoadAnimation")
	contains(loader, "Enum.AnimationPriority.Idle", "Idle priority")
	contains(loader, "Enum.AnimationPriority.Movement", "Movement priority")
	contains(loader, "Enum.AnimationPriority.Action", "Action priority")
	contains(loader, "track.Looped = clip.loop == true", "loop flag from catalog")
	contains(loader, "track:Play(fade, 1, speed)", "play with fade and speed")
	contains(loader, "function R15AnimClips.stopAll", "stop helper")

	local hatch = readExtracted("ServerScriptService.HatchServer.luau")
	contains(hatch, "R15AnimClips.load, hum, AnimCatalog.UnitClips", "unit clips loaded once at spawn")
	contains(hatch, "AnimCatalog.unitClipFor", "unit clip choice")
	contains(hatch, 'AnimCatalog.unitClipFor("celebrate", false, false)', "Rare+ celebrate uses celebrate_v81")
	contains(hatch, "actor.pendingCelebrate = true", "Rare+ celebrate plays after the hatch chain")
	contains(hatch, 'AnimationPlayer:advanceChain(records, actor.hatchState)', "hatch chain advances on track.Completed")
	contains(hatch, "applyUnitVariation(actor)", "unit rig variation applied once at spawn")
	contains(hatch, "R15AnimClips.load, hum, AnimCatalog.PlayerClips", "player pull/carry clips")
	contains(hatch, "refreshPlayerClips(player)", "player clip refresh")
	contains(hatch, "stockKey", "stock fallback key")

	local gameServer = readExtracted("ServerScriptService.GameServer.luau")
	contains(gameServer, "R15AnimClips.load, hum, AnimCatalog.GuardianClips", "guardian clips loaded once at spawn")
	contains(gameServer, "AnimCatalog.guardianClipFor", "guardian clip choice")
	contains(gameServer, "cardCarriedOnReturn", "guardian carry return")
	contains(gameServer, "R15AnimClips.stopAll(custom, nil)", "custom clips stop before a stock clip")
	contains(gameServer, 'startChain(records, "GuardianWakeChain"', "guardian wake chain started")
	contains(gameServer, "AnimationPlayer:advanceChain(records, g.wakeChainState)", "guardian wake chain advances on track.Completed")
	contains(gameServer, 'AnimationPlayer:guardianPlayback(name, "g" .. tostring(g.zone)', "guardian chase uses guardianPlayback speed scale")
	contains(gameServer, 'name, isCustom = "guardian_catch_v81", true', "guardian catch plays guardian_catch_v81")
end)

-- ===== 2. Zone music loops per zone =====
test("audio v2: all 17 ids from audio/asset_ids_v2.json are wired and v1 fallback stays", function()
	local raw = serde.decode("json", fs.readFile("../audio/asset_ids_v2.json"))
	local seen, count = {}, 0
	for _, group in ipairs({ "musicLoops", "stingers", "gameplay", "jingles" }) do
		for name, id in pairs(raw[group]) do
			count += 1
			eq(AudioLogic.SoundIdsV2[name], id, "v2 id " .. name)
			eq(AudioLogic.soundIdFor(name), id, "soundIdFor " .. name)
			seen[name] = true
		end
	end
	eq(count, 17, "17 v2 ids")
	eq(AudioLogic.soundIdFor("base_loop"), "rbxassetid://124167503256989", "v1 base_loop still resolves")
	eq(AudioLogic.soundIdFor("zone_loop"), "rbxassetid://121386713840481", "old zone_loop is the fallback")
	eq(AudioLogic.SoundIds.zone_p1_loop, nil, "v2 ids stay out of the v1 SoundIds table")
end)

test("audio v73: every zone lane picks its own 0.73.0 loop, old zone loop then zone_loop are the fallbacks", function()
	local gates = { 366, 166, -34, -234, -434, -634 }
	for zone = 1, 6 do
		local track = "zone_p" .. zone .. "_music"
		local oldTrack = "zone_p" .. zone .. "_loop"
		eq(AudioLogic.ZoneLoopTracks[zone], track, "zone " .. zone .. " loop")
		eq(AudioLogic.isMusicTrack(track), true, track .. " is a music track")
		eq(AudioLogic.isLoop(track), true, track .. " loops")
		-- Middle of the lane for this zone: 90 studs before its gate.
		eq(AudioLogic.musicTrackForPosition(-183.5, gates[zone] - 90), track, "zone " .. zone .. " lane track")
		eq(AudioLogic.fallbackTrackFor(track), oldTrack, track .. " falls back to the old zone loop")
		eq(AudioLogic.fallbackTrackFor(oldTrack), "zone_loop", oldTrack .. " falls back to zone_loop")
	end
	eq(AudioLogic.zoneForZ(376), 1, "top of zone 1")
	eq(AudioLogic.zoneForZ(-824), 6, "bottom of zone 6")
	eq(AudioLogic.musicStateFor(-183.5, 277), "zone", "lane state is zone")
	eq(AudioLogic.musicTrackForPosition(-188, 416), "base_loop", "spawn stays base_loop")
	eq(AudioLogic.musicTrackForPosition(-200, 705), "base_loop", "plot stays base_loop")
	local controller = readExtracted("ReplicatedStorage.AudioController.luau")
	contains(controller, "AudioLogic.soundIdFor(key)", "controller uses v1 + v2 ids")
	contains(controller, "AudioLogic.fallbackTrackFor(track)", "failed zone loop falls back to zone_loop")
	contains(
		controller,
		"AudioLogic.musicTrackForPosition(hrp.Position.X, hrp.Position.Z)",
		"per-zone loop from position"
	)
	contains(controller, "AudioLogic.CrossfadeSeconds", "same crossfade time")
	contains(controller, "AudioLogic.volumesForSettings", "same group volumes")
end)

test("audio v2: server cues trigger the new stingers and gameplay sounds", function()
	local hatch = readExtracted("ServerScriptService.HatchServer.luau")
	contains(hatch, 'audioCue(player, "hatch_rare")', "rare stinger")
	contains(hatch, 'audioCue(player, "hatch_epic")', "epic stinger")
	contains(hatch, 'audioCue(player, "hatch_legendary")', "legendary stinger")
	contains(hatch, 'audioCue(player, "mythic_victory")', "mythic jingle")
	contains(hatch, 'audioCueAll("pack_land"', "pack_land cue")
	contains(hatch, 'audioCue(player, "struggle_tick"', "struggle_tick cue")
	local gameServer = readExtracted("ServerScriptService.GameServer.luau")
	contains(gameServer, 'audioCue(player, "level_up")', "level_up cue")
	contains(gameServer, 'audioCue(player, "rebirth")', "rebirth stinger")
	contains(gameServer, 'audioCue(p, "guardian_growl", g.pos)', "guardian_growl chase-start cue")
	contains(gameServer, 'audioCueAll("guardian_alarm", g.pos)', "guardian_alarm wake cue")
	contains(gameServer, 'audioCue(player, "zone_gate_open"', "zone_gate_open cue")
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	contains(hud, 'sfx("ui_toggle")', "ui_toggle cue")
end)

-- ===== 3. Zone landmarks and zone props: clearance, facing, sign text =====
test("zone art: six landmarks at the lane far end, facing the lane, 8+ studs clear of road, nest and pack", function()
	local landmarks = ZoneArtCatalog.placementsOfKind("landmark")
	eq(#landmarks, 6, "six landmarks")
	for zone = 1, 6 do
		local entry = ZoneArtCatalog.find("landmark_p" .. zone)
		check(entry ~= nil, "landmark_p" .. zone .. " exists")
		eq(entry.kind, "landmark", "kind")
		eq(entry.zone, zone, "zone")
		near(entry.y, ZoneArtCatalog.LaneY, 0.05, "on the lane floor")
		check(string.match(tostring(entry.assetId), "^%d+$") ~= nil, "landmark asset id is numeric")
		local front = ZoneArtCatalog.frontVector(entry.yaw)
		check(front.z > 0.99, "landmark faces the lane (+Z toward the gate)")
		local fp = ZoneArtCatalog.footprint(entry.x, entry.z, entry.width, entry.depth, entry.yaw)
		local road = ZoneArtCatalog.roadFootprint(zone)
		local sideClear = math.min(fp.x1 - road.x1, road.x2 - fp.x2)
		check(
			sideClear >= 8.0 - 0.001,
			string.format("zone %d landmark is %.2f studs clear of the road edge", zone, sideClear)
		)
		local nest = ZoneArtCatalog.nestPoint(zone)
		local nestGap = ZoneArtCatalog.gapBetween(
			fp,
			{ x1 = nest.x - 4.4, x2 = nest.x + 4.4, z1 = nest.z - 4.4, z2 = nest.z + 4.4 }
		)
		check(nestGap >= 8.0, string.format("zone %d landmark is %.2f studs clear of the nest", zone, nestGap))
		local pack = ZoneArtCatalog.packPoint(zone)
		local packGap =
			ZoneArtCatalog.gapBetween(fp, { x1 = pack.x - 2, x2 = pack.x + 2, z1 = pack.z - 2, z2 = pack.z + 2 })
		check(packGap >= 8.0, string.format("zone %d landmark is %.2f studs clear of the buried pack", zone, packGap))
	end
	local portal = ZoneArtCatalog.find("landmark_p6")
	eq(portal.portal, true, "p6 landmark has the pulsing portal")
	local server = readExtracted("ServerScriptService.ZoneArtServer.luau")
	contains(server, 'model:FindFirstChild("PortalGlow", true)', "PortalGlow lookup")
	contains(server, "TweenService:Create(part, info, { Transparency = 0.45 })", "slow portal pulse tween")
	contains(server, "entry.glowParts", "glow parts")
end)

test("zone art: one sign, bin, bench and planter per zone clear of the lane, nest and pack", function()
	local titles = {
		[1] = "The Sound of Your Heart",
		[2] = "Lookism",
		[3] = "Wind Breaker",
		[4] = "Noblesse",
		[5] = "Tower of God",
		[6] = "Solo Leveling",
	}
	for zone = 1, 6 do
		eq(ZoneArtCatalog.ZoneTitles[zone], titles[zone], "zone title " .. zone)
		local sign = ZoneArtCatalog.find("zone_sign_p" .. zone)
		check(sign ~= nil, "zone_sign_p" .. zone)
		eq(sign.text, titles[zone], "sign text zone " .. zone)
		eq(sign.zone, zone, "sign zone")
		for _, kind in ipairs({ "bin", "bench", "planter" }) do
			check(ZoneArtCatalog.find(kind .. "_p" .. zone) ~= nil, kind .. "_p" .. zone .. " exists")
		end
		local road = ZoneArtCatalog.roadFootprint(zone)
		local nest = ZoneArtCatalog.nestPoint(zone)
		local pack = ZoneArtCatalog.packPoint(zone)
		for _, kind in ipairs({ "zone_sign", "bin", "bench", "planter" }) do
			local entry = ZoneArtCatalog.find(kind .. "_p" .. zone)
			local fp = ZoneArtCatalog.footprint(entry.x, entry.z, entry.width, entry.depth, entry.yaw)
			check(ZoneArtCatalog.gapBetween(fp, road) >= 1.0, entry.key .. " clear of the road")
			check(
				ZoneArtCatalog.gapBetween(
					fp,
					{ x1 = nest.x - 4.4, x2 = nest.x + 4.4, z1 = nest.z - 4.4, z2 = nest.z + 4.4 }
				) >= 2.0,
				entry.key .. " clear of the nest"
			)
			check(
				ZoneArtCatalog.gapBetween(fp, { x1 = pack.x - 2, x2 = pack.x + 2, z1 = pack.z - 2, z2 = pack.z + 2 })
					>= 2.0,
				entry.key .. " clear of the pack"
			)
			eq(entry.y, ZoneArtCatalog.LaneY, entry.key .. " on the lane floor")
			check(string.match(tostring(entry.assetId), "^%d+$") ~= nil, entry.key .. " asset id is numeric")
		end
		-- The zone sign stands at the lane entry, on the sidewalk beside the road, readable from the lane.
		local signFront = ZoneArtCatalog.frontVector(sign.yaw)
		check(math.abs(signFront.z) > 0.99, "zone sign faces along the lane")
	end
	local crate = ZoneArtCatalog.find("market_crate_stack")
	local board = ZoneArtCatalog.find("market_sandwich_board")
	local emblem = ZoneArtCatalog.find("safe_zone_emblem")
	check(crate ~= nil and crate.kind == "crate", "market crate stack exists")
	check(board ~= nil and board.kind == "board", "market sandwich board exists")
	check(emblem ~= nil and emblem.kind == "emblem", "safe zone emblem exists")
	check(crate.z > 460 and crate.z < 476, "crate stack near the market stalls")
	check(board.z > 460 and board.z < 476, "sandwich board near the market stalls")
	check(emblem.z >= 376 and emblem.z <= 392, "emblem at the base entrance")
	local placements = ZoneArtCatalog.placements()
	eq(
		#placements,
		33,
		"33 placements: 6 landmarks + 6 signs + 6 bins + 6 benches + 6 planters + crate + board + emblem"
	)
	local keySeen = {}
	for _, entry in ipairs(placements) do
		check(not keySeen[entry.key], "duplicate placement key " .. entry.key)
		keySeen[entry.key] = true
	end
end)

test("zone art: place has the 33 anchors, the old part-built landmarks are gone, glow and pulse are wired", function()
	local zoneArt = MapAdditions:FindFirstChild("ZoneArt")
	check(zoneArt ~= nil and zoneArt:IsA("Folder"), "MapAdditions.ZoneArt folder exists")
	local anchors = 0
	for _, d in ipairs(zoneArt:GetDescendants()) do
		if d:IsA("Model") then
			anchors += 1
			local key = d:GetAttribute("ArtKey")
			check(
				type(key) == "string" and ZoneArtCatalog.find(key) ~= nil,
				"anchor " .. tostring(key) .. " matches the catalog"
			)
			check(
				string.match(tostring(d:GetAttribute("AssetId")), "^%d+$") ~= nil,
				"anchor " .. tostring(key) .. " has an asset id"
			)
			check(
				d:GetAttribute("ArtX") == nil or type(d:GetAttribute("ArtX")) == "number",
				"anchor position attribute"
			)
		end
	end
	eq(anchors, 33, "33 anchor models in MapAdditions.ZoneArt")
	-- Old part-built landmark deco (Portal*, Tower*, Book*, Comic*, Mirror*, Spire*) is removed.
	local oldParts = 0
	local zones = MapAdditions:FindFirstChild("Zones")
	for zone = 1, 6 do
		local deco = zones and zones:FindFirstChild("ZoneDeco_p" .. zone)
		if deco then
			for _, c in ipairs(deco:GetChildren()) do
				if c:IsA("BasePart") then
					for _, prefix in ipairs({ "Portal", "Tower", "Book", "Comic", "Mirror", "Spire" }) do
						if string.sub(c.Name, 1, #prefix) == prefix then
							oldParts += 1
						end
					end
				end
			end
		end
	end
	eq(oldParts, 0, "old part-built landmark parts removed")
	check(
		place:FindFirstChild("ReplicatedStorage"):FindFirstChild("ZoneArtCatalog") ~= nil,
		"ReplicatedStorage.ZoneArtCatalog exists"
	)
	check(
		place:FindFirstChild("ServerScriptService"):FindFirstChild("ZoneArtServer") ~= nil,
		"ServerScriptService.ZoneArtServer exists"
	)
end)

-- ===== 4. Rebirth sign and prompts, helper stand prompts =====
test("signs: rebirth altar sign and prompt show 1,000 Speed and the helper prompts are not swapped", function()
	eq(GameConfig.RebirthSpeedRequired, 1000, "RebirthSpeedRequired")
	local altar = MapAdditions:FindFirstChild("RebirthAltar")
	check(altar ~= nil, "RebirthAltar exists")
	local subText, promptAction, promptObject = nil, nil, nil
	for _, d in ipairs(altar:GetDescendants()) do
		if d:IsA("TextLabel") and d.Name == "Sub" then
			subText = d.Text
		elseif d:IsA("ProximityPrompt") and d.Name == "RebirthAltarPrompt" then
			promptAction = d.ActionText
			promptObject = d.ObjectText
		end
	end
	check(type(subText) == "string", "AltarSign Sub label exists")
	contains(subText, "NEEDS 1,000 SPEED", "altar sign shows 1,000 Speed")
	check(string.find(subText, "500", 1, true) == nil, "altar sign no longer says 500")
	eq(promptAction, "Rebirth - needs 1,000 Speed", "rebirth prompt action")
	eq(promptObject, "Rebirth Altar", "rebirth prompt object")

	local helper = MapAdditions:FindFirstChild("HelperStand")
	check(helper ~= nil, "HelperStand exists")
	local prompts = 0
	for _, d in ipairs(helper:GetDescendants()) do
		if d:IsA("ProximityPrompt") and d.Name == "HelperStandPrompt" then
			prompts += 1
			eq(d.ActionText, "Hire or Upgrade", "helper prompt action is not swapped")
			eq(d.ObjectText, "Studio Assistants", "helper prompt object is not swapped")
		end
	end
	check(prompts >= 1, "helper stand prompts exist")

	local mapRevamp = fs.readFile("maprevamp/apply_maprevamp.luau")
	contains(mapRevamp, "NEEDS 1,000 SPEED", "apply_maprevamp sign text")
	check(string.find(mapRevamp, "NEEDS 500 SPEED", 1, true) == nil, "apply_maprevamp no longer has 500 Speed")
	contains(mapRevamp, 'd.ActionText = "Rebirth - needs 1,000 Speed"', "apply_maprevamp rebirth prompt")
	contains(mapRevamp, "fixPrompts()", "apply_maprevamp fixes prompts")
	local fixes = fs.readFile("wireart/apply_fixes.luau")
	contains(fixes, "Rebirth - needs 1,000 Speed", "apply_fixes rebirth prompt")
end)

-- ===== 5. Phone layout: prompts behind HUD, panels clear of jump, 44 px targets =====
local SCREENS = {
	{ name = "390x844", w = 390, h = 844 },
	{ name = "320x568", w = 320, h = 568 },
	{ name = "1024x768", w = 1024, h = 768 },
	{ name = "1920x1080", w = 1920, h = 1080 },
}

test("phone: hatch, treadmill and movement prompt layers stay behind the HUD", function()
	local hud = StarterGui:FindFirstChild("Hud")
	local hatch = StarterGui:FindFirstChild("HatchGui")
	local treadmill = StarterGui:FindFirstChild("TreadmillGui")
	local movement = StarterGui:FindFirstChild("MovementGui")
	check(hud ~= nil and hud:IsA("ScreenGui"), "Hud ScreenGui exists")
	check(hatch ~= nil and hatch:IsA("ScreenGui"), "HatchGui ScreenGui exists")
	check(treadmill ~= nil and treadmill:IsA("ScreenGui"), "TreadmillGui ScreenGui exists")
	check(movement ~= nil and movement:IsA("ScreenGui"), "MovementGui ScreenGui exists")
	check(hatch.DisplayOrder < hud.DisplayOrder, "HatchGui DisplayOrder is behind the HUD")
	check(treadmill.DisplayOrder < hud.DisplayOrder, "TreadmillGui DisplayOrder is behind the HUD")
	check(movement.DisplayOrder < hud.DisplayOrder, "MovementGui DisplayOrder is behind the HUD")
end)

test("phone: panels and the results panel clear Roblox's jump button on all four screens", function()
	for _, screen in ipairs(SCREENS) do
		local _, _, s = GuiTheme.virtualSize(screen.w, screen.h)
		local vw, vh = screen.w, screen.h
		local virtualW, virtualH = GuiTheme.virtualSize(vw, vh)
		local panelW, panelH = GuiTheme.panelSize(virtualW, virtualH)
		local safe = GuiLayout.safeBounds(vw, vh, { bottom = GuiLayout.JUMP_SIZE + GuiLayout.JUMP_MARGIN_BOTTOM })
		local r = GuiLayout.centerPanel(panelW * s, panelH * s, safe)
		local jump = GuiLayout.jumpZone(vw, vh)
		check(not GuiLayout.overlaps(r, jump), screen.name .. " panel clears the jump button")
		check(GuiLayout.contains({ x = 0, y = 0, w = vw, h = vh }, r), screen.name .. " panel stays on screen")
		check(r.y >= GuiLayout.TOP_BAR - 0.001, screen.name .. " panel starts below the top bar")
		check(r.h > 0 and r.w > 0, screen.name .. " panel has a positive size")
	end
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	contains(hud, 'require(ReplicatedStorage:WaitForChild("GuiLayout"))', "HudClient requires GuiLayout")
	contains(
		hud,
		"GuiLayout.safeBounds(vw, vh, { bottom = GuiLayout.JUMP_SIZE + GuiLayout.JUMP_MARGIN_BOTTOM })",
		"safe bounds with jump clearance"
	)
	contains(hud, "GuiLayout.centerPanel(panelW * hudScale, panelH * hudScale, safe)", "panel placed with centerPanel")
	contains(
		hud,
		"GuiLayout.centerPanel(resW * hudScale, resH * hudScale, safe)",
		"results panel placed with centerPanel"
	)
	check(fs.isFile(OUT_DIR .. "ReplicatedStorage.GuiLayout.luau"), "GuiLayout is in the place")
end)

test("phone: SpeedPlus, settings, close and UNITS HIDE / SELL are 44 px or larger", function()
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	contains(hud, "local plusSize = GuiLayout.touchTargetSize(32, hudScale)", "SpeedPlus touch target")
	contains(hud, "speedPlus.Size = UDim2.fromOffset(plusSize, plusSize)", "SpeedPlus resized")
	contains(hud, "local gearSize = GuiLayout.touchTargetSize(36, hudScale)", "settings gear touch target")
	contains(hud, "settingsButton.Size = UDim2.fromOffset(gearSize, gearSize)", "settings gear resized")
	contains(hud, "local closeSize = panelTouch(36)", "close button touch target")
	contains(hud, "closeButton.Size = UDim2.fromOffset(closeSize, closeSize)", "close button resized")
	contains(hud, "local btnH = panelTouch(30)", "UNITS HIDE / SELL touch target")
	contains(hud, '"HideBtn"', "HIDE button exists")
	contains(hud, '"SellBtn"', "SELL button exists")
	for _, screen in ipairs(SCREENS) do
		local _, _, s = GuiTheme.virtualSize(screen.w, screen.h)
		for _, design in ipairs({ 32, 36, 30 }) do
			local size = GuiLayout.touchTargetSize(design, s)
			check(size >= design, screen.name .. " target never shrinks (" .. design .. ")")
			check(
				size * s >= 44 - 0.001,
				string.format("%s target %d renders at %.1f px", screen.name, design, size * s)
			)
		end
	end
end)

-- ===== Summary =====
local total = passed + failed
print()
print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, total))
if failed > 0 then
	for _, line in ipairs(failures) do
		print("  FAILED: " .. line)
	end
	process.exit(1)
end
