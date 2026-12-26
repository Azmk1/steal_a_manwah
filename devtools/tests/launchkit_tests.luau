--!strict
-- launchkit_tests.luau: checks the launch-kit badge in SETTINGS: the version text
-- reads GameConfig.Version, the game link string sits next to it, and the placed
-- Place1.rbxl carries both.
-- Run from devtools/:  lune run tests/launchkit_tests.luau

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local BASE = getfenv(0)
local CONFIG_FILE = "extracted/ReplicatedStorage.GameConfig.luau"
local HUD_FILE = "extracted/StarterGui.Hud.HudClient.luau"
local EXPECTED_LINK = "roblox.com/games/135232626548054"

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

local function buildSettingsBody(source)
	local startAt = string.find(source, "local function buildSettingsPanel()", 1, true)
	check(startAt ~= nil, "HudClient is missing buildSettingsPanel")
	local endAt = string.find(source, "\nlocal panelTitles", startAt :: number, true)
	check(endAt ~= nil, "HudClient buildSettingsPanel has no end marker")
	return string.sub(source, startAt :: number, (endAt :: number) - 1)
end

local function labelText(body, labelName)
	local at = string.find(body, '"' .. labelName .. '"', 1, true)
	check(at ~= nil, "label missing: " .. labelName)
	return string.sub(body, at :: number, (at :: number) + 200)
end

test("settings: version text reads GameConfig.Version and matches it", function()
	local body = buildSettingsBody(hudSource)
	local label = labelText(body, "VersionValue")
	contains(label, "GameConfig.Version", "VersionValue")
	eq(string.find(label, tostring(GameConfig.Version), 1, true), nil, "VersionValue must not hardcode the version")
	eq(type(GameConfig.Version), "string", "GameConfig.Version type")
	check(string.match(GameConfig.Version, "^%d+%.%d+%.%d+$") ~= nil, "version must be major.minor.patch")
	eq(GameConfig.Version, "0.125.0", "GameConfig.Version")
end)

test("settings: game link string sits next to the version row", function()
	local body = buildSettingsBody(hudSource)
	local label = labelText(body, "GameLinkValue")
	contains(label, "GameConfig.GameLink", "GameLinkValue")
	eq(GameConfig.GameLink, EXPECTED_LINK, "GameConfig.GameLink")
	eq(string.find(label, EXPECTED_LINK, 1, true), nil, "GameLinkValue must not hardcode the link")
end)

test("place: Place1.rbxl carries version 0.42.0, the link and the badge", function()
	local place = roblox.deserializePlace(fs.readFile("../Place1.rbxl"))
	local rs = place:FindFirstChild("ReplicatedStorage")
	check(rs ~= nil, "ReplicatedStorage exists")
	local config = rs:FindFirstChild("GameConfig")
	check(config ~= nil and config.ClassName == "ModuleScript", "GameConfig ModuleScript")
	contains(config.Source, 'GameConfig.Version = "0.125.0"', "place GameConfig version")
	contains(config.Source, 'GameConfig.GameLink = "' .. EXPECTED_LINK .. '"', "place GameConfig link")
	local hud = place:FindFirstChild("StarterGui"):FindFirstChild("Hud"):FindFirstChild("HudClient")
	local body = buildSettingsBody(hud.Source)
	contains(body, "VersionValue", "place HudClient settings")
	contains(body, "GameLinkValue", "place HudClient settings")
	contains(body, "GameConfig.Version", "place HudClient settings")
	contains(body, "GameConfig.GameLink", "place HudClient settings")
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
