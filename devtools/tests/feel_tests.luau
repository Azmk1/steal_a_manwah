-- feel_tests.luau: tests for the 0.42.0 feel pass (FeelLogic + feel wiring in the exported scripts).
-- Loads the exported modules from extracted/ in a sandbox so the tests check the scripts in Place1.rbxl.
-- Run from devtools/:  lune run tests/feel_tests.luau

local fs = require("@lune/fs")
local process = require("@lune/process")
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

local function readExtracted(name)
	return fs.readFile(OUT_DIR .. name)
end

local passed = 0
local failed = 0
local failures = {}

local function test(name, fn)
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS " .. name)
	else
		failed += 1
		table.insert(failures, name .. ": " .. tostring(err))
		print("FAIL " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual, expected, label)
	if actual ~= expected then
		error((label or "value") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual), 2)
	end
end

local function truthy(value, label)
	if not value then
		error((label or "value") .. ": expected truthy, got " .. tostring(value), 2)
	end
end

local function contains(haystack, needle, label)
	if string.find(haystack, needle, 1, true) == nil then
		error((label or "source") .. ": missing '" .. needle .. "'", 2)
	end
end

local function countOf(haystack, needle)
	local count = 0
	local start = 1
	while true do
		local a, b = string.find(haystack, needle, start, true)
		if not a then
			break
		end
		count += 1
		start = b + 1
	end
	return count
end

local function jsonFile(path)
	local ok, data = pcall(function()
		return serde.decode("json", fs.readFile(path))
	end)
	if not ok then
		error("Could not read " .. path .. ": " .. tostring(data))
	end
	return data
end

local FeelLogic = loadModule(OUT_DIR .. "ReplicatedStorage.FeelLogic.luau", sandbox({}))

-- Loaded modules for id checks.
local GameConfig = loadModule(
	OUT_DIR .. "ReplicatedStorage.GameConfig.luau",
	sandbox({
		Color3 = {
			fromRGB = function(r, g, b)
				return { r, g, b }
			end,
		},
	})
)
local SlowModeLogic = loadModule(OUT_DIR .. "ReplicatedStorage.SlowModeLogic.luau", sandbox({}))

