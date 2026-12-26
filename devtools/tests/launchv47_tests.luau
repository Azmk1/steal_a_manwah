-- launchv47_tests.luau: 0.48.0 (Roblox v48) launch audit checks.
-- Covers the 15 launch-day checks from docs/LAUNCH_PLAN.md section 5 as pure logic,
-- plus the 0.48.0 bug/exploit fixes (leave cancels hatch, caught card not saved,
-- clamped coin add). Loads extracted modules in a sandbox.
-- Run from devtools/:  lune run tests/launchv47_tests.luau

local fs = require("@lune/fs")
local process = require("@lune/process")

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

local modules = {}
modules.CardData = loadModule(OUT_DIR .. "ReplicatedStorage.CardData.luau", sandbox({}))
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
modules.DailyLogic = loadModule(OUT_DIR .. "ReplicatedStorage.DailyLogic.luau", sandbox({}))

modules.TrailsLogic = loadModule(OUT_DIR .. "ReplicatedStorage.TrailsLogic.luau", sandbox({}))
modules.SummonsLogic = loadModule(OUT_DIR .. "ReplicatedStorage.SummonsLogic.luau", sandbox({}))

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

modules.GameLogic = loadModule(
	OUT_DIR .. "ReplicatedStorage.GameLogic.luau",
	sandbox({
		game = serviceStub,
		require = sharedRequire,
	})
)
modules.SaveLogic = loadModule(
	OUT_DIR .. "ReplicatedStorage.SaveLogic.luau",
	sandbox({
		game = serviceStub,
		require = sharedRequire,
	})
)
modules.HatchMath = loadModule(OUT_DIR .. "ReplicatedStorage.HatchMath.luau", sandbox({}))
modules.MovementMath = loadModule(OUT_DIR .. "ReplicatedStorage.MovementMath.luau", sandbox({}))
modules.SlowModeLogic = loadModule(OUT_DIR .. "ReplicatedStorage.SlowModeLogic.luau", sandbox({}))

local CardData = modules.CardData
local GameConfig = modules.GameConfig
local GameLogic = modules.GameLogic
local SaveLogic = modules.SaveLogic
local HatchMath = modules.HatchMath
local DailyLogic = modules.DailyLogic
local MovementMath = modules.MovementMath
local SlowModeLogic = modules.SlowModeLogic

local passed, failed = 0, 0
local failures = {}

local function approx(a, b)
	if type(a) ~= "number" or type(b) ~= "number" then
		return false
	end
	local scale = math.max(1, math.abs(b))
	return math.abs(a - b) <= 1e-9 * scale
end

local function check(cond, msg)
	if not cond then
		error(msg or "check failed", 2)
	end
end

local function eq(actual, expected, label)
	label = label or "value"
	if type(expected) == "number" then
		check(
			approx(actual, expected),
			string.format("%s: expected %s, got %s", label, tostring(expected), tostring(actual))
		)
	else
		check(actual == expected, string.format("%s: expected %s, got %s", label, tostring(expected), tostring(actual)))
	end
end

local function contains(haystack, needle, label)
	check(
		type(haystack) == "string" and string.find(haystack, needle, 1, true) ~= nil,
		(label or "text") .. ": missing " .. tostring(needle)
	)
end

local function test(name, fn)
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

local DAY = 86400
local BASE_DAY = 20000
local function noon(dayOffset)
	return (BASE_DAY + (dayOffset or 0)) * DAY + 12 * 3600
end

-- ===== Launch check 1-2 (version, SETTINGS and docs) =====
test("launch: release is 0.113.0 and SETTINGS reads GameConfig.Version", function()
	eq(GameConfig.Version, "0.113.0", "GameConfig.Version")
	local extractedConfig = readExtracted("ReplicatedStorage.GameConfig.luau")
	contains(extractedConfig, 'GameConfig.Version = "0.113.0"', "place/extracted version")
	contains(fs.readFile("tuning/GameConfig.luau"), 'GameConfig.Version = "0.113.0"', "staged tuning version")
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	contains(hud, "GameConfig.Version", "SETTINGS version reads config")
	local settingsAt = string.find(hud, "local function buildSettingsPanel()", 1, true)
	check(settingsAt ~= nil, "buildSettingsPanel exists")
	local settingsBody = string.sub(hud, settingsAt :: number, (settingsAt :: number) + 14000)
	check(string.find(settingsBody, "0.113.0", 1, true) == nil, "SETTINGS must not hardcode the version")
end)

