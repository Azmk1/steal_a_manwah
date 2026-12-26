--!strict
-- uitxtv80_tests.luau: tests for devtools/uitxtv80 (UI text pass, text labels + TextSizes only).
-- Run from devtools/:  lune run uitxtv80/uitxtv80_tests.luau
-- The repo Place1.rbxl is only read (deserialize). Every write goes to /tmp copies.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local MODULE_PATH = "uitxtv80/UiTextV80.luau"
local ORIGINAL = "../Place1.rbxl"
local TMP = "/tmp/uitxtv80_test_copy.rbxl"

local passed, failed, total = 0, 0, 0
local function check(name: string, cond: boolean, detail: any)
	total += 1
	if cond then
		passed += 1
		print("PASS " .. name)
	else
		failed += 1
		print("FAIL " .. name .. (if detail ~= nil then " :: " .. tostring(detail) else ""))
	end
end

local function loadModule()
	local src = fs.readFile(MODULE_PATH)
	local chunk = loadstring(src, "@" .. MODULE_PATH)
	assert(chunk, "could not compile " .. MODULE_PATH)
	return chunk()
end
local UiTextV80 = loadModule()

local function sumBytes(s: string): number
	local n = 0
	for i = 1, #s do
		n = (n * 131 + string.byte(s, i)) % 2147483647
	end
	return n
end

local function findPath(root: any, path: { string }): any
	local node = root
	for _, name in ipairs(path) do
		if node == nil then
			return nil
		end
		node = node:FindFirstChild(name)
	end
	return node
end

local function collect(root: any): { any }
	local out, stack = {}, { root }
	while #stack > 0 do
		local node = table.remove(stack)
		for _, child in ipairs(node:GetChildren()) do
			table.insert(out, child)
			table.insert(stack, child)
		end
	end
	return out
end

local function countTexts(game: any, text: string): number
	local n = 0
	for _, inst in ipairs(collect(game)) do
		local ok, cls = pcall(function()
			return inst.ClassName
		end)
		if ok and (cls == "TextLabel" or cls == "TextButton" or cls == "TextBox") then
			local ok2, txt = pcall(function()
				return inst.Text
			end)
			if ok2 and txt == text then
				n += 1
			end
		end
	end
	return n
end

local function hud(game: any): any
	return findPath(game, { "StarterGui", "Hud", "HudClient" })
end
local function rs(game: any, name: string): any
	return findPath(game, { "ReplicatedStorage", name })
end

-- ===== 1. anchor integrity on the live place (read-only) =====
local originalRaw = fs.readFile(ORIGINAL)
local originalHash = sumBytes(originalRaw)
local orig = roblox.deserializePlace(originalRaw)
local hudSourceBeforePlan = hud(orig).Source
local plan0 = UiTextV80.plan(orig)
local nScript, nSize, nLabel = 0, 0, 0
for _, c in ipairs(plan0.changes) do
	if c.kind == "script" then
		nScript += 1
	elseif c.kind == "textsize" then
		nSize += 1
	elseif c.kind == "label" then
		nLabel += 1
	end