-- ===== Moments and durations =====
test("feel: all twelve moments exist and match docs/FEEL.md durations", function()
	local expected = {
		guardian_spots = 1.4,
		chase_start = 1.1,
		near_catch = 0.8,
		caught_card = 1.6,
		caught_pack = 1.2,
		chase_safe = 1.4,
		hatch_start = 1.0,
		hatch_lands = 1.2,
		hatch_rare_lands = 1.6,
		gate_open = 1.2,
		rebirth = 1.8,
		pack_open = 1.2,
	}
	eq(#FeelLogic.Order, 12, "moment count")
	for _, id in ipairs(FeelLogic.Order) do
		local def = FeelLogic.Moments[id]
		truthy(def, "moment " .. id)
		eq(def.duration, expected[id], id .. " duration")
		truthy(def.edgeSeconds > 0 and def.edgeSeconds <= def.duration, id .. " edge inside duration")
		truthy(def.banner ~= nil and def.banner ~= "", id .. " banner text")
		truthy(def.color ~= nil, id .. " colour")
	end
end)

test("feel: docs/FEEL.md names every moment banner and duration", function()
	local doc = fs.readFile("../docs/FEEL.md")
	for _, id in ipairs(FeelLogic.Order) do
		local def = FeelLogic.Moments[id]
		if id == "hatch_rare_lands" then
			contains(doc, "<RARITY> HATCH! · <card name>", "FEEL.md banner " .. id)
		else
			contains(doc, def.banner, "FEEL.md banner " .. id)
		end
		contains(doc, id, "FEEL.md moment id " .. id)
	end
	contains(doc, "8.0 degrees", "FEEL.md shake per second cap")
	contains(doc, "4.0 degrees", "FEEL.md shake per event cap")
	contains(doc, "SLOW MODE", "FEEL.md slow mode section")
end)

test("feel: near_catch plays the whoosh, 0.113.0 stage 3", function()
	eq(#FeelLogic.MomentSounds.near_catch, 1, "near_catch sounds")
	eq(FeelLogic.MomentSounds.near_catch[1], "whoosh", "near_catch sound slot")
	eq(#FeelLogic.Moments.near_catch.sounds, 1, "near_catch moment sounds")
	eq(FeelLogic.Moments.near_catch.sounds[1], "whoosh", "near_catch moment slot")
end)

-- ===== Sound ids =====
local audioV1 = jsonFile("../audio/asset_ids.json")
local audioV2 = jsonFile("../audio/asset_ids_v2.json")
local hatchAssets = jsonFile("../hatch/asset_ids.json")
local vfxIds = jsonFile("../vfxkit/asset_ids.json")

local soundIdBySlot = {}
for slot, id in pairs(audioV1.musicLoops or {}) do
	soundIdBySlot[slot] = id
end
for slot, id in pairs(audioV1.oneShots or {}) do
	soundIdBySlot[slot] = id
end
for slot, id in pairs(audioV2.musicLoops or {}) do
	soundIdBySlot[slot] = id
end
for slot, id in pairs(audioV2.stingers or {}) do
	soundIdBySlot[slot] = id
end
for slot, id in pairs(audioV2.gameplay or {}) do
	soundIdBySlot[slot] = id
end
for slot, id in pairs(audioV2.jingles or {}) do
	soundIdBySlot[slot] = id
end
soundIdBySlot["Hatch.Burst"] = hatchAssets.assets.burst.rbxAssetId
soundIdBySlot["Hatch.Appear"] = hatchAssets.assets.character_appear.rbxAssetId
soundIdBySlot.RebirthSound = GameConfig.RebirthSound

test("feel: every moment sound slot resolves to an uploaded audio id", function()
	for _, id in ipairs(FeelLogic.Order) do
		local slots = FeelLogic.MomentSounds[id]
		truthy(slots ~= nil, id .. " sound slots")
		local def = FeelLogic.Moments[id]
		eq(#def.sounds, #slots, id .. " sounds mirror MomentSounds")
		for i, slot in ipairs(slots) do
			eq(def.sounds[i], slot, id .. " sound order")
			local assetId = soundIdBySlot[slot]
			-- 0.45.0: the legacy RebirthSound id was removed; the allow-listed v2 "rebirth" cue plays instead.
			if slot == "RebirthSound" and assetId == "" then
				continue
			end
			truthy(assetId ~= nil and string.sub(assetId, 1, 13) == "rbxassetid://", id .. " sound " .. slot)
		end
	end
end)

test("feel: wired sound ids match audio files (v1, v2, hatch kit)", function()
	local wired = {
		guardian_alarm = "rbxassetid://135109421614413",
		guardian_growl = "rbxassetid://115947976559526",
		whoosh = "rbxassetid://114293279859922",
		card_lost = "rbxassetid://82976269865078",
		pack_land = "rbxassetid://80925751424332",
		hatch_rare = "rbxassetid://108316443233782",
		hatch_epic = "rbxassetid://126341345083039",
		hatch_legendary = "rbxassetid://73938070713857",
		mythic_victory = "rbxassetid://96998423263907",
		zone_gate_open = "rbxassetid://105854041508846",
		rebirth = "rbxassetid://123094375600858",
		pack_open_loop = "rbxassetid://125586466564693",
		ui_open = "rbxassetid://73643115087318",
	}
	for slot, id in pairs(wired) do
		eq(soundIdBySlot[slot], id, "audio file id " .. slot)
	end
	eq(soundIdBySlot["Hatch.Burst"], "rbxassetid://128683805480339", "hatch burst id")
	eq(soundIdBySlot["Hatch.Appear"], "rbxassetid://103634509110748", "hatch appear id")
	eq(soundIdBySlot.RebirthSound, "", "legacy rebirth sound removed (v2 rebirth cue plays)")
end)

-- ===== VFX ids =====
test("feel: vfx ids are Approved in vfxkit/asset_ids.json", function()
	local textures = vfxIds.textures
	for name, entry in pairs(FeelLogic.VfxAssets) do
		local recorded = textures[name]
		truthy(recorded, "vfx texture " .. name)
		eq(recorded.rbxassetid, entry.assetId, name .. " asset id")
		eq(recorded.moderationState, "Approved", name .. " moderation")
		eq(recorded.kind or entry.kind, entry.kind, name .. " kind")
	end
	for _, id in ipairs(FeelLogic.Order) do
		local vfx = FeelLogic.Moments[id].vfx
		if vfx then
			if vfx.kind == "VfxV81" then
				local path = "vfxv81/effects/" .. vfx.name .. ".luau"
				truthy(fs.isFile(path), id .. " VfxV81 module exists: " .. vfx.name)
				local chunk = loadstring(fs.readFile(path), "@" .. path)
				truthy(chunk ~= nil, id .. " VfxV81 module compiles")
				local effect = chunk()
				eq(effect.id, vfx.name, id .. " VfxV81 id")
				eq(effect.slowMode, false, id .. " VfxV81 normal play flag")
				local recorded = textures[effect.texture]
				truthy(recorded, id .. " VfxV81 texture in vfxkit: " .. tostring(effect.texture))
				eq(effect.assetId, recorded.rbxassetid, id .. " VfxV81 asset id")
				eq(recorded.moderationState, "Approved", id .. " VfxV81 moderation")
			else
				truthy(FeelLogic.VfxAssets[vfx.name], id .. " vfx in asset table")
				eq(vfx.assetId, FeelLogic.VfxAssets[vfx.name].assetId, id .. " vfx id")
			end
		end
	end
end)

-- ===== Fires once, no stacking =====
test("feel: claim fires a moment once and ignores re-triggers while active", function()
	local lastTimes = {}
	for _, id in ipairs(FeelLogic.Order) do
		local def = FeelLogic.Moments[id]
		eq(FeelLogic.claim(lastTimes, id, 100), true, id .. " first fire")
		eq(FeelLogic.claim(lastTimes, id, 100.2), false, id .. " same moment again")
		eq(FeelLogic.claim(lastTimes, id, 100 + def.duration - 0.01), false, id .. " inside duration")
		eq(FeelLogic.claim(lastTimes, id, 100 + def.duration + 0.01), true, id .. " after duration")
	end
	eq(FeelLogic.claim(lastTimes, "unknown_moment", 5), false, "unknown moment")
	eq(FeelLogic.claim(lastTimes, "guardian_spots", 0 / 0), false, "NaN time")
	eq(FeelLogic.claim(lastTimes, 5, 1), false, "non-string moment")
end)

test("feel: effectsFor returns one banner, one edge, one tint, one shake (no stacks)", function()
	for _, id in ipairs(FeelLogic.Order) do
		local fx = FeelLogic.effectsFor(id, false, nil)
		truthy(fx, id .. " effects")
		truthy(type(fx.banner) == "string" and fx.banner ~= "", id .. " banner")
		truthy(fx.edge ~= nil and type(fx.edge) == "table", id .. " edge")
		truthy(type(fx.duration) == "number", id .. " duration")
		if fx.tint ~= nil then
			truthy(type(fx.tint) == "table", id .. " tint table")
		end
		if fx.shake ~= nil then
			truthy(type(fx.shake) == "table", id .. " shake table")
		end
	end
end)

test("feel: controller keeps one of each overlay (source check)", function()
	local src = readExtracted("ReplicatedStorage.FeelController.luau")
	contains(src, "local activeEdge: ActiveEdge? = nil", "one edge slot")
	contains(src, "local activeTint: ActiveTint? = nil", "one tint slot")
	contains(src, "local activeBanner: ActiveBanner? = nil", "one banner slot")
	contains(src, "local activeShake: ActiveShake? = nil", "one shake slot")
	contains(src, "if not FeelLogic.claim(lastTimes, momentId, now) then", "claim gate")
	eq(countOf(src, 'Instance.new("Frame")') >= 1, true, "plain UI frames")
	contains(src, "bannerText.Text = FeelLogic.bannerText(momentId, payload)", "one banner label updated in place")
end)

test("feel: server sends each moment once per event", function()
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	eq(countOf(gs, 'feelCue(player, "guardian_spots"'), 2, "guardian_spots in take and card take")
	eq(countOf(gs, 'feelCue(p, "chase_start"'), 1, "chase_start on waking->chasing")
	eq(countOf(gs, 'feelCue(p, "near_catch"'), 1, "near_catch once")
	eq(countOf(gs, 'feelCue(player, "caught_card"'), 1, "caught_card once")
	eq(countOf(gs, 'feelCue(player, "caught_pack"'), 1, "caught_pack once")
	contains(gs, "g.nearCatchSent = true", "near catch guard set")
	contains(
		gs,
		"if not g.nearCatchSent and catchDistance <= FeelLogic.NearCatchDistance then",
		"near catch guard check"
	)
	contains(gs, "g.nearCatchSent = false", "near catch reset")

	local hs = readExtracted("ServerScriptService.HatchServer.luau")
	eq(countOf(hs, 'feelCue(player, "hatch_start"'), 1, "hatch_start once")
	eq(countOf(hs, 'feelCue(player, "hatch_lands"'), 1, "hatch_lands once")
	eq(countOf(hs, 'feelCue(player, "hatch_rare_lands"'), 1, "hatch_rare_lands once")
	contains(hs, 'audioCue(player, "pack_land")', "hatch start sound")
	contains(hs, "seconds = hatchSeconds", "hatch_start carries the real hatch seconds")

	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	eq(countOf(hud, 'FeelController.trigger("pack_open"'), 1, "pack_open trigger once")

	local runner = readExtracted("StarterPlayer.StarterPlayerScripts.FeelRunner.luau")
	contains(runner, 'name == "feel"', "feel cue channel")
	contains(runner, 'name == "zone_gate_open"', "gate open cue")
	contains(runner, 'name == "rebirth"', "rebirth cue")
end)

test("feel: banner text formatting", function()
	eq(FeelLogic.bannerText("guardian_spots", {}), "Watch out — guardian!", "guardian banner")
	eq(FeelLogic.bannerText("hatch_start", { seconds = 4 }), "Hatching · 4s", "hatch start banner shows 4 s")
	eq(FeelLogic.bannerText("hatch_start", { seconds = 30 }), "Hatching · 30s", "hatch start banner shows real seconds")
	eq(FeelLogic.bannerText("hatch_start", {}), "Hatching", "hatch start banner without seconds")
	eq(FeelLogic.bannerText("hatch_lands", { name = "Lookism" }), "Hatched · Lookism", "hatch lands banner")
	eq(
		FeelLogic.bannerText("hatch_rare_lands", { rarity = "Epic", name = "Noblesse" }),
		"EPIC HATCH! · Noblesse",
		"rare hatch banner"
	)
	eq(FeelLogic.bannerText("gate_open", { zone = "Newsstand Alley" }), "Zone open · Newsstand Alley", "gate banner")
	eq(FeelLogic.bannerText("rebirth", { multiplier = 1.25 }), "Rebirth · ×1.25", "rebirth banner")
	eq(FeelLogic.bannerText("pack_open", { rarity = "Common" }), "Pack opened", "common pack banner")
	eq(FeelLogic.bannerText("pack_open", { rarity = "Legendary" }), "LEGENDARY PACK!", "rare pack banner")
end)

test("feel: best rarity picks the highest card in a pack", function()
	eq(FeelLogic.bestRarity({ { rarity = "Common" }, { rarity = "Rare" } }), "Rare", "rare best")
	eq(FeelLogic.bestRarity({ { rarity = "Rare" }, { rarity = "Mythic" } }), "Mythic", "mythic best")
	eq(FeelLogic.bestRarity({ { rarity = "Common" } }), "Common", "common best")
	eq(FeelLogic.bestRarity(nil), "Common", "nil safe")
end)

test("feel: rarity colours follow the palette", function()
	eq(FeelLogic.rarityColor("Rare"), "#1e90ff", "Rare blue")
	eq(FeelLogic.rarityColor("Epic"), "#a855f7", "Epic purple")
	eq(FeelLogic.rarityColor("Legendary"), "#ffb627", "Legendary gold")
	eq(FeelLogic.rarityColor("Mythic"), "#ff465a", "Mythic red")
	eq(FeelLogic.colorFor("hatch_rare_lands", "Mythic"), "#ff465a", "rare hatch colour by rarity")
	eq(FeelLogic.colorFor("hatch_lands", "Mythic"), "#00d4ff", "common hatch stays cyan")
	eq(FeelLogic.colorFor("guardian_spots", "Mythic"), "#ff465a", "warning red")
end)

test("feel: rare hatch colour and tint follow the card rarity", function()
	local fx = FeelLogic.effectsFor("hatch_rare_lands", false, "Epic")
	eq(fx.edge.color, "#a855f7", "epic edge")
	eq(fx.tint.color, "#a855f7", "epic tint")
	eq(fx.vfx.name, "rare_flare_v81", "rare hatch flare vfx")
	eq(fx.vfx.kind, "VfxV81", "rare hatch vfx kind")
	local packFx = FeelLogic.effectsFor("pack_open", false, "Rare")
	eq(packFx.edge.color, "#1e90ff", "rare pack edge")
	eq(packFx.sheen, true, "rare pack sheen")
	eq(packFx.flashes, 3, "rare pack edge + tint + sheen")
	local commonPack = FeelLogic.effectsFor("pack_open", false, "Common")
	eq(commonPack.sheen, false, "common pack has no rarity sheen")
end)

-- ===== Shake caps =====
test("feel: every moment respects the per-event shake caps", function()
	for _, id in ipairs(FeelLogic.Order) do
		local def = FeelLogic.Moments[id]
		if def.shake then
			truthy(def.shake.degrees <= FeelLogic.ShakeMaxDegrees, id .. " degrees cap")
			truthy(def.shake.seconds <= FeelLogic.ShakeMaxSeconds, id .. " seconds cap")
			local fx = FeelLogic.effectsFor(id, false)
			truthy(fx.shake ~= nil, id .. " shake present")
			truthy(fx.shake.degrees <= 4.0, id .. " effective degrees cap")
			truthy(fx.shake.seconds <= 0.35, id .. " effective seconds cap")
		end
	end
	eq(FeelLogic.ShakeMaxDegrees, 4.0, "max degrees")
	eq(FeelLogic.ShakeMaxSeconds, 0.35, "max seconds")
end)

test("feel: shake per-second cap holds under rapid triggers", function()
	local state = { windowStart = -10, used = 0 }
	local plan1 = FeelLogic.planShake(state, "caught_card", 10.0, false)
	truthy(plan1 ~= nil, "first shake allowed")
	eq(plan1.degrees, 4.0, "first shake 4 deg")
	local plan2 = FeelLogic.planShake(state, "caught_card", 10.05, false)
	truthy(plan2 ~= nil, "second shake takes remaining budget")
	eq(plan2.degrees, 4.0, "second shake 4 deg (8 total)")
	local plan3 = FeelLogic.planShake(state, "caught_card", 10.1, false)
	eq(plan3, nil, "third shake capped to zero inside 1 s")
	local plan4 = FeelLogic.planShake(state, "near_catch", 10.2, false)
	eq(plan4, nil, "different moment also capped")
	local plan5 = FeelLogic.planShake(state, "caught_card", 11.05, false)
	truthy(plan5 ~= nil, "new window resets budget")
	truthy(plan5.degrees <= FeelLogic.ShakeMaxDegreesPerSecond, "within per-second cap")
	-- Sum over the first window never passes 8 deg.
	truthy(plan1.degrees + plan2.degrees <= FeelLogic.ShakeMaxDegreesPerSecond + 1e-6, "window budget")
end)

test("feel: shake angles stay inside the peak and end at zero", function()
	for _, id in ipairs(FeelLogic.Order) do
		local def = FeelLogic.Moments[id]
		if def.shake then
			local peak = def.shake.degrees
			local sec = def.shake.seconds
			for step = 0, 20 do
				local t = (step / 20) * sec
				local x, y = FeelLogic.shakeAngles(peak, sec, t)
				truthy(math.abs(x) <= peak + 1e-6, id .. " x bound")
				truthy(math.abs(y) <= peak + 1e-6, id .. " y bound")
			end
			local ex, ey = FeelLogic.shakeAngles(peak, sec, sec + 0.01)
			eq(ex, 0, id .. " x ends")
			eq(ey, 0, id .. " y ends")
		end
	end
	local cx, cy = FeelLogic.shakeAngles(50, 5, 0.05)
	truthy(math.abs(cx) <= FeelLogic.ShakeMaxDegrees, "degrees clamped")
	local _, _ = cy, nil
end)

-- ===== SLOW MODE =====
test("feel: SLOW MODE disables shake, VFX, tint and sheen; keeps banner and one flash", function()
	for _, id in ipairs(FeelLogic.Order) do
		local fx = FeelLogic.effectsFor(id, true, "Mythic")
		truthy(fx ~= nil, id .. " slow effects")
		eq(fx.slow, true, id .. " slow flag")
		eq(fx.shake, nil, id .. " no shake in slow mode")
		eq(fx.vfx, nil, id .. " no particle/beam vfx in slow mode")
		eq(fx.tint, nil, id .. " no tint flash in slow mode")
		eq(fx.sheen, false, id .. " no sheen in slow mode")
		truthy(fx.edge ~= nil, id .. " edge pulse kept")
		truthy(fx.banner ~= nil and fx.banner ~= "", id .. " banner kept")
		truthy(fx.flashes <= 1, id .. " at most one flash")
		eq(fx.flashes, 1, id .. " exactly one flash")
		local state = { windowStart = -10, used = 0 }
		eq(FeelLogic.planShake(state, id, 1, true), nil, id .. " no shake plan in slow mode")
	end
end)

test("feel: full quality keeps the documented VFX and shake", function()
	local spots = FeelLogic.effectsFor("guardian_spots", false)
	eq(spots.vfx.name, "guardian_wake_smoke_v81", "guardian wake smoke")
	eq(spots.vfx.kind, "VfxV81", "guardian wake vfx kind")
	local caught = FeelLogic.effectsFor("caught_card", false)
	eq(caught.vfx.name, "guardian_catch_snatch_v81", "guardian catch snatch")
	eq(caught.vfx.kind, "VfxV81", "guardian catch vfx kind")
	truthy(spots.shake ~= nil and spots.shake.degrees == 2.2, "guardian spot shake")
	local gate = FeelLogic.effectsFor("gate_open", false)
	eq(gate.vfx.name, "gate_flash", "gate flash beam")
	eq(gate.vfx.kind, "Beam", "gate vfx kind")
	local rebirth = FeelLogic.effectsFor("rebirth", false)
	eq(rebirth.vfx.name, "ripple_ring", "rebirth ripple")
	eq(rebirth.edge.color, "#a855f7", "rebirth purple edge")
	local hatch = FeelLogic.effectsFor("hatch_lands", false)
	eq(hatch.vfx, nil, "common hatch adds no emitter")
end)

test("feel: SLOW MODE never changes walk speed", function()
	eq(GameConfig.WalkSpeed, 16, "base walk speed unchanged")
	eq(SlowModeLogic.walkSpeed(16, true), 16, "slow mode on walk speed")
	eq(SlowModeLogic.walkSpeed(16, false), 16, "slow mode off walk speed")
	eq(SlowModeLogic.walkSpeed(12.8, true), 12.8, "carry slow walk speed")
	local logic = readExtracted("ReplicatedStorage.FeelLogic.luau")
	local controller = readExtracted("ReplicatedStorage.FeelController.luau")
	local runner = readExtracted("StarterPlayer.StarterPlayerScripts.FeelRunner.luau")
	for name, src in pairs({ FeelLogic = logic, FeelController = controller, FeelRunner = runner }) do
		eq(string.find(src, "WalkSpeed%s*=") ~= nil, false, name .. " no WalkSpeed write")
		eq(string.find(src, "%.WalkSpeed") ~= nil, false, name .. " no WalkSpeed read")
		eq(string.find(src, "Humanoid%.") ~= nil, false, name .. " no Humanoid method calls")
	end
end)

test("feel: controller source gates heavy parts behind SLOW MODE", function()
	local src = readExtracted("ReplicatedStorage.FeelController.luau")
	contains(src, 'local slow = player:GetAttribute("SlowMode") == true', "reads slow attribute")
	contains(src, "if effects.vfx and not slow then", "vfx gated by slow mode")
	contains(src, "if effects.sheen and not slow then", "sheen gated by slow mode")
	contains(src, "if effects.tint and not slow then", "tint gated by slow mode")
	contains(src, "FeelLogic.planShake(shakeState, momentId, now, slow)", "shake gated by slow mode")
	contains(src, "Enum.RenderPriority.Camera.Value + 1", "camera priority")
	contains(src, 'RunService:UnbindFromRenderStep("FeelShake")', "shake unbind")
	contains(src, 'player:GetAttribute("SlowMode") == true', "slow mode check")
	contains(src, "spawnParticleVfx", "particle emitter path")
	contains(src, "spawnBeamVfx", "beam path")
end)

test("feel: no new animation, model or paid-item changes in the feel scripts", function()
	local logic = readExtracted("ReplicatedStorage.FeelLogic.luau")
	local controller = readExtracted("ReplicatedStorage.FeelController.luau")
	for name, src in pairs({ FeelLogic = logic, FeelController = controller }) do
		eq(string.find(src, "LoadAnimation", 1, true) ~= nil, false, name .. " no animation changes")
		eq(string.find(src, "DeveloperProduct", 1, true) ~= nil, false, name .. " no paid product")
		eq(string.find(src, "GamePass", 1, true) ~= nil, false, name .. " no game pass")
	end
	eq(GameConfig.Version, "0.125.0", "version label")
end)

test("feel: 0.42.0 marker and scripts are in the place export", function()
	local runner = readExtracted("StarterPlayer.StarterPlayerScripts.FeelRunner.luau")
	contains(runner, "FeelController", "runner requires controller")
	local controller = readExtracted("ReplicatedStorage.FeelController.luau")
	contains(controller, "FeelLogic", "controller requires logic")
end)


-- ===== 0.113.0 Guardian Chase stages 1 to 5 =====
test("guardian chase 0.113.0 stage 1: honest catch copy and first-pack warning", function()
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	contains(gs, 'notify(player, "Caught! Pack back on its stand.")', "honest pack catch toast")
	contains(gs, 'notify(player, "Caught! Card lost.")', "honest card catch toast")
	truthy(string.find(gs, "Caught! Pack returned", 1, true) == nil, "old ambiguous pack copy removed")
	-- 0.121.0 stage 1: the free first stand pack is calm: no warning, no alarm and no wake.
	truthy(string.find(gs, 'The guardian wakes when you take a pack. SPRINT to the Safe Zone!', 1, true) == nil, "old first-pack warning removed")
	truthy(string.find(gs, "firstPackWarned", 1, true) == nil, "old warning table removed")
	contains(gs, "if not freeFirstPack then", "guardian wake is skipped for the free first pack")
	contains(gs, "local freeFirstPack = GameLogic.isFreeFirstPack(data)", "free first pack check")
	eq(FeelLogic.Moments.caught_pack.banner, "Caught — pack back on its stand.", "honest pack banner")
	eq(FeelLogic.Moments.caught_card.banner, "Caught — card lost.", "card banner unchanged")
	eq(GameConfig.Version, "0.125.0", "version label")
end)

test("guardian chase 0.121.0 stage 2: real 1.5 s stand wake, 0.5 s buried card, split alarm and growl", function()
	eq(GameConfig.GuardianWakeSeconds, 1.5, "stand-pack wake 1.5 s")
	eq(GameConfig.GuardianCardWakeSeconds, 0.5, "buried-card wake 0.5 s")
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	contains(gs, "g.wakeAt = os.clock() + GameConfig.GuardianWakeSeconds", "stand-pack wake uses 1.5 s")
	contains(gs, "g.wakeAt = os.clock() + (GameConfig.GuardianCardWakeSeconds or 0.5)", "card wake uses 0.5 s")
	contains(gs, "g.wakeFromCard = false", "stand pack can chase before the wake clip ends")
	contains(gs, "g.wakeFromCard = true", "buried card records its source")
	contains(gs, "if now >= g.wakeAt then", "both sources start at their own timer without waiting for the wake clip")
	eq(countOf(gs, 'audioCueAll("guardian_alarm", g.pos)'), 2, "alarm once on take and once on card take")
	eq(countOf(gs, 'audioCueAll("guardian_growl"'), 0, "no growl in the wake call")
	eq(countOf(gs, 'audioCue(p, "guardian_growl", g.pos)'), 3, "growl on chase start, overdrive and the buried last stretch")
	contains(gs, 'feelCue(p, "chase_start", { position = g.pos })', "chase_start cue")
	truthy(countOf(gs, 'audioCue(p, "guardian_growl", g.pos)') == 3, "growl plays on chase start, overdrive and Z 340")
	eq(#FeelLogic.MomentSounds.guardian_spots, 1, "wake sound list one cue")
	eq(FeelLogic.MomentSounds.guardian_spots[1], "guardian_alarm", "wake plays alarm")
	eq(#FeelLogic.MomentSounds.chase_start, 1, "chase start sound list one cue")
	eq(FeelLogic.MomentSounds.chase_start[1], "guardian_growl", "chase start plays growl")
end)

test("guardian chase 0.113.0 stage 3: sticky banner, ring pulse, accelerating stomp and near-catch whoosh", function()
	eq(FeelLogic.Moments.chase_start.banner, "RUN TO THE SAFE ZONE!", "sticky banner text")
	eq(FeelLogic.Moments.chase_start.sticky, true, "chase_start is sticky")
	eq(GameConfig.GuardianChaseRingSeconds, 1.5, "ring pulse every 1.5 s")
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	contains(gs, 'effect = "guardian_wake_ring_v81"', "red ring pulse uses existing ring")
	contains(gs, "g.nextRingAt = now + GameConfig.GuardianChaseRingSeconds", "ring pulse timer")
	contains(gs, "g.nextStompAt = now + FeelLogic.stompInterval(catchDistance)", "stomp timer speeds up")
	eq(countOf(gs, 'audioCue(p, "land", g.pos)'), 1, "stomp uses existing land sound")
	eq(countOf(gs, 'audioCue(p, "whoosh", g.pos)'), 1, "whoosh on near catch")
	truthy(string.find(gs, 'audioCue(p, "whoosh")\n', 1, true) == nil, "whoosh removed from chase start")
	contains(gs, 'audioCue(p, "chase_end")', "chase end cue clears sticky banner")
	local fc = readExtracted("ReplicatedStorage.FeelController.luau")
	contains(fc, "function FeelController.clearBanner()", "sticky banner clear API")
	contains(fc, "if isSticky or not stickyBanner then", "non-sticky banner never replaces the sticky chase banner")
	local runner = readExtracted("StarterPlayer.StarterPlayerScripts.FeelRunner.luau")
	contains(runner, 'elseif name == "chase_end" then', "runner handles chase_end")
	contains(runner, "FeelController.clearBanner()", "runner clears sticky banner")
	eq(FeelLogic.StompBaseSeconds, 0.5, "stomp base 0.5 s")
	eq(FeelLogic.StompMinSeconds, 0.25, "stomp floor 0.25 s")
	truthy(math.abs(FeelLogic.stompInterval(20) - 0.5) < 1e-9, "stomp 0.5 s far")
	truthy(math.abs(FeelLogic.stompInterval(100) - 0.5) < 1e-9, "stomp 0.5 s beyond far")
	truthy(math.abs(FeelLogic.stompInterval(8) - 0.25) < 1e-9, "stomp 0.25 s near")
	truthy(math.abs(FeelLogic.stompInterval(0) - 0.25) < 1e-9, "stomp 0.25 s at catch")
	truthy(math.abs(FeelLogic.stompInterval(14) - 0.375) < 1e-9, "stomp linear between")
	truthy(math.abs(FeelLogic.stompInterval(0 / 0) - 0.5) < 1e-9, "stomp NaN uses base")
	eq(FeelLogic.MomentSounds.near_catch[1], "whoosh", "near catch whoosh slot")
end)

test("guardian chase 0.113.0 stage 4: safe cue and +10 coins at Z 380 after a real escaped chase, no saved flag", function()
	eq(GameConfig.GuardianEscapeCoins, 10, "escape reward 10 coins")
	eq(GameConfig.SafeZoneZ, 380, "pay line is Z 380")
	eq(FeelLogic.Moments.chase_safe.banner, "Safe! The guardian stopped.", "safe banner")
	eq(FeelLogic.Moments.chase_safe.sounds[1], "coin", "safe cue sound")
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	contains(gs, "guardianEscaped[p] = true", "real chase sets the transient escape flag")
	contains(gs, "local wasRealChase = g.state == \"chasing\" or g.state == \"overdrive\"", "only a real chase counts")
	contains(gs, "if guardianEscaped[player] == true and hrp.Position.Z >= GameConfig.SafeZoneZ then", "paid at Z 380")
	contains(gs, "local reward = GameConfig.GuardianEscapeCoins", "reward from config")
	contains(gs, "data.coins = GameLogic.addCoins(data.coins, reward)", "clamped coin add")
	contains(gs, 'notify(player, "Safe! The guardian stopped. +" .. tostring(reward) .. " coins")', "safe notice with reward")
	contains(gs, 'feelCue(player, "chase_safe", {})', "safe feel cue")
	contains(gs, 'audioCue(player, "coin")', "safe coin cue")
	contains(gs, "guardianEscaped[player] = nil", "escape flag cleared on payout, catch and leave")
	contains(gs, 'saveData(player, { critical = true, reason = "guardian_escape" })', "reward saved through existing path")
	truthy(string.find(gs, "escapedChase", 1, true) == nil, "no new saved field")
	local sl = readExtracted("ReplicatedStorage.SaveLogic.luau")
	truthy(string.find(sl, "guardianEscaped", 1, true) == nil, "SaveLogic has no escape flag field")
end)

test("guardian chase 0.113.0 stage 5: 0.6 s hold before respawn", function()
	eq(GameConfig.GuardianCatchHoldSeconds, 0.6, "catch hold 0.6 s")
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	contains(gs, "local hold = GameConfig.GuardianCatchHoldSeconds or 0.6", "hold read from config")
	contains(gs, "g.catchUntil = os.clock() + math.max(AnimCatalog and AnimCatalog.length(\"guardian_catch_v81\") or 0.6, hold)", "catch state holds at least 0.6 s")
	local at = string.find(gs, "local function guardianCatch(g, player)", 1, true)
	truthy(at ~= nil, "guardianCatch exists")
	local body = string.sub(gs, at :: number, (at :: number) + 2600)
	local waitAt = string.find(body, "task.wait(hold)", 1, true)
	local loadAt = string.find(body, "player:LoadCharacter()", 1, true)
	truthy(waitAt ~= nil and loadAt ~= nil and waitAt < loadAt, "respawn waits the 0.6 s hold before LoadCharacter")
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
