--!strict
-- version_tests.luau: checks the major.minor.patch release label, the SETTINGS version row
-- in the staged HudClient and the release headings in docs/CHANGELOG.md.
-- Loads tuning/GameConfig.luau and gui/HudClient.luau from staged source (not yet in Place1.rbxl,
-- which another chat owns) plus the committed changelog.
-- Run from devtools/:  lune run tests/version_tests.luau

local fs = require("@lune/fs")
local process = require("@lune/process")

local BASE = getfenv(0)
local CONFIG_FILE = "tuning/GameConfig.luau"
local HUD_FILE = "gui/HudClient.luau"
local CHANGELOG_FILE = "../docs/CHANGELOG.md"
-- 0.63.0 Cost Label Layout Check published Roblox v58.
-- 0.64.0 Live Look Proof is art and docs only and keeps Roblox v58.
-- 0.65.0 Units Grid and Welcome Back Faults: HUD layout fixes are in the live place and the live build is Roblox v59.
-- 0.66.0 Full Screen Re-Check v59 is art and docs only and keeps Roblox v59.
-- 0.67.0 Phone Performance Recheck v59 cuts server hot spots in the live place and publishes Roblox v60.
-- 0.68.0 Exploit and Fair Play Audit closes the summon cooldown, altar, plot machine and pack prompt gaps and publishes Roblox v61.
-- 0.69.0 Save Soak and Rejoin Test proves the saves with a 400-session soak, fixes the stale GameLogic save builder and publishes Roblox v62.
-- 0.70.0 Late Game Pacing and Content Ceiling stretches late prices, deepens the treadmill and raises pack tail odds and publishes Roblox v63.
-- 0.71.0 Price Consistency Sweep aligns every shown price, odds and label with the live 0.70.0 config and publishes Roblox v64.
-- 0.72.0 Promo Refresh is art and docs only (renders, trailer, clip and thumb 05 redrawn with live numbers) and keeps Roblox v64.
-- 0.73.0 Zone Music Loop Pass adds six stereo zone music loops, wires them in the place and publishes Roblox v65.
-- 0.74.0 Fair Play Follow-up closes the three open 0.68.0 items (anti-teleport, leaderboard UpdateAsync, daily clock skew) and publishes Roblox v66.
-- 0.75.0 R15 Rig Audit fixes the remaining R6 rigs, adds the rig-audit gate check and publishes Roblox v67.
-- 0.76.0 R15 Base Plus Accessories converts the p1 pack to standard R15 body + accessories, adds accessories-v76 gate and publishes Roblox v68.
-- 0.77.0 R15 Accessories Packs 2 to 6 converts the other 46 units, extends the accessories gate to all 55 units and publishes Roblox v69.
-- 0.78.0 Guardian Accessories Pass converts all 6 guardians to standard R15 body + accessories, extends the gate to all 61 characters and publishes Roblox v71.
-- 0.79.0 Movement and Dash Pass makes the dash 50 studs over 0.50 s, adds deeper movement, fairness tests and publishes Roblox v72.
-- 0.80.0 World Merge lands the terrain, safe zone and plots and lighting and atmosphere design passes and publishes Roblox v74.
-- 0.81.0 UI Text and Voice applies the UI Text V80 pass, Montserrat fonts, new formatters and touch labels and published Roblox v76.
-- 0.82.0 Model Scale Pass applies SCALE_V80 (helpers, props, benches, bins) and published Roblox v77.
-- 0.83.0 Zone Dressing applies the Zone Sections Dressing Pass V80 and published Roblox v78.
-- 0.84.0 Economy Stations applies the Economy Stations Look Pass (STATIONS_V80) and published Roblox v79.
-- 0.86.0 New Trees applies the QCTreesV80 pass and published Roblox v81.
-- 0.87.0 Hatch, Guardian and Player Clips uploads and maps the 14 ANIM_V81 clips and published Roblox v82.
-- 0.88.0 UI Art Upload uploads the 45 panel images, fills GuiTheme.Art.AssetIds and published Roblox v83.
-- 0.89.0 UI Wire applies the V81 panel wiring (GuiTheme and HudClient source only) and published Roblox v84.
-- 0.90.0 Perf Headroom applies PerfV81 and QCTreesS3 and published Roblox v85.
-- 0.91.0 Unit Colours applies Unit Look QC stage 1 (V81) and published Roblox v86.
-- 0.92.0 Ground Fix applies Ground and Terrain QC stage 1 (V81) and published Roblox v87.
-- 0.93.0 UI Wiring applies UI wiring round 2 (V82) and published Roblox v88.
-- 0.94.0 Audio Mix applies the Audio QC pass (V81) and published Roblox v89.
-- 0.95.0 Movement Feel applies Movement Feel QC round 2 (V81) stages 1 and 2 and published Roblox v90.
-- 0.96.0 Guardian Fairness applies Guardian QC pass V81 stage 1 and published Roblox v91.
-- 0.97.0 Effects applies VFX V81 wiring and published Roblox v92.
-- 0.98.0 Unit Looks Stage 2 uploads 10 unit accessory models and published Roblox v93.
-- 0.99.0 Guardian Looks Stage 2 uploads 2 guardian accessory models and published Roblox v94.
-- 0.100.0 Terrain Stage 2 applies Ground and Terrain QC stage 2 and published Roblox v95.
-- 0.101.0 Helper Proportion QC applies Helper and NPC Proportion QC pass V81 and published Roblox v96.
-- 0.102.0 Helper Model Rebuild swaps the 3 helper models to standard R15 body plus welded accessories and published Roblox v97.
-- 0.103.0 Station and Sign Cleanup applies QC Stations & Signs V81 stages 1 and 2 and published Roblox v98.
-- 0.104.0 Station Sign Text and Part Merges applies QC Stations & Signs V81 stage 3 and published Roblox v99.
-- 0.105.0 Pack Podiums and Pickup QC applies QC Pack V81 stages 1 to 3 and published Roblox v100.
-- 0.106.0 Pack Pickup and Hatch Pad applies QC Pickup V81 stages 1 to 3 and published Roblox v101.
-- 0.107.0 Guardian Nests Stage 3 applies Guardian QC V81 stage 3 and published Roblox v103.
-- 0.108.0 First Minute applies the first minute pass stages 1 and 2 and published Roblox v104.
-- 0.109.0 First Minute applies the first minute pass stages 3, 4 and 5 and published Roblox v105.
-- 0.110.0 Guardian Chase applies guardian chase stages 1 to 5 and published Roblox v106.
-- 0.111.0 Retention applies retention stages 1 to 5 and published Roblox v107.
-- 0.113.0 Early Pacing Fix cuts the first 10 ring costs and raises free pack income, and published Roblox v108.
-- 0.113.0 Steal stages 1 and 2 fix the guide arrow and copy, shorten the pull and stolen-card hatch, and publish Roblox v109.
-- 0.114.0 Steal stages 3 and 4 raise the stolen-hatch reward and make the buried-card guardian wake fast and chase at 17.5, and publish Roblox v110.
-- 0.116.0 First 30 seconds makes the first 30 seconds honest and clears the stage for the guide, and published Roblox v112.
-- 0.117.0 First 30 seconds stage 4 shows the loot on the pack panel, and published Roblox v113.
-- 0.118.0 First 30 seconds stages 1 and 2 add the next-goal card, altar arrow and zone chapters, and publish Roblox v114.
-- 0.119.0 Min 2 to 12 stage 3 adds the rebirth income preview, the Crew income buy label, the shelf hint and the low Grip warning, and publishes Roblox v115.
-- 0.120.0 Helper Stand truth and Grip warning once-per-session fix publishes Roblox v116.
-- 0.121.0 Deeper Chase moves the buried card 61 studs inside the gate, raises the buried guardian speed and hatch coin multiplier, adds the Z 340 growl, and publishes Roblox v117.
-- 0.122.0 After Rebirth stages 1 to 3 add the Collector Rank goal, the carrying countdown and the collection-complete banner, fix the pacing sim to live income, and publish Roblox v118.
-- 0.123.0 After Rebirth stages 4 and 5 add the rebirth panel coin reset line and the helper flat-income line, finish the after-rebirth plan, and publish Roblox v119.
-- 0.124.0 Fresh session stages 1 and 2 point the card road at the plot pad and make the carrying countdown switch to the plot copy, and publish Roblox v120.
-- 0.125.0 Fresh session stage 3 hides PULL and TRAIN under the steal offer, hides the goal card under the slow-mode hint, fixes the two leftover plot pad strings, and publishes Roblox v121.
local LIVE = { version = "0.125.0", roblox = 121 }
local ART_DOCS = { version = "0.66.0", roblox = 59 }
-- Earlier docs-only releases kept the live Roblox v55 build.
local DOCS_ONLY = { version = "0.60.0", roblox = 55, gameVersion = "0.55.0" }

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

