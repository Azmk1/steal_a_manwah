-- propinsert_tests.luau: tests for the prop kit models (manifest completeness, treadmill tier choice,
-- board text formatting, fallback path) and the place wiring of PropServer / PropClient / TreadmillServer /
-- TreadmillClient / GameServer.
-- Loads the exported modules from extracted/ in a sandbox, like run_tests.luau, so the tests check
-- the scripts that are inside Place1.rbxl. Also cross-checks asset_ids.json and propkit/ServerStorage/.
-- Run from devtools/:  lune run tests/propinsert_tests.luau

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

local passed, failed = 0, 0
local failures = {}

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

local function eq(actual, expected, label)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", label, tostring(expected), tostring(actual)), 2)
	end
end

local function check(cond, label)
	if not cond then
		error(label, 2)
	end
end

local function join(list)
	return table.concat(list, ",")
end

local PropCatalog = loadModule(OUT_DIR .. "ReplicatedStorage.PropCatalog.luau", sandbox({}))
local PropManifest = loadModule(OUT_DIR .. "ServerStorage.PropManifest.luau", sandbox({}))
local GameConfig = loadModule(OUT_DIR .. "ReplicatedStorage.GameConfig.luau", sandbox({
	Color3 = {
		fromRGB = function(r, g, b)
			return { r, g, b }
		end,
	},
}))
local assetIds = serde.decode("json", fs.readFile("../asset_ids.json"))
local QcHelpersV81 = require("../qchelpersv81/QcHelpersV81")
local QcHelpersV81S2 = require("../qchelpersv81/s2/QcHelpersV81S2")

local BOARD_CONFIG = {
	order = GameConfig.UpgradeOrder,
	upgrades = GameConfig.Upgrades,
	maxLevel = GameConfig.MaxUpgradeLevel,
	treadmillMax = GameConfig.Treadmill.MaxLevel,
	rebirthBonus = GameConfig.RebirthIncomeBonus,
}

local PROP_KEYS = { "treadmill", "rebirth_altar", "upgrade_board", "lamp_post", "manhwa_stall" }
local HELPER_KEYS = { "helper_intern", "helper_editor", "helper_producer" }
local HELPER_CLIPS = { "idle", "walk" }

-- Stage 2 (0.102.0) swaps the helper ids; the old ids stay in PropManifest as legacy.
local function s2Applied(): boolean
	local entry = PropManifest.helpers.helper_intern
	return entry ~= nil and entry.modelAssetId == QcHelpersV81S2.Helpers.helper_intern.modelAssetId
end