test("launch: WIKI, LAUNCH_PLAN, CONTROLS and CHANGELOG tell 0.113.0 and live numbers", function()
	local wiki = fs.readFile("../docs/WIKI.md")
	contains(wiki, "current version, 0.113.0 (Roblox v109)", "WIKI version line")
	contains(wiki, "Early Pacing Fix release", "WIKI 0.112.0 early pacing sentence")
	contains(wiki, "apply_pacing_v112.luau --apply", "WIKI 0.112.0 apply script")
	contains(wiki, "FirstPackHatch.Income = 3", "WIKI 0.112.0 free pack income")
	contains(wiki, "Steal Stages 1 and 2 release", "WIKI 0.113.0 steal sentence")
	contains(wiki, "apply_steal_v113.luau --apply", "WIKI 0.113.0 apply script")
	contains(wiki, "STEAL_V113.md", "WIKI 0.113.0 doc link")
	contains(wiki, "Retention Stages 1 to 5 release", "WIKI 0.111.0 retention sentence")
	contains(wiki, "apply_retention_v111.luau --apply", "WIKI 0.111.0 apply script")
	contains(wiki, "RETENTION_V111.md", "WIKI 0.111.0 retention doc link")
	contains(wiki, "Rebirth ready! Go to the Rebirth Altar.", "WIKI 0.111.0 cue")
	contains(wiki, "Guardian Chase release", "WIKI 0.110.0 guardian chase sentence")
	contains(wiki, "apply_guardianchase_v110.luau --apply", "WIKI 0.110.0 apply script")
	contains(wiki, "GUARDIAN_CHASE_V110.md", "WIKI 0.110.0 guardian chase doc link")
	contains(wiki, "RUN TO THE SAFE ZONE!", "WIKI 0.110.0 sticky banner")
	contains(wiki, "First Minute release", "WIKI 0.109.0 first minute sentence")
	contains(wiki, "apply_firstminute_v109.luau --apply", "WIKI 0.109.0 apply script")
	contains(wiki, "apply_firstminute_v108.luau --apply", "WIKI 0.108.0 apply script")
	contains(wiki, "FIRST_MINUTE_V108.md", "WIKI 0.109.0 first minute doc link")
	contains(wiki, "FIRST HATCH +$1/s", "WIKI 0.109.0 landing notice")
	contains(wiki, "CarrySlowMinUnits = 1", "WIKI 0.109.0 carry slow rule")
	contains(wiki, "Guardian Nests Stage 3 release", "WIKI 0.107.0 guardian sentence")
	contains(wiki, "apply_s3.luau --apply", "WIKI 0.107.0 apply script")
	contains(wiki, "rollback_s3.json", "WIKI 0.107.0 rollback file")
	contains(wiki, "1,967 parts", "WIKI 0.107.0 workspace count")
	contains(wiki, "QC_GUARDIAN_V81.md", "WIKI 0.107.0 guardian doc link")
	contains(wiki, "Pack Pickup and Hatch Pad release", "WIKI 0.106.0 pickup sentence")
	contains(wiki, "apply_qcpickupv81.luau --apply", "WIKI 0.106.0 apply script")
	contains(wiki, "rollback_qcpickupv81.json", "WIKI 0.106.0 rollback file")
	contains(wiki, "1,972 parts", "WIKI 0.106.0 workspace count")
	contains(wiki, "QC_PICKUP_V81.md", "WIKI 0.106.0 pickup doc link")
	contains(wiki, "Pack Podiums and Pickup QC release", "WIKI 0.105.0 pack sentence")
	contains(wiki, "apply_qcppackv81.luau --apply", "WIKI 0.105.0 apply script")
	contains(wiki, "rollback_qcppackv81.json", "WIKI 0.105.0 rollback file")
	contains(wiki, "1,972 parts", "WIKI 0.105.0 workspace count")
	contains(wiki, "QC_PACK_V81.md", "WIKI 0.105.0 pack doc link")
	contains(wiki, "Station Sign Text and Part Merges release", "WIKI 0.104.0 station sentence")
	contains(wiki, "apply_qcstationsv81.luau --stage 3 --apply", "WIKI 0.104.0 apply script")
	contains(wiki, "rollback_stage3_qcstationsv81.json", "WIKI 0.104.0 rollback file")
	contains(wiki, "1,980 parts", "WIKI 0.104.0 workspace count")
	contains(wiki, "QC_STATIONS_V81.md", "WIKI 0.104.0 station doc link")
	contains(wiki, "Station and Sign Cleanup release", "WIKI 0.103.0 station sentence")
	contains(wiki, "rollback_qcstationsv81.json", "WIKI 0.103.0 rollback file")
	contains(wiki, "1,992 parts", "WIKI 0.103.0 workspace count")
	contains(wiki, "Helper Model Rebuild release", "WIKI 0.102.0 helper model sentence")
	contains(wiki, "apply_qchelpersv81_s2.luau", "WIKI 0.102.0 apply script")
	contains(wiki, "rollback_qchelpersv81_s2.json", "WIKI 0.102.0 rollback file")
	contains(wiki, "137422559062990", "WIKI 0.102.0 intern id")
	contains(wiki, "126501349164833", "WIKI 0.102.0 editor id")
	contains(wiki, "123389423812832", "WIKI 0.102.0 producer id")
	contains(wiki, "Helper Proportion QC release", "WIKI 0.101.0 helper sentence")
	contains(wiki, "apply_qchelpersv81.luau", "WIKI 0.101.0 apply script")
	contains(wiki, "rollback_qchelpersv81.json", "WIKI 0.101.0 rollback file")
	contains(wiki, "QC_HELPERS_V81.md", "WIKI 0.101.0 helper doc link")
	contains(wiki, "Terrain Stage 2 release", "WIKI 0.100.0 terrain sentence")
	contains(wiki, "apply_qcterrainv81_s2.luau", "WIKI 0.100.0 apply script")
	contains(wiki, "rollback_qcterrainv81_s2.json", "WIKI 0.100.0 rollback file")
	contains(wiki, "QC_TERRAIN_V81.md", "WIKI 0.100.0 terrain doc link")
	contains(wiki, "Guardian Looks Stage 2 release", "WIKI 0.99.0 guardian looks sentence")
	contains(wiki, "2 new guardian accessory models", "WIKI 0.99.0 upload count")
	contains(wiki, "5,942 total", "WIKI 0.99.0 accessory triangle total")
	contains(wiki, "apply_qcguardv81_s2.luau", "WIKI 0.99.0 apply script")
	contains(wiki, "rollback_qcguardv81_s2.json", "WIKI 0.99.0 rollback file")
	contains(wiki, "asset_ids_v81_stage2.json", "WIKI 0.99.0 asset ids file")
	contains(wiki, "2,819 / 3,000", "WIKI 0.99.0 part total")
	contains(wiki, "2,830 / 3,000", "WIKI 0.99.0 proxy total")
	contains(wiki, "QC_UNITS_V81.md", "WIKI 0.99.0 QC doc link")
	contains(wiki, "Unit Looks Stage 2 release", "WIKI 0.98.0 unit looks sentence")
	contains(wiki, "10 new unit accessory models", "WIKI 0.98.0 upload count")
	contains(wiki, "27,748 total", "WIKI 0.98.0 accessory triangle total")
	contains(wiki, "asset_ids_v81_stage2.json", "WIKI 0.98.0 asset ids file")
	contains(wiki, "2,819 / 3,000", "WIKI 0.98.0 part total")
	contains(wiki, "2,830 / 3,000", "WIKI 0.98.0 proxy total")
	contains(wiki, "QC_UNITS_V81.md", "WIKI 0.98.0 unit QC doc link")
	contains(wiki, "Effects release", "WIKI 0.97.0 effects sentence")
	contains(wiki, "25 anchored edits", "WIKI 0.97.0 edit count")
	contains(wiki, "VFX_V81.md", "WIKI 0.97.0 vfx doc link")
	contains(wiki, "Guardian Fairness release", "WIKI 0.96.0 guardian fairness sentence")
	contains(wiki, "5 anchored edits", "WIKI 0.96.0 edit count")
	contains(wiki, "1.5 s", "WIKI 0.96.0 wake number")
	contains(wiki, "2.5 studs", "WIKI 0.96.0 catch number")
	contains(wiki, "QC_GUARDIANS_V81.md", "WIKI 0.96.0 guardian doc link")
	contains(wiki, "Movement Feel release", "WIKI 0.95.0 movement feel sentence")
	contains(wiki, "38 edits", "WIKI 0.95.0 edit count")
	contains(wiki, "60 studs over 0.60 s", "WIKI 0.95.0 dash numbers")
	contains(wiki, "QC_MOVEMENT_V81.md", "WIKI 0.95.0 movement doc link")
	contains(wiki, "Audio Mix release", "WIKI 0.94.0 audio mix sentence")
	contains(wiki, "11 edits", "WIKI 0.94.0 edit count")
	contains(wiki, "45 sounds", "WIKI 0.94.0 sound count")
	contains(wiki, "QC_AUDIO_V81.md", "WIKI 0.94.0 audio doc link")
	contains(wiki, "UI Wiring release", "WIKI 0.93.0 UI wiring sentence")
	contains(wiki, "round 2", "WIKI 0.93.0 round 2")
	contains(wiki, "2,819 / 3,000", "WIKI 0.93.0 part total")
	contains(wiki, "2,830 / 3,000", "WIKI 0.93.0 proxy total")
	contains(wiki, "UI_WIRE_V82.md", "WIKI 0.93.0 wire doc link")
	contains(wiki, "Ground Fix release", "WIKI 0.92.0 ground fix sentence")
	contains(wiki, "378 property edits on 297 parts", "WIKI 0.92.0 edit totals")
	contains(wiki, "2,819 / 3,000", "WIKI 0.92.0 part total")
	contains(wiki, "2,830 / 3,000", "WIKI 0.92.0 proxy total")
	contains(wiki, "QC_TERRAIN_V81.md", "WIKI 0.92.0 terrain QC doc link")
	contains(wiki, "Unit Colours release", "WIKI 0.91.0 unit colours sentence")
	contains(wiki, "60 change records and 75 part paint rows", "WIKI 0.91.0 edit totals")
	contains(wiki, "2,819 / 3,000", "WIKI 0.91.0 part total")
	contains(wiki, "2,830 / 3,000", "WIKI 0.91.0 proxy total")
	contains(wiki, "QC_UNITS_V81.md", "WIKI 0.91.0 unit QC doc link")
	contains(wiki, "Perf Headroom release", "WIKI 0.90.0 perf headroom sentence")
	contains(wiki, "163 parts and 163 proxies", "WIKI 0.90.0 freed totals")
	contains(wiki, "2,819 / 3,000", "WIKI 0.90.0 part total")
	contains(wiki, "2,830 / 3,000", "WIKI 0.90.0 proxy total")
	contains(wiki, "ZoneNatureV80", "WIKI 0.90.0 zone nature layer")
	contains(wiki, "PERF_HEADROOM_V81.md", "WIKI 0.90.0 perf doc link")
	contains(wiki, "QC_TREES_V80.md", "WIKI 0.90.0 trees doc link")
	contains(wiki, "UI Wire release", "WIKI 0.89.0 UI wire sentence")
	contains(wiki, "9-slice frames", "WIKI 0.89.0 frames")
	contains(wiki, "GuiTheme.Art.Wire", "WIKI 0.89.0 wire table")
	contains(wiki, "13 px text floor", "WIKI 0.89.0 text floor")
	contains(wiki, "UI Art Upload release", "WIKI 0.88.0 UI art sentence")
	contains(wiki, "45 UI panel art PNGs", "WIKI 0.88.0 upload count")
	contains(wiki, "GuiTheme.Art.AssetIds", "WIKI 0.88.0 asset ids")
	contains(wiki, "Hatch, Guardian and Player Clips release", "WIKI 0.87.0 clips sentence")
	contains(wiki, "player_sprint_heavy_v81", "WIKI 0.87.0 heavy player clip")
	contains(wiki, "guardian_catch_v81", "WIKI 0.87.0 guardian catch clip")
	contains(wiki, "New Trees release", "WIKI 0.86.0 new trees sentence")
	contains(wiki, "Heavy Idle and Walk release", "WIKI 0.85.0 heavy idle and walk sentence")
	contains(wiki, "Economy Stations release", "WIKI 0.84.0 economy stations sentence")
	contains(wiki, "Zone Dressing", "WIKI 0.83.0 zone dressing sentence")
	contains(wiki, "Model Scale Pass", "WIKI 0.82.0 model scale sentence")
	contains(wiki, "UI Text and Voice", "WIKI 0.81.0 UI text sentence")
	contains(wiki, "World Merge", "WIKI 0.80.0 world merge sentence")
	contains(wiki, "Movement and Dash Pass", "WIKI 0.79.0 movement dash sentence")
	contains(wiki, "Guardian Accessories Pass", "WIKI 0.78.0 guardian accessories sentence")
	contains(wiki, "R15 Accessories Packs 2 to 6", "WIKI 0.77.0 accessories sentence")
	contains(wiki, "R15 Base Plus Accessories", "WIKI 0.76.0 accessories sentence")
	contains(wiki, "R15 Rig Audit", "WIKI 0.75.0 rig audit sentence")
	contains(wiki, "Fair Play Follow-up", "WIKI 0.74.0 fair play sentence")
	contains(wiki, "Zone Music Loop Pass", "WIKI 0.73.0 music sentence")
	contains(wiki, "| Producer | 280,000 coins | 265,000 coins | +30 coins per second |", "WIKI Producer row")
	contains(wiki, "| Crimson Break | Mythic | `#E0362F` | 380,000 |", "WIKI Crimson Break row")
	contains(wiki, "| The Breaker | The Breaker | Legendary | 260,000 |", "WIKI Breaker row")
	contains(wiki, "maximum level is 35, which gives 21,910 Speed", "WIKI treadmill max")
	contains(wiki, "Dust Runner", "WIKI trails table")
	contains(wiki, "Teenage Mercenary", "WIKI summons table")
	contains(wiki, "Mythic | 15", "WIKI Mythic income")
	contains(wiki, "Rebirth needs 1,000 Speed", "WIKI rebirth threshold")
	local plan = fs.readFile("../docs/LAUNCH_PLAN.md")
	contains(plan, "| Version | `0.113.0` |", "LAUNCH_PLAN version row")
	contains(plan, "| `0.113.0` |", "LAUNCH_PLAN v113 row")
	contains(plan, "apply_steal_v113.luau --apply", "LAUNCH_PLAN 0.113 apply script")
	contains(plan, "STEAL_V113.md", "LAUNCH_PLAN 0.113 doc link")
	contains(plan, "| `0.112.0` |", "LAUNCH_PLAN v112 row")
	contains(plan, "apply_pacing_v112.luau --apply", "LAUNCH_PLAN 0.112 apply script")
	contains(plan, "| `0.111.0` |", "LAUNCH_PLAN v111 row")
	contains(plan, "apply_retention_v111.luau --apply", "LAUNCH_PLAN 0.111 apply script")
	contains(plan, "RETENTION_V111.md", "LAUNCH_PLAN 0.111 retention doc link")
	contains(plan, "| `0.110.0` |", "LAUNCH_PLAN v110 row")
	contains(plan, "apply_guardianchase_v110.luau --apply", "LAUNCH_PLAN 0.110 apply script")
	contains(plan, "GUARDIAN_CHASE_V110.md", "LAUNCH_PLAN 0.110 guardian chase doc link")
	contains(plan, "| `0.109.0` |", "LAUNCH_PLAN v109 row")
	contains(plan, "apply_firstminute_v109.luau --apply", "LAUNCH_PLAN 0.109 apply script")
	contains(plan, "apply_firstminute_v108.luau --apply", "LAUNCH_PLAN 0.108 apply script")
	contains(plan, "FIRST_MINUTE_V108.md", "LAUNCH_PLAN 0.109 first minute doc link")
	contains(plan, "| `0.107.0` |", "LAUNCH_PLAN v107 row")
	contains(plan, "apply_s3.luau --apply", "LAUNCH_PLAN 0.107 apply script")
	contains(plan, "rollback_s3.json", "LAUNCH_PLAN 0.107 rollback file")
	contains(plan, "1,967 parts", "LAUNCH_PLAN 0.107 part count")
	contains(plan, "QC_GUARDIAN_V81.md", "LAUNCH_PLAN 0.107 guardian doc link")
	contains(plan, "| `0.106.0` |", "LAUNCH_PLAN v106 row")
	contains(plan, "apply_qcpickupv81.luau --apply", "LAUNCH_PLAN 0.106 apply script")
	contains(plan, "rollback_qcpickupv81.json", "LAUNCH_PLAN 0.106 rollback file")
	contains(plan, "1,972 parts", "LAUNCH_PLAN 0.106 part count")
	contains(plan, "QC_PICKUP_V81.md", "LAUNCH_PLAN 0.106 pickup doc link")
	contains(plan, "| `0.105.0` |", "LAUNCH_PLAN v105 row")
	contains(plan, "apply_qcppackv81.luau --apply", "LAUNCH_PLAN 0.105 apply script")
	contains(plan, "rollback_qcppackv81.json", "LAUNCH_PLAN 0.105 rollback file")
	contains(plan, "1,972 parts", "LAUNCH_PLAN 0.105 part count")
	contains(plan, "QC_PACK_V81.md", "LAUNCH_PLAN 0.105 pack doc link")
	contains(plan, "| `0.104.0` |", "LAUNCH_PLAN v104 row")
	contains(plan, "| `0.103.0` |", "LAUNCH_PLAN v103 row")
	contains(plan, "apply_qcstationsv81.luau", "LAUNCH_PLAN 0.103 apply script")
	contains(plan, "rollback_qcstationsv81.json", "LAUNCH_PLAN 0.103 rollback file")
	contains(plan, "2,896 / 3,000", "LAUNCH_PLAN 0.103 proxy total")
	contains(plan, "QC_STATIONS_V81.md", "LAUNCH_PLAN 0.103 station doc link")
	contains(plan, "| `0.102.0` |", "LAUNCH_PLAN v102 row")
	contains(plan, "apply_qchelpersv81_s2.luau", "LAUNCH_PLAN 0.102 apply script")
	contains(plan, "rollback_qchelpersv81_s2.json", "LAUNCH_PLAN 0.102 rollback file")
	contains(plan, "137422559062990", "LAUNCH_PLAN 0.102 intern id")
	contains(plan, "QC_HELPERS_V81.md", "LAUNCH_PLAN 0.102 helper doc link")
	contains(plan, "| `0.101.0` |", "LAUNCH_PLAN v101 row")
	contains(plan, "apply_qchelpersv81.luau", "LAUNCH_PLAN 0.101 apply script")
	contains(plan, "rollback_qchelpersv81.json", "LAUNCH_PLAN 0.101 rollback file")
	contains(plan, "54 rig-row source edits", "LAUNCH_PLAN 0.101 edit count")
	contains(plan, "2,819 / 3,000", "LAUNCH_PLAN 0.101 part total")
	contains(plan, "2,830 / 3,000", "LAUNCH_PLAN 0.101 proxy total")
	contains(plan, "QC_HELPERS_V81.md", "LAUNCH_PLAN 0.101 helper doc link")
	contains(plan, "| `0.100.0` |", "LAUNCH_PLAN v100 row")
	contains(plan, "apply_qcterrainv81_s2.luau", "LAUNCH_PLAN 0.100 apply script")
	contains(plan, "rollback_qcterrainv81_s2.json", "LAUNCH_PLAN 0.100 rollback file")
	contains(plan, "88 edits on 56 parts", "LAUNCH_PLAN 0.100 edit count")
	contains(plan, "2,819 / 3,000", "LAUNCH_PLAN 0.100 part total")
	contains(plan, "2,830 / 3,000", "LAUNCH_PLAN 0.100 proxy total")
	contains(plan, "QC_TERRAIN_V81.md", "LAUNCH_PLAN 0.100 terrain doc link")
	contains(plan, "| `0.99.0` |", "LAUNCH_PLAN v99 row")
	contains(plan, "apply_qcguardv81_s2.luau", "LAUNCH_PLAN 0.99 apply script")
	contains(plan, "140318883327035", "LAUNCH_PLAN 0.99 g6 id")
	contains(plan, "140557440864630", "LAUNCH_PLAN 0.99 g4 id")
	contains(plan, "5,942 total", "LAUNCH_PLAN 0.99 accessory triangle total")
	contains(plan, "R15 body tables byte-identical", "LAUNCH_PLAN 0.99 body guard")
	contains(plan, "2,819 / 3,000", "LAUNCH_PLAN 0.99 part total")
	contains(plan, "2,830 / 3,000", "LAUNCH_PLAN 0.99 proxy total")
	contains(plan, "| `0.98.0` |", "LAUNCH_PLAN v98 row")
	contains(plan, "apply_qcunitv81_s2.luau", "LAUNCH_PLAN 0.98 apply script")
	contains(plan, "asset_ids_v81_stage2.json", "LAUNCH_PLAN 0.98 asset ids file")
	contains(plan, "27,748 total", "LAUNCH_PLAN 0.98 accessory triangle total")
	contains(plan, "R15 body tables byte-identical", "LAUNCH_PLAN 0.98 body guard")
	contains(plan, "2,819 / 3,000", "LAUNCH_PLAN 0.98 part total")
	contains(plan, "2,830 / 3,000", "LAUNCH_PLAN 0.98 proxy total")
	contains(plan, "QC_UNITS_V81.md", "LAUNCH_PLAN 0.98 doc link")
	contains(plan, "| `0.97.0` |", "LAUNCH_PLAN v97 row")
	contains(plan, "apply_vfx_wiring_v97.luau", "LAUNCH_PLAN 0.97 wiring script")
	contains(plan, "25 anchored edits", "LAUNCH_PLAN 0.97 edit count")
	contains(plan, "VFX_V81.md", "LAUNCH_PLAN 0.97 vfx doc link")
	contains(plan, "35/35", "LAUNCH_PLAN 0.97 vfx test count")
	contains(plan, "9/9", "LAUNCH_PLAN 0.97 wiring test count")
	contains(plan, "| `0.96.0` |", "LAUNCH_PLAN v96 row")
	contains(plan, "apply_qcguardv81.luau", "LAUNCH_PLAN 0.96 apply script")
	contains(plan, "5 anchored edits", "LAUNCH_PLAN 0.96 edit count")
	contains(plan, "2,819 / 3,000", "LAUNCH_PLAN 0.96 part total")
	contains(plan, "2,830 / 3,000", "LAUNCH_PLAN 0.96 proxy total")
	contains(plan, "QC_GUARDIANS_V81.md", "LAUNCH_PLAN 0.96 doc link")
	contains(plan, "| `0.95.0` |", "LAUNCH_PLAN v95 row")
	contains(plan, "apply_qcmovev81.luau", "LAUNCH_PLAN 0.95 apply script")
	contains(plan, "38 edits", "LAUNCH_PLAN 0.95 edit count")
	contains(plan, "2,819 / 3,000", "LAUNCH_PLAN 0.95 part total")
	contains(plan, "2,830 / 3,000", "LAUNCH_PLAN 0.95 proxy total")
	contains(plan, "QC_MOVEMENT_V81.md", "LAUNCH_PLAN 0.95 doc link")
	contains(plan, "| `0.94.0` |", "LAUNCH_PLAN v94 row")
	contains(plan, "apply_qcaudiov81.luau", "LAUNCH_PLAN 0.94 apply script")
	contains(plan, "11 edits", "LAUNCH_PLAN 0.94 edit count")
	contains(plan, "2,819 / 3,000", "LAUNCH_PLAN 0.94 part total")
	contains(plan, "2,830 / 3,000", "LAUNCH_PLAN 0.94 proxy total")
	contains(plan, "QC_AUDIO_V81.md", "LAUNCH_PLAN 0.94 doc link")
	contains(plan, "| `0.93.0` |", "LAUNCH_PLAN v93 row")
	contains(plan, "apply_uiwire_v82.luau", "LAUNCH_PLAN 0.93 apply script")
	contains(plan, "2,819 / 3,000", "LAUNCH_PLAN 0.93 part total")
	contains(plan, "2,830 / 3,000", "LAUNCH_PLAN 0.93 proxy total")
	contains(plan, "UI_WIRE_V82.md", "LAUNCH_PLAN 0.93 doc link")
	contains(plan, "| `0.92.0` |", "LAUNCH_PLAN v92 row")
	contains(plan, "apply_qcterrainv81.luau", "LAUNCH_PLAN 0.92 apply script")
	contains(plan, "378 property edits on 297 parts", "LAUNCH_PLAN 0.92 edit totals")
	contains(plan, "2,819 / 3,000", "LAUNCH_PLAN 0.92 part total")
	contains(plan, "2,830 / 3,000", "LAUNCH_PLAN 0.92 proxy total")
	contains(plan, "QC_TERRAIN_V81.md", "LAUNCH_PLAN 0.92 doc link")
	contains(plan, "| `0.91.0` |", "LAUNCH_PLAN v91 row")
	contains(plan, "apply_qcunitv81.luau", "LAUNCH_PLAN 0.91 apply script")
	contains(plan, "60 change records and 75 part paint rows", "LAUNCH_PLAN 0.91 edit totals")
	contains(plan, "2,819 / 3,000", "LAUNCH_PLAN 0.91 part total")
	contains(plan, "2,830 / 3,000", "LAUNCH_PLAN 0.91 proxy total")
	contains(plan, "QC_UNITS_V81.md", "LAUNCH_PLAN 0.91 doc link")
	contains(plan, "| `0.90.0` |", "LAUNCH_PLAN v90 row")
	contains(plan, "apply_perfv81.luau", "LAUNCH_PLAN 0.90 apply perf script")
	contains(plan, "apply_qctrees_s3.luau", "LAUNCH_PLAN 0.90 apply tree stage 3 script")
	contains(plan, "2,819 / 3,000", "LAUNCH_PLAN 0.90 part total")
	contains(plan, "2,830 / 3,000", "LAUNCH_PLAN 0.90 proxy total")
	contains(plan, "PERF_HEADROOM_V81.md", "LAUNCH_PLAN 0.90 perf doc link")
	contains(plan, "| `0.89.0` |", "LAUNCH_PLAN v89 row")
	contains(plan, "apply_uiwire_v81.luau", "LAUNCH_PLAN 0.89 apply script")
	contains(plan, "9-slice frames", "LAUNCH_PLAN 0.89 frames")
	contains(plan, "44 px close button", "LAUNCH_PLAN 0.89 close button")
	contains(plan, "| `0.88.0` |", "LAUNCH_PLAN v88 row")
	contains(plan, "45 `assets/ui_v81/` PNGs", "LAUNCH_PLAN 0.88.0 upload row")
	contains(plan, "2,964 / 3,000", "LAUNCH_PLAN 0.88.0 part budget")
	contains(plan, "| `0.87.0` |", "LAUNCH_PLAN v87 row")
	contains(plan, "89410383494932", "LAUNCH_PLAN 0.87.0 hatch id")
	contains(plan, "79935207032511", "LAUNCH_PLAN 0.87.0 double jump id")
	contains(plan, "| `0.86.0` |", "LAUNCH_PLAN v86 row")
	contains(plan, "| `0.85.0` |", "LAUNCH_PLAN v85 row")
	contains(plan, "| `0.84.0` |", "LAUNCH_PLAN v84 row")
	contains(plan, "| `0.83.0` |", "LAUNCH_PLAN v83 row")
	contains(plan, "| `0.82.0` |", "LAUNCH_PLAN v82 row")
	contains(plan, "| `0.81.0` |", "LAUNCH_PLAN v81 row")
	contains(plan, "| `0.80.0` |", "LAUNCH_PLAN v80 row")
	contains(plan, "| `0.79.0` |", "LAUNCH_PLAN v79 row")
	contains(plan, "| `0.78.0` |", "LAUNCH_PLAN v78 row")
	contains(plan, "| `0.77.0` |", "LAUNCH_PLAN v77 row")
	contains(plan, "| `0.76.0` |", "LAUNCH_PLAN v76 row")
	contains(plan, "| `0.75.0` |", "LAUNCH_PLAN v75 row")
	contains(plan, "| `0.74.0` |", "LAUNCH_PLAN v74 row")
	contains(plan, "| `0.73.0` |", "LAUNCH_PLAN v73 row")
	contains(plan, "| `0.72.0` |", "LAUNCH_PLAN v72 row")
	contains(plan, "| `0.72.0` |", "LAUNCH_PLAN v72 row")
	contains(plan, "| `0.71.0` |", "LAUNCH_PLAN v71 row")
	contains(plan, "| `0.70.0` |", "LAUNCH_PLAN v70 row")
	contains(plan, "| `0.69.0` |", "LAUNCH_PLAN v69 row")
	contains(plan, "| `0.68.0` |", "LAUNCH_PLAN v68 row")
	contains(plan, "| `0.67.0` |", "LAUNCH_PLAN v67 row")
	contains(plan, "| `0.66.0` |", "LAUNCH_PLAN v66 row")
	contains(plan, "| `0.65.0` |", "LAUNCH_PLAN new row")
	contains(plan, "| `0.64.0` |", "LAUNCH_PLAN look proof row")
	contains(plan, "| `0.63.0` |", "LAUNCH_PLAN ladder row")
	contains(plan, "| `0.62.0` |", "LAUNCH_PLAN 0.62 ladder row")
	contains(plan, "| `0.61.0` |", "LAUNCH_PLAN 0.61 ladder row")
	contains(plan, "| `0.55.0` |", "LAUNCH_PLAN earlier ladder row")
	contains(plan, "| Card income per second | Common 1, Rare 1.5, Epic 3, Legendary 7, Mythic 15 |", "plan Mythic row")
	contains(plan, "| Rebirth | 1,000 Speed; +25% additive", "plan rebirth row")
	local controls = fs.readFile("../docs/CONTROLS_GUIDE.md")
	contains(controls, "1,000 Speed", "CONTROLS rebirth threshold")
	contains(controls, "70 coins for +31 Speed", "CONTROLS treadmill level 1")
	local changelog = fs.readFile("../docs/CHANGELOG.md")
	contains(changelog, "Player notes from 0.13.0 to 0.113.0", "CHANGELOG intro range")
	contains(changelog, "## 0.113.0 (Roblox v109)", "CHANGELOG 0.113 heading")
	contains(changelog, "0.113.0 is the Steal Stages 1 and 2 release and is Roblox v109", "CHANGELOG 0.113 Roblox mapping")
	contains(changelog, "apply_steal_v113.luau --apply", "CHANGELOG 0.113 apply script")
	contains(changelog, "STEAL_V113.md", "CHANGELOG 0.113 doc link")
	contains(changelog, "## 0.112.0 (Roblox v108)", "CHANGELOG 0.112 heading")
	contains(changelog, "0.112.0 is the Early Pacing Fix release and is Roblox v108", "CHANGELOG 0.112 Roblox mapping")
	contains(changelog, "## 0.111.0 (Roblox v107)", "CHANGELOG 0.111 heading")
	contains(changelog, "0.111.0 is the Retention Stages 1 to 5 release and is Roblox v107", "CHANGELOG 0.111 Roblox mapping")
	contains(changelog, "apply_retention_v111.luau --apply", "CHANGELOG 0.111 apply script")
	contains(changelog, "RETENTION_V111.md", "CHANGELOG 0.111 retention doc link")
	contains(changelog, "## 0.110.0 (Roblox v106)", "CHANGELOG 0.110 heading")
	contains(changelog, "0.110.0 is the Guardian Chase release and is Roblox v106", "CHANGELOG 0.110 Roblox mapping")
	contains(changelog, "apply_guardianchase_v110.luau --apply", "CHANGELOG 0.110 apply script")
	contains(changelog, "## 0.109.0 (Roblox v105)", "CHANGELOG 0.109 heading")
	contains(changelog, "0.109.0 is the First Minute release and is Roblox v105", "CHANGELOG 0.109 Roblox mapping")
	contains(changelog, "apply_firstminute_v109.luau --apply", "CHANGELOG 0.109 apply script")
	contains(changelog, "## 0.108.0 (Roblox v104)", "CHANGELOG 0.108 heading")
	contains(changelog, "0.108.0 is the First Minute release and is Roblox v104", "CHANGELOG 0.108 Roblox mapping")
	contains(changelog, "apply_firstminute_v108.luau --apply", "CHANGELOG 0.108 apply script")
	contains(changelog, "FIRST_MINUTE_V108.md", "CHANGELOG 0.108 first minute doc link")
	contains(changelog, "## 0.107.0 (Roblox v103)", "CHANGELOG 0.107 heading")
	contains(changelog, "0.107.0 is the Guardian Nests Stage 3 release and is Roblox v103", "CHANGELOG 0.107 Roblox mapping")
	contains(changelog, "apply_s3.luau --apply", "CHANGELOG 0.107 apply script")
	contains(changelog, "rollback_s3.json", "CHANGELOG 0.107 rollback file")
	contains(changelog, "## 0.106.0 (Roblox v101)", "CHANGELOG 0.106 heading")
	contains(changelog, "0.106.0 is the Pack Pickup and Hatch Pad release and is Roblox v101", "CHANGELOG 0.106 Roblox mapping")
	contains(changelog, "apply_qcpickupv81.luau --apply", "CHANGELOG 0.106 apply script")
	contains(changelog, "rollback_qcpickupv81.json", "CHANGELOG 0.106 rollback file")
	contains(changelog, "QC_PICKUP_V81.md", "CHANGELOG 0.106 pickup doc link")
	contains(changelog, "## 0.105.0 (Roblox v100)", "CHANGELOG 0.105 heading")
	contains(changelog, "0.105.0 is the Pack Podiums and Pickup QC release and is Roblox v100", "CHANGELOG 0.105 Roblox mapping")
	contains(changelog, "apply_qcppackv81.luau --apply", "CHANGELOG 0.105 apply script")
	contains(changelog, "rollback_qcppackv81.json", "CHANGELOG 0.105 rollback file")
	contains(changelog, "QC_PACK_V81.md", "CHANGELOG 0.105 pack doc link")
	contains(changelog, "## 0.104.0 (Roblox v99)", "CHANGELOG 0.104 heading")
	contains(changelog, "0.104.0 is the Station Sign Text and Part Merges release and is Roblox v99", "CHANGELOG 0.104 Roblox mapping")
	contains(changelog, "## 0.103.0 (Roblox v98)", "CHANGELOG 0.103 heading")
	contains(changelog, "0.103.0 is the Station and Sign Cleanup release and is Roblox v98", "CHANGELOG 0.103 Roblox mapping")
	contains(changelog, "apply_qcstationsv81.luau", "CHANGELOG 0.103 apply script")
	contains(changelog, "rollback_qcstationsv81.json", "CHANGELOG 0.103 rollback file")
	contains(changelog, "1,992 parts", "CHANGELOG 0.103 workspace count")
	contains(changelog, "QC_STATIONS_V81.md", "CHANGELOG 0.103 station doc link")
	contains(changelog, "## 0.102.0 (Roblox v97)", "CHANGELOG 0.102 heading")
	contains(changelog, "0.102.0 is the Helper Model Rebuild release and is Roblox v97", "CHANGELOG 0.102 Roblox mapping")
	contains(changelog, "apply_qchelpersv81_s2.luau", "CHANGELOG 0.102 apply script")
	contains(changelog, "rollback_qchelpersv81_s2.json", "CHANGELOG 0.102 rollback file")
	contains(changelog, "## 0.101.0 (Roblox v96)", "CHANGELOG 0.101 heading")
	contains(changelog, "0.101.0 is the Helper Proportion QC release and is Roblox v96", "CHANGELOG 0.101 Roblox mapping")
	contains(changelog, "apply_qchelpersv81.luau", "CHANGELOG 0.101 apply script")
	contains(changelog, "rollback_qchelpersv81.json", "CHANGELOG 0.101 rollback file")
	contains(changelog, "54 rig-row source edits", "CHANGELOG 0.101 edit count")
	contains(changelog, "## 0.100.0 (Roblox v95)", "CHANGELOG 0.100 heading")
	contains(changelog, "0.100.0 is the Terrain Stage 2 release and is Roblox v95", "CHANGELOG 0.100 Roblox mapping")
	contains(changelog, "apply_qcterrainv81_s2.luau", "CHANGELOG 0.100 apply script")
	contains(changelog, "rollback_qcterrainv81_s2.json", "CHANGELOG 0.100 rollback file")
	contains(changelog, "88 edits on 56 parts", "CHANGELOG 0.100 edit count")
	contains(changelog, "2,839", "CHANGELOG 0.100 worst case proxy total")
	contains(changelog, "QC_TERRAIN_V81.md", "CHANGELOG 0.100 terrain doc link")
	contains(changelog, "## 0.99.0 (Roblox v94)", "CHANGELOG 0.99 heading")
	contains(changelog, "0.99.0 is the Guardian Looks Stage 2 release and is Roblox v94", "CHANGELOG 0.99 Roblox mapping")
	contains(changelog, "apply_qcguardv81_s2.luau", "CHANGELOG 0.99 apply script")
	contains(changelog, "140318883327035", "CHANGELOG 0.99 g6 id")
	contains(changelog, "140557440864630", "CHANGELOG 0.99 g4 id")
	contains(changelog, "5,942", "CHANGELOG 0.99 accessory triangle total")
	contains(changelog, "2,819 / 3,000", "CHANGELOG 0.99 part total")
	contains(changelog, "2,830 / 3,000", "CHANGELOG 0.99 proxy total")
	contains(changelog, "## 0.98.0 (Roblox v93)", "CHANGELOG 0.98 heading")
	contains(changelog, "0.98.0 is the Unit Looks Stage 2 release and is Roblox v93", "CHANGELOG 0.98 Roblox mapping")
	contains(changelog, "apply_qcunitv81_s2.luau", "CHANGELOG 0.98 apply script")
	contains(changelog, "asset_ids_v81_stage2.json", "CHANGELOG 0.98 asset ids file")
	contains(changelog, "docs/QC_UNITS_V81.md", "CHANGELOG 0.98 doc link")
	contains(changelog, "27,748 total", "CHANGELOG 0.98 accessory triangle total")
	contains(changelog, "2,819 / 3,000", "CHANGELOG 0.98 part total")
	contains(changelog, "held and not uploaded", "CHANGELOG 0.98 guardian held note")
	contains(changelog, "## 0.97.0 (Roblox v92)", "CHANGELOG 0.97 heading")
	contains(changelog, "0.97.0 is the Effects release and is Roblox v92", "CHANGELOG 0.97 Roblox mapping")
	contains(changelog, "apply_vfx_wiring_v97.luau", "CHANGELOG 0.97 wiring script")
	contains(changelog, "docs/VFX_V81.md", "CHANGELOG 0.97 vfx doc link")
	contains(changelog, "25 anchored edits", "CHANGELOG 0.97 edit count")
	contains(changelog, "35/35", "CHANGELOG 0.97 vfx test count")
	contains(changelog, "9/9", "CHANGELOG 0.97 wiring test count")
	contains(changelog, "1070 Lune tests", "CHANGELOG 0.97 test count")
	contains(changelog, "2,819 / 3,000", "CHANGELOG 0.97 part total")
	contains(changelog, "2,830 / 3,000", "CHANGELOG 0.97 proxy total")
	contains(changelog, "## 0.96.0 (Roblox v91)", "CHANGELOG 0.96 heading")
	contains(changelog, "0.96.0 is the Guardian Fairness release and is Roblox v91", "CHANGELOG 0.96 Roblox mapping")
	contains(changelog, "apply_qcguardv81.luau", "CHANGELOG 0.96 apply script")
	contains(changelog, "docs/QC_GUARDIANS_V81.md", "CHANGELOG 0.96 doc link")
	contains(changelog, "5 anchored edits", "CHANGELOG 0.96 edit count")
	contains(changelog, "34/34", "CHANGELOG 0.96 check count")
	contains(changelog, "29/29", "CHANGELOG 0.96 test count")
	contains(changelog, "2,819 / 3,000", "CHANGELOG 0.96 part total")
	contains(changelog, "2,830 / 3,000", "CHANGELOG 0.96 proxy total")
	contains(changelog, "1070 Lune tests", "CHANGELOG 0.96 test count")
	contains(changelog, "## 0.95.0 (Roblox v90)", "CHANGELOG 0.95 heading")
	contains(changelog, "0.95.0 is the Movement Feel release and is Roblox v90", "CHANGELOG 0.95 Roblox mapping")
	contains(changelog, "apply_qcmovev81.luau", "CHANGELOG 0.95 apply script")
	contains(changelog, "docs/QC_MOVEMENT_V81.md", "CHANGELOG 0.95 doc link")
	contains(changelog, "38 edits", "CHANGELOG 0.95 edit count")
	contains(changelog, "70/70", "CHANGELOG 0.95 check count")
	contains(changelog, "53/53", "CHANGELOG 0.95 test count")
	contains(changelog, "2,819 / 3,000", "CHANGELOG 0.95 part total")
	contains(changelog, "2,830 / 3,000", "CHANGELOG 0.95 proxy total")
	contains(changelog, "1070 Lune tests", "CHANGELOG 0.95 test count")
	contains(changelog, "## 0.94.0 (Roblox v89)", "CHANGELOG 0.94 heading")
	contains(changelog, "0.94.0 is the Audio Mix release and is Roblox v89", "CHANGELOG 0.94 Roblox mapping")
	contains(changelog, "apply_qcaudiov81.luau", "CHANGELOG 0.94 apply script")
	contains(changelog, "docs/QC_AUDIO_V81.md", "CHANGELOG 0.94 doc link")
	contains(changelog, "11 edits", "CHANGELOG 0.94 edit count")
	contains(changelog, "39/39", "CHANGELOG 0.94 check count")
	contains(changelog, "2,819 / 3,000", "CHANGELOG 0.94 part total")
	contains(changelog, "2,830 / 3,000", "CHANGELOG 0.94 proxy total")
	contains(changelog, "1070 Lune tests", "CHANGELOG 0.94 test count")
	contains(changelog, "## 0.93.0 (Roblox v88)", "CHANGELOG 0.93 heading")
	contains(changelog, "0.93.0 is the UI Wiring release and is Roblox v88", "CHANGELOG 0.93 Roblox mapping")
	contains(changelog, "apply_uiwire_v82.luau", "CHANGELOG 0.93 apply script")
	contains(changelog, "docs/UI_WIRE_V82.md", "CHANGELOG 0.93 doc link")
	contains(changelog, "HudClient", "CHANGELOG 0.93 HudClient")
	contains(changelog, "PropClient", "CHANGELOG 0.93 PropClient")
	contains(changelog, "TreadmillClient", "CHANGELOG 0.93 TreadmillClient")
	contains(changelog, "2,819 / 3,000", "CHANGELOG 0.93 part total")
	contains(changelog, "2,830 / 3,000", "CHANGELOG 0.93 proxy total")
	contains(changelog, "1070 Lune tests", "CHANGELOG 0.93 test count")
	contains(changelog, "## 0.92.0 (Roblox v87)", "CHANGELOG 0.92 heading")
	contains(changelog, "0.92.0 is the Ground Fix release and is Roblox v87", "CHANGELOG 0.92 Roblox mapping")
	contains(changelog, "apply_qcterrainv81.luau", "CHANGELOG 0.92 apply script")
	contains(changelog, "docs/QC_TERRAIN_V81.md", "CHANGELOG 0.92 doc link")
	contains(changelog, "378 property edits on 297 parts", "CHANGELOG 0.92 edit totals")
	contains(changelog, "2,819 / 3,000", "CHANGELOG 0.92 part total")
	contains(changelog, "2,830 / 3,000", "CHANGELOG 0.92 proxy total")
	contains(changelog, "rollback_v81.json", "CHANGELOG 0.92 rollback manifest")
	contains(changelog, "1070 Lune tests", "CHANGELOG 0.92 test count")
	contains(changelog, "## 0.91.0 (Roblox v86)", "CHANGELOG 0.91 heading")
	contains(changelog, "0.91.0 is the Unit Colours release and is Roblox v86", "CHANGELOG 0.91 Roblox mapping")
	contains(changelog, "apply_qcunitv81.luau", "CHANGELOG 0.91 apply script")
	contains(changelog, "docs/QC_UNITS_V81.md", "CHANGELOG 0.91 doc link")
	contains(changelog, "60 change records and 75 part paint rows", "CHANGELOG 0.91 edit totals")
	contains(changelog, "2,819 / 3,000", "CHANGELOG 0.91 part total")
	contains(changelog, "2,830 / 3,000", "CHANGELOG 0.91 proxy total")
	contains(changelog, "rollback_qcunitv81.json", "CHANGELOG 0.91 rollback manifest")
	contains(changelog, "1070 Lune tests", "CHANGELOG 0.91 test count")
	contains(changelog, "## 0.90.0 (Roblox v85)", "CHANGELOG 0.90 heading")
	contains(changelog, "0.90.0 is the Perf Headroom release and is Roblox v85", "CHANGELOG 0.90 Roblox mapping")
	contains(changelog, "apply_perfv81.luau", "CHANGELOG 0.90 perf apply script")
	contains(changelog, "apply_qctrees_s3.luau", "CHANGELOG 0.90 tree apply script")
	contains(changelog, "docs/PERF_HEADROOM_V81.md", "CHANGELOG 0.90 perf doc link")
	contains(changelog, "docs/QC_TREES_V80.md", "CHANGELOG 0.90 tree doc link")
	contains(changelog, "163 parts and 163 proxies", "CHANGELOG 0.90 freed totals")
	contains(changelog, "2,819 / 3,000", "CHANGELOG 0.90 part total")
	contains(changelog, "2,830 / 3,000", "CHANGELOG 0.90 proxy total")
	contains(changelog, "1013 Lune tests", "CHANGELOG 0.90 test count")
	contains(changelog, "## 0.89.0 (Roblox v84)", "CHANGELOG 0.89 heading")
	contains(changelog, "0.89.0 is the UI Wire release and is Roblox v84", "CHANGELOG 0.89 Roblox mapping")
	contains(changelog, "apply_uiwire_v81.luau", "CHANGELOG 0.89 apply script")
	contains(changelog, "GuiTheme.Art.Wire", "CHANGELOG 0.89 wire table")
	contains(changelog, "13 px", "CHANGELOG 0.89 text floor")
	contains(changelog, "997 Lune tests", "CHANGELOG 0.89 test count")
	contains(changelog, "## 0.88.0 (Roblox v83)", "CHANGELOG 0.88 heading")
	contains(changelog, "0.88.0 is the UI Art Upload release and is Roblox v83", "CHANGELOG 0.88 Roblox mapping")
	contains(changelog, "devtools/uiv81/asset_ids.json", "CHANGELOG 0.88 ledger")
	contains(changelog, "106501818389398", "CHANGELOG 0.88 panel_frame id")
	contains(changelog, "84828917938060", "CHANGELOG 0.88 ambience id")
	contains(changelog, "## 0.87.0 (Roblox v82)", "CHANGELOG 0.87 heading")
	contains(changelog, "0.87.0 is the Hatch, Guardian and Player Clips release and is Roblox v82", "CHANGELOG 0.87 Roblox mapping")
	contains(changelog, "docs/ANIM_PLAYER_V81.md", "CHANGELOG ANIM_PLAYER_V81 link")
	contains(changelog, "89410383494932", "CHANGELOG hatch pop id")
	contains(changelog, "135967320626358", "CHANGELOG guardian wake id")
	contains(changelog, "79935207032511", "CHANGELOG double jump id")
	contains(changelog, "## 0.86.0 (Roblox v81)", "CHANGELOG 0.86 heading")
	contains(changelog, "0.86.0 is the New Trees release and is Roblox v81", "CHANGELOG 0.86 Roblox mapping")
	contains(changelog, "docs/QC_TREES_V80.md", "CHANGELOG QC_TREES_V80 link")
	contains(changelog, "## 0.85.0 (Roblox v80)", "CHANGELOG 0.85 heading")
	contains(changelog, "0.85.0 is the Heavy Idle and Walk release and is Roblox v80", "CHANGELOG 0.85 Roblox mapping")
	contains(changelog, "docs/ANIM_V81.md", "CHANGELOG ANIM_V81 link")
	contains(changelog, "95335671051802", "CHANGELOG idle_heavy_v81 asset id")
	contains(changelog, "94184246698900", "CHANGELOG walk_heavy_v81 asset id")
	contains(changelog, "## 0.84.0 (Roblox v79)", "CHANGELOG 0.84 heading")
	contains(changelog, "0.84.0 is the Economy Stations release and is Roblox v79", "CHANGELOG 0.84 Roblox mapping")
	contains(changelog, "docs/STATIONS_V80.md", "CHANGELOG STATIONS_V80 link")
	contains(changelog, "## 0.83.0 (Roblox v78)", "CHANGELOG 0.83 heading")
	contains(changelog, "0.83.0 is the Zone Dressing release and is Roblox v78", "CHANGELOG 0.83 Roblox mapping")
	contains(changelog, "docs/ZONEDRESS_V80.md", "CHANGELOG ZONEDRESS_V80 link")
	contains(changelog, "## 0.82.0 (Roblox v77)", "CHANGELOG 0.82 heading")
	contains(changelog, "0.82.0 is the Model Scale Pass release and is Roblox v77", "CHANGELOG 0.82 Roblox mapping")
	contains(changelog, "docs/SCALE_V80.md", "CHANGELOG SCALE_V80 link")
	contains(changelog, "## 0.81.0 (Roblox v76)", "CHANGELOG 0.81 heading")
	contains(changelog, "0.81.0 is the UI Text and Voice release and is Roblox v76", "CHANGELOG 0.81 Roblox mapping")
	contains(changelog, "docs/UI_TEXT_V80.md", "CHANGELOG UI_TEXT_V80 link")
	contains(changelog, "## 0.80.0 (Roblox v74)", "CHANGELOG 0.80 heading")
	contains(changelog, "0.80.0 is the World Merge release and is Roblox v74", "CHANGELOG 0.80 Roblox mapping")
	contains(changelog, "docs/TERRAIN_V78.md", "CHANGELOG TERRAIN_V78 link")
	contains(changelog, "docs/SECTIONS_V78.md", "CHANGELOG SECTIONS_V78 link")
	contains(changelog, "docs/ATMOS_V78.md", "CHANGELOG ATMOS_V78 link")
	contains(changelog, "## 0.79.0 (Roblox v72)", "CHANGELOG 0.79 heading")
	contains(changelog, "## 0.78.0 (Roblox v71)", "CHANGELOG 0.78 heading")
	contains(changelog, "## 0.77.0 (Roblox v69)", "CHANGELOG 0.77 heading")
	contains(changelog, "## 0.76.0 (Roblox v68)", "CHANGELOG 0.76 heading")
	contains(changelog, "0.78.0 is the Guardian Accessories Pass release and is Roblox v71", "CHANGELOG 0.78 Roblox mapping")
	contains(changelog, "0.79.0 is the Movement and Dash Pass release and is Roblox v72", "CHANGELOG 0.79 Roblox mapping")
	contains(changelog, "docs/MOVEMENT_V79.md", "CHANGELOG MOVEMENT_V79 link")
	contains(changelog, "0.77.0 is the R15 Accessories Packs 2 to 6 release and is Roblox v69", "CHANGELOG 0.77 Roblox mapping")
	contains(changelog, "docs/R15_ACCESSORIES_V78.md", "CHANGELOG R15_ACCESSORIES_V78 link")
	contains(changelog, "docs/R15_ACCESSORIES_V77.md", "CHANGELOG R15_ACCESSORIES_V77 link")
	contains(changelog, "## 0.75.0 (Roblox v67)", "CHANGELOG top heading")
	contains(changelog, "## 0.74.0 (Roblox v66)", "CHANGELOG 0.74 heading")
	contains(changelog, "## 0.73.0 (Roblox v65)", "CHANGELOG 0.73 heading")
	contains(changelog, "## 0.72.0 (Roblox v64)", "CHANGELOG 0.72 heading")
	contains(changelog, "## 0.71.0 (Roblox v64)", "CHANGELOG 0.71 heading")
	contains(changelog, "## 0.70.0 (Roblox v63)", "CHANGELOG 0.70 heading")
	contains(changelog, "## 0.69.0 (Roblox v62)", "CHANGELOG 0.69 heading")
	contains(changelog, "## 0.68.0 (Roblox v61)", "CHANGELOG 0.68 heading")
	contains(changelog, "## 0.67.0 (Roblox v60)", "CHANGELOG 0.67 heading")
	contains(changelog, "## 0.66.0 (Roblox v59)", "CHANGELOG 0.66 heading")
	contains(changelog, "## 0.65.0 (Roblox v59)", "CHANGELOG 0.65 heading")
	contains(changelog, "## 0.64.0 (Roblox v58)", "CHANGELOG 0.64 heading")
	contains(changelog, "## 0.63.0 (Roblox v58)", "CHANGELOG 0.63 heading")
	contains(changelog, "## 0.62.0 (Roblox v57)", "CHANGELOG 0.62 heading")
	contains(changelog, "## 0.61.0 (Roblox v56)", "CHANGELOG 0.61 heading")
	contains(changelog, "0.55.0 is Roblox v55", "CHANGELOG Roblox mapping")
	contains(changelog, "0.61.0 is the Apply Review Fixes release and is Roblox v56", "CHANGELOG 0.61 Roblox mapping")
	contains(
		changelog,
		"0.62.0 is the Economy Pacing Simulation release and is Roblox v57",
		"CHANGELOG 0.62 Roblox mapping"
	)
	contains(
		changelog,
		"0.63.0 is the Cost Label Layout Check release and is Roblox v58",
		"CHANGELOG 0.63 Roblox mapping"
	)
	contains(
		changelog,
		"0.64.0 is the Live Look Proof and Launch Packet v58 release and keeps Roblox v58",
		"CHANGELOG 0.64 Roblox mapping"
	)
	contains(
		changelog,
		"0.65.0 is the Units Grid and Welcome Back Faults release and is Roblox v59",
		"CHANGELOG 0.65 Roblox mapping"
	)
	contains(
		changelog,
		"0.66.0 is the Full Screen Re-Check v59 release, is art and docs only and keeps Roblox v59",
		"CHANGELOG 0.66 Roblox mapping"
	)
	contains(
		changelog,
		"0.67.0 is the Phone Performance Recheck v59 release and is Roblox v60",
		"CHANGELOG 0.67 Roblox mapping"
	)
	contains(
		changelog,
		"0.68.0 is the Exploit and Fair Play Audit release and is Roblox v61",
		"CHANGELOG 0.68 Roblox mapping"
	)
	contains(
		changelog,
		"0.69.0 is the Save Soak and Rejoin Test release and is Roblox v62",
		"CHANGELOG 0.69 Roblox mapping"
	)
	contains(
		changelog,
		"0.73.0 is the Zone Music Loop Pass release and is Roblox v65",
		"CHANGELOG 0.73 Roblox mapping"
	)
	contains(
		changelog,
		"0.74.0 is the Fair Play Follow-up release and is Roblox v66",
		"CHANGELOG 0.74 Roblox mapping"
	)
	local fairplay = fs.readFile("../docs/FAIRPLAY_V74.md")
	contains(fairplay, "Fair Play Follow-up", "FAIRPLAY_V74 title")
	contains(fairplay, "UpdateAsync", "FAIRPLAY_V74 leaderboard write")
	contains(fairplay, "anti-teleport", "FAIRPLAY_V74 anti-teleport")
	contains(fairplay, "clock skew", "FAIRPLAY_V74 clock skew")
	contains(fairplay, "What to check on a phone", "FAIRPLAY_V74 phone checklist")
	contains(changelog, "docs/FAIRPLAY_V74.md", "CHANGELOG FAIRPLAY_V74 link")
	contains(changelog, "docs/RIGS_V75.md", "CHANGELOG RIGS_V75 link")
	local rigs75 = fs.readFile("../docs/RIGS_V75.md")
	contains(rigs75, "R15 rig audit - 0.75.0 (Roblox v67)", "RIGS_V75 title")
	contains(rigs75, "LegacyTemplate", "RIGS_V75 LegacyTemplate fix")
	contains(rigs75, "Not verified in Studio", "RIGS_V75 phone note")
	contains(changelog, "docs/R15_ACCESSORIES_V76.md", "CHANGELOG R15_ACCESSORIES_V76 link")
	local acc76 = fs.readFile("../docs/R15_ACCESSORIES_V76.md")
	contains(acc76, "R15 Base Plus Accessories - 0.76.0 (Roblox v68)", "R15_ACCESSORIES_V76 title")
	contains(acc76, "2,858", "R15_ACCESSORIES_V76 max accessory tris")
	contains(acc76, "214 welded accessories", "R15_ACCESSORIES_V76 accessory total")
	contains(acc76, "build_unit_accessories.py", "R15_ACCESSORIES_V76 pipeline")
	local acc77 = fs.readFile("../docs/R15_ACCESSORIES_V77.md")
	contains(acc77, "R15 Base Plus Accessories Packs 2 to 6 - 0.77.0 (Roblox v69)", "R15_ACCESSORIES_V77 title")
	contains(acc77, "2,984", "R15_ACCESSORIES_V77 max accessory tris")
	contains(acc77, "1,134 welded accessories", "R15_ACCESSORIES_V77 this-stage accessory total")
	contains(acc77, "celebrate", "R15_ACCESSORIES_V77 clips")
	contains(acc77, "build_unit_accessories.py", "R15_ACCESSORIES_V77 pipeline")
	local acc78 = fs.readFile("../docs/R15_ACCESSORIES_V78.md")
	contains(acc78, "R15 Base Plus Accessories Guardians - 0.78.0 (Roblox v71)", "R15_ACCESSORIES_V78 title")
	contains(acc78, "2,996", "R15_ACCESSORIES_V78 max guardian accessory tris")
	contains(acc78, "103 welded accessories", "R15_ACCESSORIES_V78 accessory total")
	contains(acc78, "guardian_roar", "R15_ACCESSORIES_V78 guardian_roar clip")
	contains(acc78, "guardian_carry", "R15_ACCESSORIES_V78 guardian_carry clip")
	contains(acc78, "build_guardian_accessories.py", "R15_ACCESSORIES_V78 pipeline")
	local agents = fs.readFile("../AGENTS.md")
	contains(agents, "Accessory rule (0.78.0, Roblox v71; introduced 0.76.0, Roblox v68)", "AGENTS accessory rule")
	contains(agents, "check_accessories_v76.mjs", "AGENTS accessories gate")
	contains(
		changelog,
		"0.72.0 is the Promo Refresh release and is Roblox v64",
		"CHANGELOG 0.72 Roblox mapping"
	)
	local music = fs.readFile("../docs/MUSIC_V73.md")
	contains(music, "Zone Music Loop Pass", "MUSIC_V73 title")
	contains(music, "zone_p1_music", "MUSIC_V73 p1 slot")
	contains(music, "audio/asset_ids_v73.json", "MUSIC_V73 manifest")
	contains(music, "gen_music_v73.py", "MUSIC_V73 rebuild command")
	contains(music, "-18.0 LUFS", "MUSIC_V73 loudness target")
	contains(music, "seam", "MUSIC_V73 seam section")
	contains(music, "What to listen for on a phone", "MUSIC_V73 phone listen list")
	contains(changelog, "docs/MUSIC_V73.md", "CHANGELOG MUSIC_V73 link")
	contains(
		changelog,
		"0.71.0 is the Price Consistency Sweep release and is Roblox v64",
		"CHANGELOG 0.71 Roblox mapping"
	)
	contains(
		changelog,
		"0.70.0 is the Late Game Pacing and Content Ceiling release and is Roblox v63",
		"CHANGELOG 0.70 Roblox mapping"
	)
	local pacing = fs.readFile("../docs/PACING_V70.md")
	contains(pacing, "**Target:", "PACING_V70 target line")
	contains(pacing, "| **Own everything** | **10:09:25 (40:24:25)** | **13:46:34 (55:01:34)** |", "PACING_V70 own-everything row")
	contains(pacing, "| **55th unit (all cards)** | **not reached / not reached** | **10:09:23 / 13:46:32** |", "PACING_V70 before/after 55th unit row")
	contains(pacing, "devtools/pacing_v70/numbers.luau", "PACING_V70 live numbers")
	contains(pacing, "devtools/pacingv70/apply_pacingv70.luau", "PACING_V70 place patch")
	contains(changelog, "docs/PACING_V70.md", "CHANGELOG PACING_V70 link")
	local saveSoak = fs.readFile("../docs/SAVE_SOAK_V69.md")
	contains(saveSoak, "Save Soak and Rejoin Test", "SAVE_SOAK_V69 title")
	contains(changelog, "docs/SAVE_SOAK_V69.md", "CHANGELOG SAVE_SOAK_V69 link")
	local fairplay = fs.readFile("../docs/FAIRPLAY_V68.md")
	contains(fairplay, "Exploit and Fair Play Audit", "FAIRPLAY_V68 title")
	contains(changelog, "docs/FAIRPLAY_V68.md", "CHANGELOG FAIRPLAY_V68 link")
	local perf67 = fs.readFile("../docs/PERF_V67.md")
	contains(perf67, "Phone performance recheck", "PERF_V67 title")
	contains(changelog, "docs/PERF_V67.md", "CHANGELOG PERF_V67 link")
	local look = fs.readFile("../promo/look_v64/README.md")
	contains(look, "contact_sheet_640x360.png", "look set README small contact sheet")
	contains(look, "contact_sheet_844x390.png", "look set README phone contact sheet")
	contains(look, "contact_sheet_1080x1920.png", "look set README tall contact sheet")
	local look72 = fs.readFile("../promo/look_v72/README.md")
	contains(look72, "contact_sheet_640x360.png", "look v72 README small contact sheet")
	contains(look72, "contact_sheet_844x390.png", "look v72 README phone contact sheet")
	contains(look72, "contact_sheet_1080x1920.png", "look v72 README tall contact sheet")
	contains(look72, "current look set", "look v72 README current marker")
	contains(look72, "live build stays 0.71.0 (Roblox v64)", "look v72 README live build")
	local look72report = fs.readFile("../promo/look_v72/report.txt")
	contains(look72report, "layout faults: 0", "look v72 report is clean")
	local hud72report = fs.readFile("../promo/hudv2/v72/report.txt")
	contains(hud72report, "layout faults: 0", "hudv2 v72 report is clean")
	contains(hud72report, "ring_max_844x390", "hudv2 v72 max ring render")
	local look66 = fs.readFile("../promo/look_v66/README.md")
	contains(look66, "contact_sheet_640x360.png", "look v66 README small contact sheet")
	contains(look66, "contact_sheet_844x390.png", "look v66 README phone contact sheet")
	contains(look66, "contact_sheet_1080x1920.png", "look v66 README tall contact sheet")
	local look66report = fs.readFile("../promo/look_v66/report.txt")
	contains(look66report, "layout faults: 0", "look v66 report is clean")
	local look65 = fs.readFile("../promo/look_v65/README.md")
	contains(look65, "contact_sheet_640x360.png", "look v65 README small contact sheet")
	contains(look65, "contact_sheet_844x390.png", "look v65 README phone contact sheet")
	contains(look65, "contact_sheet_1080x1920.png", "look v65 README tall contact sheet")
	contains(changelog, "0.56.0 is a docs-only refresh and keeps Roblox v55", "CHANGELOG docs-only mapping")
	contains(changelog, "0.57.0 is an art and docs refresh that keeps Roblox v55", "CHANGELOG art/docs-only mapping")
	contains(changelog, "0.58.0 is a video and docs refresh that keeps Roblox v55", "CHANGELOG video/docs-only mapping")
	contains(
		changelog,
		"0.59.0 is a clip pack and docs refresh that keeps Roblox v55",
		"CHANGELOG clip-pack/docs-only mapping"
	)
	contains(
		changelog,
		"0.60.0 is a final code review and docs refresh that keeps Roblox v55",
		"CHANGELOG code-review/docs-only mapping"
	)
	-- The launch-day click list matches the live 0.62.0 build; thumbnails keep their 0.55.0 build tag.
	local store = fs.readFile("../docs/STORE_PAGE.md")
	contains(store, "# Steal a Manhwa Pack", "STORE_PAGE title")
	contains(store, "What you do", "STORE_PAGE what you do line")
	contains(store, "How to play", "STORE_PAGE three steps")
	contains(store, "What is free", "STORE_PAGE free section")
	contains(store, "2.0 seconds", "STORE_PAGE pull time")
	contains(store, "4 seconds", "STORE_PAGE hatch time")
	contains(store, "20%", "STORE_PAGE carry slow")
	contains(store, "1,000 Speed", "STORE_PAGE rebirth gate")
	contains(store, "+25%", "STORE_PAGE rebirth income")
	contains(store, "55 unit characters", "STORE_PAGE unit count")
	contains(store, "six guardians", "STORE_PAGE guardian count")
	contains(store, "five trails", "STORE_PAGE trails")
	contains(store, "three summons", "STORE_PAGE summons")
	contains(store, "three daily goals", "STORE_PAGE daily goals")
	contains(store, "top 10", "STORE_PAGE leaderboard")
	contains(store, "2,500", "STORE_PAGE first trail price")
	contains(store, "260,000", "STORE_PAGE last summon price")
	contains(store, "plain text", "STORE_PAGE plain-text titles rule")
	contains(store, "not affiliated with or endorsed by the rights holders", "STORE_PAGE disclaimer")
	contains(store, "no Robux", "STORE_PAGE free rule")
	local day = fs.readFile("../docs/LAUNCH_DAY.md")
	contains(day, "Live build: 0.113.0 (Roblox v109)", "LAUNCH_DAY live build")
	contains(day, "Steal Stages 1 and 2: 0.113.0 (Roblox v109)", "LAUNCH_DAY 0.113 steal line")
	contains(day, "apply_steal_v113.luau --apply", "LAUNCH_DAY 0.113 apply script")
	contains(day, "STEAL_V113.md", "LAUNCH_DAY 0.113 doc link")
	contains(day, "Early Pacing Fix: 0.112.0 (Roblox v108)", "LAUNCH_DAY 0.112 early pacing line")
	contains(day, "apply_pacing_v112.luau --apply", "LAUNCH_DAY 0.112 apply script")
	contains(day, "Retention Stages 1 to 5: 0.111.0 (Roblox v107)", "LAUNCH_DAY 0.111 retention line")
	contains(day, "apply_retention_v111.luau --apply", "LAUNCH_DAY 0.111 apply script")
	contains(day, "Guardian Chase: 0.110.0 (Roblox v106)", "LAUNCH_DAY 0.110 guardian chase line")
	contains(day, "apply_guardianchase_v110.luau --apply", "LAUNCH_DAY 0.110 apply script")
	contains(day, "GUARDIAN_CHASE_V110.md", "LAUNCH_DAY 0.110 guardian chase doc link")
	contains(day, "First Minute: 0.109.0 (Roblox v105)", "LAUNCH_DAY 0.109 first minute line")
	contains(day, "apply_firstminute_v109.luau --apply", "LAUNCH_DAY 0.109 apply script")
	contains(day, "First Minute: 0.108.0 (Roblox v104)", "LAUNCH_DAY 0.108 first minute line")
	contains(day, "apply_firstminute_v108.luau --apply", "LAUNCH_DAY 0.108 apply script")
	contains(day, "FIRST_MINUTE_V108.md", "LAUNCH_DAY 0.109 first minute doc link")
	contains(day, "Guardian Nests Stage 3: 0.107.0 (Roblox v103)", "LAUNCH_DAY 0.107 guardian line")
	contains(day, "apply_s3.luau --apply", "LAUNCH_DAY 0.107 apply script")
	contains(day, "rollback_s3.json", "LAUNCH_DAY 0.107 rollback file")
	contains(day, "Pack Pickup and Hatch Pad: 0.106.0 (Roblox v101)", "LAUNCH_DAY 0.106 pickup line")
	contains(day, "apply_qcpickupv81.luau --apply", "LAUNCH_DAY 0.106 apply script")
	contains(day, "rollback_qcpickupv81.json", "LAUNCH_DAY 0.106 rollback file")
	contains(day, "QC_PICKUP_V81.md", "LAUNCH_DAY 0.106 pickup doc link")
	contains(day, "Pack Podiums and Pickup QC: 0.105.0 (Roblox v100)", "LAUNCH_DAY 0.105 pack line")
	contains(day, "apply_qcppackv81.luau --apply", "LAUNCH_DAY 0.105 apply script")
	contains(day, "rollback_qcppackv81.json", "LAUNCH_DAY 0.105 rollback file")
	contains(day, "QC_PACK_V81.md", "LAUNCH_DAY 0.105 pack doc link")
	contains(day, "Station Sign Text and Part Merges: 0.104.0 (Roblox v99)", "LAUNCH_DAY 0.104 stage 3 line")
	contains(day, "apply_qcstationsv81.luau --stage 3 --apply", "LAUNCH_DAY 0.104 apply script")
	contains(day, "rollback_stage3_qcstationsv81.json", "LAUNCH_DAY 0.104 rollback file")
	contains(day, "QC_STATIONS_V81.md", "LAUNCH_DAY 0.104 station doc link")
	contains(day, "Station and Sign Cleanup: 0.103.0 (Roblox v98)", "LAUNCH_DAY 0.103 station line")
	contains(day, "Helper Model Rebuild: 0.102.0 (Roblox v97)", "LAUNCH_DAY 0.102 helper model line")
	contains(day, "apply_qchelpersv81_s2.luau", "LAUNCH_DAY 0.102 apply script")
	contains(day, "rollback_qchelpersv81_s2.json", "LAUNCH_DAY 0.102 rollback file")
	contains(day, "137422559062990", "LAUNCH_DAY 0.102 intern id")
	contains(day, "Helper Proportion QC: 0.101.0 (Roblox v96)", "LAUNCH_DAY 0.101 helper line")
	contains(day, "apply_qchelpersv81.luau", "LAUNCH_DAY 0.101 apply script")
	contains(day, "rollback_qchelpersv81.json", "LAUNCH_DAY 0.101 rollback file")
	contains(day, "54 rig-row source edits", "LAUNCH_DAY 0.101 edit count")
	contains(day, "QC_HELPERS_V81.md", "LAUNCH_DAY 0.101 helper doc link")
	contains(day, "Terrain Stage 2: 0.100.0 (Roblox v95)", "LAUNCH_DAY 0.100 terrain line")
	contains(day, "**Terrain stage 2 (0.100.0):**", "LAUNCH_DAY 0.100 terrain phone check")
	contains(day, "apply_qcterrainv81_s2.luau", "LAUNCH_DAY 0.100 apply script")
	contains(day, "88 edits on 56 parts", "LAUNCH_DAY 0.100 edit count")
	contains(day, "QC_TERRAIN_V81.md", "LAUNCH_DAY 0.100 terrain doc link")
	contains(day, "Guardian Looks Stage 2: 0.99.0 (Roblox v94)", "LAUNCH_DAY 0.99 guardian looks line")
	contains(day, "**Guardian looks stage 2 (0.99.0):**", "LAUNCH_DAY 0.99 guardian looks phone check")
	contains(day, "140318883327035", "LAUNCH_DAY 0.99 g6 id")
	contains(day, "140557440864630", "LAUNCH_DAY 0.99 g4 id")
	contains(day, "5,942", "LAUNCH_DAY 0.99 accessory triangle total")
	contains(day, "Unit Looks Stage 2: 0.98.0 (Roblox v93)", "LAUNCH_DAY 0.98 unit looks line")
	contains(day, "**Unit looks stage 2 (0.98.0):**", "LAUNCH_DAY 0.98 unit looks phone check")
	contains(day, "asset_ids_v81_stage2.json", "LAUNCH_DAY 0.98 asset ids file")
	contains(day, "QC_UNITS_V81.md", "LAUNCH_DAY 0.98 unit doc link")
	contains(day, "Effects: 0.97.0 (Roblox v92)", "LAUNCH_DAY 0.97 effects line")
	contains(day, "**Effects (0.97.0):**", "LAUNCH_DAY 0.97 effects phone check")
	contains(day, "turn SLOW MODE on", "LAUNCH_DAY 0.97 slow mode check")
	contains(day, "VFX_V81.md", "LAUNCH_DAY 0.97 vfx doc link")
	contains(day, "Guardian Fairness: 0.96.0 (Roblox v91)", "LAUNCH_DAY 0.96 guardian fairness line")
	contains(day, "**Guardian fairness (0.96.0):**", "LAUNCH_DAY 0.96 guardian fairness phone check")
	contains(day, "1.5 s tell", "LAUNCH_DAY 0.96 wake check")
	contains(day, "12 studs/s", "LAUNCH_DAY 0.96 chase speed")
	contains(day, "2.5 studs", "LAUNCH_DAY 0.96 catch radius")
	contains(day, "20 s", "LAUNCH_DAY 0.96 chase cap")
	contains(day, "40 studs", "LAUNCH_DAY 0.96 give-up gap")
	contains(day, "QC_GUARDIANS_V81.md", "LAUNCH_DAY 0.96 doc link")
	contains(day, "Movement Feel: 0.95.0 (Roblox v90)", "LAUNCH_DAY 0.95 movement feel line")
	contains(day, "**Movement feel (0.95.0):**", "LAUNCH_DAY 0.95 movement feel phone check")
	contains(day, "dash across the plot", "LAUNCH_DAY 0.95 dash check")
	contains(day, "cooldown", "LAUNCH_DAY 0.95 cooldown check")
	contains(day, "jump and land", "LAUNCH_DAY 0.95 jump land check")
	contains(day, "wall run", "LAUNCH_DAY 0.95 wall check")
	contains(day, "60 studs over 0.60 s", "LAUNCH_DAY 0.95 dashes numbers")
	contains(day, "1.35 s cooldown", "LAUNCH_DAY 0.95 cooldown numbers")
	contains(day, "QC_MOVEMENT_V81.md", "LAUNCH_DAY 0.95 doc link")
	contains(day, "Audio Mix: 0.94.0 (Roblox v89)", "LAUNCH_DAY 0.94 audio mix line")
	contains(day, "**Audio mix (0.94.0):**", "LAUNCH_DAY 0.94 audio mix phone check")
	contains(day, "hatch a unit", "LAUNCH_DAY 0.94 hatch listen check")
	contains(day, "guardian wake", "LAUNCH_DAY 0.94 guardian listen check")
	contains(day, "tap a UI button", "LAUNCH_DAY 0.94 UI button listen check")
	contains(day, "treadmill", "LAUNCH_DAY 0.94 treadmill listen check")
	contains(day, "MASTER VOLUME", "LAUNCH_DAY 0.94 volume setting")
	contains(day, "QC_AUDIO_V81.md", "LAUNCH_DAY 0.94 doc link")
	contains(day, "UI Wiring: 0.93.0 (Roblox v88)", "LAUNCH_DAY 0.93 UI wiring line")
	contains(day, "**UI wiring (0.93.0):**", "LAUNCH_DAY 0.93 UI wiring phone check")
	contains(day, "SETTINGS toggle", "LAUNCH_DAY 0.93 toggle check")
	contains(day, "toast", "LAUNCH_DAY 0.93 toast check")
	contains(day, "daily reward card", "LAUNCH_DAY 0.93 daily card check")
	contains(day, "hatch result pop-up", "LAUNCH_DAY 0.93 result pop-up check")
	contains(day, "gate sign", "LAUNCH_DAY 0.93 gate sign check")
	contains(day, "treadmill signs", "LAUNCH_DAY 0.93 treadmill signs check")
	contains(day, "UI_WIRE_V82.md", "LAUNCH_DAY 0.93 doc link")
	contains(day, "Ground Fix: 0.92.0 (Roblox v87)", "LAUNCH_DAY 0.92 ground fix line")
	contains(day, "**Ground fix (0.92.0):**", "LAUNCH_DAY 0.92 ground fix phone check")
	contains(day, "Walk the hub and one zone edge", "LAUNCH_DAY 0.92 walk check")
	contains(day, "wall gap", "LAUNCH_DAY 0.92 wall gap check")
	contains(day, "tile seams", "LAUNCH_DAY 0.92 tile seams check")
	contains(day, "level ground", "LAUNCH_DAY 0.92 level ground check")
	contains(day, "378 property edits on 297 parts", "LAUNCH_DAY 0.92 edit totals")
	contains(day, "QC_TERRAIN_V81.md", "LAUNCH_DAY 0.92 doc link")
	contains(day, "Unit Colours: 0.91.0 (Roblox v86)", "LAUNCH_DAY 0.91 unit colours line")
	contains(day, "**Unit colours (0.91.0):**", "LAUNCH_DAY 0.91 unit colours phone check")
	contains(day, "UNITS page", "LAUNCH_DAY 0.91 UNITS page check")
	contains(day, "your plot", "LAUNCH_DAY 0.91 plot check")
	contains(day, "60 change records and 75 part paint rows", "LAUNCH_DAY 0.91 edit totals")
	contains(day, "QC_UNITS_V81.md", "LAUNCH_DAY 0.91 doc link")
	contains(day, "Perf Headroom: 0.90.0 (Roblox v85)", "LAUNCH_DAY 0.90 perf headroom line")
	contains(day, "**Perf headroom (0.90.0):**", "LAUNCH_DAY 0.90 perf headroom phone check")
	contains(day, "guardian nests", "LAUNCH_DAY guardian nests check")
	contains(day, "zen gardens", "LAUNCH_DAY zen gardens check")
	contains(day, "yard trees", "LAUNCH_DAY yard trees check")
	contains(day, "gaps or floating pieces", "LAUNCH_DAY floating pieces check")
	contains(day, "2,819 / 3,000", "LAUNCH_DAY 0.90 part total")
	contains(day, "2,830 / 3,000", "LAUNCH_DAY 0.90 proxy total")
	contains(day, "UI Wire: 0.89.0 (Roblox v84)", "LAUNCH_DAY 0.89 UI wire line")
	contains(day, "**UI wire (0.89.0):**", "LAUNCH_DAY UI wire phone check")
	contains(day, "UNITS, SHOP, REBIRTH, SETTINGS, DAILY and LEADERBOARD", "LAUNCH_DAY panels list")
	contains(day, "text is at least 13 px", "LAUNCH_DAY 13 px check")
	contains(day, "UI_WIRE_V81.md", "LAUNCH_DAY UI wire doc link")
	contains(day, "UI Art Upload: 0.88.0 (Roblox v83)", "LAUNCH_DAY 0.88 UI art line")
	contains(day, "**UI art upload (0.88.0):**", "LAUNCH_DAY UI art phone check")
	contains(day, "uiv81/README.md", "LAUNCH_DAY uiv81 README link")
	contains(day, "Hatch, Guardian and Player Clips: 0.87.0 (Roblox v82)", "LAUNCH_DAY 0.87 clips line")
	contains(day, "ANIM_PLAYER_V81.md", "LAUNCH_DAY anim player v81 doc link")
	contains(day, "**Hatch, guardian and player clips (0.87.0):**", "LAUNCH_DAY clips phone check")
	contains(day, "New Trees: 0.86.0 (Roblox v81)", "LAUNCH_DAY new trees line")
	contains(day, "QC_TREES_V80.md", "LAUNCH_DAY QC trees doc link")
	contains(day, "**New trees:**", "LAUNCH_DAY tree phone check")
	contains(day, "Heavy Idle and Walk: 0.85.0 (Roblox v80)", "LAUNCH_DAY heavy idle and walk line")
	contains(day, "ANIM_V81.md", "LAUNCH_DAY anim v81 doc link")
	contains(day, "95335671051802", "LAUNCH_DAY idle asset id")
	contains(day, "94184246698900", "LAUNCH_DAY walk asset id")
	contains(day, "Economy Stations: 0.84.0 (Roblox v79)", "LAUNCH_DAY economy stations line")
	contains(day, "STATIONS_V80.md", "LAUNCH_DAY economy stations doc link")
	contains(day, "Zone Dressing: 0.83.0 (Roblox v78)", "LAUNCH_DAY zone dressing line")
	contains(day, "ZONEDRESS_V80.md", "LAUNCH_DAY zone dressing doc link")
	contains(day, "Model Scale: 0.82.0 (Roblox v77)", "LAUNCH_DAY model scale line")
	contains(day, "SCALE_V80.md", "LAUNCH_DAY model scale doc link")
	contains(day, "UI Text and Voice: 0.81.0 (Roblox v76)", "LAUNCH_DAY UI text line")
	contains(day, "UI_TEXT_V80.md", "LAUNCH_DAY UI text doc link")
	contains(day, "World Merge: 0.80.0 (Roblox v74)", "LAUNCH_DAY world merge line")
	contains(day, "TERRAIN_V78.md", "LAUNCH_DAY terrain doc link")
	contains(day, "SECTIONS_V78.md", "LAUNCH_DAY sections doc link")
	contains(day, "ATMOS_V78.md", "LAUNCH_DAY atmos doc link")
	contains(day, "Movement and Dash Pass: 0.79.0 (Roblox v72)", "LAUNCH_DAY movement dash line")
	contains(day, "MOVEMENT_V79.md", "LAUNCH_DAY v79 movement doc link")
	contains(day, "Guardian Accessories Pass: 0.78.0 (Roblox v71)", "LAUNCH_DAY guardian accessories line")
	contains(day, "R15_ACCESSORIES_V78.md", "LAUNCH_DAY v78 accessories doc link")
	contains(day, "R15 Accessories Packs 2 to 6: 0.77.0 (Roblox v69)", "LAUNCH_DAY accessories line")
	contains(day, "R15_ACCESSORIES_V77.md", "LAUNCH_DAY v77 accessories doc link")
	contains(day, "R15_ACCESSORIES_V76.md", "LAUNCH_DAY accessories doc link")
	contains(day, "R15 Rig Audit: 0.75.0 (Roblox v67)", "LAUNCH_DAY rig audit line")
	contains(day, "RIGS_V75.md", "LAUNCH_DAY rig audit link")
	contains(day, "Fair play: 0.74.0 (Roblox v66)", "LAUNCH_DAY fair play line")
	contains(day, "Zone music: 0.73.0 (Roblox v65)", "LAUNCH_DAY zone music line")
	contains(day, "MUSIC_V73.md", "LAUNCH_DAY music link")
	contains(day, "Promo refresh: 0.72.0 (Roblox v64, art and docs only; live build stays 0.71.0)", "LAUNCH_DAY promo refresh")
	contains(day, "promo/look_v72/README.md", "LAUNCH_DAY look v72 link")
	contains(day, "Docs refresh: 0.66.0 (Roblox v59, art and docs only)", "LAUNCH_DAY docs refresh")
	contains(day, "promo/look_v65/README.md", "LAUNCH_DAY look v65 link")
	contains(day, "promo/look_v66/README.md", "LAUNCH_DAY look v66 link")
	contains(day, "0.55.0` build tag", "LAUNCH_DAY build tag note")
	contains(day, "Steal a Manhwa Pack", "LAUNCH_DAY title value")
	contains(day, "launch/icon_512.png", "LAUNCH_DAY icon path")
	for i = 1, 7 do
		local names = {
			"launch/thumbs_v57/thumb_01_hatch_burst_1920x1080.png",
			"launch/thumbs_v57/thumb_02_guardian_chase_1920x1080.png",
			"launch/thumbs_v57/thumb_03_summon_distract_1920x1080.png",
			"launch/thumbs_v57/thumb_04_trail_speed_gates_1920x1080.png",
			"launch/thumbs_v57/thumb_05_treadmill_speed_ring_1920x1080.png",
			"launch/thumbs_v57/thumb_06_daily_goal_cards_1920x1080.png",
			"launch/thumbs_v57/thumb_07_leaderboard_board_1920x1080.png",
		}
		contains(day, names[i], "LAUNCH_DAY thumbnail " .. i)
	end
	contains(day, "Public", "LAUNCH_DAY Public setting step")
	contains(day, "OFF", "LAUNCH_DAY Public left off")
	contains(day, "Monetization", "LAUNCH_DAY monetization step")
	contains(day, "Phone playtest", "LAUNCH_DAY phone checklist")
	contains(day, "Steal a buried card, then SPRINT to the Safe Zone.", "LAUNCH_DAY goal copy check")
	local kit = fs.readFile("../docs/LAUNCH_KIT.md")
	contains(kit, "Live build: 0.113.0 (Roblox v109)", "LAUNCH_KIT live build")
	contains(kit, "Steal Stages 1 and 2: 0.113.0 (Roblox v109)", "LAUNCH_KIT 0.113 steal line")
	contains(kit, "apply_steal_v113.luau --apply", "LAUNCH_KIT 0.113 apply script")
	contains(kit, "STEAL_V113.md", "LAUNCH_KIT 0.113 doc link")
	contains(kit, "Early Pacing Fix: 0.112.0 (Roblox v108)", "LAUNCH_KIT 0.112 early pacing line")
	contains(kit, "apply_pacing_v112.luau --apply", "LAUNCH_KIT 0.112 apply script")
	contains(kit, "Retention Stages 1 to 5: 0.111.0 (Roblox v107)", "LAUNCH_KIT 0.111 retention line")
	contains(kit, "apply_retention_v111.luau --apply", "LAUNCH_KIT 0.111 apply script")
	contains(kit, "Guardian Chase: 0.110.0 (Roblox v106)", "LAUNCH_KIT 0.110 guardian chase line")
	contains(kit, "apply_guardianchase_v110.luau --apply", "LAUNCH_KIT 0.110 apply script")
	contains(kit, "GUARDIAN_CHASE_V110.md", "LAUNCH_KIT 0.110 guardian chase doc link")
	contains(kit, "First Minute: 0.109.0 (Roblox v105)", "LAUNCH_KIT 0.109 first minute line")
	contains(kit, "apply_firstminute_v109.luau --apply", "LAUNCH_KIT 0.109 apply script")
	contains(kit, "First Minute: 0.108.0 (Roblox v104)", "LAUNCH_KIT 0.108 first minute line")
	contains(kit, "apply_firstminute_v108.luau --apply", "LAUNCH_KIT 0.108 apply script")
	contains(kit, "FIRST_MINUTE_V108.md", "LAUNCH_KIT 0.109 first minute doc link")
	contains(kit, "Guardian Nests Stage 3: 0.107.0 (Roblox v103)", "LAUNCH_KIT 0.107 guardian line")
	contains(kit, "apply_s3.luau --apply", "LAUNCH_KIT 0.107 apply script")
	contains(kit, "rollback_s3.json", "LAUNCH_KIT 0.107 rollback file")
	contains(kit, "Pack Pickup and Hatch Pad: 0.106.0 (Roblox v101)", "LAUNCH_KIT 0.106 pickup line")
	contains(kit, "apply_qcpickupv81.luau --apply", "LAUNCH_KIT 0.106 apply script")
	contains(kit, "rollback_qcpickupv81.json", "LAUNCH_KIT 0.106 rollback file")
	contains(kit, "QC_PICKUP_V81.md", "LAUNCH_KIT 0.106 pickup doc link")
	contains(kit, "Pack Podiums and Pickup QC: 0.105.0 (Roblox v100)", "LAUNCH_KIT 0.105 pack line")
	contains(kit, "apply_qcppackv81.luau --apply", "LAUNCH_KIT 0.105 apply script")
	contains(kit, "rollback_qcppackv81.json", "LAUNCH_KIT 0.105 rollback file")
	contains(kit, "QC_PACK_V81.md", "LAUNCH_KIT 0.105 pack doc link")
	contains(kit, "Station Sign Text and Part Merges: 0.104.0 (Roblox v99)", "LAUNCH_KIT 0.104 stage 3 line")
	contains(kit, "apply_qcstationsv81.luau --stage 3 --apply", "LAUNCH_KIT 0.104 apply script")
	contains(kit, "rollback_stage3_qcstationsv81.json", "LAUNCH_KIT 0.104 rollback file")
	contains(kit, "QC_STATIONS_V81.md", "LAUNCH_KIT 0.104 station doc link")
	contains(kit, "Station and Sign Cleanup: 0.103.0 (Roblox v98)", "LAUNCH_KIT 0.103 station line")
	contains(kit, "Helper Model Rebuild: 0.102.0 (Roblox v97)", "LAUNCH_KIT 0.102 helper model line")
	contains(kit, "apply_qchelpersv81_s2.luau", "LAUNCH_KIT 0.102 apply script")
	contains(kit, "rollback_qchelpersv81_s2.json", "LAUNCH_KIT 0.102 rollback file")
	contains(kit, "137422559062990", "LAUNCH_KIT 0.102 intern id")
	contains(kit, "Helper Proportion QC: 0.101.0 (Roblox v96)", "LAUNCH_KIT 0.101 helper line")
	contains(kit, "apply_qchelpersv81.luau", "LAUNCH_KIT 0.101 apply script")
	contains(kit, "rollback_qchelpersv81.json", "LAUNCH_KIT 0.101 rollback file")
	contains(kit, "54 rig-row source edits", "LAUNCH_KIT 0.101 edit count")
	contains(kit, "QC_HELPERS_V81.md", "LAUNCH_KIT 0.101 helper doc link")
	contains(kit, "Terrain Stage 2: 0.100.0 (Roblox v95)", "LAUNCH_KIT 0.100 terrain line")
	contains(kit, "apply_qcterrainv81_s2.luau", "LAUNCH_KIT 0.100 apply script")
	contains(kit, "88 edits on 56 parts", "LAUNCH_KIT 0.100 edit count")
	contains(kit, "QC_TERRAIN_V81.md", "LAUNCH_KIT 0.100 terrain doc link")
	contains(kit, "Guardian Looks Stage 2: 0.99.0 (Roblox v94)", "LAUNCH_KIT 0.99 guardian looks line")
	contains(kit, "140318883327035", "LAUNCH_KIT 0.99 g6 id")
	contains(kit, "140557440864630", "LAUNCH_KIT 0.99 g4 id")
	contains(kit, "5,942", "LAUNCH_KIT 0.99 accessory triangle total")
	contains(kit, "Unit Looks Stage 2: 0.98.0 (Roblox v93)", "LAUNCH_KIT 0.98 unit looks line")
	contains(kit, "apply_qcunitv81_s2.luau", "LAUNCH_KIT 0.98 apply script")
	contains(kit, "asset_ids_v81_stage2.json", "LAUNCH_KIT 0.98 asset ids file")
	contains(kit, "QC_UNITS_V81.md", "LAUNCH_KIT 0.98 unit doc link")
	contains(kit, "Effects: 0.97.0 (Roblox v92)", "LAUNCH_KIT 0.97 effects line")
	contains(kit, "apply_vfx_wiring_v97.luau", "LAUNCH_KIT 0.97 wiring script")
	contains(kit, "25 anchored edits", "LAUNCH_KIT 0.97 edit count")
	contains(kit, "VFX_V81.md", "LAUNCH_KIT 0.97 vfx doc link")
	contains(kit, "Guardian Fairness: 0.96.0 (Roblox v91)", "LAUNCH_KIT 0.96 guardian fairness line")
	contains(kit, "apply_qcguardv81.luau", "LAUNCH_KIT 0.96 apply script")
	contains(kit, "5 anchored edits", "LAUNCH_KIT 0.96 edit count")
	contains(kit, "QC_GUARDIANS_V81.md", "LAUNCH_KIT 0.96 doc link")
	contains(kit, "Movement Feel: 0.95.0 (Roblox v90)", "LAUNCH_KIT 0.95 movement feel line")
	contains(kit, "apply_qcmovev81.luau", "LAUNCH_KIT 0.95 apply script")
	contains(kit, "38 edits", "LAUNCH_KIT 0.95 edit count")
	contains(kit, "QC_MOVEMENT_V81.md", "LAUNCH_KIT 0.95 doc link")
	contains(kit, "Audio Mix: 0.94.0 (Roblox v89)", "LAUNCH_KIT 0.94 audio mix line")
	contains(kit, "apply_qcaudiov81.luau", "LAUNCH_KIT 0.94 apply script")
	contains(kit, "11 edits", "LAUNCH_KIT 0.94 edit count")
	contains(kit, "QC_AUDIO_V81.md", "LAUNCH_KIT 0.94 doc link")
	contains(kit, "UI Wiring: 0.93.0 (Roblox v88)", "LAUNCH_KIT 0.93 UI wiring line")
	contains(kit, "apply_uiwire_v82.luau", "LAUNCH_KIT 0.93 apply script")
	contains(kit, "UI_WIRE_V82.md", "LAUNCH_KIT 0.93 doc link")
	contains(kit, "Ground Fix: 0.92.0 (Roblox v87)", "LAUNCH_KIT 0.92 ground fix line")
	contains(kit, "378 property edits on 297 parts", "LAUNCH_KIT 0.92 edit totals")
	contains(kit, "QC_TERRAIN_V81.md", "LAUNCH_KIT 0.92 doc link")
	contains(kit, "Unit Colours: 0.91.0 (Roblox v86)", "LAUNCH_KIT 0.91 unit colours line")
	contains(kit, "60 change records, 75 part paint rows", "LAUNCH_KIT 0.91 edit totals")
	contains(kit, "QC_UNITS_V81.md", "LAUNCH_KIT 0.91 doc link")
	contains(kit, "Perf Headroom: 0.90.0 (Roblox v85)", "LAUNCH_KIT 0.90 perf headroom line")
	contains(kit, "2,819 / 3,000", "LAUNCH_KIT 0.90 part total")
	contains(kit, "2,830 / 3,000", "LAUNCH_KIT 0.90 proxy total")
	contains(kit, "PERF_HEADROOM_V81.md", "LAUNCH_KIT 0.90 perf doc link")
	contains(kit, "UI Wire: 0.89.0 (Roblox v84)", "LAUNCH_KIT 0.89 UI wire line")
	contains(kit, "UI_WIRE_V81.md", "LAUNCH_KIT UI wire doc link")
	contains(kit, "UI Art Upload: 0.88.0 (Roblox v83)", "LAUNCH_KIT 0.88 UI art line")
	contains(kit, "uiv81/README.md", "LAUNCH_KIT uiv81 README link")
	contains(kit, "Hatch, Guardian and Player Clips: 0.87.0 (Roblox v82)", "LAUNCH_KIT 0.87 clips line")
	contains(kit, "ANIM_PLAYER_V81.md", "LAUNCH_KIT anim player v81 doc link")
	contains(kit, "New Trees: 0.86.0 (Roblox v81)", "LAUNCH_KIT new trees line")
	contains(kit, "QC_TREES_V80.md", "LAUNCH_KIT QC trees doc link")
	contains(kit, "Heavy Idle and Walk: 0.85.0 (Roblox v80)", "LAUNCH_KIT heavy idle and walk line")
	contains(kit, "ANIM_V81.md", "LAUNCH_KIT anim v81 doc link")
	contains(kit, "95335671051802", "LAUNCH_KIT idle asset id")
	contains(kit, "94184246698900", "LAUNCH_KIT walk asset id")
	contains(kit, "Economy Stations: 0.84.0 (Roblox v79)", "LAUNCH_KIT economy stations line")
	contains(kit, "STATIONS_V80.md", "LAUNCH_KIT economy stations doc link")
	contains(kit, "Zone Dressing: 0.83.0 (Roblox v78)", "LAUNCH_KIT zone dressing line")
	contains(kit, "ZONEDRESS_V80.md", "LAUNCH_KIT zone dressing doc link")
	contains(kit, "Model Scale: 0.82.0 (Roblox v77)", "LAUNCH_KIT model scale line")
	contains(kit, "SCALE_V80.md", "LAUNCH_KIT model scale doc link")
	contains(kit, "UI Text and Voice: 0.81.0 (Roblox v76)", "LAUNCH_KIT UI text line")
	contains(kit, "UI_TEXT_V80.md", "LAUNCH_KIT UI text doc link")
	contains(kit, "World Merge: 0.80.0 (Roblox v74)", "LAUNCH_KIT world merge line")
	contains(kit, "TERRAIN_V78.md", "LAUNCH_KIT terrain doc link")
	contains(kit, "SECTIONS_V78.md", "LAUNCH_KIT sections doc link")
	contains(kit, "ATMOS_V78.md", "LAUNCH_KIT atmos doc link")
	contains(kit, "Movement and Dash Pass: 0.79.0 (Roblox v72)", "LAUNCH_KIT movement dash line")
	contains(kit, "MOVEMENT_V79.md", "LAUNCH_KIT v79 movement doc link")
	contains(kit, "Guardian accessories: 0.78.0 (Roblox v71)", "LAUNCH_KIT guardian accessories line")
	contains(kit, "R15_ACCESSORIES_V78.md", "LAUNCH_KIT v78 link")
	contains(kit, "R15 accessories packs 2 to 6: 0.77.0 (Roblox v69)", "LAUNCH_KIT accessories line")
	contains(kit, "R15 rig audit: 0.75.0 (Roblox v67)", "LAUNCH_KIT rig audit line")
	contains(kit, "Fair play: 0.74.0 (Roblox v66)", "LAUNCH_KIT fair play line")
	contains(kit, "Zone music: 0.73.0 (Roblox v65)", "LAUNCH_KIT zone music line")
	contains(kit, "MUSIC_V73.md", "LAUNCH_KIT music link")
	contains(kit, "Promo refresh: 0.72.0 (Roblox v64, art and docs only; live build stays 0.71.0)", "LAUNCH_KIT promo refresh")
	contains(kit, "## HUD look set (v72, current)", "LAUNCH_KIT look set v72 section")
	contains(kit, "## HUD look set (v66)", "LAUNCH_KIT look set v66 section")
	contains(kit, "## HUD look set (v65)", "LAUNCH_KIT look set v65 section")
	contains(kit, "## HUD look set (v64)", "LAUNCH_KIT look set section")
	contains(kit, "Keep the experience not Public", "LAUNCH_KIT Public rule")
	contains(plan, "| `0.56.0` |", "LAUNCH_PLAN docs refresh row")
	contains(plan, "| `0.57.0` |", "LAUNCH_PLAN art refresh row")
	contains(plan, "| `0.58.0` |", "LAUNCH_PLAN video refresh row")
	contains(plan, "| `0.59.0` |", "LAUNCH_PLAN clip pack row")
	contains(plan, "| `0.60.0` |", "LAUNCH_PLAN final code review row")
	contains(plan, "| `0.61.0` |", "LAUNCH_PLAN apply review fixes row")
	contains(plan, "| `0.63.0` |", "LAUNCH_PLAN cost label layout check row")
	contains(plan, "| `0.62.0` |", "LAUNCH_PLAN economy pacing simulation row")
	contains(kit, "launch/thumbs_v57/thumb_01_hatch_burst_1920x1080.png", "LAUNCH_KIT main thumbnail path")
	local clips = fs.readFile("../promo/clips_v59/README.md")
	contains(clips, "# Launch Clip Pack - Steal a Manhwa Pack (0.59.0)", "clips README heading")
	contains(clips, "v59_01_hook_hatch_1080x1920.mp4", "clips README vertical hook file")
	contains(clips, "v59_06_chase_1080x1080.mp4", "clips README square chase file")
	contains(clips, "## Post captions", "clips README post captions section")
	contains(clips, "## Launch post", "clips README launch post section")
	contains(clips, "https://www.roblox.com/games/135232626548054", "clips README real link")
	local trailer = fs.readFile("../promo/trailer/README.md")
	contains(trailer, "## Trailer v3 launch (0.58.0, current)", "trailer README current section")
	contains(trailer, "manhwa_pack_trailer_v3_1080p.mp4", "trailer README video output")
	contains(trailer, "manhwa_pack_trailer_v3_poster.png", "trailer README poster output")
	contains(trailer, "https://www.roblox.com/games/135232626548054", "trailer README real link")
	local balance = fs.readFile("../balance/BALANCE.md")
	contains(balance, "Version 27 snapshot", "BALANCE historical snapshot label")
	contains(balance, "Proposed column matches the live game", "BALANCE live column label")
end)