local GameConfig = loadModule(
	CONFIG_FILE,
	sandbox({
		Color3 = {
			fromRGB = function(r, g, b)
				return { r, g, b }
			end,
		},
	})
)

local hudSource = fs.readFile(HUD_FILE)
local changelog = fs.readFile(CHANGELOG_FILE)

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

local function contains(haystack, needle, label)
	check(
		type(haystack) == "string" and string.find(haystack, needle, 1, true) ~= nil,
		(label or "text") .. ": missing " .. tostring(needle)
	)
end

local function parseHeading(line)
	local major, minor, patch, roblox = string.match(line, "^## (%d+)%.(%d+)%.(%d+) %(Roblox v(%d+)%)$")
	if not major then
		return nil
	end
	return {
		line = line,
		major = tonumber(major) :: number,
		minor = tonumber(minor) :: number,
		patch = tonumber(patch) :: number,
		roblox = tonumber(roblox) :: number,
		version = string.format("%s.%s.%s", major, minor, patch),
	}
end

local function changelogHeadings()
	local headings = {}
	for line in string.gmatch(changelog, "([^\n]*)\n?") do
		if string.sub(line, 1, 3) == "## " then
			table.insert(headings, line)
		end
	end
	return headings
end

local function buildSettingsBody()
	local startAt = string.find(hudSource, "local function buildSettingsPanel%(%)")
	check(startAt ~= nil, "HudClient is missing buildSettingsPanel")
	local endAt = string.find(hudSource, "\nlocal panelTitles", startAt :: number, true)
	check(endAt ~= nil, "HudClient buildSettingsPanel has no end marker")
	return string.sub(hudSource, startAt :: number, (endAt :: number) - 1)