-- Expected PropManifest source after the stage 2 helper id swap and legacy line insert.
local function stage2ManifestSource(src: string): string
	for _, key in ipairs(HELPER_KEYS) do
		local h = QcHelpersV81S2.Helpers[key]
		local startNeedle = "\t" .. key .. " = {\n"
		local s = string.find(src, startNeedle, 1, true)
		check(s ~= nil, key .. " manifest anchor")
		local stop = string.find(src, "\n\t},\n", s :: number, true)
		check(stop ~= nil, key .. " manifest end")
		local block = string.sub(src, s :: number, (stop :: number) + 4)
		local oldIdLine = '\t\tmodelAssetId = "' .. h.legacyModelAssetId .. '",\n'
		local newIdLine = '\t\tmodelAssetId = "' .. h.modelAssetId .. '",\n'
		eq(string.find(block, oldIdLine, 1, true) ~= nil, true, key .. " manifest modelAssetId anchor")
		block = string.gsub(block, oldIdLine, newIdLine:gsub("%%", "%%%%"), 1)
		local oldModLine = '\t\tmoduleName = "Unit_' .. h.legacyModelAssetId .. '",\n'
		local newModLine = '\t\tmoduleName = "Unit_' .. h.modelAssetId .. '",\n'
		eq(string.find(block, oldModLine, 1, true) ~= nil, true, key .. " manifest moduleName anchor")
		block = string.gsub(block, oldModLine, newModLine:gsub("%%", "%%%%"), 1)
		local out = {}
		local inserted = false
		for line in string.gmatch(block, "[^\n]*\n") do
			out[#out + 1] = line
			local anim = string.match(line, "^\t\tanimations = (%b{})")
			if anim ~= nil and not inserted then
				out[#out + 1] = '\t\tlegacy = { modelAssetId = "' .. h.legacyModelAssetId .. '", moduleName = "Unit_' .. h.legacyModelAssetId .. '", animations = ' .. anim .. ' },\n'
				inserted = true
			end
		end
		check(inserted, key .. " manifest animations line missing")
		src = string.sub(src, 1, (s :: number) - 1) .. table.concat(out) .. string.sub(src, (stop :: number) + 5)
	end
	return src
end

local function boardRow(data, key)
	for _, row in ipairs(data.rows) do
		if row.key == key then
			return row
		end
	end
	return nil
end

-- ===== 1. Manifest completeness =====

test("manifest: five props and three helpers, every entry complete", function()
	local propCount, helperCount = 0, 0
	for _ in pairs(PropManifest.props) do
		propCount += 1
	end
	for _ in pairs(PropManifest.helpers) do
		helperCount += 1
	end
	eq(propCount, 5, "props count")
	eq(helperCount, 3, "helpers count")
	eq(join(PropCatalog.missingKeys(PropManifest)), "", "missing or incomplete entries")
	for _, key in ipairs(PROP_KEYS) do
		local entry = PropCatalog.propEntry(PropManifest, key)
		check(entry ~= nil, "props." .. key .. " must be valid")
		check(type(entry.modelAssetId) == "string" and string.match(entry.modelAssetId, "^%d+$") ~= nil, key .. " modelAssetId")
		eq(entry.moduleName, "Pack_" .. entry.modelAssetId, key .. " moduleName")
		check(#entry.parts > 0, key .. " part list")
	end
	for _, key in ipairs(HELPER_KEYS) do
		local entry = PropCatalog.helperEntry(PropManifest, key)
		check(entry ~= nil, "helpers." .. key .. " must be valid")
		eq(entry.moduleName, "Unit_" .. entry.modelAssetId, key .. " moduleName")
		for _, clip in ipairs(HELPER_CLIPS) do
			check(type(entry.animations[clip]) == "string" and entry.animations[clip] ~= "", key .. " clip " .. clip)
		end
	end
end)

test("manifest: ids, modules, parts and clips match asset_ids.json", function()
	for _, key in ipairs(PROP_KEYS) do
		local entry = PropCatalog.propEntry(PropManifest, key)
		local asset = assetIds.props[key]
		check(asset ~= nil, "asset_ids.json props." .. key .. " missing")
		eq(entry.modelAssetId, tostring(asset.modelAssetId), key .. " modelAssetId")
		eq(#entry.parts, #asset.partNames, key .. " part count")
		local partSet = {}
		for _, partName in ipairs(entry.parts) do
			partSet[partName] = true
		end
		for _, partName in ipairs(asset.partNames) do
			check(partSet[partName] == true, key .. " parts list is missing " .. partName)
		end
	end
	for _, key in ipairs(HELPER_KEYS) do
		local entry = PropCatalog.helperEntry(PropManifest, key)
		local asset = assetIds.helpers[key]
		check(asset ~= nil, "asset_ids.json helpers." .. key .. " missing")
		if s2Applied() then
			local h = QcHelpersV81S2.Helpers[key]
			eq(entry.modelAssetId, h.modelAssetId, key .. " modelAssetId (stage 2)")
			eq(entry.moduleName, h.moduleName, key .. " moduleName (stage 2)")
			eq(entry.legacy.modelAssetId, tostring(asset.modelAssetId), key .. " legacy modelAssetId")
			eq(entry.legacy.moduleName, "Unit_" .. tostring(asset.modelAssetId), key .. " legacy moduleName")
			for _, clip in ipairs(HELPER_CLIPS) do
				eq(entry.legacy.animations[clip], tostring(asset.animations[clip]), key .. " legacy clip " .. clip)
			end
		else
			eq(entry.modelAssetId, tostring(asset.modelAssetId), key .. " modelAssetId")
		end
		eq(entry.name, asset.name, key .. " name")
		eq(entry.tier, asset.tier, key .. " tier")
		eq(entry.price, asset.price, key .. " price")
		eq(entry.income, asset.income, key .. " income")
		for _, clip in ipairs(HELPER_CLIPS) do
			eq(entry.animations[clip], tostring(asset.animations[clip]), key .. " clip " .. clip)
		end
	end
	-- Helper prices and income must stay the live GameConfig values.
	for _, key in ipairs(HELPER_KEYS) do
		local entry = PropCatalog.helperEntry(PropManifest, key)
		local def = GameConfig.Helpers[entry.tier]
		check(def ~= nil, "GameConfig.Helpers[" .. entry.tier .. "] missing")
		eq(entry.name, def.Name, key .. " matches GameConfig name")
		eq(entry.price, def.Price, key .. " matches GameConfig price")
		eq(entry.income, def.Income, key .. " matches GameConfig income")
	end
end)

test("manifest: ServerStorage modules in the place match propkit/ServerStorage", function()
	local names = { "PropManifest" }
	for _, key in ipairs(PROP_KEYS) do
		table.insert(names, "Pack_" .. assetIds.props[key].modelAssetId)
	end
	for _, name in ipairs(names) do
		local placeSrc = fs.readFile(OUT_DIR .. "ServerStorage." .. name .. ".luau")
		local kitSrc = fs.readFile("../propkit/ServerStorage/" .. name .. ".lua")
		if name == "PropManifest" and s2Applied() then
			eq(placeSrc, stage2ManifestSource(kitSrc), name .. " source equals propkit module with stage 2 helper ids")
		else
			eq(placeSrc, kitSrc, name .. " source equals propkit module")
		end
	end
	-- Legacy helper modules keep the 0.101.0 Helper QC V81 rig rows; stage 2 adds new active modules.
	for _, key in ipairs(HELPER_KEYS) do
		local name = "Unit_" .. assetIds.helpers[key].modelAssetId
		local placeSrc = fs.readFile(OUT_DIR .. "ServerStorage." .. name .. ".luau")
		local kitSrc = fs.readFile("../propkit/ServerStorage/" .. name .. ".lua")
		local expected, err = QcHelpersV81.patchSource(kitSrc, key)
		check(expected ~= nil, name .. " patch failed: " .. tostring(err))
		eq(placeSrc, expected, name .. " legacy source equals propkit module with Helper QC V81 rig rows")
		if s2Applied() then
			local h = QcHelpersV81S2.Helpers[key]
			local s2Place = fs.readFile(OUT_DIR .. "ServerStorage." .. h.moduleName .. ".luau")
			local s2Src = fs.readFile("qchelpersv81/s2/modules/" .. h.moduleName .. ".luau")
			eq(s2Place, s2Src, h.moduleName .. " source equals stage 2 helper module")
		end
	end
end)

test("manifest: treadmill has three tiers at levels 1 / 4 / 8 and lists every Tier part", function()
	local entry = PropCatalog.propEntry(PropManifest, "treadmill")
	eq(#entry.tiers, 3, "tier count")
	local expected = {
		{ tier = 1, minLevel = 1, prefix = "Tier1_" },
		{ tier = 2, minLevel = 4, prefix = "Tier2_" },
		{ tier = 3, minLevel = 8, prefix = "Tier3_" },
	}
	for i, t in ipairs(expected) do
		eq(entry.tiers[i].tier, t.tier, "tier " .. i .. " number")
		eq(entry.tiers[i].minLevel, t.minLevel, "tier " .. i .. " minLevel")
		eq(entry.tiers[i].prefix, t.prefix, "tier " .. i .. " prefix")
	end
	local tierParts, parts = 0, {}
	for _, partName in ipairs(entry.parts) do
		parts[partName] = true
		if string.sub(partName, 1, 4) == "Tier" then
			tierParts += 1
		end
	end
	eq(tierParts, 12, "Tier* parts in manifest")
	for _, partName in ipairs({ "Belt", "BeltSlat1", "BeltSlat6", "DeckFrame", "ConsoleDisplay", "Tier1_GlowStrip_L", "Tier2_GlowStrip_R", "Tier3_SpeedChevron_R" }) do
		check(parts[partName] == true, "treadmill parts must include " .. partName)
	end
	check(parts["BoardScreen"] == nil, "treadmill must not list BoardScreen")
	local board = PropCatalog.propEntry(PropManifest, "upgrade_board")
	local boardParts = {}
	for _, partName in ipairs(board.parts) do
		boardParts[partName] = true
	end
	check(boardParts["BoardScreen"] == true, "upgrade board parts must include BoardScreen")
	local altar = PropCatalog.propEntry(PropManifest, "rebirth_altar")
	local altarParts = {}
	for _, partName in ipairs(altar.parts) do
		altarParts[partName] = true
	end
	check(altarParts["CoreGem"] == true, "altar parts must include CoreGem")
	local stall = PropCatalog.propEntry(PropManifest, "manhwa_stall")
	local stallParts = {}
	for _, partName in ipairs(stall.parts) do
		stallParts[partName] = true
	end
	check(stallParts["CounterTop"] == true, "stall parts must include CounterTop")
	check(stallParts["RidgeBook"] == true, "stall parts must include RidgeBook")
end)

test("manifest: incomplete entries are rejected", function()
	local broken = {
		props = {
			treadmill = { modelAssetId = "85881484877404", moduleName = "Pack_85881484877404", parts = {} },
			rebirth_altar = { modelAssetId = "abc", moduleName = "Pack_113303151954593", parts = { "CoreGem" } },
			upgrade_board = { modelAssetId = "81008801146116", parts = { "BoardScreen" } },
			lamp_post = { modelAssetId = "125774386499533", moduleName = "Pack_125774386499533", parts = { "Post" } },
		},
		helpers = {
			helper_intern = { name = "Intern", tier = 1, price = 500, income = 5, modelAssetId = "131820464673726", moduleName = "Unit_131820464673726", animations = { idle = "138536831117782" } },
			helper_editor = { name = "Editor", tier = 2, price = 13000, income = 48, modelAssetId = "72667551717722", moduleName = "Unit_72667551717722", animations = { idle = "1", walk = "2" } },
		},
	}
	check(PropCatalog.propEntry(broken, "treadmill") == nil, "empty part list must be rejected")
	check(PropCatalog.propEntry(broken, "rebirth_altar") == nil, "non-numeric asset id must be rejected")
	check(PropCatalog.propEntry(broken, "upgrade_board") == nil, "missing moduleName must be rejected")
	check(PropCatalog.propEntry(broken, "lamp_post") ~= nil, "complete prop entry must pass")
	check(PropCatalog.propEntry(broken, "manhwa_stall") == nil, "missing prop entry must be nil")
	check(PropCatalog.helperEntry(broken, "helper_intern") == nil, "missing walk clip must be rejected")
	check(PropCatalog.helperEntry(broken, "helper_editor") ~= nil, "complete helper entry must pass")
	eq(join(PropCatalog.missingKeys(broken)), "treadmill,rebirth_altar,upgrade_board,manhwa_stall,helper_intern,helper_producer", "missing keys")
	eq(join(PropCatalog.missingKeys(nil)), join(PROP_KEYS) .. "," .. join(HELPER_KEYS), "nil manifest misses every key")
end)

-- ===== 2. Treadmill tier choice =====

test("tiers: level 0 shows no tier parts", function()
	eq(join(PropCatalog.tiersShown(PropManifest, 0)), "", "tiers at level 0")
	for _, slot in ipairs(PropCatalog.treadmillTierPlan(PropManifest, 0)) do
		eq(slot.visible, false, "tier " .. slot.tier .. " hidden at level 0")
	end
end)

test("tiers: level 1 shows tier 1 only", function()
	eq(join(PropCatalog.tiersShown(PropManifest, 1)), "1", "tiers at level 1")
	eq(join(PropCatalog.tiersShown(PropManifest, 3)), "1", "tiers at level 3")
end)

test("tiers: level 4 shows tiers 1 and 2", function()
	eq(join(PropCatalog.tiersShown(PropManifest, 4)), "1,2", "tiers at level 4")
	eq(join(PropCatalog.tiersShown(PropManifest, 7)), "1,2", "tiers at level 7")
end)

test("tiers: level 8 and level 25 show all three tiers", function()
	eq(join(PropCatalog.tiersShown(PropManifest, 8)), "1,2,3", "tiers at level 8")
	eq(join(PropCatalog.tiersShown(PropManifest, 25)), "1,2,3", "tiers at level 25")
end)

test("tiers: odd and missing levels count as a floored, non-negative level", function()
	eq(join(PropCatalog.tiersShown(PropManifest, nil)), "", "nil level")
	eq(join(PropCatalog.tiersShown(PropManifest, -5)), "", "negative level")
	eq(join(PropCatalog.tiersShown(PropManifest, "abc")), "", "text level")
	eq(join(PropCatalog.tiersShown(PropManifest, 4.9)), "1,2", "fractional level")
	eq(join(PropCatalog.tiersShown(PropManifest, "8")), "1,2,3", "number text level")
	eq(join(PropCatalog.tiersShown(PropManifest, 0 / 0)), "", "NaN level")
	eq(join(PropCatalog.tiersShown(PropManifest, 999)), "1,2,3", "huge level")
end)

test("tiers: tierPartVisible matches tier prefixes and leaves other parts alone", function()
	local plan0 = PropCatalog.treadmillTierPlan(PropManifest, 0)
	local plan1 = PropCatalog.treadmillTierPlan(PropManifest, 1)
	local plan4 = PropCatalog.treadmillTierPlan(PropManifest, 4)
	local plan8 = PropCatalog.treadmillTierPlan(PropManifest, 8)
	eq(PropCatalog.tierPartVisible(plan0, "Tier1_GlowStrip_L"), false, "Tier1 at 0")
	eq(PropCatalog.tierPartVisible(plan1, "Tier1_GlowStrip_L"), true, "Tier1 at 1")
	eq(PropCatalog.tierPartVisible(plan1, "Tier1_SpeedChevron_R"), true, "Tier1 chevron at 1")
	eq(PropCatalog.tierPartVisible(plan1, "Tier2_GlowStrip_L"), false, "Tier2 at 1")
	eq(PropCatalog.tierPartVisible(plan4, "Tier2_SpeedChevron_L"), true, "Tier2 at 4")
	eq(PropCatalog.tierPartVisible(plan4, "Tier3_GlowStrip_R"), false, "Tier3 at 4")
	eq(PropCatalog.tierPartVisible(plan8, "Tier3_SpeedChevron_R"), true, "Tier3 at 8")
	for _, partName in ipairs({ "Belt", "BeltSlat1", "DeckFrame", "Rail_L", "ConsoleDisplay", "DeckSkirt" }) do
		eq(PropCatalog.tierPartVisible(plan8, partName), nil, partName .. " is not a tier part")
	end
	eq(PropCatalog.tierPartVisible(plan8, nil), nil, "nil part name")
	eq(PropCatalog.tierPartVisible(nil, "Tier1_GlowStrip_L"), nil, "nil plan")
end)

test("tiers: every Tier part of the treadmill model is hidden at level 0 and shown at level 25", function()
	local entry = PropCatalog.propEntry(PropManifest, "treadmill")
	local plan0 = PropCatalog.treadmillTierPlan(PropManifest, 0)
	local plan25 = PropCatalog.treadmillTierPlan(PropManifest, 25)
	local checked = 0
	for _, partName in ipairs(entry.parts) do
		if string.sub(partName, 1, 4) == "Tier" then
			checked += 1
			eq(PropCatalog.tierPartVisible(plan0, partName), false, partName .. " hidden at 0")
			eq(PropCatalog.tierPartVisible(plan25, partName), true, partName .. " shown at 25")
		end
	end
	eq(checked, 12, "Tier parts checked")
	-- The defaults cover the same plan when the manifest has no tiers table.
	local noTiers = { props = { treadmill = { modelAssetId = "85881484877404", moduleName = "Pack_85881484877404", parts = { "Belt" } } } }
	eq(join(PropCatalog.tiersShown(noTiers, 4)), "1,2", "default tiers")
	eq(join(PropCatalog.tiersShown({}, 8)), "1,2,3", "default tiers without manifest")
end)

-- ===== 3. Board text formatting =====

test("boardText: shows each upgrade level and next cost for a real state", function()
	local data = PropCatalog.boardText({
		upgrades = { Treadmill = 3, Grip = 0, Luck = 25, Shelf = 1 },
		treadmillLevel = 3,
		rebirths = 1,
	}, BOARD_CONFIG)
	eq(data.title, "UPGRADE BOARD", "title")
	eq(data.subtitle, "YOUR LEVELS  ·  NEXT COST", "subtitle")
	eq(data.hint, "PRESS F OR TAP TO OPEN", "hint")
	eq(#data.rows, 4, "row count")
	eq(data.rows[1].key, "Treadmill", "row 1 key")
	eq(data.rows[1].text, "TREADMILL  LV 3/25  ·  NEXT $800", "row 1 text")
	eq(data.rows[1].cost, 800, "Treadmill next cost")
	eq(data.rows[2].text, "GRIP  LV 0/4  ·  NEXT $150", "row 2 text")
	eq(data.rows[3].text, "LUCK  LV 8/8  ·  MAX", "row 3 text")
	eq(data.rows[3].maxed, true, "Luck maxed at 8")
	eq(data.rows[3].cost, nil, "maxed row has no cost")
	eq(data.rows[4].text, "SHELF  LV 1/25  ·  NEXT $640", "row 4 text")
	eq(data.lines[1], "TREADMILL  LV 3/25  ·  NEXT $800", "line 1")
	eq(data.lines[5], "TREADMILL LEVEL 3", "treadmill line")
	eq(data.lines[6], "REBIRTH 1  ·  +25% INCOME", "rebirth line")
	eq(data.treadmillLine, "TREADMILL LEVEL 3", "treadmillLine field")
	eq(data.rebirthLine, "REBIRTH 1  ·  +25% INCOME", "rebirthLine field")
	eq(data.rebirthBonusPercent, 25, "rebirth bonus percent")
end)

test("boardText: empty or nil state shows level 0 and base costs", function()
	for _, state in ipairs({ nil, {}, { upgrades = {} } }) do
		local data = PropCatalog.boardText(state, BOARD_CONFIG)
		eq(data.rows[1].text, "TREADMILL  LV 0/25  ·  NEXT $100", "Treadmill row")
		eq(data.rows[2].text, "GRIP  LV 0/4  ·  NEXT $150", "Grip row")
		eq(data.rows[3].text, "LUCK  LV 0/8  ·  NEXT $200", "Luck row")
		eq(data.rows[4].text, "SHELF  LV 0/25  ·  NEXT $400", "Shelf row")
		eq(data.treadmillLine, "TREADMILL LEVEL 0", "treadmill line")
		eq(data.rebirthLine, "REBIRTH 0  ·  +0% INCOME", "rebirth line")
	end
end)

test("boardText: clamps levels, rebirths and treadmill level; accepts text numbers", function()
	local data = PropCatalog.boardText({
		upgrades = { Treadmill = -4, Grip = 99, Luck = 2.9, Shelf = "7" },
		treadmillLevel = 60,
		rebirths = 3,
	}, BOARD_CONFIG)
	eq(data.rows[1].level, 0, "negative level clamps to 0")
	eq(data.rows[1].costText, "NEXT $100", "clamped negative cost")
	eq(data.rows[2].level, 4, "level above max clamps to Grip cap 4")
	eq(data.rows[2].costText, "MAX", "clamped high row is MAX")
	eq(data.rows[3].level, 2, "fraction floors")
	eq(data.rows[3].costText, "NEXT $800", "Luck level 2 cost")
	eq(data.rows[4].level, 7, "text number level")
	eq(data.rows[4].costText, "NEXT $10,737", "Shelf level 7 cost")
	eq(data.treadmillLine, "TREADMILL LEVEL 35", "treadmill level clamps to max")
	eq(data.rebirthLine, "REBIRTH 3  ·  +75% INCOME", "rebirth bonus")
	local garbage = PropCatalog.boardText({
		upgrades = { Treadmill = "x", Grip = 0 / 0 },
		treadmillLevel = "nope",
		rebirths = -2,
	}, BOARD_CONFIG)
	eq(garbage.rows[1].level, 0, "text level counts as 0")
	eq(garbage.rows[2].level, 0, "NaN level counts as 0")
	eq(garbage.treadmillLine, "TREADMILL LEVEL 0", "text treadmill level counts as 0")
	eq(garbage.rebirths, 0, "negative rebirths clamp to 0")
end)

test("boardText: next cost follows base * growth^level up to each upgrade's own max", function()
	for name, def in pairs(GameConfig.Upgrades) do
		local maxLevel = def.MaxLevel or GameConfig.MaxUpgradeLevel
		check(maxLevel < GameConfig.MaxUpgradeLevel or maxLevel == GameConfig.MaxUpgradeLevel, name .. " cap within save ceiling")
		for level = 0, maxLevel - 1 do
			local state = { upgrades = { Treadmill = 0, Grip = 0, Luck = 0, Shelf = 0 } }
			state.upgrades[name] = level
			local row = boardRow(PropCatalog.boardText(state, BOARD_CONFIG), name)
			check(row ~= nil, "row for " .. name)
			eq(row.maxLevel, maxLevel, name .. " row max level")
			eq(row.levelText, "LV " .. level .. "/" .. maxLevel, name .. " level text at " .. level)
			eq(row.cost, math.floor(def.BaseCost * (def.CostGrowth ^ level)), name .. " cost at level " .. level)
			eq(row.maxed, false, name .. " not maxed at level " .. level)
		end
		local state = { upgrades = { Treadmill = 25, Grip = 25, Luck = 25, Shelf = 25 } }
		local row = boardRow(PropCatalog.boardText(state, BOARD_CONFIG), name)
		eq(row.level, maxLevel, name .. " level clamps to its own max")
		eq(row.maxed, true, name .. " maxed at level " .. maxLevel)
		eq(row.costText, "MAX", name .. " maxed text")
	end
	-- Default config works too when the config table is absent.
	local plain = PropCatalog.boardText({ upgrades = { Treadmill = 2 } })
	eq(plain.rows[1].text, "TREADMILL  LV 2/25  ·  NEXT $400", "default config row")
end)

test("commaNumber: groups thousands, millions and handles odd input", function()
	eq(PropCatalog.commaNumber(0), "0", "0")
	eq(PropCatalog.commaNumber(950), "950", "950")
	eq(PropCatalog.commaNumber(1000), "1,000", "1000")
	eq(PropCatalog.commaNumber(12500), "12,500", "12500")
	eq(PropCatalog.commaNumber(104857600), "104,857,600", "104857600")
	eq(PropCatalog.commaNumber(1234567.9), "1,234,567", "fraction floors")
	eq(PropCatalog.commaNumber("42000"), "42,000", "text number")
	eq(PropCatalog.commaNumber(nil), "0", "nil")
	eq(PropCatalog.commaNumber(0 / 0), "0", "NaN")
	eq(PropCatalog.commaNumber(-1500), "-1,500", "negative")
end)

-- ===== 4. Helper text and tiers =====

test("helperKeyForTier: tiers 1, 2, 3 map to Intern, Editor, Producer", function()
	eq(PropCatalog.helperKeyForTier(1), "helper_intern", "tier 1")
	eq(PropCatalog.helperKeyForTier(2), "helper_editor", "tier 2")
	eq(PropCatalog.helperKeyForTier(3), "helper_producer", "tier 3")
	eq(PropCatalog.helperKeyForTier(0), nil, "tier 0")
	eq(PropCatalog.helperKeyForTier(4), nil, "tier 4")
	eq(PropCatalog.helperKeyForTier(nil), nil, "nil tier")
	eq(PropCatalog.helperKeyForTier("2"), "helper_editor", "text tier")
end)

test("helperBoardText: lists the three helpers with price and income", function()
	local info = PropCatalog.helperBoardText(PropManifest)
	eq(info.title, "STUDIO ASSISTANTS", "title")
	eq(info.hint, "PRESS E OR TAP TO HIRE", "hint")
	eq(#info.rows, 3, "row count")
	eq(info.rows[1].text, "INTERN  $1,000  +$1/s", "Intern row")
	eq(info.rows[2].text, "EDITOR  $15,000  +$10/s", "Editor row")
	eq(info.rows[3].text, "PRODUCER  $280,000  +$30/s", "Producer row")
	eq(info.rows[1].priceText, "$1,000", "Intern price")
	eq(info.rows[3].incomeText, "+$30/s", "Producer income")
	eq(#PropCatalog.helperBoardText(nil).rows, 0, "nil manifest has no rows")
	-- The placed helper stand, board and prompt read the live GameConfig.Helpers numbers.
	local live = PropCatalog.helperBoardText(PropManifest, GameConfig)
	eq(#live.rows, #GameConfig.Helpers, "live row count matches GameConfig.Helpers")
	for i, def in ipairs(GameConfig.Helpers) do
		eq(live.rows[i].name, string.upper(def.Name), "live name " .. i)
		eq(live.rows[i].price, def.Price, "live price " .. i)
		eq(live.rows[i].income, def.Income, "live income " .. i)
		eq(live.rows[i].text, string.upper(def.Name) .. "  $" .. PropCatalog.commaNumber(def.Price) .. "  +$" .. PropCatalog.commaNumber(def.Income) .. "/s", "live row text " .. i)
	end
	eq(live.rows[2].text, "EDITOR  $15,000  +$10/s", "Editor price comes from GameConfig")
	local propClient = fs.readFile("extracted/StarterPlayer.StarterPlayerScripts.PropClient.luau")
	check(string.find(propClient, "PropCatalog.helperBoardText(nil, GameConfig)", 1, true) ~= nil, "PropClient refreshes HelperStand board from GameConfig")
	local propServer = fs.readFile("extracted/ServerScriptService.PropServer.luau")
	check(string.find(propServer, "PropCatalog.helperBoardText(manifest, GameConfig)", 1, true) ~= nil, "PropServer helper sign reads GameConfig")
	local boardConfig = string.find(propClient, "PropCatalog.boardText(state, BOARD_CONFIG)", 1, true)
	check(boardConfig ~= nil, "PropClient board reads BOARD_CONFIG (from GameConfig)")
end)

-- ===== 5. Fallback path =====

local FAKE_MANIFEST = {
	props = {
		lamp_post = { modelAssetId = "125774386499533", moduleName = "Pack_fake_lamp", parts = { "LampBase", "Post" } },
	},
	helpers = {
		helper_intern = {
			name = "Intern",
			tier = 1,
			price = 500,
			income = 5,
			modelAssetId = "131820464673726",
			moduleName = "Unit_fake_intern",
			animations = { idle = "1", walk = "2" },
		},
	},
}

test("fallback: loadPropModule reports missing entry, loader error and bad module", function()
	local mod, err = PropCatalog.loadPropModule(PropManifest, "unknown_prop", function() end)
	check(mod == nil and string.find(err, "no prop model", 1, true) ~= nil, "missing entry warning: " .. tostring(err))
	mod, err = PropCatalog.loadPropModule(FAKE_MANIFEST, "lamp_post", function()
		error("InsertService:LoadAsset failed")
	end)
	check(mod == nil and string.find(err, "failed to load", 1, true) ~= nil and string.find(err, "Pack_fake_lamp", 1, true) ~= nil, "loader error warning: " .. tostring(err))
	mod, err = PropCatalog.loadPropModule(FAKE_MANIFEST, "lamp_post", function()
		return { spawn = "not a function" }
	end)
	check(mod == nil and string.find(err, "has no spawn function", 1, true) ~= nil, "bad module warning: " .. tostring(err))
	mod, err = PropCatalog.loadPropModule(FAKE_MANIFEST, "lamp_post", nil)
	check(mod == nil and string.find(err, "no module loader", 1, true) ~= nil, "nil loader warning: " .. tostring(err))
end)

test("fallback: spawnProp returns nil and a warning when spawn throws or returns nothing", function()
	local parent, cf = "parent", "cframe"
	local mod, err = PropCatalog.spawnProp(FAKE_MANIFEST, "lamp_post", function()
		return {
			spawn = function()
				error("model asset is missing parts: Post")
			end,
		}
	end, parent, cf)
	check(mod == nil and string.find(err, "failed to spawn", 1, true) ~= nil and string.find(err, "missing parts", 1, true) ~= nil, "throw warning: " .. tostring(err))
	mod, err = PropCatalog.spawnProp(FAKE_MANIFEST, "lamp_post", function()
		return {
			spawn = function()
				return nil
			end,
		}
	end, parent, cf)
	check(mod == nil and string.find(err, "returned no model", 1, true) ~= nil, "nil model warning: " .. tostring(err))
	mod, err = PropCatalog.spawnProp(PropManifest, "manhwa_stall", function()
		error("module missing")
	end, parent, cf)
	check(mod == nil and string.find(err, "failed to load", 1, true) ~= nil, "manifest module missing: " .. tostring(err))
end)

test("fallback: spawnProp passes parent and cframe and returns the model on success", function()
	local parent, cf = "parent", "cframe"
	local gotParent, gotCF
	local fakeModel = { Name = "Pack_lamp_post" }
	local mod, err = PropCatalog.spawnProp(FAKE_MANIFEST, "lamp_post", function(moduleName)
		eq(moduleName, "Pack_fake_lamp", "module name passed to loader")
		return {
			spawn = function(p, c)
				gotParent, gotCF = p, c
				return fakeModel
			end,
		}
	end, parent, cf)
	eq(err, nil, "no warning on success")
	eq(mod, fakeModel, "model returned")
	eq(gotParent, parent, "parent passed")
	eq(gotCF, cf, "cframe passed")
end)

test("fallback: loadHelperModule reports missing entry, loader error and module without play", function()
	local mod, err = PropCatalog.loadHelperModule(PropManifest, "helper_nobody", function() end)
	check(mod == nil and string.find(err, "no helper model", 1, true) ~= nil, "missing entry warning: " .. tostring(err))
	mod, err = PropCatalog.loadHelperModule(FAKE_MANIFEST, "helper_intern", function()
		error("LoadAsset failed")
	end)
	check(mod == nil and string.find(err, "failed to load", 1, true) ~= nil and string.find(err, "Unit_fake_intern", 1, true) ~= nil, "loader error warning: " .. tostring(err))
	mod, err = PropCatalog.loadHelperModule(FAKE_MANIFEST, "helper_intern", function()
		return { spawn = function() end }
	end)
	check(mod == nil and string.find(err, "no spawn/play functions", 1, true) ~= nil, "missing play warning: " .. tostring(err))
end)

test("fallback: spawnHelper plays the idle clip at the root cframe", function()
	local played = nil
	local calls = {}
	local fakeHelper = {
		rootHeight = 1.872,
		spawn = function(parent, rootCF)
			table.insert(calls, { parent = parent, rootCF = rootCF })
			return { Name = "Unit_intern" }, { ClassName = "Humanoid" }, { idle = { Played = false }, walk = { Played = false } }
		end,
		play = function(tracks, clip)
			played = clip
			tracks[clip].Played = true
			return tracks[clip]
		end,
	}
	eq(PropCatalog.rootHeight(fakeHelper), 1.872, "rootHeight")
	eq(PropCatalog.rootHeight({}), 0, "missing rootHeight")
	eq(PropCatalog.rootHeight(nil), 0, "nil module rootHeight")
	local rig, humanoid, tracks = PropCatalog.spawnHelper(FAKE_MANIFEST, "helper_intern", function(moduleName)
		eq(moduleName, "Unit_fake_intern", "helper module name")
		return fakeHelper
	end, "parent", "rootCF", nil)
	check(rig ~= nil and humanoid ~= nil and tracks ~= nil, "rig, humanoid and tracks returned")
	eq(played, "idle", "idle clip played by default")
	eq(tracks.idle.Played, true, "idle track started")
	eq(#calls, 1, "spawn called once")
	eq(calls[1].parent, "parent", "parent passed")
	eq(calls[1].rootCF, "rootCF", "root cframe passed")
	local _, _, tracks2 = PropCatalog.spawnHelper(FAKE_MANIFEST, "helper_intern", function()
		return fakeHelper
	end, "parent", "rootCF2", "walk")
	eq(played, "walk", "explicit clip played")
	eq(tracks2.walk.Played, true, "explicit track started")
end)

test("fallback: spawnHelper returns nil and a warning when spawn or play fails", function()
	local rig, err = PropCatalog.spawnHelper(FAKE_MANIFEST, "helper_intern", function()
		return {
			rootHeight = 1.872,
			spawn = function()
				error("missing parts: UpperTorso")
			end,
			play = function() end,
		}
	end, "parent", "rootCF")
	check(rig == nil and string.find(err, "failed to spawn", 1, true) ~= nil and string.find(err, "UpperTorso", 1, true) ~= nil, "spawn error warning: " .. tostring(err))

	rig, err = PropCatalog.spawnHelper(FAKE_MANIFEST, "helper_intern", function()
		return {
			rootHeight = 1.872,
			spawn = function()
				return { Name = "Unit_intern" }, { ClassName = "Humanoid" }, {}
			end,
			play = function(tracks, clip)
				error("no clip named " .. tostring(clip))
			end,
		}
	end, "parent", "rootCF")
	check(rig == nil and string.find(err, "failed to play idle", 1, true) ~= nil and string.find(err, "no clip named idle", 1, true) ~= nil, "play error warning: " .. tostring(err))

	rig, err = PropCatalog.spawnHelperRig(nil, "helper_intern", "parent", "rootCF")
	check(rig == nil and string.find(err, "no spawn/play functions", 1, true) ~= nil, "bad module warning: " .. tostring(err))
end)

-- ===== 6. Place wiring =====

test("wiring: GameServer starts PropServer before TreadmillServer and uses real helpers with robot fallback", function()
	local gs = fs.readFile(OUT_DIR .. "ServerScriptService.GameServer.luau")
	local propInit = string.find(gs, "propServer = PropServer.init({", 1, true)
	local treadInit = string.find(gs, "treadmillServer = TreadmillServer.init({", 1, true)
	check(propInit ~= nil and treadInit ~= nil and propInit < treadInit, "PropServer.init must run before TreadmillServer.init")
	for _, needle in ipairs({
		'WaitForChild("PropCatalog", 10)',
		'WaitForChild("PropServer", 10)',
		"PropCatalog.helperKeyForTier(tier)",
		"propServer.spawnHelperModel(helperFolder, helperKey, feetCF,",
		"if rig then",
		'rig:SetAttribute("Owner", player.UserId)',
		"animated = true",
		"if vis.animated",
		"then vis.basePos",
		"else vis.basePos + Vector3.new(0, math.sin(t * 2.2) * 0.45, 0)",
		"Fallback: the old floating robot when the helper model cannot load.",
	}) do
		check(string.find(gs, needle, 1, true) ~= nil, "GameServer is missing: " .. needle)
	end
end)

test("wiring: TreadmillServer applies tiers from the saved level and accepts the real deck", function()
	local ts = fs.readFile(OUT_DIR .. "ServerScriptService.TreadmillServer.luau")
	for _, needle in ipairs({
		'require(ReplicatedStorage:WaitForChild("PropCatalog", 10))',
		'PropCatalog.treadmillTierPlan(propManifest, level)',
		"PropCatalog.tierPartVisible(plan, c.Name)",
		'local base = tonumber(c:GetAttribute("BaseTransparency")) or 0',
		"c.Transparency = if visible then base else 1",
		"applyTreadmillTiers(treadmill, best)",
		"applyTreadmillTiers(treadmill, 0)",
		'treadmill:FindFirstChild("Belt")',
		'treadmill:FindFirstChild("DeckFrame")',
		'GameLogic.treadmillCost(best)',
		'GameLogic.treadmillSpeedGain(best + 1)',
		'trainRemote.OnServerEvent:Connect',
		'upgradeRemote.OnServerInvoke = function(player)',
	}) do
		check(string.find(ts, needle, 1, true) ~= nil, "TreadmillServer is missing: " .. needle)
	end
	local refresh = string.find(ts, "local function refreshPlotTreadmill", 1, true)
	local tiers = string.find(ts, "applyTreadmillTiers(treadmill, best)", 1, true)
	check(refresh ~= nil and tiers ~= nil and tiers > refresh, "tier parts refresh with the plot treadmill")
end)

test("wiring: TreadmillClient handles the real belt and swaps to the PropServer model", function()
	local tc = fs.readFile(OUT_DIR .. "StarterPlayer.StarterPlayerScripts.TreadmillClient.luau")
	for _, needle in ipairs({
		'local function registerTreadmill(i, model)',
		'local isReal = model:FindFirstChild("Belt") ~= nil and model:FindFirstChild("BeltSlat1") ~= nil',
		'string.match(c.Name, "^Slat(%d+)$") or string.match(c.Name, "^BeltSlat(%d+)$")',
		'elseif c.Name == "ConsoleDisplay" or (not isReal and (c.Name == "SideStripL" or c.Name == "SideStripR")) then',
		'local function bindPlot(i)',
		"plot.ChildAdded:Connect",
		"plot.ChildRemoved:Connect",
		'model:FindFirstChild("PlateAnchor")',
		'Tier1_..Tier3_ neon parts stay under TreadmillServer control',
		"TrainTreadmill:FireServer(true)",
		"TrainTreadmill:FireServer(false)",
	}) do
		check(string.find(tc, needle, 1, true) ~= nil, "TreadmillClient is missing: " .. needle)
	end
	check(string.find(tc, "model:FindFirstChild(\"PlateAnchor\") or model:FindFirstChild(\"TreadmillDeck\")", 1, true) ~= nil, "billboard anchor falls back to the real belt")
end)

test("wiring: PropServer replaces every prop group and warns once per failed key", function()
	local ps = fs.readFile(OUT_DIR .. "ServerScriptService.PropServer.luau")
	for _, needle in ipairs({
		'require(ServerStorage:WaitForChild("PropManifest", 10))',
		"PropCatalog.missingKeys(manifest)",
		"local function warnOnce(key, message)",
		"warnOnce(key, \"Prop model \" .. key .. \" failed: \" .. tostring(err))",
		'PropCatalog.spawnProp(manifest, key, moduleLoader, parent, cf)',
		"local function replacePlotTreadmills()",
		"local function replaceAltar()",
		"local function replaceUpgradeBoard()",
		"local function replaceHelperStand()",
		"local function placeLaneProps()",
		'replacePlotTreadmills()\n\t\treplaceAltar()\n\t\treplaceUpgradeBoard()\n\t\treplaceHelperStand()\n\t\tplaceLaneProps()',
		'newModel.Name = "Treadmill"',
		'newModel.Name = "RebirthAltar"',
		'newModel.Name = "UpgradeBoardModel"',
		'newModel.Name = "HelperStand"',
		'prompt.Parent = newModel:FindFirstChild("CoreGem")',
		'prompt.Parent = screen',
		'prompt.Parent = host',
		'prompt.MaxActivationDistance = math.max(prompt.MaxActivationDistance, 11)',
		'addPlateAnchor(newModel, cf)',
		'CFrame.Angles(0, -math.pi / 2, 0)',
		'CFrame.new(counter.Position.X, groundY, counter.Position.Z + HELPER_STALL_Z_OFFSET)',
		'local HELPER_STALL_Z_OFFSET = 1.4',
		'PropCatalog.HelperClip',
		'buildHelperStandIn(newModel, spot.key, feetCF)',
		"old:SetAttribute(\"PropFallback\", true)",
		'anchor:SetAttribute("PropFallback", true)',
		'local function addHelperSign(model)',
		'PropCatalog.helperBoardText(manifest, GameConfig)',
		"local function prepareHelperRig(rig, humanoid)",
		'd.Anchored = (d == root)',
	}) do
		check(string.find(ps, needle, 1, true) ~= nil, "PropServer is missing: " .. needle)
	end
	-- Each prop group must stay in place when its model fails: the old model is only destroyed after a spawn success.
	local tread = string.find(ps, "local function replacePlotTreadmills()", 1, true)
	local altar = string.find(ps, "local function replaceAltar()", 1, true)
	check(tread ~= nil and altar ~= nil, "replacement functions found")
	local treadBody = string.sub(ps, tread, altar)
	local destroyAt = string.find(treadBody, "old:Destroy()", 1, true)
	local spawnAt = string.find(treadBody, "local newModel = spawnProp(\"treadmill\", cf, mapAdditions)", 1, true)
	local failAt = string.find(treadBody, "if newModel then", 1, true)
	check(spawnAt ~= nil and failAt ~= nil and destroyAt ~= nil and spawnAt < failAt and failAt < destroyAt, "plain-part treadmill stays until the real model spawns")
end)

test("wiring: PropClient draws the board SurfaceGui on BoardScreen and follows state changes", function()
	local pc = fs.readFile(OUT_DIR .. "StarterPlayer.StarterPlayerScripts.PropClient.luau")
	for _, needle in ipairs({
		'require(ReplicatedStorage:WaitForChild("PropCatalog"))',
		"PropCatalog.boardText(state, BOARD_CONFIG)",
		'Instance.new("SurfaceGui")',
		"surface.Adornee = screenPart",
		"surface.Face = Enum.NormalId.Front",
		"surface.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize",
		"surface.CanvasSize = UDim2.fromOffset(CANVAS_W, CANVAS_H)",
		"surface.LightInfluence = 0",
		"local CANVAS_W = 640",
		"local CANVAS_H = 568",
		'local screen = board and board:FindFirstChild("BoardScreen")',
		"StateChangedEvent.OnClientEvent:Connect(function(newState)",
		"return GetState:InvokeServer()",
		"row.name .. \"  \" .. row.levelText",
		"row.costText",
		"row.maxed then MINT else CYAN",
		"data.treadmillLine",
		"data.rebirthLine",
		"data.hint",
		"mapAdditions.DescendantAdded:Connect",
	}) do
		check(string.find(pc, needle, 1, true) ~= nil, "PropClient is missing: " .. needle)
	end
	-- The default board must be readable at phone distance: main rows use at least 40 px text on a 640 px canvas.
	check(string.find(pc, "CANVAS_W - 64, 44), BOLD_FONT", 1, true) ~= nil, "hint label height")
	check(string.find(pc, "CANVAS_W - 64, 62), TITLE_FONT", 1, true) ~= nil, "title label height")
	check(string.find(pc, "UDim2.fromOffset(370, 58), BOLD_FONT", 1, true) ~= nil, "row label height")
end)

test("wiring: apply script builds 6 lamps + 2 stalls and checks world positions", function()
	local src = fs.readFile("propinsert/apply_propinsert.luau")
	local lamps, stalls = 0, 0
	for _, line in ipairs(string.split(src, "\n")) do
		if string.find(line, 'kind = "lamp_post"', 1, true) then
			lamps += 1
		elseif string.find(line, 'kind = "manhwa_stall"', 1, true) then
			stalls += 1
		end
	end
	eq(lamps, 6, "lamp post count")
	eq(stalls, 2, "manhwa stall count")
	check(lamps + stalls >= 6 and lamps + stalls <= 10, "total lane props must be 6 to 10")
	for _, needle in ipairs({
		'PropManifest + 5 Pack_ + 3 Unit_',
		'inst.Parent = ServerStorage',
		'replaceScript(ReplicatedStorage, "PropCatalog", "ModuleScript"',
		'replaceScript(ServerScriptService, "PropServer", "ModuleScript"',
		'replaceScript(ServerScriptService, "GameServer", "Script"',
		'replaceScript(ServerScriptService, "TreadmillServer", "ModuleScript"',
		'replaceScript(StarterPlayerScripts, "PropClient", "LocalScript"',
		'replaceScript(StarterPlayerScripts, "TreadmillClient", "LocalScript"',
		'laneProps.Name = "LaneProps"',
		'anchor:SetAttribute("PropKey", spot.kind)',
		'WORLD CHECK:',
		'error("World check failed: " .. tostring(firstBad))',
	}) do
		check(string.find(src, needle, 1, true) ~= nil, "apply script is missing: " .. needle)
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