-- ===== Launch check 3: pull timing and drain =====
test("launch 3: pull timing, range and ring drain", function()
	eq(HatchMath.PullSeconds, 2.0, "pull seconds (0.113.0)")
	eq(HatchMath.PullRange, 7, "pull range")
	eq(HatchMath.BuriedRestockSeconds, 15, "buried restock")
	eq(HatchMath.DrainPerSecond, 0.5, "drain per second")
	local p = HatchMath.advancePull(0, 2.0, true)
	eq(p, 1, "2.0 s hold fills the ring")
	check(not HatchMath.isPullComplete(HatchMath.advancePull(0, 1.99, true)), "1.99 s is not complete")
	eq(HatchMath.advancePull(p, 2, false), 0, "2 s release drains a full ring")
	eq(HatchMath.advancePull(1, 1, false), 0.5, "1 s drains half")
	eq(HatchMath.advancePull(0.4, 2, false), 0, "drain clamps at 0")
	check(HatchMath.isNearBuriedCard(0, 0, 7, 0), "exactly 7 studs is in range")
	check(not HatchMath.isNearBuriedCard(0, 0, 7.01, 0), "7.01 studs is out of range")
end)

-- ===== Launch check 4: carry slow =====
test("launch 4: carry slow is 20% and Grip removes it by 5% per level", function()
	eq(GameConfig.CarrySlowPercent, 20, "base carry slow")
	eq(GameConfig.CarrySlowMinUnits, 1, "carry slow starts after the first unit")
	eq(GameConfig.WalkSpeed, 16, "base walk")
	eq(GameConfig.WalkSpeed * (1 - GameLogic.carrySlowPercent({}) / 100), 16, "no unit carry walk")
	eq(GameLogic.carrySlowPercent({}), 0, "no unit = no carry slow")
	local oneUnit = { { uid = 1, cardId = "p1-01", rank = 1 } }
	eq(GameConfig.WalkSpeed * (1 - GameLogic.carrySlowPercent({ units = oneUnit }) / 100), 12.8, "first unit carry walk")
	eq(GameLogic.carrySlowPercent({ units = oneUnit }), 20, "first unit + no Grip = 20%")
	eq(GameLogic.carrySlowPercent({ units = oneUnit, upgrades = { Grip = 1 } }), 15, "Grip 1 = 15%")
	eq(GameLogic.carrySlowPercent({ units = oneUnit, upgrades = { Grip = 4 } }), 0, "Grip 4 = 0%")
	eq(GameLogic.carrySlowPercent({ units = oneUnit, upgrades = { Grip = 99 } }), 0, "Grip over cap stays 0%")
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	contains(gs, "speed = speed * (1 - GameLogic.carrySlowPercent(data) / 100)", "server applies carry slow")
	eq(SlowModeLogic.walkSpeed(16), 16, "SLOW MODE never changes walk speed")
end)