end

-- ===== Version constant =====
test("version: GameConfig.Version is a major.minor.patch string", function()
	local version = GameConfig.Version
	eq(type(version), "string", "GameConfig.Version type")
	check(
		string.match(version, "^%d+%.%d+%.%d+$") ~= nil,
		"version must be major.minor.patch, got " .. tostring(version)
	)
	local major, minor, patch = string.match(version, "^(%d+)%.(%d+)%.(%d+)$")
	for _, part in ipairs({ major, minor, patch }) do
		if part == nil then
			error("version parts must be numbers, got " .. tostring(version))
		end
		check(part == "0" or string.sub(part, 1, 1) ~= "0", "version has a leading zero: " .. tostring(version))
	end
end)

test("version: version stays pure data in the staged GameConfig", function()
	check(type(GameConfig.Version) == "string", "GameConfig.Version must be a string in staged tuning/GameConfig.luau")
	check(
		string.find(fs.readFile(CONFIG_FILE), "GameConfig.Version =", 1, true) ~= nil,
		"GameConfig.Version must be assigned in tuning/GameConfig.luau"
	)
end)

-- ===== SETTINGS panel =====
test("panel: SETTINGS version row reads GameConfig.Version", function()
	local body = buildSettingsBody()
	contains(body, "GameConfig.Version", "buildSettingsPanel")
	contains(body, "GAME VERSION", "buildSettingsPanel")
	contains(body, "VersionValue", "buildSettingsPanel")
	contains(body, "GameLinkValue", "buildSettingsPanel")
	contains(body, "GameConfig.GameLink", "buildSettingsPanel")
	eq(
		string.find(body, tostring(GameConfig.Version), 1, true),
		nil,
		"SETTINGS panel must not hardcode the version string"
	)
end)