end
check("plan has zero anchor errors", #plan0.errors == 0, table.concat(plan0.errors, " | "))
if #plan0.changes == 0 then
	check(
		"applied place matches every V80 swap and label",
		#plan0.alreadyApplied >= 13,
		string.format("alreadyApplied=%d", #plan0.alreadyApplied)
	)
else
	check("plan changes come from all three kinds", nScript >= 80 and nSize == 2 and nLabel >= 6, string.format("script=%d size=%d label=%d", nScript, nSize, nLabel))
end
check("plan does not mutate the place", hud(orig).Source == hudSourceBeforePlan)
check("version is 0.0.0 form", string.match(UiTextV80.Version, "^%d+%.%d+%.%d+$") ~= nil, UiTextV80.Version)

-- ===== 2. apply to a /tmp copy =====
fs.writeFile(TMP, originalRaw)
local copy = roblox.deserializePlace(fs.readFile(TMP))
local gameServerBefore = findPath(copy, { "ServerScriptService", "GameServer" }).Source
local gameConfigBefore = rs(copy, "GameConfig").Source
local cardDataBefore = rs(copy, "CardData").Source
local instancesBefore = #collect(copy)
local applied = UiTextV80.apply(copy)
fs.writeFile(TMP, roblox.serializePlace(copy))
check("apply reports every planned edit", applied == #plan0.changes, string.format("applied=%d planned=%d", applied, #plan0.changes))

local after = roblox.deserializePlace(fs.readFile(TMP))
local afterHud = hud(after).Source
local afterFeel = rs(after, "FeelLogic").Source
local afterHelp = rs(after, "FirstHelpLogic").Source
local afterReturn = rs(after, "ReturnLogic").Source
local afterTheme = rs(after, "GuiTheme").Source

check("HUD action labels use the new words", string.find(afterHud, "\t\"IndexButton\",\n\t\"Card list\",", 1, true) ~= nil and string.find(afterHud, "\"INDEX\"", 1, true) == nil and string.find(afterHud, "\"INV\"", 1, true) == nil)
check("HUD panel titles use sentence case", string.find(afterHud, "helpers = \"Studio assistants\",", 1, true) ~= nil and string.find(afterHud, "\"STUDIO ASSISTANTS\"", 1, true) == nil and string.find(afterHud, "shop = \"Shop\",", 1, true) ~= nil)
check("emoji icon labels are cleared", string.find(afterHud, "icon = \"🎴\",", 1, true) == nil and string.find(afterHud, "icon = \"🛒\",", 1, true) == nil and string.find(afterHud, "icon = \"\",", 1, true) ~= nil)
check("HUD jargon is cut", string.find(afterHud, "RENDERED STILL", 1, true) == nil and string.find(afterHud, "00:00 UTC", 1, true) == nil and string.find(afterHud, "Pool: ", 1, true) == nil and string.find(afterHud, "Shape: ", 1, true) == nil)
check("HUD helper text says assistant", string.find(afterHud, "\"Your assistant: \"", 1, true) ~= nil and string.find(afterHud, "better helper", 1, true) == nil)
check("HUD multiplier uses the times sign", string.find(afterHud, "\"CONFIRM REBIRTH (x\"", 1, true) == nil and string.find(afterHud, "× 40", 1, true) ~= nil)
check("FeelLogic banners are rewritten", string.find(afterFeel, "\"Watch out — guardian!\"", 1, true) ~= nil and string.find(afterFeel, "\"GUARDIAN SPOTTED\"", 1, true) == nil and string.find(afterFeel, "\"RUN TO THE SAFE ZONE!\"", 1, true) ~= nil and string.find(afterFeel, "\"Run home to your plot.\"", 1, true) == nil)
check("FirstHelp steps are rewritten", string.find(afterHelp, "\"Take a free pack from a stand.\"", 1, true) ~= nil and string.find(afterHelp, "\"Take the cards to your plot pad and tap the ground there.\"", 1, true) ~= nil and string.find(afterHelp, "Tap + to open the Speed panel. Train on your plot treadmill.", 1, true) ~= nil and string.find(afterHelp, "\"Walk to a zone lane.\"", 1, true) == nil)
check("ReturnLogic welcome card is rewritten", string.find(afterReturn, "\"Welcome back\"", 1, true) ~= nil and string.find(afterReturn, "\"WELCOME BACK\"", 1, true) == nil)
check("GuiTheme TextSize tokens are raised", string.find(afterTheme, "\tHint = 13,", 1, true) ~= nil and string.find(afterTheme, "\tChipLabel = 13,", 1, true) ~= nil and string.find(afterTheme, "\tHint = 11,", 1, true) == nil and string.find(afterTheme, "\tChipLabel = 9,", 1, true) == nil)
check("GuiTheme Type Phone sizes are raised", string.find(afterTheme, "\t\tBodySmall = 13,", 1, true) ~= nil and string.find(afterTheme, "\t\tBodySmall = 12,", 1, true) == nil and string.find(afterTheme, "\t\tToast = 15,", 1, true) ~= nil)
check("static zone tags lose the double space", countTexts(after, "ZONE 1 · NEWSSTAND ALLEY") >= 1 and countTexts(after, "ZONE 1  ·  NEWSSTAND ALLEY") == 0 and countTexts(after, "ZONE 6 · FINALE SPIRE") >= 1)
check("static assistant footer uses the current plot copy", countTexts(after, "BUY AT YOUR PLOT ➤") >= 1 and countTexts(after, "WALK UP AND PRESS E TO HIRE OR UPGRADE") == 0)
check("marker attribute is set", after.ReplicatedStorage:GetAttribute("UiTextV80") == "0.79.0")

-- untouched data: gameplay scripts and instance counts are the same
check("GameServer source is untouched", findPath(after, { "ServerScriptService", "GameServer" }).Source == gameServerBefore)
check("GameConfig source is untouched", rs(after, "GameConfig").Source == gameConfigBefore)
check("CardData source is untouched", rs(after, "CardData").Source == cardDataBefore)
check("instance count is unchanged", #collect(after) == instancesBefore, string.format("before=%d after=%d", instancesBefore, #collect(after)))

-- ===== 3. idempotence: second plan/apply is a no-op =====
local plan2 = UiTextV80.plan(after)
check("second plan has zero changes and zero errors", #plan2.changes == 0 and #plan2.errors == 0, string.format("changes=%d errors=%s", #plan2.changes, table.concat(plan2.errors, " | ")))
local secondApply = UiTextV80.apply(after)
check("second apply returns 0 edits", secondApply == 0)
fs.writeFile(TMP .. ".2", roblox.serializePlace(after))
check("second apply leaves the place bytes unchanged", fs.readFile(TMP) == fs.readFile(TMP .. ".2"))
fs.removeFile(TMP .. ".2")

-- ===== 4. negative: a missing anchor stops the whole run =====
local broken = roblox.deserializePlace(originalRaw)
local hs = hud(broken)
local beforeBroken = hs.Source
local oldBadAnchor = "\"SLOW MODE - less graphics, same speed\""
local newBadAnchor = "\"Slow mode · Less graphics, same speed.\""
local badAnchor = if string.find(beforeBroken, oldBadAnchor, 1, true) then oldBadAnchor else newBadAnchor
local pa, pb = string.find(beforeBroken, badAnchor, 1, true)
assert(pa ~= nil, "test anchor not found in HudClient")
hs.Source = string.sub(beforeBroken, 1, pa - 1) .. "\"SLOW MODE\"" .. string.sub(beforeBroken, pb + 1)
local planBroken = UiTextV80.plan(broken)
local hasMissing = false
for _, e in ipairs(planBroken.errors) do
	if string.find(e, "anchor missing", 1, true) then
		hasMissing = true
	end
end
check("missing anchor is reported", #planBroken.errors >= 1 and hasMissing, table.concat(planBroken.errors, " | "))
local okApply = pcall(function()
	UiTextV80.apply(broken)
end)
check("apply refuses a place with errors", okApply == false)

-- ===== 5. negative: a duplicated anchor stops the whole run =====
local dup = roblox.deserializePlace(originalRaw)
local helpInst = rs(dup, "FirstHelpLogic")
local dupAnchor = "\"FIRST STEPS\""
local dupCount = 0
local dupFrom = 1
while true do
	local a = string.find(helpInst.Source, dupAnchor, dupFrom, true)
	if not a then
		break
	end
	dupCount += 1
	dupFrom = a + #dupAnchor
end
local dupNeeded = math.max(0, 2 - dupCount)
if dupNeeded > 0 then
	helpInst.Source = helpInst.Source .. string.rep("\nlocal _dupText = \"FIRST STEPS\"", dupNeeded) .. "\n"
end
local planDup = UiTextV80.plan(dup)
local hasTwice = false
for _, e in ipairs(planDup.errors) do
	if string.find(e, "found 2 times", 1, true) then
		hasTwice = true
	end
end
check("duplicate anchor is reported", #planDup.errors >= 1 and hasTwice, table.concat(planDup.errors, " | "))

-- ===== 6. TextSize floor: every new Phone/Text token is at least 13 design px =====
local function block(text: string, header: string): string
	local a = string.find(text, header, 1, true)
	if not a then
		return ""
	end
	local b = string.find(text, "\n}", a, true)
	return string.sub(text, a, b or #text)
end
local minToken, minBad = 999, ""
local function checkBlock(header: string, onlyPhone: boolean)
	local blk = block(afterTheme, header)
	if onlyPhone then
		local a = string.find(blk, "Phone = {", 1, true)
		local b = string.find(blk, "Tablet = {", 1, true)
		blk = string.sub(blk, a, b - 1)
	end
	for name, val in string.gmatch(blk, "([%w]+) = (%d+),") do
		local v = tonumber(val) or 0
		if v < minToken then
			minToken = v
		end
		if v < 13 then
			minBad ..= name .. "=" .. val .. " "
		end
	end
end
checkBlock("GuiTheme.Text = {", false)
checkBlock("GuiTheme.Type = {", true)
check("TextSize floor is 13 design px (12.0 real px at 360)", minToken >= 13 and minBad == "", "min=" .. minToken .. " " .. minBad)

-- ===== 7. copy rules on every new string =====
local banned = { "  ", "UTC", "Pool:", "Shape:", "Odds", "INV", "INDEX", "HELPER", "RENDERED STILL", "TRAIN TO TRAIN" }
local copyBad = {}
local function checkNew(new: string, where: string)
	for _, b in ipairs(banned) do
		if string.find(new, b, 1, true) then
			table.insert(copyBad, where .. ": " .. b .. " in " .. new)
		end
	end
	if string.find(new, "x1", 1, true) or string.find(new, "(x", 1, true) then
		table.insert(copyBad, where .. ": ascii x multiplier in " .. new)
	end
end
for _, entry in ipairs(UiTextV80.Scripts) do
	for _, sw in ipairs(entry.swaps) do
		checkNew(sw[2], entry.id)
	end
end
for _, sw in ipairs(UiTextV80.Labels) do
	checkNew(sw[2], "label")
end
check("new copy has no double spaces or banned jargon", #copyBad == 0, table.concat(copyBad, " | "))

-- ===== 8. the repo place was never modified by this test =====
check("repo Place1.rbxl is byte-identical after the test", sumBytes(fs.readFile(ORIGINAL)) == originalHash)
fs.removeFile(TMP)

print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, total))
if failed > 0 then
	process.exit(1)
end
