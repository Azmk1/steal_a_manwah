--!strict
-- uiv81_tests.luau: tests for devtools/uiv81 (UI panel art pass V81, 0.81.0).
-- Run from devtools/:  lune run uiv81/uiv81_tests.luau
-- Reads the theme module, assets/ui_v81/, promo/uip_art_v81/ and Place1.rbxl (read only).
-- The only write is a /tmp copy of the place for the apply script test.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local THEME_PATH = "uiv81/ReplicatedStorage.GuiTheme.luau"
local ASSET_DIR = "../assets/ui_v81"
local PROMO = "../promo/uip_art_v81"
local ORIGINAL = "../Place1.rbxl"
local TMP = "/tmp/uiv81_test_copy.rbxl"
local MAX_BYTES = 60 * 1024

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

local BASE = getfenv(0)
local function sandbox(extra)
	return setmetatable(extra or {}, { __index = BASE })
end

local function loadModule(path: string, env: any)
	local src = fs.readFile(path)
	local chunk, err = loadstring(src, "@" .. path)
	if not chunk then
		error("Could not compile " .. path .. ": " .. tostring(err))
	end
	setfenv(chunk, env)
	return chunk()
end

local GuiTheme = loadModule(
	THEME_PATH,
	sandbox({
		Color3 = {
			fromRGB = function(r, g, b)
				return { r, g, b, _rgb = true }
			end,
		},
	})
)
local A = GuiTheme.Art
local hex = A.Colors

local function colorIs(c: any, r: number, g: number, b: number): boolean
	return c ~= nil and c[1] == r and c[2] == g and c[3] == b
end

local function hexToRgb(h: string): { number }
	local s = string.gsub(h, "#", "")
	return { tonumber(string.sub(s, 1, 2), 16) :: number, tonumber(string.sub(s, 3, 4), 16) :: number, tonumber(string.sub(s, 5, 6), 16) :: number }
end

local function fileSize(path: string): number
	local ok, data = pcall(fs.readFile, path)
	if not ok then
		return -1
	end
	return #data
end

local function isPng(path: string): boolean
	local ok, data = pcall(fs.readFile, path)
	if not ok or #data < 24 then
		return false
	end
	local sig = string.char(137, 80, 78, 71, 13, 10, 26, 10)
	return string.sub(data, 1, 8) == sig
end

-- 1. Version label (pre-launch 0.0.0 form, never 1.0.0+).
local major, minor, patch = string.match(A.Version, "^(%d+)%.(%d+)%.(%d+)$")
check("version label is major.minor.patch and pre-launch", major ~= nil and tonumber(major) == 0 and tonumber(minor) == 81 and tonumber(patch) == 0, A.Version)

-- 2. Palette locked: navy glass plus cyan and blue, as hex and as Color3.
check("palette glassDeep #051428 matches GuiTheme.Palette.bgDeep", hex.glassDeep == "#051428" and colorIs(GuiTheme.Palette.bgDeep, 5, 20, 40), hex.glassDeep)
check("palette glassMid #0a1932 matches GuiTheme.Palette.bgMid", hex.glassMid == "#0a1932" and colorIs(GuiTheme.Palette.bgMid, 10, 25, 50), hex.glassMid)
check("palette cyan #00d4ff and blue #1e90ff match GuiTheme.Palette", hex.cyan == "#00d4ff" and hex.blue == "#1e90ff" and colorIs(GuiTheme.Palette.cyan, 0, 212, 255) and colorIs(GuiTheme.Palette.blue, 30, 144, 255))
local palOk = true
for name, h in pairs(hex) do
	local rgb = hexToRgb(h)
	if #rgb ~= 3 or rgb[1] == nil then
		palOk = false
	end
	if name == "glassDeep" and (rgb[1] ~= 5 or rgb[2] ~= 20 or rgb[3] ~= 40) then
		palOk = false
	end
end
check("every palette art colour is a valid 6-digit hex", palOk)

-- 3. Corner radius numbers.
local R = A.Radius
check("corner radius: panel 16, card 12, well 12, button 10, chip 8, toggle 14", R.panel == 16 and R.card == 12 and R.well == 12 and R.button == 10 and R.chip == 8 and R.toggle == 14)