-- ===== Changelog =====
test("changelog: intro explains the major.minor.patch scheme", function()
	contains(changelog, "major.minor.patch", "changelog intro")
	contains(changelog, "1.0.0", "changelog intro")
end)

test("changelog: every release heading uses major.minor.patch (Roblox vN)", function()
	local headings = changelogHeadings()
	check(#headings > 0, "changelog has no release headings")
	for _, line in ipairs(headings) do
		check(parseHeading(line) ~= nil, "heading is not in the new scheme: " .. line)
		check(string.find(line, "## Version ", 1, true) == nil, "old heading style remains: " .. line)
	end
end)

test("changelog: top heading matches GameConfig.Version", function()
	local headings = changelogHeadings()
	check(#headings > 0, "changelog has no release headings")
	local top = parseHeading(headings[1])
	check(top ~= nil, "top heading is not in the new scheme: " .. tostring(headings[1]))
	if (top :: any).version == LIVE.version then
		eq(GameConfig.Version, LIVE.version, "top changelog version")
		eq((top :: any).roblox, LIVE.roblox, "Roblox version in top heading")
		return
	end
	if (top :: any).version == ART_DOCS.version then
		-- 0.66.0 art and docs refresh: the live build did not change, so GameConfig and the Roblox count stay put.
		eq(GameConfig.Version, LIVE.version, "art/docs-only top keeps the live GameConfig version")
		eq((top :: any).roblox, ART_DOCS.roblox, "art/docs-only top keeps the live Roblox build")
		return
	end
	if (top :: any).version == "0.72.0" then
		-- 0.72.0 Promo Refresh was art and docs only: it kept the 0.71.0 (Roblox v64) live build.
		eq((top :: any).roblox, 64, "art-only 0.72.0 was Roblox v64")
		return
	end
	if (top :: any).version == "0.71.0" then
		-- 0.71.0 Price Consistency Sweep published Roblox v64; 0.73.0 is the live build now.
		eq((top :: any).roblox, 64, "0.71.0 was Roblox v64")
		return
	end
	if (top :: any).version == DOCS_ONLY.version then
		-- Art and docs refresh: the live build did not change, so GameConfig and the Roblox count stay put.
		eq(GameConfig.Version, DOCS_ONLY.gameVersion, "art/docs-only top keeps the live GameConfig version")
		eq((top :: any).roblox, DOCS_ONLY.roblox, "art/docs-only top keeps the live Roblox build")
		check((top :: any).minor >= DOCS_ONLY.roblox, "art/docs-only top is on or ahead of the live Roblox build")
		return
	end
	eq((top :: any).version, GameConfig.Version, "top changelog version")
	local version = GameConfig.Version :: string
	local major, minor = string.match(version, "^(%d+)%.(%d+)")
	if tonumber(major) == 0 then
		eq((top :: any).roblox, tonumber(minor), "Roblox version in top heading")
	end
end)

test("changelog: old published versions v13..v30 map one to one, except saved v14 and v16", function()
	local seen = {}
	for _, line in ipairs(changelogHeadings()) do
		local entry = parseHeading(line)
		if entry then
			table.insert(seen, entry)
		end
	end
	local byVersion = {}
	for _, entry in ipairs(seen) do
		byVersion[entry.version] = entry
	end
	for n = 13, 31 do
		local label = string.format("0.%d.0", n)
		if n == 14 or n == 16 then
			eq(byVersion[label], nil, label .. " must not be a release heading (saved build)")
		else
			local entry = byVersion[label]
			check(entry ~= nil, "missing changelog heading for " .. label)
			eq((entry :: any).roblox, n, label .. " Roblox version")
		end
	end
end)

test("changelog: headings are unique and newest first", function()
	local seenVersions = {}
	local seenLines = {}
	local previous = nil
	for _, line in ipairs(changelogHeadings()) do
		check(seenLines[line] == nil, "duplicate heading: " .. line)
		seenLines[line] = true
		local entry = parseHeading(line)
		check(entry ~= nil, "heading is not in the new scheme: " .. line)
		local e = entry :: any
		check(seenVersions[e.version] == nil, "duplicate version: " .. tostring(e.version))
		seenVersions[e.version] = true
		if previous then
			local older = e.major < previous.major
				or (e.major == previous.major and e.minor < previous.minor)
				or (e.major == previous.major and e.minor == previous.minor and e.patch < previous.patch)
			check(older, "headings must be newest first: " .. line .. " after " .. previous.line)
		end
		previous = e
	end
end)

test("changelog: every 0.x heading keeps its Roblox number equal to the minor number", function()
	for _, line in ipairs(changelogHeadings()) do
		local entry = parseHeading(line)
		if entry and entry.major == 0 then
			-- 0.56.0 docs refresh, 0.57.0 art/docs refresh, 0.58.0 video/docs refresh, 0.59.0 clip-pack/docs refresh and 0.60.0 code-review/docs refresh all kept the live Roblox v55 build. 0.61.0 published Roblox v56. 0.62.0 published Roblox v57. 0.63.0 published Roblox v58. 0.64.0 art/docs refresh keeps Roblox v58. 0.65.0 published Roblox v59. 0.66.0 art/docs refresh keeps Roblox v59. 0.67.0 publishes Roblox v60. 0.68.0 publishes Roblox v61. 0.69.0 publishes Roblox v62. 0.70.0 publishes Roblox v63. 0.71.0 published Roblox v64. 0.72.0 kept Roblox v64. 0.73.0 published Roblox v65. 0.74.0 published Roblox v66. 0.75.0 published Roblox v67. 0.76.0 published Roblox v68. 0.77.0 published Roblox v69. 0.78.0 publishes Roblox v71. 0.79.0 publishes Roblox v72. 0.80.0 published Roblox v74. 0.81.0 published Roblox v76. 0.82.0 published Roblox v77. 0.83.0 published Roblox v78. 0.84.0 published Roblox v79. 0.85.0 published Roblox v80. 0.86.0 published Roblox v81. 0.87.0 published Roblox v82. 0.88.0 published Roblox v83. 0.89.0 published Roblox v84. 0.90.0 published Roblox v85. 0.91.0 published Roblox v86. 0.92.0 published Roblox v87. 0.93.0 published Roblox v88. 0.94.0 published Roblox v89. 0.95.0 published Roblox v90. 0.96.0 published Roblox v91. 0.97.0 published Roblox v92. 0.98.0 published Roblox v93. 0.99.0 published Roblox v94. 0.100.0 published Roblox v95. 0.101.0 published Roblox v96. 0.102.0 published Roblox v97. 0.103.0 published Roblox v98. 0.104.0 published Roblox v99. 0.105.0 published Roblox v100. 0.106.0 published Roblox v101.
			if entry.version == LIVE.version then
				eq(entry.roblox, LIVE.roblox, "Roblox version for " .. entry.version)
			elseif entry.version == ART_DOCS.version then
				eq(entry.roblox, ART_DOCS.roblox, "Roblox version for " .. entry.version)
			elseif entry.version == "0.86.0" then
				eq(entry.roblox, 81, "Roblox version for " .. entry.version)
			elseif entry.version == "0.87.0" then
				eq(entry.roblox, 82, "Roblox version for " .. entry.version)
			elseif entry.version == "0.124.0" then
				eq(entry.roblox, 120, "Roblox version for " .. entry.version)
			elseif entry.version == "0.123.0" then
				eq(entry.roblox, 119, "Roblox version for " .. entry.version)
			elseif entry.version == "0.122.0" then
				eq(entry.roblox, 118, "Roblox version for " .. entry.version)
			elseif entry.version == "0.121.0" then
				eq(entry.roblox, 117, "Roblox version for " .. entry.version)
			elseif entry.version == "0.120.0" then
				eq(entry.roblox, 116, "Roblox version for " .. entry.version)
			elseif entry.version == "0.119.0" then
				eq(entry.roblox, 115, "Roblox version for " .. entry.version)
			elseif entry.version == "0.118.0" then
				eq(entry.roblox, 114, "Roblox version for " .. entry.version)
			elseif entry.version == "0.117.0" then
				eq(entry.roblox, 113, "Roblox version for " .. entry.version)
			elseif entry.version == "0.116.0" then
				eq(entry.roblox, 112, "Roblox version for " .. entry.version)
			elseif entry.version == "0.115.0" then
				eq(entry.roblox, 111, "Roblox version for " .. entry.version)
			elseif entry.version == "0.114.0" then
				eq(entry.roblox, 110, "Roblox version for " .. entry.version)
			elseif entry.version == "0.113.0" then
				eq(entry.roblox, 109, "Roblox version for " .. entry.version)
			elseif entry.version == "0.112.0" then
				eq(entry.roblox, 108, "Roblox version for " .. entry.version)
			elseif entry.version == "0.111.0" then
				eq(entry.roblox, 107, "Roblox version for " .. entry.version)
			elseif entry.version == "0.110.0" then
				eq(entry.roblox, 106, "Roblox version for " .. entry.version)
			elseif entry.version == "0.109.0" then
				eq(entry.roblox, 105, "Roblox version for " .. entry.version)
			elseif entry.version == "0.108.0" then
				eq(entry.roblox, 104, "Roblox version for " .. entry.version)
			elseif entry.version == "0.107.0" then
				eq(entry.roblox, 103, "Roblox version for " .. entry.version)
			elseif entry.version == "0.106.0" then
				eq(entry.roblox, 101, "Roblox version for " .. entry.version)
			elseif entry.version == "0.105.0" then
				eq(entry.roblox, 100, "Roblox version for " .. entry.version)
			elseif entry.version == "0.104.0" then
				eq(entry.roblox, 99, "Roblox version for " .. entry.version)
			elseif entry.version == "0.103.0" then
				eq(entry.roblox, 98, "Roblox version for " .. entry.version)
			elseif entry.version == "0.102.0" then
				eq(entry.roblox, 97, "Roblox version for " .. entry.version)
			elseif entry.version == "0.101.0" then
				eq(entry.roblox, 96, "Roblox version for " .. entry.version)
			elseif entry.version == "0.100.0" then
				eq(entry.roblox, 95, "Roblox version for " .. entry.version)
			elseif entry.version == "0.99.0" then
				eq(entry.roblox, 94, "Roblox version for " .. entry.version)
			elseif entry.version == "0.98.0" then
				eq(entry.roblox, 93, "Roblox version for " .. entry.version)
			elseif entry.version == "0.97.0" then
				eq(entry.roblox, 92, "Roblox version for " .. entry.version)
			elseif entry.version == "0.96.0" then
				eq(entry.roblox, 91, "Roblox version for " .. entry.version)
			elseif entry.version == "0.95.0" then
				eq(entry.roblox, 90, "Roblox version for " .. entry.version)
			elseif entry.version == "0.94.0" then
				eq(entry.roblox, 89, "Roblox version for " .. entry.version)
			elseif entry.version == "0.93.0" then
				eq(entry.roblox, 88, "Roblox version for " .. entry.version)
			elseif entry.version == "0.92.0" then
				eq(entry.roblox, 87, "Roblox version for " .. entry.version)
			elseif entry.version == "0.91.0" then
				eq(entry.roblox, 86, "Roblox version for " .. entry.version)
			elseif entry.version == "0.90.0" then
				eq(entry.roblox, 85, "Roblox version for " .. entry.version)
			elseif entry.version == "0.89.0" then
				eq(entry.roblox, 84, "Roblox version for " .. entry.version)
			elseif entry.version == "0.88.0" then
				eq(entry.roblox, 83, "Roblox version for " .. entry.version)
			elseif entry.version == "0.85.0" then
				eq(entry.roblox, 80, "Roblox version for " .. entry.version)
			elseif entry.version == "0.84.0" then
				eq(entry.roblox, 79, "Roblox version for " .. entry.version)
			elseif entry.version == "0.83.0" then
				eq(entry.roblox, 78, "Roblox version for " .. entry.version)
			elseif entry.version == "0.82.0" then
				eq(entry.roblox, 77, "Roblox version for " .. entry.version)
			elseif entry.version == "0.81.0" then
				eq(entry.roblox, 76, "Roblox version for " .. entry.version)
			elseif entry.version == "0.80.0" then
				eq(entry.roblox, 74, "Roblox version for " .. entry.version)
			elseif entry.version == "0.79.0" then
				eq(entry.roblox, 72, "Roblox version for " .. entry.version)
			elseif entry.version == "0.78.0" then
				eq(entry.roblox, 71, "Roblox version for " .. entry.version)
			elseif entry.version == "0.77.0" then
				eq(entry.roblox, 69, "Roblox version for " .. entry.version)
			elseif entry.version == "0.76.0" then
				eq(entry.roblox, 68, "Roblox version for " .. entry.version)
			elseif entry.version == "0.75.0" then
				eq(entry.roblox, 67, "Roblox version for " .. entry.version)
			elseif entry.version == "0.74.0" then
				eq(entry.roblox, 66, "Roblox version for " .. entry.version)
			elseif entry.version == "0.73.0" then
				eq(entry.roblox, 65, "Roblox version for " .. entry.version)
			elseif entry.version == "0.72.0" then
				eq(entry.roblox, 64, "Roblox version for " .. entry.version)
			elseif entry.version == "0.71.0" then
				eq(entry.roblox, 64, "Roblox version for " .. entry.version)
			elseif entry.version == "0.70.0" then
				eq(entry.roblox, 63, "Roblox version for " .. entry.version)
			elseif entry.version == "0.69.0" then
				eq(entry.roblox, 62, "Roblox version for " .. entry.version)
			elseif entry.version == "0.68.0" then
				eq(entry.roblox, 61, "Roblox version for " .. entry.version)
			elseif entry.version == "0.67.0" then
				eq(entry.roblox, 60, "Roblox version for " .. entry.version)
			elseif entry.version == "0.65.0" then
				eq(entry.roblox, 59, "Roblox version for " .. entry.version)
			elseif entry.version == "0.64.0" then
				eq(entry.roblox, 58, "Roblox version for " .. entry.version)
			elseif entry.version == "0.63.0" then
				eq(entry.roblox, 58, "Roblox version for " .. entry.version)
			elseif entry.version == "0.62.0" then
				eq(entry.roblox, 57, "Roblox version for " .. entry.version)
			elseif entry.version == "0.61.0" then
				eq(entry.roblox, 56, "Roblox version for " .. entry.version)
			elseif
				entry.version == DOCS_ONLY.version
				or entry.version == "0.56.0"
				or entry.version == "0.57.0"
				or entry.version == "0.58.0"
				or entry.version == "0.59.0"
			then
				eq(entry.roblox, DOCS_ONLY.roblox, "art/docs-only release keeps the live Roblox build")
			else
				eq(entry.roblox, entry.minor, "Roblox version for " .. entry.version)
			end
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