-- ===== Launch check 5: guardian catch and dodge window =====
test("launch 5: guardian wake, chase, catch radius, overdrive and dodge i-frames", function()
	eq(GameConfig.GuardianWakeSeconds, 1.5, "wake seconds")
	eq(GameConfig.GuardianSpeed, 12, "guardian speed")
	eq(GameConfig.GuardianCatchRadius, 2.5, "catch radius")
	eq(GameConfig.GetawaySeconds, 12, "overdrive delay")
	eq(GameConfig.OverdriveSpeedBonus, 0.15, "overdrive bonus")
	eq(GameConfig.GuardianSpeed * (1 + GameConfig.OverdriveSpeedBonus), 13.8, "overdrive speed")
	eq(MovementMath.DodgeDistance, 60, "dash distance")
	eq(MovementMath.DodgeDuration, 0.6, "dash duration")
	eq(MovementMath.DodgeIFrames, 0.3, "dodge i-frames")
	eq(MovementMath.DodgeCooldown, 1.35, "dodge cooldown")
	check(MovementMath.canGuardianCatch(2.5, 2.5, false), "catch at exact radius")
	check(not MovementMath.canGuardianCatch(2.51, 2.5, false), "no catch outside radius")
	check(not MovementMath.canGuardianCatch(1, 2.5, true), "dodge i-frame blocks catch")
	local start = 10
	check(MovementMath.isDodgeInvulnerable(start, 10), "immune at start")
	check(MovementMath.isDodgeInvulnerable(start, 10.3), "immune at 0.3 s boundary")
	check(not MovementMath.isDodgeInvulnerable(start, 10.31), "vulnerable after 0.3 s")
	check(MovementMath.isDodgeInvulnerable(nil, 10) == false, "no dodge = vulnerable")
end)