-- 4. Border weights and inner glow numbers.
local B, G = A.Border, A.Glow
check("border weights: panel 1.5, card 1.0, button 1.5, hairline 1.5", B.panel == 1.5 and B.card == 1.0 and B.button == 1.5 and B.hairline == 1.5)
check("inner glow: 8 px, 12% cyan, top highlight 30%, bottom shadow 28%", G.width == 8 and G.alpha == 0.12 and G.topHighlight == 0.30 and G.bottomShadow == 0.28)

-- 5. Spacing scale.
local S = A.Spacing
check("spacing scale is 4, 8, 12, 16, 20, 24", #S == 6 and S[1] == 4 and S[2] == 8 and S[3] == 12 and S[4] == 16 and S[5] == 20 and S[6] == 24)

-- 6. Layout numbers (390x844 panel canvas, 44 px taps, 48 px cost buttons).
local Ly = A.Layout
check("panel box is 366x696 at (12, 44), pad 16, row gap 8, section gap 16", Ly.panelX == 12 and Ly.panelY == 44 and Ly.panelW == 366 and Ly.panelH == 696 and Ly.panelPad == 16 and Ly.rowGap == 8 and Ly.sectionGap == 16)
check("header 60, row 68, button 48, tap minimum 44", Ly.headerHeight == 60 and Ly.rowHeight == 68 and Ly.buttonHeight == 48 and Ly.tapMin == 44 and Ly.buttonHeight >= Ly.tapMin)
check("panel clears the jump circle: panel bottom 740 < 750", Ly.panelY + Ly.panelH == 740)

-- 7. Icon style numbers.
local I = A.Icon
check("icon style: 24 grid, 2 px stroke, 20 px display, 36 px tile, 3 px accent", I.grid == 24 and I.stroke == 2 and I.display == 20 and I.tile == 36 and I.accentWidth == 3)

-- 8. Type sizes: no text under 13 px in theme or art.
local minType = 999
for _, group in ipairs({ GuiTheme.Text, GuiTheme.Type.Phone, GuiTheme.Type.Tablet }) do
	for _, v in pairs(group) do
		if type(v) == "number" and v < minType then
			minType = v
		end
	end
end
check("theme type sizes are all >= 13 px", minType >= 13, minType)
check("art type scale starts at label 13 and floor 13", A.Type.label == 13 and A.Type.hint == 13 and A.Type.min == 13 and A.Type.display == 30 and A.Type.title == 18 and A.Type.body == 15)

-- 9. Six panels with header, list item, selected, locked and empty state.
local wantedPanels = { "units", "shop", "rebirth", "settings", "daily", "leaderboard" }
local panelsOk, panelCount = true, 0
for _, name in ipairs(wantedPanels) do
	local p = A.Panels[name]
	if p == nil then
		panelsOk = false
	else
		panelCount += 1
		if p.frame ~= "panel_frame" or p.header ~= "panel_header" or p.list ~= "list_item" then
			panelsOk = false
		end
		if p.selected ~= "list_item_selected" or p.locked ~= "list_item_locked" or p.empty ~= "empty_well" then
			panelsOk = false
		end
		if p.icon == nil or A.Icons[p.icon] == nil or p.title == nil or p.title == "" then
			panelsOk = false
		end
		if p.button == nil or A.Slices[p.button] == nil then
			panelsOk = false
		end
	end
end
check("six panels exist, each with header, list item, selected, locked and empty state", panelsOk and panelCount == 6, panelCount)

-- 10. Every panel frame referenced by a panel exists in Slices and as a PNG file.
local frameNames: { [string]: boolean } = {}
for _, key in ipairs({ "frame", "header", "list", "selected", "locked", "empty", "button", "buttonAlt" }) do
	for _, name in ipairs(wantedPanels) do
		local p = A.Panels[name]
		local ref = p and p[key]
		if ref ~= nil then
			frameNames[ref] = true
		end
	end
end
frameNames["inset_well"] = true -- Rebirth stat well
frameNames["toggle_on"] = true -- Settings slow mode toggle
frameNames["toggle_off"] = true -- Settings FPS meter toggle
frameNames["chip"] = true -- header icon tile, chips and tags
frameNames["accent_bar"] = true -- selected row accent
frameNames["bar_track"] = true -- Rebirth progress track
frameNames["bar_fill"] = true -- Rebirth progress fill
frameNames["scrollbar_thumb"] = true -- scroll hint
local framesOk, frameCount = true, 0
for name in pairs(frameNames) do
	frameCount += 1
	local s = A.Slices[name]
	if s == nil or not isPng(ASSET_DIR .. "/" .. s.file) then
		framesOk = false
		print("  missing frame " .. tostring(name))
	end
end
check("every panel frame referenced by a panel exists in Slices and as a PNG", framesOk and frameCount >= 10, frameCount)

-- 11. Every icon referenced by a panel or a use exists in Icons and as a PNG.
local iconRefs: { [string]: boolean } = {}
for _, name in ipairs(wantedPanels) do
	iconRefs[A.Panels[name].icon] = true
end
for _, u in ipairs(A.Uses) do
	if u.kind == "icon" then
		iconRefs[u.name] = true
	end
end
for _, fixed in ipairs({ "close", "lock", "chevron", "check", "pack", "coin", "eye", "info", "rebirth", "music", "effects", "ambience", "ranks", "units", "star", "settings" }) do
	iconRefs[fixed] = true
end
local iconsOk, iconRefCount = true, 0
for name in pairs(iconRefs) do
	iconRefCount += 1
	local ico = A.Icons[name]
	if ico == nil or not isPng(ASSET_DIR .. "/" .. ico.file) then
		iconsOk = false
		print("  missing icon " .. tostring(name))
	end
end
check("every panel icon and icon use exists in Icons and as a PNG", iconsOk and iconRefCount >= 16, iconRefCount)

-- 12. Every file in assets/ui_v81 is referenced by the theme (no orphans) and every Slice/Icon file exists.
local files = fs.readDir(ASSET_DIR)
local referenced: { [string]: boolean } = {}
local missingIdSlot: { string } = {}
for name, s in pairs(A.Slices) do
	referenced[s.file] = true
	if A.AssetIds[name] == nil then
		table.insert(missingIdSlot, name)
	end
end
for name, ic in pairs(A.Icons) do
	referenced[ic.file] = true
	if A.AssetIds[name] == nil then
		table.insert(missingIdSlot, name)
	end
end
check("every Slice and Icon has an Art.AssetIds slot", #missingIdSlot == 0, table.concat(missingIdSlot, ", "))
local orphan, missingPng = {}, {}
for _, f in ipairs(files) do
	if string.sub(f, -4) == ".png" then
		if not referenced[f] then
			table.insert(orphan, f)
		end
	else
		table.insert(orphan, f)
	end
end
for f in pairs(referenced) do
	local exists = false
	for _, g in ipairs(files) do
		if g == f then
			exists = true
		end
	end
	if not exists then
		table.insert(missingPng, f)
	end
end
check("every file in assets/ui_v81 is referenced by the theme", #orphan == 0, table.concat(orphan, ", "))
check("every Slice and Icon file exists in assets/ui_v81", #missingPng == 0, table.concat(missingPng, ", "))
check("asset count is 45 (21 frames + 24 icons)", #files == 45, #files)

-- 13. Every image is under 60 KB and is a real PNG.
local biggest, bigName, allSmall, badPng = 0, "", true, {}
for _, f in ipairs(files) do
	local size = fileSize(ASSET_DIR .. "/" .. f)
	if size > biggest then
		biggest, bigName = size, f
	end
	if size < 0 or size >= MAX_BYTES then
		allSmall = false
	end
	if not isPng(ASSET_DIR .. "/" .. f) then
		table.insert(badPng, f)
	end
end
check("every asset image is under 60 KB", allSmall, bigName .. " " .. tostring(biggest))
check("every asset image has a PNG signature", #badPng == 0, table.concat(badPng, ", "))

-- 14. Every ImageLabel use has a valid ratio or is a declared 9-slice.
local ratioOk, useCount, badUse = true, 0, ""
local iconUseCount = 0
for _, u in ipairs(A.Uses) do
	useCount += 1
	if u.kind == "icon" then
		iconUseCount += 1
		local ico = A.Icons[u.name]
		if ico == nil then
			ratioOk, badUse = false, "unknown icon " .. u.name
		elseif type(u.ratio) ~= "number" or u.w <= 0 or u.h <= 0 then
			ratioOk, badUse = false, "bad size " .. u.name
		elseif math.abs(u.ratio - u.w / u.h) > 0.0001 or math.abs(u.ratio - ico.ratio) > 0.0001 then
			ratioOk, badUse = false, "ratio mismatch " .. u.name
		elseif math.abs(ico.w / ico.h - ico.ratio) > 0.0001 then
			ratioOk, badUse = false, "icon nominal ratio " .. u.name
		end
	elseif u.kind == "9slice" then
		if A.Slices[u.name] == nil or u.w <= 0 or u.h <= 0 or u.ratio ~= false then
			ratioOk, badUse = false, "bad 9slice " .. u.name
		end
	else
		ratioOk, badUse = false, "unknown kind " .. tostring(u.kind)
	end
	local p = A.Panels[u.panel]
	if p == nil then
		ratioOk, badUse = false, "unknown panel " .. tostring(u.panel)
	end
end
check("every ImageLabel use has a valid ratio (icons 1:1) or is a declared 9-slice", ratioOk, badUse)
check("panels use at least 20 distinct image uses and 10 icon uses", useCount >= 20 and iconUseCount >= 10, tostring(useCount) .. "/" .. tostring(iconUseCount))

-- 15. imageUrl / slice helpers: empty while an asset id is 0, valid after upload.
local savedId = A.AssetIds.panel_frame
A.AssetIds.panel_frame = 0
local emptyUrl = GuiTheme.imageUrl("panel_frame")
A.AssetIds.panel_frame = 123456789
local url = GuiTheme.imageUrl("panel_frame")
A.AssetIds.panel_frame = savedId
check("imageUrl returns empty string while an asset id is 0", emptyUrl == "", emptyUrl)
check("imageUrl returns rbxassetid://<id> after upload", url == "rbxassetid://123456789", url)

-- 15b. Uploaded asset ids: all 45 are Approved in asset_ids.json and match GuiTheme.Art.AssetIds.
local ledger = serde.decode("json", fs.readFile("uiv81/asset_ids.json"))
check("upload ledger has group 5809182 and 45 Image assets", ledger.group == "5809182" and ledger.assetType == "Image" and ledger.count == 45 and ledger.assets ~= nil)
local idsOk, idsDetail = true, ""
local assetCount, approvedCount = 0, 0
for name, id in pairs(A.AssetIds) do
	assetCount += 1
	local entry = ledger.assets[name]
	if type(id) ~= "number" or id <= 0 then
		idsOk, idsDetail = false, name .. " id is " .. tostring(id)
	elseif entry == nil then
		idsOk, idsDetail = false, name .. " missing from asset_ids.json"
	elseif entry.moderationState ~= "Approved" then
		idsOk, idsDetail = false, name .. " moderation " .. tostring(entry.moderationState)
	elseif entry.displayName ~= name then
		idsOk, idsDetail = false, name .. " displayName " .. tostring(entry.displayName)
	elseif entry.id ~= tostring(id) or entry.assetId ~= "rbxassetid://" .. tostring(id) then
		idsOk, idsDetail = false, name .. " id mismatch " .. tostring(entry.id)
	elseif entry.groupId ~= "5809182" or entry.assetType ~= "Image" then
		idsOk, idsDetail = false, name .. " group/type mismatch"
	elseif entry.file ~= "assets/ui_v81/" .. name .. ".png" then
		idsOk, idsDetail = false, name .. " file mismatch"
	elseif entry.bytes ~= fileSize("../assets/ui_v81/" .. name .. ".png") then
		idsOk, idsDetail = false, name .. " bytes mismatch"
	else
		approvedCount += 1
	end
	if GuiTheme.imageUrl(name) ~= "rbxassetid://" .. tostring(id) then
		idsOk, idsDetail = false, name .. " imageUrl mismatch"
	end
end
for name in pairs(ledger.assets) do
	if A.AssetIds[name] == nil then
		idsOk, idsDetail = false, name .. " ledger key not in AssetIds"
	end
end
check("all 45 AssetIds are nonzero, Approved and match asset_ids.json", idsOk and assetCount == 45 and approvedCount == 45, idsDetail .. " " .. tostring(approvedCount) .. "/" .. tostring(assetCount))
-- The zero default remains available to callers that have not uploaded an asset.
local zeroCheck = GuiTheme.imageUrl("not_a_real_asset")
check("imageUrl returns empty string for an unknown key", zeroCheck == "", zeroCheck)
local sl = GuiTheme.slice("panel_frame")
check("slice() returns the 9-slice margin at 2x (32 px) and center rect numbers", sl ~= nil and sl.slice == 32 and sl.center[1] == 32 and sl.center[3] == 96 and sl.center[4] == 96)
check("panelArt() returns the units map and nil for unknown", GuiTheme.panelArt("units") ~= nil and GuiTheme.panelArt("nope") == nil)
check("asset group id is 5809182 and asset dir is assets/ui_v81", A.GroupId == "5809182" and A.AssetDir == "assets/ui_v81")

-- 16. Rendered output: six panels at 390x844, contact sheet, reference sheet, report gates.
local promoFiles = {
	"01_units_390x844.png",
	"02_shop_and_packs_390x844.png",
	"03_rebirth_390x844.png",
	"04_settings_390x844.png",
	"05_daily_goals_390x844.png",
	"06_leaderboard_390x844.png",
	"contact_sheet_390x844.png",
	"00_reference_sheet.png",
}
local promoOk, missingPromo = true, {}
for _, f in ipairs(promoFiles) do
	if not isPng(PROMO .. "/" .. f) then
		promoOk = false
		table.insert(missingPromo, f)
	end
end
check("six 390x844 panels, contact sheet and reference sheet are present", promoOk, table.concat(missingPromo, ", "))

local reportOk, report = pcall(fs.readFile, PROMO .. "/render_report.txt")
local reportText = if reportOk then report else ""
local minPx = tonumber(string.match(reportText, "min_text_px=(%d+)") or "")
local failures = tonumber(string.match(reportText, "failures=(%d+)") or "")
local panelRows = 0
for _ in string.gmatch(reportText, "%[(%a+)%] texts=") do
	panelRows += 1
end
check("render report: 6 panels, 0 failures, no text under 13 px", panelRows == 6 and failures == 0 and minPx ~= nil and minPx >= 13, tostring(panelRows) .. "/" .. tostring(failures) .. "/" .. tostring(minPx))

-- 17. Locked rules in the theme and promo README: no paid packs, no PvP, titles plain text, version 0.x.
local readme = fs.readFile(PROMO .. "/README.md")
local lower = string.lower(readme)
local textOk = string.find(lower, "real manhwa titles are plain text only", 1, true) ~= nil
	and string.find(lower, "no 3d parts", 1, true) ~= nil
	and string.find(lower, "5809182", 1, true) ~= nil
check("promo README records the locked rules (plain-text titles, no 3D parts, group 5809182)", textOk)
local badWords = { "robux pack", "pvp", "cover art." }
local cleanTheme = true
for _, w in ipairs(badWords) do
	if string.find(string.lower(A.Version), w, 1, true) then
		cleanTheme = false
	end
end
local noPvp = true
for _, p in pairs(A.Panels) do
	local t = string.lower(p.title .. " " .. p.states .. " " .. p.icon)
	if string.find(t, "pvp", 1, true) or string.find(t, "robux", 1, true) then
		noPvp = false
	end
end
check("panel art names carry no PvP or Robux wording", cleanTheme and noPvp)

-- 18. Apply script: the published place is already applied (no changes) unless main has staged a
-- later GuiTheme edit (for example the UI wiring map); a stale copy takes one patch, apply writes
-- only GuiTheme, second apply is a no-op, and repo Place1.rbxl is byte-identical.
local function runApply(args: { string }): string
	local res = process.exec("lune", { "run", "uiv81/apply_uiv81.luau", table.unpack(args) })
	local out = string.gsub(res.stdout, "\r", "")
	return out
end
local before = fs.readFile(ORIGINAL)
local dryMain = runApply({ ORIGINAL })
local dryMainOk = string.find(dryMain, "no changes", 1, true) ~= nil
	or (string.find(dryMain, "1 change", 1, true) ~= nil and string.find(dryMain, "pending", 1, true) ~= nil)
check("apply dry run reports no changes on the published place (or one staged GuiTheme change)", dryMainOk, dryMain)
if fs.isFile(TMP) then
	fs.removeFile(TMP)
end
-- Build a stale copy with a different GuiTheme source, so the patch path is still exercised.
local stale = roblox.deserializePlace(before)
local staleTheme = stale:FindFirstChild("ReplicatedStorage") and stale.ReplicatedStorage:FindFirstChild("GuiTheme")
check("stale copy has ReplicatedStorage.GuiTheme", staleTheme ~= nil)
if staleTheme then
	staleTheme.Source = "-- stale GuiTheme for apply test\nreturn {}\n"
end
fs.writeFile(TMP, roblox.serializePlace(stale))
local dry = runApply({ TMP })
check("apply dry run reports one pending change on a stale copy", string.find(dry, "1 change", 1, true) ~= nil and string.find(dry, "pending", 1, true) ~= nil, dry)
local a1 = runApply({ TMP, "--apply" })
local after1 = fs.readFile(TMP)
local a2 = runApply({ TMP, "--apply" })
local after2 = fs.readFile(TMP)
local origNow = fs.readFile(ORIGINAL)
fs.removeFile(TMP)
check("apply writes the patch once and a second apply reports no changes", string.find(a1, "1 change", 1, true) ~= nil and string.find(a2, "no changes", 1, true) ~= nil and after1 == after2, a1 .. " | " .. a2)
check("repo Place1.rbxl is unchanged by the tests", before == origNow and #origNow == #before)
-- The patched copy must hold the same part count (no 3D parts added).
local function countParts(game: any): (number, number)
	local parts, all = 0, 0
	for _, d in ipairs(game:GetDescendants()) do
		all += 1
		if d:IsA("BasePart") then
			parts += 1
		end
	end
	return parts, all
end
local g0 = roblox.deserializePlace(before)
local g1 = roblox.deserializePlace(after1)
local p0, n0 = countParts(g0)
local p1, n1 = countParts(g1)
check("apply adds no instances and no parts (part count identical)", p0 == p1 and n0 == n1 and p0 <= 3000, tostring(p0) .. "->" .. tostring(p1) .. " parts, " .. tostring(n0) .. "->" .. tostring(n1) .. " instances")
local g0Theme = g0:FindFirstChild("ReplicatedStorage") and g0.ReplicatedStorage:FindFirstChild("GuiTheme")
local placeIdsOk = false
if g0Theme ~= nil and g0Theme:IsA("ModuleScript") then
	local chunk = loadstring(g0Theme.Source, "@placeGuiTheme")
	if chunk ~= nil then
		setfenv(chunk, sandbox({ Color3 = { fromRGB = function(r, g, b) return { r, g, b, _rgb = true } end } }))
		local ok, placeTheme = pcall(chunk)
		if ok and placeTheme ~= nil and placeTheme.Art ~= nil and placeTheme.Art.AssetIds ~= nil then
			placeIdsOk = true
			for name, id in pairs(A.AssetIds) do
				if placeTheme.Art.AssetIds[name] ~= id then
					placeIdsOk = false
				end
			end
		end
	end
end
check("published place GuiTheme carries all 45 filled AssetIds", placeIdsOk)

print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, total))
if failed > 0 then
	process.exit(1)
end