-- ===== Launch checks 6, 7: incubation cancel on leave and 30 s hatch grant =====
test("launch 6: leave cancels a running hatch and grants no unit", function()
	local hs = readExtracted("ServerScriptService.HatchServer.luau")
	local removeAt = string.find(hs, "api.onPlayerRemoving = function(player)", 1, true)
	check(removeAt ~= nil, "onPlayerRemoving exists")
	local removeEnd = string.find(hs, "\t\tclearUnits(player)", removeAt :: number, true)
	check(removeEnd ~= nil, "clearUnits marker exists")
	local body = string.sub(hs, removeAt :: number, removeEnd :: number)
	contains(body, "hatch.cancelled = true", "leave sets cancelled")
	contains(body, "hatch.anchor:Destroy()", "leave destroys anchor")
	check(string.find(body, "grantHatchUnit", 1, true) == nil, "leave never grants a hatch unit")
	check(string.find(body, "spawnUnit(", 1, true) == nil, "leave never spawns a hatch unit")
end)

test("launch 7: hatch pays only at the 4 s mark and rip/warn timings match", function()
	eq(HatchMath.IncubateSeconds, 4, "incubate seconds (0.113.0)")
	eq(HatchMath.RipStartSeconds, 2.4, "rip start")
	eq(HatchMath.WarnSeconds, 2, "warn seconds")
	check(not HatchMath.isHatchDone(0, 3.99), "3.99 s not done")
	check(HatchMath.isHatchDone(0, 4), "4 s done")
	eq(HatchMath.secondsLeft(0, 2), 2, "2 s left")
	check(HatchMath.isWarning(HatchMath.secondsLeft(0, 2)), "warn at 2 s left")
	check(not HatchMath.isWarning(HatchMath.secondsLeft(0, 1.9)), "no warn before 2 s left")
	check(HatchMath.isRipping(0, 2.4), "rip at 2.4 s")
	check(not HatchMath.isRipping(0, 2.39), "no rip before 2.4 s")
	local hs = readExtracted("ServerScriptService.HatchServer.luau")
	local startAt = string.find(hs, "startHatch = function(player, card, plotIndex, x, z, groundY, duration, firstPack)", 1, true)
	check(startAt ~= nil, "startHatch exists")
	local body = string.sub(hs, startAt :: number, (startAt :: number) + 2600)
	contains(
		body,
		"local hatchSeconds = tonumber(duration) or HatchMath.IncubateSeconds",
		"default hatch duration is 4 s"
	)
	contains(
		body,
		"while not hatch.cancelled and workspace:GetServerTimeNow() < startTime + hatchSeconds do",
		"timer waits the full hatch duration"
	)
	contains(body, "spawnUnit(player, pdata, hatch)", "spawnUnit runs after the timer")
	check(string.find(body, "grantHatchUnit", 1, true) == nil, "startHatch does not grant early")
end)

-- ===== Launch check 8: plot model cap vs 200 saved units all paying =====
test("launch 8: 12 visible unit models, 200 saved units and every saved unit pays", function()
	eq(HatchMath.UnitModelCap, 12, "model cap")
	eq(GameLogic.MaxUnits, 200, "max units")
	eq(SaveLogic.PlotUnitCap, 200, "save plot unit cap")
	local units = {}
	for i = 1, 200 do
		units[i] = { uid = i, cardId = "p1-01", rank = 1, hidden = i > 12 }
	end
	local data = { units = units, cards = {}, upgrades = {}, rebirths = 0, helpers = { tier = 0 } }
	eq(GameLogic.incomePerSecond(data), 200 * 21, "all 200 p1-01 units pay 3 x Crew cap x7, including 188 hidden")
	eq(GameLogic.unitCount(data), 200, "unit count")
	local summary = GameLogic.unitSummary(data)
	eq(summary.total, 200, "summary total")
	eq(summary.shown, 12, "summary shown")
	eq(summary.hidden, 188, "summary hidden")
	local saved = SaveLogic.sanitize({ units = units })
	eq(#saved.units, 200, "all 200 units save")
	eq(GameLogic.incomePerSecond(saved), 200 * 21, "all loaded p1-01 units pay 3 x Crew cap x7")
	eq(GameLogic.unitIncomePerSecond({ units = units, rebirths = 1 }), 200 * 21 * 1.25, "unit income uses Crew and rebirth multiplier")
	units[201] = { uid = 201, cardId = "p1-01", rank = 1, hidden = true }
	eq(#SaveLogic.sanitize({ units = units }).units, 200, "saved unit cap clamps to 200")
end)

-- ===== Launch check 9: gates at exact Speed values =====
test("launch 9: zone gates open at the exact Speed values and block below them", function()
	local req = GameConfig.ZoneSpeedRequirements
	local gz = GameConfig.GateZ
	eq(#req, 6, "six gates")
	eq(#gz, 6, "six gate positions")
	eq(req[1], 0, "zone 1 = 0")
	eq(req[2], 100, "zone 2 = 100")
	eq(req[3], 200, "zone 3 = 200")
	eq(req[4], 300, "zone 4 = 300")
	eq(req[5], 400, "zone 5 = 400")
	eq(req[6], 500, "zone 6 = 500")
	for zone = 1, 6 do
		local zNow = gz[zone] - 1
		eq(GameLogic.speedRequiredForZone(zone), req[zone], "required Speed zone " .. zone)
		eq(GameLogic.blockedGate(zNow, req[zone]), nil, "exact Speed opens zone " .. zone)
		if req[zone] > 0 then
			eq(GameLogic.blockedGate(zNow, req[zone] - 0.01), zone, "below Speed blocks zone " .. zone)
		end
		local beforeSpeed = if req[zone] > 0 then req[zone] else 0
		eq(
			GameLogic.blockedGate(gz[zone] + 2, beforeSpeed),
			nil,
			"before gate " .. zone .. " is allowed with enough Speed"
		)
	end
	eq(GameLogic.blockedGate(gz[2] - 1, 0), 2, "zero Speed blocks zone 2")
	eq(GameLogic.blockedGate(gz[3] - 1, 50), 2, "first unmet gate is zone 2")
	eq(GameLogic.blockedGate(gz[3] - 1, 150), 3, "first unmet gate is zone 3")
	eq(GameLogic.blockedGate(gz[3] - 1, 200), nil, "zone 2 and 3 open at 200")
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	contains(gs, "local zone = GameLogic.blockedGate(pos.Z, GameLogic.zoneSpeed(data))", "server gate check uses GameLogic")
end)

-- ===== Launch check 10: treadmill cost and Speed gain formula =====
test("launch 10: treadmill cost, gain, total and training formulas", function()
	local costs = { 70, 100, 140, 190, 270, 400 }
	for level = 0, 5 do
		eq(GameLogic.treadmillCost(level), costs[level + 1], "cost from level " .. level)
	end
	eq(GameLogic.treadmillCost(9), 1620, "level 10 cost (0.113.0 early cost)")
	eq(GameLogic.treadmillCost(24), 31370, "level 24 to 25 cost")
	eq(GameLogic.treadmillCost(25), 33920, "level 25 to 26 cost (0.70.0)")
	eq(GameLogic.treadmillCost(34), 61370, "level 34 to 35 cost (0.70.0)")
	eq(GameLogic.treadmillCost(35), nil, "no cost at max level")
	local gains = { 31, 44, 59, 76, 95, 116 }
	local total = 0
	for level = 1, 6 do
		eq(GameLogic.treadmillSpeedGain(level), gains[level], "gain at level " .. level)
		total += gains[level]
	end
	eq(total, 421, "cumulative Speed at level 6")
	eq(GameLogic.treadmillSpeedAtLevel(25), 9275, "cumulative Speed at level 25 (same as 0.69.0)")
	eq(GameLogic.treadmillSpeedAtLevel(35), 21910, "cumulative Speed at max level (0.70.0)")
	local fresh = SaveLogic.defaults()
	eq(GameLogic.speedPerSecond(fresh), 0.8, "base training Speed/s")
	eq(GameLogic.treadmillTrainGain(fresh), 2.4, "one 3 s bar at start")
	local trained = { treadmillLevel = 4, upgrades = { Treadmill = 3 } }
	eq(GameLogic.speedPerSecond(trained), 0.8 + 0.30 + 0.24, "0.8 + 0.10 x 3 + 0.06 x 4")
	eq(GameLogic.treadmillTrainGain(trained), 3 * 1.34, "bar gain at level 4, upgrade 3")
end)

-- ===== Launch check 11: upgrade costs =====
test("launch 11: upgrade costs and max levels match the board", function()
	eq(GameLogic.upgradeCost("Treadmill", 0), 100, "Treadmill L1")
	eq(GameLogic.upgradeCost("Treadmill", 1), 200, "Treadmill L2")
	eq(GameLogic.upgradeCost("Treadmill", 2), 400, "Treadmill L3")
	eq(GameLogic.upgradeCost("Grip", 0), 150, "Grip L1")
	eq(GameLogic.upgradeCost("Grip", 1), 300, "Grip L2")
	eq(GameLogic.upgradeCost("Luck", 0), 200, "Luck L1")
	eq(GameLogic.upgradeCost("Luck", 7), 25600, "Luck L8")
	eq(GameLogic.upgradeCost("Shelf", 0), 400, "Shelf L1")
	eq(GameLogic.upgradeCost("Shelf", 1), 640, "Shelf L2")
	eq(GameLogic.upgradeCost("Shelf", 10), math.floor(400 * 1.6 ^ 10), "Shelf L11")
	eq(GameLogic.upgradeCost("Missing", 0), nil, "unknown upgrade")
	eq(GameLogic.upgradeMaxLevel("Treadmill"), 25, "Treadmill max")
	eq(GameLogic.upgradeMaxLevel("Grip"), 4, "Grip max")
	eq(GameLogic.upgradeMaxLevel("Luck"), 8, "Luck max")
	eq(GameLogic.upgradeMaxLevel("Shelf"), 25, "Shelf max")
	eq(GameLogic.upgradeLevel({ upgrades = { Grip = 99 } }, "Grip"), 4, "level clamps to max")
	eq(GameLogic.upgradeLevel({ upgrades = { Shelf = -2 } }, "Shelf"), 0, "negative level = 0")
	local gameserver = readExtracted("ServerScriptService.GameServer.luau")
	contains(gameserver, "local cost = GameLogic.upgradeCost(name, level)", "buyUpgrade uses GameLogic cost")
end)

-- ===== Launch check 12: helper prices =====
test("launch 12: helper prices, incomes and upgrade costs", function()
	eq(GameConfig.Helpers[1].Name, "Intern", "Intern name")
	eq(GameConfig.Helpers[1].Price, 1000, "Intern price")
	eq(GameConfig.Helpers[1].Income, 1, "Intern income")
	eq(GameConfig.Helpers[2].Name, "Editor", "Editor name")
	eq(GameConfig.Helpers[2].Price, 15000, "Editor price")
	eq(GameConfig.Helpers[2].Income, 10, "Editor income")
	eq(GameConfig.Helpers[3].Name, "Producer", "Producer name")
	eq(GameConfig.Helpers[3].Price, 280000, "Producer price")
	eq(GameConfig.Helpers[3].Income, 30, "Producer income")
	eq(GameLogic.helperUpgradeCost({ helpers = { tier = 0 } }, 1), 1000, "Intern from none")
	eq(GameLogic.helperUpgradeCost({ helpers = { tier = 1 } }, 2), 14000, "Editor from Intern")
	eq(GameLogic.helperUpgradeCost({ helpers = { tier = 2 } }, 3), 265000, "Producer from Editor")
	eq(GameLogic.helperUpgradeCost({ helpers = { tier = 1 } }, 3), 279000, "Producer straight from Intern")
	eq(GameLogic.helperUpgradeCost({ helpers = { tier = 2 } }, 2), nil, "same tier cannot be bought again")
	eq(GameLogic.helperUpgradeCost({ helpers = { tier = 2 } }, 1), nil, "cannot downgrade")
	eq(GameLogic.helperIncome({ helpers = { tier = 3 } }), 30, "helper income flat")
	local income = GameLogic.incomePerSecond({ cards = { ["p1-09"] = 1 }, helpers = { tier = 3 }, rebirths = 5 })
	eq(income, 15 * (1 + 0.25 * 5) + 30, "helper is not multiplied by rebirth")
end)

-- ===== Launch check 13: sell value and duplicate guard =====
test("launch 13: sell values and last-copy guard", function()
	local byIncome = { [1] = 10, [1.5] = 15, [3] = 30, [7] = 70, [15] = 150 }
	for _, card in ipairs(CardData.cards) do
		local want = byIncome[card.income]
		check(want ~= nil, "known income for " .. card.id)
		eq(GameLogic.unitSellValue({ cardId = card.id, rank = 5 }), want, "sell value " .. card.id)
	end
	eq(GameLogic.unitSellValue({ cardId = "p1-09", rank = 1 }), 150, "Mythic sell value")
	eq(GameLogic.unitSellValue({ cardId = "p1-01", rank = 5 }), 10, "sell value ignores rank")
	local units = {
		{ uid = 1, cardId = "p1-09" },
		{ uid = 2, cardId = "p1-09" },
		{ uid = 3, cardId = "p1-01" },
	}
	check(GameLogic.canSellUnit(units, 1), "duplicate can be sold")
	check(GameLogic.canSellUnit(units, 2), "second duplicate can be sold")
	check(not GameLogic.canSellUnit(units, 3), "last copy cannot be sold")
	eq(GameLogic.findUnitIndex(units, 2), 2, "find by uid")
	eq(GameLogic.findUnitIndex(units, 99), nil, "missing uid")
	local hs = readExtracted("ServerScriptService.HatchServer.luau")
	contains(hs, "local index = GameLogic.findUnitIndex(data.units, tonumber(uid))", "sell finds by uid")
	contains(hs, "if not GameLogic.canSellUnit(data.units, index) then", "sell guards last copy")
	contains(hs, "table.remove(data.units, index)", "sell removes the unit before payout")
	contains(hs, "GameLogic.addCoins(data.coins, value)", "sell adds clamped coins")
end)

-- ===== Launch check 14: rebirth reset, keep and additive +25% =====
test("launch 14: rebirth threshold, resets, keeps, and additive +25% multiplier", function()
	eq(GameConfig.RebirthSpeedRequired, 1000, "rebirth needs 1,000 Speed")
	eq(GameConfig.RebirthIncomeBonus, 0.25, "rebirth bonus")
	eq(GameLogic.rebirthMultiplier({ rebirths = 0 }), 1, "0 rebirths")
	eq(GameLogic.rebirthMultiplier({ rebirths = 1 }), 1.25, "1 rebirth")
	eq(GameLogic.rebirthMultiplier({ rebirths = 2 }), 1.5, "2 rebirths additive")
	eq(GameLogic.rebirthMultiplier({ rebirths = 4 }), 2.0, "4 rebirths additive")
	eq(GameLogic.rebirthMultiplier({ rebirths = 10 }), 3.5, "10 rebirths additive")
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	local at = string.find(gs, "local function doRebirth(player)", 1, true)
	check(at ~= nil, "doRebirth exists")
	local body = string.sub(gs, at :: number, (at :: number) + 1400)
	contains(body, "if (data.speed or 0) < need then", "rebirth Speed guard")
	contains(body, "data.speed = 0", "resets Speed")
	contains(body, "data.coins = 0", "resets coins")
	contains(body, "data.upgrades[name] = 0", "resets upgrades")
	contains(body, "data.rebirths = (data.rebirths or 0) + 1", "increments rebirth count")
	check(string.find(body, "data.cards =", 1, true) == nil, "keeps cards")
	check(string.find(body, "data.units =", 1, true) == nil, "keeps units")
	check(string.find(body, "data.treadmillLevel =", 1, true) == nil, "keeps treadmill level")
	check(string.find(body, "data.helpers =", 1, true) == nil, "keeps helper")
	check(string.find(body, "data.carried =", 1, true) == nil, "keeps carried packs")
	eq(GameLogic.rebirthMultiplier({ rebirths = -3 }), 1, "bad rebirths = 1")
end)

-- ===== Launch check 15: daily rotation, streak and comeback payouts =====
test("launch 15: daily sets rotate by dayIndex % 6 on the UTC day boundary", function()
	eq(DailyLogic.DaySeconds, 86400, "day seconds")
	eq(DailyLogic.dayIndex(0), 0, "epoch day 0")
	eq(DailyLogic.dayIndex(86399), 0, "last second of UTC day 0")
	eq(DailyLogic.dayIndex(86400), 1, "first second of UTC day 1")
	eq(DailyLogic.dayIndex(-1), -1, "negative time floors")
	for offset = 0, 11 do
		local day = BASE_DAY + offset
		local expected = (day % 6) + 1
		eq(DailyLogic.setForDay(day), expected, "set for day " .. day)
		local goals = DailyLogic.goalsForDay(day)
		eq(#goals, 3, "three goals per day")
		for _, goal in ipairs(goals) do
			check(type(goal.id) == "string" and goal.target > 0 and goal.reward > 0, "goal has id/target/reward")
		end
	end
	eq(DailyLogic.setForDay(BASE_DAY), DailyLogic.setForDay(BASE_DAY + 6), "six-day rotation")
	eq(DailyLogic.setForDay(BASE_DAY), DailyLogic.setForDay(BASE_DAY + 60), "rotation repeats at 6")
end)

test("launch 15: streak bonuses pay once at day 3 and day 7, missed day resets", function()
	eq(DailyLogic.StreakBonus[3], 300, "day 3 bonus")
	eq(DailyLogic.StreakBonus[7], 700, "day 7 bonus")
	local raw = DailyLogic.defaultState(0)
	DailyLogic.onJoin(raw, noon(0))
	local bonuses = {}
	for day = 0, 6 do
		local now = noon(day)
		DailyLogic.onLeave(raw, now - 3600)
		DailyLogic.onJoin(raw, now)
		local goals = DailyLogic.goalsForDay(raw.day)
		for i, goal in ipairs(goals) do
			for _ = 1, goal.target do
				DailyLogic.recordEvent(raw, now, "steal", goal.zone)
				DailyLogic.recordEvent(raw, now, "earn", 100000)
				DailyLogic.recordEvent(raw, now, "hatch", nil)
				DailyLogic.recordEvent(raw, now, "treadmill", nil)
			end
			eq(raw.progress[goal.kind], goal.target, "goal " .. i .. " capped")
			local r = DailyLogic.claimGoal(raw, now, i)
			check(r.ok, "claim goal " .. i .. " day " .. day)
			if i == 3 then
				bonuses[day + 1] = r.bonus
				eq(r.payout, r.reward + r.bonus, "payout = reward + bonus")
			end
		end
		eq(raw.streak, day + 1, "streak after day " .. (day + 1))
	end
	for day = 1, 7 do
		eq(bonuses[day], if day == 3 then 300 elseif day == 7 then 700 else 0, "bonus day " .. day)
	end
	local first = DailyLogic.claimGoal(raw, noon(6), 1)
	check(not first.ok, "same day cannot be claimed twice")
	eq(first.reason, "Already claimed.", "repeat reason")
	DailyLogic.onJoin(raw, noon(9))
	local goals9 = DailyLogic.goalsForDay(raw.day)
	for i = 1, 3 do
		for _ = 1, goals9[i].target do
			DailyLogic.recordEvent(raw, noon(9), "earn", 100000)
			DailyLogic.recordEvent(raw, noon(9), "hatch", nil)
			DailyLogic.recordEvent(raw, noon(9), "steal", goals9[i].zone)
			DailyLogic.recordEvent(raw, noon(9), "treadmill", nil)
		end
		local r = DailyLogic.claimGoal(raw, noon(9), i)
		check(r.ok, "claim after missed day " .. i)
		if i == 3 then
			eq(raw.streak, 1, "missed day resets streak")
			eq(r.bonus, 0, "no bonus after reset")
		end
	end
	eq(#goals9, 3, "three goals after reset")
end)

test("launch 15: comeback gift pays 300 once after 2+ days away", function()
	eq(DailyLogic.ComebackCoins, 300, "comeback coins")
	eq(DailyLogic.ComebackSeconds, 172800, "comeback seconds")
	local raw = DailyLogic.defaultState(0)
	eq(DailyLogic.onJoin(raw, noon(0)).gift, 0, "new player gets no comeback gift")
	DailyLogic.onLeave(raw, noon(0))
	eq(DailyLogic.onJoin(raw, noon(0) + 172799).gift, 0, "just under 2 days gets no gift")
	DailyLogic.onLeave(raw, noon(0) + 172799)
	local dueTime = noon(0) + 172799 + 172800
	eq(DailyLogic.onJoin(raw, dueTime).gift, 300, "2+ days away pays 300")
	eq(DailyLogic.onJoin(raw, dueTime + 60).gift, 0, "same return cannot stack the gift")
	DailyLogic.onLeave(raw, dueTime + 60)
	eq(DailyLogic.onJoin(raw, dueTime + 3 * 86400).gift, 300, "a newer 2+ day absence pays once again")
	local saved = SaveLogic.sanitize({ daily = raw })
	eq(saved.daily.lastSeen, raw.lastSeen, "lastSeen saved")
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	contains(gs, "GameLogic.addCoins(data.coins, dailyInfo.gift)", "comeback gift uses clamped coin add")
end)

-- ===== Launch check 15 / job 3: double-claim guards =====
test("launch: daily, rebirth, helper and sell cannot double-claim", function()
	local raw = DailyLogic.defaultState(0)
	DailyLogic.onJoin(raw, noon(0))
	local todayGoals = DailyLogic.goalsForDay(raw.day)
	DailyLogic.recordEvent(raw, noon(0), "earn", 100000)
	DailyLogic.recordEvent(raw, noon(0), "hatch", nil)
	DailyLogic.recordEvent(raw, noon(0), "steal", todayGoals[1].zone)
	DailyLogic.recordEvent(raw, noon(0), "treadmill", nil)
	local first = DailyLogic.claimGoal(raw, noon(0), 1)
	check(first.ok, "first daily claim succeeds")
	local second = DailyLogic.claimGoal(raw, noon(0), 1)
	check(not second.ok and second.reason == "Already claimed.", "second daily claim rejected")
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	local rbAt = string.find(gs, "local function doRebirth(player)", 1, true)
	check(rbAt ~= nil, "doRebirth exists")
	local rbBody = string.sub(gs, rbAt :: number, (rbAt :: number) + 1400)
	local resetAt = string.find(rbBody, "data.speed = 0", 1, true)
	local rbSaveAt = string.find(rbBody, "saveData(", 1, true)
	check(resetAt ~= nil and rbSaveAt ~= nil and resetAt < rbSaveAt, "rebirth resets before save")
	local hbAt = string.find(gs, "local function buyHelper(player, tier)", 1, true)
	check(hbAt ~= nil, "buyHelper exists")
	local hbBody = string.sub(gs, hbAt :: number, (hbAt :: number) + 1300)
	contains(hbBody, "if tier == cur then", "same helper rejected")
	contains(hbBody, "if tier < cur then", "downgrade rejected")
	contains(hbBody, "data.helpers = { tier = tier }", "helper set once for the new tier")
	local hs = readExtracted("ServerScriptService.HatchServer.luau")
	local sellAt = string.find(hs, "api.sellUnit = function(player, uid)", 1, true)
	check(sellAt ~= nil, "sellUnit exists")
	local sellBody = string.sub(hs, sellAt :: number, (sellAt :: number) + 1500)
	local removeAt = string.find(sellBody, "table.remove(data.units, index)", 1, true)
	local payAt = string.find(sellBody, "GameLogic.addCoins(data.coins, value)", 1, true)
	check(removeAt ~= nil and payAt ~= nil and removeAt < payAt, "sell removes unit before paying")
	local findAt = string.find(sellBody, "GameLogic.findUnitIndex", 1, true)
	check(findAt ~= nil and findAt < removeAt, "sell looks up fresh each call")
end)

-- ===== Job 3: coin income cannot go negative or overflow =====
test("fix: coin payouts stay finite, non-negative and at or below the save ceiling", function()
	eq(GameLogic.MaxCoins, SaveLogic.MaxCoins, "same coin ceiling as SaveLogic")
	eq(GameLogic.addCoins(100, 25), 125, "normal add")
	eq(GameLogic.addCoins(-50, 25), 25, "negative current starts at 0")
	eq(GameLogic.addCoins(0, -25), 0, "negative payout cannot subtract coins")
	eq(GameLogic.addCoins(GameLogic.MaxCoins - 10, 50), GameLogic.MaxCoins, "add clamps at the ceiling")
	eq(GameLogic.addCoins(GameLogic.MaxCoins, GameLogic.MaxCoins), GameLogic.MaxCoins, "no overflow on huge add")
	eq(GameLogic.addCoins(math.huge, 25), 25, "infinite current falls back to 0")
	eq(GameLogic.addCoins(100, math.huge), 100, "infinite payout is ignored")
	local nan = 0 / 0
	eq(GameLogic.addCoins(nan, 25), 25, "NaN current falls back to 0")
	eq(GameLogic.addCoins(100, nan), 100, "NaN payout is ignored")
	local bad = GameLogic.sanitizeData({
		coins = math.huge,
		speed = math.huge,
		rebirths = math.huge,
		packsOpened = math.huge,
		cards = { ["p1-01"] = 2000000, ["p1-02"] = math.huge },
		upgrades = { Shelf = 1000000000 },
		treadmillLevel = 1000000000,
		helpers = { tier = 99 },
		units = { { cardId = "p1-01", rank = 99, dx = math.huge, dz = 0, uid = math.huge } },
		nextUnitUid = math.huge,
	})
	check(bad.coins == bad.coins and bad.coins <= GameLogic.MaxCoins, "coins finite and capped")
	check(bad.speed == bad.speed and bad.speed <= GameLogic.MaxSpeed, "Speed finite and capped")
	check(bad.rebirths == bad.rebirths and bad.rebirths <= GameLogic.MaxRebirths, "rebirths finite and capped")
	check(bad.packsOpened == bad.packsOpened and bad.packsOpened <= GameLogic.MaxPacksOpened, "packs finite and capped")
	eq(bad.cards["p1-01"], GameLogic.MaxCardCopies, "copies capped")
	eq(bad.cards["p1-02"], nil, "infinite copies are dropped")
	eq(bad.upgrades.Shelf, 25, "upgrades capped")
	eq(bad.treadmillLevel, 35, "treadmill capped")
	eq(bad.helpers.tier, 3, "helper tier capped")
	eq(bad.units[1].rank, 5, "unit rank capped")
	eq(bad.units[1].dx, 0, "bad dx becomes 0")
	eq(type(bad.units[1].uid), "number", "unit uid gets a finite value")
	eq(type(bad.nextUnitUid), "number", "next uid finite")
	local income = GameLogic.incomePerSecond(bad)
	check(income == income and income ~= math.huge and income >= 0, "income finite and non-negative")
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	contains(gs, "data.coins = GameLogic.addCoins(data.coins, inc)", "income tick uses clamped add")
	contains(gs, "data.coins = GameLogic.addCoins(data.coins, result.payout)", "daily claim uses clamped add")
end)

-- ===== Job 3: caught card cannot come back on rejoin =====
test("fix: guardian catch clears saved carriedCard and saves", function()
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	local at = string.find(gs, "local function guardianCatch(g, player)", 1, true)
	check(at ~= nil, "guardianCatch exists")
	local body = string.sub(gs, at :: number, (at :: number) + 1200)
	contains(body, 'player:SetAttribute("CarryingCardId", nil)', "catch clears hand card attribute")
	contains(body, "local caughtData = playerData[player]", "catch reads saved profile")
	contains(body, 'caughtData.carriedCard = ""', "catch clears saved carriedCard")
	contains(body, 'saveData(player, { critical = true, reason = "caught_card" })', "catch saves the loss")
	eq(SaveLogic.sanitize({ carriedCard = "p1-09", coins = 10 }).carriedCard, "p1-09", "valid carried card round trips")
	eq(SaveLogic.sanitize({ carriedCard = "" }).carriedCard, "", "empty carried card clears")
	eq(SaveLogic.sanitize({ carriedCard = "bogus" }).carriedCard, "", "unknown carried card clears")
end)

-- ===== Job 3: save round trip and join safety =====
test("fix: rejoin keeps progress and a failed or corrupt save never stops the join", function()
	local profile = SaveLogic.sanitize({
		coins = 1234.5,
		speed = 421,
		rebirths = 2,
		cards = { ["p1-09"] = 3 },
		upgrades = { Shelf = 4, Grip = 2 },
		helpers = { tier = 2 },
		packsOpened = 7,
		carried = { "p1" },
		plot = 3,
		units = { { uid = 5, cardId = "p2-06", rank = 2, dx = 1, dz = -1 } },
		treadmillLevel = 6,
		slowMode = true,
		guided = true,
		carriedCard = "p1-09",
		daily = { day = BASE_DAY, progress = { earn = 50 }, claimed = { true, false, false } },
	})
	local again = SaveLogic.sanitize(profile)
	eq(again.coins, 1234.5, "coins survive")
	eq(again.speed, 421, "Speed survives")
	eq(again.rebirths, 2, "rebirths survive")
	eq(again.cards["p1-09"], 3, "cards survive")
	eq(again.units[1].uid, 5, "unit survives")
	eq(again.treadmillLevel, 6, "treadmill level survives")
	eq(again.helpers.tier, 2, "helper survives")
	eq(again.slowMode, true, "SLOW MODE survives")
	eq(again.carriedCard, "p1-09", "carried card survives")
	eq(again.daily.day, BASE_DAY, "daily survives")
	local corrupt = { SaveLogic.sanitize("corrupt"), SaveLogic.sanitize(12), SaveLogic.sanitize({ bogus = true }) }
	for i, item in ipairs(corrupt) do
		check(
			type(item) == "table" and item.coins == 0 and item.daily ~= nil,
			"corrupt profile " .. i .. " loads defaults"
		)
	end
	local fresh = SaveLogic.defaults()
	local join = DailyLogic.onJoin(fresh.daily, os.time())
	check(type(join) == "table" and join.gift == 0, "fresh join daily hook works")
	eq(
		SaveLogic.shouldAcceptSave(
			{ coins = 1234.5, sessionLock = { job = "jobA", sid = "a", at = 100 } },
			profile,
			"jobA",
			"a"
		),
		true,
		"own lock accepts save"
	)
	local ok, reason = SaveLogic.shouldAcceptSave(
		{ coins = 1234.5, sessionLock = { job = "jobB", sid = "b", at = os.time() } },
		profile,
		"jobA",
		"a"
	)
	eq(ok, false, "other session lock rejects overwrite")
	eq(reason, "session lock is held by another server", "lock reason")
	eq(SaveLogic.isUnreadableRecord({ bogus = true }), true, "corrupt record is unreadable")
	eq(SaveLogic.isUnreadableRecord(nil), false, "new player is readable")
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	contains(gs, "session.loadFailed = true", "failed load path exists")
	contains(
		gs,
		"This session will not save, so the existing save is not overwritten.",
		"failed load keeps existing save"
	)
	contains(gs, "if not player.Parent or not loadedSession or loadedSession.released then", "leave-during-load guard")
end)

-- ===== Locked design rules =====
test("launch: locked design rules survive the release", function()
	eq(GameConfig.WalkSpeed, 16, "walk speed 16")
	eq(SlowModeLogic.walkSpeed(GameConfig.WalkSpeed), 16, "SLOW MODE walk speed unchanged")
	eq(GameConfig.RankMultipliers[5], 2.1, "rank 5 = 2.1")
	eq(GameConfig.MaxCardRank, 5, "five ranks")
	eq(#CardData.cards, 55, "55 cards")
	eq(#CardData.packs, 6, "six packs")
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	check(string.find(gs, "MarketplaceService", 1, true) == nil, "no paid item code")
	check(string.find(gs, "DeveloperProduct", 1, true) == nil, "no developer product code")
	check(string.find(gs, "GamePass", 1, true) == nil, "no game pass code")
	local sm = readExtracted("ReplicatedStorage.SlowModeLogic.luau")
	contains(sm, "never changes walk speed", "slow mode comment rule")
end)

-- ===== 0.111.0 Retention stages 1 to 5 =====
test("retention 0.111.0 stage 1: rebirth keeps best Speed and opened zones stay open", function()
	local data = SaveLogic.sanitize({
		speed = 1000,
		bestSpeed = 700,
		coins = 500,
		upgrades = { Shelf = 2 },
		cards = { ["p1-09"] = 1 },
		units = { { uid = 1, cardId = "p1-09", rank = 1 } },
		treadmillLevel = 10,
		helpers = { tier = 2 },
		carried = { "p1-01" },
		rebirths = 0,
	})
	eq(GameLogic.noteBestSpeed(data), 1000, "noteBestSpeed records current Speed")
	eq(data.bestSpeed, 1000, "bestSpeed saved before rebirth")
	-- Same state change as doRebirth: Speed, coins and upgrades reset; bestSpeed stays.
	data.speed = 0
	data.coins = 0
	for name in pairs(GameConfig.Upgrades) do
		data.upgrades[name] = 0
	end
	data.rebirths += 1
	eq(data.bestSpeed, 1000, "rebirth preserves bestSpeed")
	eq(GameLogic.zoneSpeed(data), 1000, "zone gate Speed is max(speed, bestSpeed)")
	local gz = GameConfig.GateZ
	eq(GameLogic.blockedGate(gz[6] + 2, GameLogic.zoneSpeed(data)), nil, "Zone 6 still open after rebirth")
	eq(GameLogic.blockedGate(gz[6] + 2, data.speed), 2, "current Speed 0 alone blocks at the first gate (Zone 2)")
	local saved = SaveLogic.sanitize(data)
	eq(saved.bestSpeed, 1000, "bestSpeed survives save and reload")
	eq(GameLogic.zoneSpeed(saved), 1000, "reloaded save keeps zones open")
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	local at = string.find(gs, "local function doRebirth(player)", 1, true)
	check(at ~= nil, "doRebirth exists")
	local body = string.sub(gs, at :: number, (at :: number) + 2000)
	contains(body, "GameLogic.noteBestSpeed(data)", "doRebirth saves best Speed before reset")
	contains(body, "data.speed = 0", "doRebirth still resets current Speed")
	check(string.find(body, "data.bestSpeed = 0", 1, true) == nil, "doRebirth never clears bestSpeed")
	contains(gs, "local zone = GameLogic.blockedGate(pos.Z, GameLogic.zoneSpeed(data))", "gate loop uses saved best Speed")
end)

test("retention 0.111.0 stage 2: training rates 0.8 / 0.10 / 0.06 with ring unchanged", function()
	eq(GameConfig.Treadmill.TrainRateBase, 0.8, "base rate")
	eq(GameConfig.Treadmill.TrainRatePerUpgrade, 0.10, "Treadmill upgrade rate")
	eq(GameConfig.Treadmill.TrainRatePerLevel, 0.06, "treadmill level rate")
	local fresh = SaveLogic.defaults()
	eq(GameLogic.speedPerSecond(fresh), 0.8, "base 0.8 Speed/s")
	eq(GameLogic.treadmillTrainGain(fresh), 2.4, "one 3 s bar pays 2.4 Speed at start")
	local trained = { treadmillLevel = 4, upgrades = { Treadmill = 3 } }
	eq(GameLogic.speedPerSecond(trained), 0.8 + 0.30 + 0.24, "0.8 + 0.10 x 3 + 0.06 x 4")
	eq(GameLogic.treadmillTrainGain(trained), 4.02, "bar pays 4.02 Speed")
	eq(GameLogic.speedPerSecond({ treadmillLevel = 35, upgrades = { Treadmill = 25 } }), 5.4, "max training rate 5.4 Speed/s")
	eq(GameLogic.treadmillCost(0), 70, "level 1 ring cost (0.113.0 early cost)")
	eq(GameLogic.treadmillSpeedGain(1), 31, "level 1 ring gain unchanged")
	eq(GameLogic.treadmillCost(34), 61370, "max level ring cost unchanged")
	eq(GameLogic.treadmillSpeedGain(35), 1595, "max level ring gain unchanged")
end)

test("retention 0.111.0 stage 3: Crew bonus and hatch coin bonuses", function()
	eq(GameConfig.Crew.IncomeBonusPerUnit, 0.03, "Crew per unit")
	eq(GameConfig.Crew.IncomeBonusCap, 6.0, "Crew cap +600%")
	eq(GameLogic.crewMultiplier({}), 1, "no units = x1")
	local ten = {}
	for i = 1, 10 do
		ten[i] = { uid = i, cardId = "p1-01", rank = 1 }
	end
	eq(GameLogic.crewMultiplier({ units = ten }), 1.3, "10 units = +30%")
	local cap = {}
	for i = 1, 500 do
		cap[i] = { uid = i, cardId = "p1-01", rank = 1 }
	end
	eq(GameLogic.crewMultiplier({ units = cap }), 7, "cap at +600% (x7)")
	local incomeData = {
		cards = { ["p1-09"] = 1 },
		units = ten,
		upgrades = { Shelf = 1 },
		rebirths = 1,
		helpers = { tier = 3 },
	}
	-- cards 15 * 1.12 = 16.8; ten p1-01 units pay 10 * 3 = 30; sum 46.8 * Crew 1.3 * rebirth 1.25 = 76.05; helper 30 flat.
	eq(GameLogic.incomePerSecond(incomeData), 106.05, "Crew applies before rebirth and not to helper")
	eq(GameLogic.unitIncomePerSecond(incomeData), 48.75, "unit income includes Crew and rebirth")
	eq(GameLogic.unitIncomeShown(incomeData, ten[1]), 4.875, "UNITS panel income includes Crew and rebirth")
	local bonuses = { Common = 100, Rare = 150, Epic = 300, Legendary = 700, Mythic = 1500 }
	for rarity, want in pairs(bonuses) do
		eq(GameLogic.hatchCoinBonus(rarity), want, "hatch bonus " .. rarity)
	end
	eq(GameLogic.hatchCoinBonus("Missing"), 0, "unknown rarity pays 0")
	local hs = readExtracted("ServerScriptService.HatchServer.luau")
	contains(hs, "local hatchBonus = GameLogic.hatchCoinBonus(card.rarity)", "spawnUnit pays hatch bonus by rarity")
	contains(hs, "data.coins = GameLogic.addCoins(data.coins, hatchBonus)", "hatch bonus uses clamped coins")
	contains(hs, 'hatchText ..= " · +" .. formatCoins(hatchBonus) .. " coins"', "notify appends coin bonus")
end)

test("retention 0.111.0 stage 4: SPEED panel buys a level anywhere, ring and prompt stay", function()
	local ts = readExtracted("ServerScriptService.TreadmillServer.luau")
	contains(ts, "local function upgradeTreadmill(player, fromRing, fromPanel)", "upgrade signature")
	contains(ts, "if fromRing ~= true and fromPanel ~= true and not atOwnTreadmill(player, data) then", "prompt still needs own treadmill")
	contains(ts, "return upgradeTreadmill(player, false, true)", "panel remote buys from anywhere")
	contains(ts, "local ok = upgradeTreadmill(player)", "treadmill prompt path unchanged")
	contains(ts, "local ok = upgradeTreadmill(player, true)", "ring path unchanged")
	contains(ts, 'NetGuard.check(player, "UpgradeTreadmill")', "NetGuard schema unchanged")
	local ng = readExtracted("ReplicatedStorage.NetGuard.luau")
	contains(ng, "UpgradeTreadmill = {}", "NetGuard UpgradeTreadmill still takes 0 args")
	check(string.find(ts, "UpgradeTreadmill", 1, true) ~= nil, "remote uses existing UpgradeTreadmill schema")
end)

test("retention 0.111.0 stage 5: one-shot rebirth-ready cue at 1,000 Speed", function()
	eq(GameConfig.RebirthReadyText, "Rebirth ready! Go to the Rebirth Altar.", "exact cue text")
	eq(GameConfig.RebirthReadyCue, "level_up", "existing level_up audio cue")
	local gs = readExtracted("ServerScriptService.GameServer.luau")
	contains(gs, "local rebirthReadyCued = {}", "transient per-player flag")
	contains(gs, "notify(player, GameConfig.RebirthReadyText)", "sends rebirth-ready text")
	contains(gs, "audioCue(player, GameConfig.RebirthReadyCue)", "plays rebirth-ready audio")
	contains(gs, "if (data.speed or 0) >= GameConfig.RebirthSpeedRequired and not rebirthReadyCued[player] then", "fires once at 1,000 Speed")
	local at = string.find(gs, "local function doRebirth(player)", 1, true)
	check(at ~= nil, "doRebirth exists")
	local body = string.sub(gs, at :: number, (at :: number) + 2000)
	contains(body, "rebirthReadyCued[player] = nil", "doRebirth clears the one-shot flag")
	check(string.find(gs, "PlayerRemoving", 1, true) ~= nil, "PlayerRemoving cleanup exists")
end)

print("")
print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, passed + failed))
if failed > 0 then
	for _, f in ipairs(failures) do
		print("FAILED: " .. f)
	end
	process.exit(1)
end
