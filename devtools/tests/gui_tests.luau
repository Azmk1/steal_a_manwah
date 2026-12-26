-- gui_tests.luau: tests for the GUI theme module (palette, layout numbers, number formatting,
-- UI text fit rules) plus source checks on the restyled HUD and touch buttons.
-- Loads the exported copies from extracted/, like run_tests.luau, so it checks what is in Place1.rbxl.
-- Run from devtools/:  lune run tests/gui_tests.luau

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
	local ok, okSrc = pcall(fs.readFile, OUT_DIR .. name)
	if ok and okSrc then
		return okSrc
	end
	return ""
end

local GuiTheme = loadModule(
	OUT_DIR .. "ReplicatedStorage.GuiTheme.luau",
	sandbox({
		Color3 = {
			fromRGB = function(r, g, b)
				return { r, g, b, _rgb = true }
			end,
		},
	})
)

local passed, failed = 0, 0
local failures = {}

local function approx(a, b, eps)
	if type(a) ~= "number" or type(b) ~= "number" then
		return false
	end
	local scale = math.max(1, math.abs(b))
	return math.abs(a - b) <= (eps or 1e-9) * scale
end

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

local function rgbEq(actual, r, g, b, label)
	if type(actual) ~= "table" or actual[1] ~= r or actual[2] ~= g or actual[3] ~= b then
		error(
			string.format(
				"%s: expected rgb(%d,%d,%d), got %s",
				label or "colour",
				r,
				g,
				b,
				type(actual) == "table"
						and string.format(
							"rgb(%s,%s,%s)",
							tostring(actual[1]),
							tostring(actual[2]),
							tostring(actual[3])
						)
					or tostring(actual)
			),
			2
		)
	end
end

local function contains(haystack, needle, label)
	if type(haystack) ~= "string" or not string.find(haystack, needle, 1, true) then
		error((label or "text") .. ": missing " .. tostring(needle), 2)
	end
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

local P = GuiTheme.Palette
local D = GuiTheme.Design
local T = GuiTheme.Text
local U = GuiTheme.Units

-- ===== Palette table lookup =====
test("palette: style-guide colours are exact", function()
	rgbEq(P.bgDeep, 5, 20, 40, "bgDeep #051428")
	rgbEq(P.bgMid, 10, 25, 50, "bgMid #0a1932")
	rgbEq(P.cyan, 0, 212, 255, "cyan #00d4ff")
	rgbEq(P.blue, 30, 144, 255, "blue #1e90ff")
	rgbEq(P.purple, 168, 85, 247, "purple #a855f7")
	rgbEq(P.red, 255, 70, 90, "red #ff465a")
	rgbEq(P.white, 240, 248, 255, "white")
end)

test("palette: every entry is a Color3-like table with 3 channels", function()
	local count = 0
	for name, c in pairs(P) do
		count += 1
		check(type(name) == "string", "palette key must be a string")
		check(type(c) == "table" and c[1] and c[2] and c[3], "palette entry " .. tostring(name) .. " must be a colour")
		for i = 1, 3 do
			check(c[i] >= 0 and c[i] <= 255, "channel out of range in " .. name)
		end
	end
	check(count >= 20, "palette should hold at least 20 colours, got " .. count)
end)

test("palette: color(name) returns the same table, no copies", function()
	check(GuiTheme.color("cyan") == P.cyan, "cyan lookup")
	check(GuiTheme.color("bgDeep") == P.bgDeep, "bgDeep lookup")
	check(GuiTheme.color("purple") == P.purple, "purple lookup")
end)

test("palette: unknown name falls back to a key, a colour, or white", function()
	check(GuiTheme.color("not_a_colour", "blue") == P.blue, "fallback key")
	check(GuiTheme.color("not_a_colour", P.red) == P.red, "fallback colour")
	check(GuiTheme.color("not_a_colour") == P.white, "default fallback white")
	check(GuiTheme.color("not_a_colour", "also_missing") == P.white, "missing fallback key gives white")
	check(GuiTheme.color(nil, "cyan") == P.cyan, "nil name uses fallback")
end)

test("palette: rarity and zone colour lookups", function()
	rgbEq(GuiTheme.rarityColor("Common"), 143, 163, 191, "Common")
	rgbEq(GuiTheme.rarityColor("Rare"), 30, 144, 255, "Rare")
	rgbEq(GuiTheme.rarityColor("Epic"), 168, 85, 247, "Epic")
	rgbEq(GuiTheme.rarityColor("Legendary"), 255, 182, 39, "Legendary")
	rgbEq(GuiTheme.rarityColor("Mythic"), 255, 70, 90, "Mythic")
	check(GuiTheme.rarityColor("Unknown") == P.white, "unknown rarity gives white")
	rgbEq(GuiTheme.zoneColor(1), 100, 220, 90, "zone 1")
	rgbEq(GuiTheme.zoneColor(6), 190, 120, 240, "zone 6")
	check(GuiTheme.zoneColor(0) == P.white, "zone 0 gives white")
	check(GuiTheme.zoneColor(99) == P.white, "zone 99 gives white")
	eq(#GuiTheme.RarityOrder, 5, "rarity order length")
	eq(GuiTheme.RarityOrder[1], "Common", "rarity order first")
	eq(GuiTheme.RarityOrder[5], "Mythic", "rarity order last")
end)

test("fonts: Montserrat SemiBold headings and Medium body", function()
	for _, key in ipairs({ "Heading", "Body", "BodyBold", "BodyMedium" }) do
		contains(GuiTheme.Fonts[key].family, "Montserrat.json", key .. " family")
	end
	eq(GuiTheme.Fonts.Heading.weight, "SemiBold", "heading weight")
	eq(GuiTheme.Fonts.Body.weight, "Medium", "body weight")
	eq(GuiTheme.Fonts.BodyBold.weight, "SemiBold", "bold body weight")
	eq(GuiTheme.Fonts.BodyMedium.weight, "Medium", "medium body weight")
	check(T.PanelTitle >= 14, "panel title reads on a phone")
	check(T.Button >= 13, "button text reads on a phone")
end)

-- ===== Number formatting: money and Speed =====
test("formatNumber: commas under 10,000, compact K/M/B/T above with carry", function()
	eq(GuiTheme.formatNumber(0), "0", "0")
	eq(GuiTheme.formatNumber(999), "999", "999")
	eq(GuiTheme.formatNumber(1200), "1,200", "1200")
	eq(GuiTheme.formatNumber(9999), "9,999", "9999")
	eq(GuiTheme.formatNumber(9999.5), "10K", "rounding carry to 10K")
	eq(GuiTheme.formatNumber(10000), "10K", "10000")
	eq(GuiTheme.formatNumber(12400), "12.4K", "12400")
	eq(GuiTheme.formatNumber(99949), "99.9K", "99,949")
	eq(GuiTheme.formatNumber(99950), "100K", "99,950 carries to 100K")
	eq(GuiTheme.formatNumber(123456), "123K", "123,456")
	eq(GuiTheme.formatNumber(999999), "1M", "999,999 carries to 1M")
	eq(GuiTheme.formatNumber(1500000), "1.5M", "1500000")
	eq(GuiTheme.formatNumber(2500000000), "2.5B", "2.5 billion")
	eq(GuiTheme.formatNumber(3000000000000), "3T", "3 trillion")
	eq(GuiTheme.formatNumber("1500"), "1,500", "numeric string")
	eq(GuiTheme.formatNumber(nil), "0", "nil")
	eq(GuiTheme.formatNumber(0 / 0), "0", "NaN")
	eq(GuiTheme.formatNumber(math.huge), "0", "infinity")
	eq(GuiTheme.formatNumber(-500), "-500", "negative")
end)

test("formatMoney: dollar sign, compact values and negatives", function()
	eq(GuiTheme.formatMoney(0), "$0", "$0")
	eq(GuiTheme.formatMoney(999), "$999", "$999")
	eq(GuiTheme.formatMoney(9999), "$9,999", "under 10,000 stays full")
	eq(GuiTheme.formatMoney(10000), "$10K", "$10K")
	eq(GuiTheme.formatMoney(12400), "$12.4K", "$12.4K")
	eq(GuiTheme.formatMoney(1500000), "$1.5M", "$1.5M")
	eq(GuiTheme.formatMoney(-50), "-$50", "-$50")
	eq(GuiTheme.formatMoney(nil), "$0", "nil")
	eq(GuiTheme.formatMoney("bad"), "$0", "not a number")
end)

test("formatSpeed: full digits with commas under one million, compact above", function()
	eq(GuiTheme.formatSpeed(0), "0", "0")
	eq(GuiTheme.formatSpeed(450), "450", "450")
	eq(GuiTheme.formatSpeed(1250), "1,250", "1250")
	eq(GuiTheme.formatSpeed(999999), "999,999", "999999")
	eq(GuiTheme.formatSpeed(1000000), "1M", "one million")
	eq(GuiTheme.formatSpeed(1500000), "1.5M", "1.5 million")
	eq(GuiTheme.formatSpeed(-1250), "-1,250", "negative")
	eq(GuiTheme.formatSpeed(0 / 0), "0", "NaN")
end)

test("commaNumber: thousands separators", function()
	eq(GuiTheme.commaNumber(0), "0", "0")
	eq(GuiTheme.commaNumber(999), "999", "999")
	eq(GuiTheme.commaNumber(1000), "1,000", "1000")
	eq(GuiTheme.commaNumber(50000), "50,000", "50000")
	eq(GuiTheme.commaNumber(1000000), "1,000,000", "one million")
	eq(GuiTheme.commaNumber(-1234), "-1,234", "negative")
	eq(GuiTheme.commaNumber(1234.9), "1,234", "floor first")
end)

test("formatRate: one decimal under 10, compact above", function()
	eq(GuiTheme.formatRate(0), "0", "0")
	eq(GuiTheme.formatRate(1), "1", "1")
	eq(GuiTheme.formatRate(2.5), "2.5", "2.5")
	eq(GuiTheme.formatRate(4), "4", "4")
	eq(GuiTheme.formatRate(9.5), "9.5", "9.5")
	eq(GuiTheme.formatRate(10), "10", "10")
	eq(GuiTheme.formatRate(12400), "12.4K", "12400")
	eq(GuiTheme.formatRate("bad"), "0", "bad input")
end)

test("formatMult: times sign, one or two decimals, never drops the last digit", function()
	eq(GuiTheme.formatMult(1), "×1.0", "1")
	eq(GuiTheme.formatMult(1.25), "×1.25", "1.25")
	eq(GuiTheme.formatMult(1.5), "×1.5", "1.5")
	eq(GuiTheme.formatMult(1.75), "×1.75", "1.75")
	eq(GuiTheme.formatMult(2), "×2.0", "2")
	eq(GuiTheme.formatMult(1.5 + 0.25 * 3), "×2.25", "rebirth x3")
	eq(GuiTheme.formatMult(0 / 0), "×1.0", "NaN")
	eq(GuiTheme.formatMult(math.huge), "×1.0", "infinity")
end)

test("formatTime: countdown text in minutes and hours without In", function()
	eq(GuiTheme.formatTime(0), "0m 0s", "0")
	eq(GuiTheme.formatTime(75), "1m 15s", "75")
	eq(GuiTheme.formatTime(3599), "59m 59s", "3599")
	eq(GuiTheme.formatTime(3600), "1h 0m", "3600")
	eq(GuiTheme.formatTime(3661), "1h 1m", "3661")
	eq(GuiTheme.formatTime(-30), "0m 0s", "negative clamps to zero")
end)

test("formatPercent and formatStars", function()
	eq(GuiTheme.formatPercent(0), "0%", "0")
	eq(GuiTheme.formatPercent(0.644), "64%", "0.644")
	eq(GuiTheme.formatPercent(1), "100%", "1")
	eq(GuiTheme.formatPercent(1.5), "100%", "clamped to 100%")
	eq(GuiTheme.formatStars(3, 5), "★★★☆☆", "3 of 5")
	eq(GuiTheme.formatStars(0, 5), "☆☆☆☆☆", "0 of 5")
	eq(GuiTheme.formatStars(5, 5), "★★★★★", "5 of 5")
	eq(GuiTheme.formatStars(9, 5), "★★★★★", "clamped to max")
end)

-- ===== Layout numbers and the 390 x 844 phone canvas =====
test("layout: HUD rows fit 390 wide with margins and stay above the thumb area", function()
	eq(D.Width, 390, "design width")
	eq(D.Height, 844, "design height")
	local innerW = D.Width - D.Margin * 2
	check(D.TopBarY >= D.SafeTop, "top bar clears the Roblox top bar")
	check(D.TopBarY + D.TopBarHeight <= D.ActionsY, "top bar ends above the action grid")
	local actionW = math.floor((innerW - D.ActionGap * (D.ActionCols - 1)) / D.ActionCols)
	eq(actionW, 87, "action button width on a phone")
	check(D.ActionCols * actionW + (D.ActionCols - 1) * D.ActionGap == innerW, "action grid fills the inner width")
	check(D.ActionsY + D.ActionHeight * 2 + D.ActionGap <= D.UtilityY, "actions end above utility row")
	check(D.UtilityY + D.UtilityHeight <= D.StatusY, "utility row ends above status row")
	check(D.StatusY + D.StatusHeight <= D.ToastY, "status row ends above the toast")
	check(D.ToastY + D.ToastHeight <= D.Height - D.FooterSafe, "toast stays out of the bottom thumb zone")
	check(D.UtilityHeight >= 36, "utility chips stay tappable")
	check(D.ActionHeight >= 44, "action buttons are big enough to tap")
	check(D.MaxScale > 1 and D.MaxScale <= 1.5, "scale cap keeps tablets readable")
end)

test("fitScale and virtualSize: phone fills width, desktop is capped", function()
	check(approx(GuiTheme.fitScale(390, 844), 1, 1e-6), "390x844 scale is 1")
	local sShort = GuiTheme.fitScale(375, 667)
	check(approx(sShort, 375 / 390, 1e-6), "short phone shrinks by width")
	local sDesk = GuiTheme.fitScale(1920, 1080)
	check(approx(sDesk, D.MaxScale, 1e-6), "desktop stops at MaxScale")
	local vw, vh, s = GuiTheme.virtualSize(390, 844)
	check(approx(vw, 390, 1e-6) and approx(vh, 844, 1e-6) and approx(s, 1, 1e-6), "phone virtual canvas is 390x844")
	local vw2, vh2, s2 = GuiTheme.virtualSize(1920, 1080)
	check(approx(vw2 * s2, 1920, 1e-6), "virtual width maps back to viewport width")
	check(approx(vh2 * s2, 1080, 1e-6), "virtual height maps back to viewport height")
	check(vh2 >= D.MinHeight, "virtual height stays at or above MinHeight")
	local vw0, vh0, s0 = GuiTheme.virtualSize(0, 0)
	check(
		approx(vw0, 390, 1e-6) and approx(vh0, 844, 1e-6) and approx(s0, 1, 1e-6),
		"zero viewport uses phone defaults"
	)
	check(GuiTheme.fitScale(10, 10) >= 0.1, "scale never drops below 0.1")
end)

test("panelSize: tall sheet on phones, wide window on desktop, always on screen", function()
	local w, h = GuiTheme.panelSize(390, 844)
	eq(w, 366, "phone panel width")
	eq(h, 694, "phone panel height")
	check(w <= 390 - D.Margin and h <= 844 - D.Margin, "panel inside phone canvas")
	local dw, dh = GuiTheme.panelSize(1102, 620)
	check(dw > 560 and dw <= 860, "desktop panel width range")
	check(dh <= 620 - 48, "desktop panel keeps top and bottom space")
	check(dw >= 560, "desktop panel wide enough for 4 unit columns")
	local sw, sh = GuiTheme.panelSize(390, 620)
	check(sw == 366 and sh <= 620 - D.Margin, "short phone panel clamps inside the canvas")
end)

test("UNITS grid: 2 columns on phone, 4 on wide canvases, cells fit content", function()
	eq(GuiTheme.unitsColumns(390), 2, "phone columns")
	eq(GuiTheme.unitsColumns(799), 2, "below breakpoint")
	eq(GuiTheme.unitsColumns(800), 4, "at breakpoint")
	eq(GuiTheme.unitsColumns(1280), 4, "desktop columns")
	local contentW = 366 - 28
	local cell2 = GuiTheme.unitCellWidth(contentW, 2)
	eq(cell2, 155, "phone unit cell width")
	check(cell2 * 2 + U.Gap + U.GridPad * 2 + U.ScrollBar <= contentW, "2 columns fit the phone content width")
	local cell4 = GuiTheme.unitCellWidth(690, 4)
	check(cell4 >= 96, "desktop cell minimum")
	check(cell4 * 4 + U.Gap * 3 + U.GridPad * 2 + U.ScrollBar <= 690, "4 columns fit desktop content")
	check(U.CardHeight >= U.ViewportHeight + 120, "card leaves room for title, income and buttons under the model")
end)

test("result grid: 1 column on phone, 2 on wide, cells fit the panel", function()
	eq(GuiTheme.resultColumns(390), 1, "phone result columns")
	eq(GuiTheme.resultColumns(600), 2, "at wide breakpoint")
	local w1 = GuiTheme.resultCellWidth(366, 1)
	check(w1 >= 180 and w1 <= 366 - 64, "phone result cell fits")
	local w2 = GuiTheme.resultCellWidth(720, 2)
	check(w2 * 2 + 8 + 64 <= 720, "two desktop result cells fit")
end)

-- ===== UI text fit rules =====
test("textFits: short button text fits, oversized text does not", function()
	check(GuiTheme.textFits("BUY $1.2K", 104, 42, 11, GuiTheme.TextFit.HeadingCharWidth), "short heading fits")
	check(GuiTheme.textFits("OK", 140, 42, 12, GuiTheme.TextFit.HeadingCharWidth), "OK fits")
	check(
		not GuiTheme.textFits(
			"UPGRADE TREADMILL NOW WITH A VERY LONG LABEL",
			60,
			12,
			20,
			GuiTheme.TextFit.HeadingCharWidth
		),
		"long text in a tiny box fails"
	)
	local lines = GuiTheme.estimateLines(
		"one two three four five six seven eight nine ten",
		80,
		10,
		GuiTheme.TextFit.BodyCharWidth
	)
	check(lines >= 2, "estimateLines wraps long text, got " .. lines)
	eq(GuiTheme.estimateLines("", 100, 10, GuiTheme.TextFit.BodyCharWidth), 1, "empty text is one line")
end)

test("fitTextSize: shrinks to fit and stays within [minSize, maxSize]", function()
	local function fitsAt(size)
		return GuiTheme.textFits("CONFIRM REBIRTH (x1.25)", 300, 40, size, GuiTheme.TextFit.HeadingCharWidth)
	end
	local fitted = GuiTheme.fitTextSize("CONFIRM REBIRTH (x1.25)", 300, 40, 16, 8, GuiTheme.TextFit.HeadingCharWidth)
	check(fitted >= 8 and fitted <= 16, "fitted size in range")
	check(fitsAt(fitted), "fitted size fits the box")
	check(fitted == 16 or not fitsAt(fitted + 1), "fitted size is the largest that fits")
	local tiny = GuiTheme.fitTextSize("CONFIRM REBIRTH (x1.25)", 300, 6, 16, 8, GuiTheme.TextFit.HeadingCharWidth)
	eq(tiny, 8, "never goes below minSize")
	local big = GuiTheme.fitTextSize("OK", 300, 40, 16, 8, GuiTheme.TextFit.HeadingCharWidth)
	eq(big, 16, "never goes above maxSize")
	check(
		GuiTheme.fitTextSize("CONFIRM REBIRTH (x1.25)", 300, 40, 16, 8, 0.68)
			<= GuiTheme.fitTextSize("CONFIRM REBIRTH (x1.25)", 300, 40, 16, 8, 0.52),
		"wider glyph estimate never allows a larger size"
	)
end)

test("scaledBounds: returns integer UITextSizeConstraint bounds", function()
	local hi, lo =
		GuiTheme.scaledBounds("UPGRADE TREADMILL  $900  +115 SPEED", 300, 36, 12, 8, GuiTheme.TextFit.HeadingCharWidth)
	check(hi >= lo and lo == 8 and hi <= 12, "bounds ordered and clamped")
	eq(hi, math.floor(hi), "max bound is an integer")
	eq(lo, math.floor(lo), "min bound is an integer")
	local hi2, lo2 = GuiTheme.scaledBounds("OK", 140, 42, 12, 9, GuiTheme.TextFit.HeadingCharWidth)
	eq(hi2, 12, "short text keeps the max size")
	eq(lo2, 9, "min size kept")
	local hi3 = GuiTheme.scaledBounds("LONG TEXT", 100, 20, 12, 40, GuiTheme.TextFit.BodyCharWidth)
	check(hi3 <= 12 and hi3 >= 1, "min above max does not break the bounds")
end)

test("every HUD button caption fits at phone size", function()
	local captions = {
		{ "PACK", 118 - 50, 40 },
		{ "UNITS", 118 - 50, 40 },
		{ "REBIRTH", 118 - 50, 40 },
		{ "CONFIRM REBIRTH (x1.25)", 294, 40 },
		{ "NEEDS 1,000 SPEED", 294, 40 },
		{ "UPGRADE TREADMILL  $900  +115 SPEED", 294, 38 },
		{ "BUY $50,000", 104, 36 },
		{ "SELL $2,500", 104, 30 },
		{ "SOUND: OFF", 132, 36 },
	}
	for _, c in ipairs(captions) do
		local size = GuiTheme.fitTextSize(c[1], c[2], c[3], 16, 7, GuiTheme.TextFit.HeadingCharWidth)
		check(size >= 7, "caption " .. c[1] .. " can be drawn")
		check(
			GuiTheme.textFits(c[1], c[2], c[3], size, GuiTheme.TextFit.HeadingCharWidth),
			"caption " .. c[1] .. " fits at fitted size"
		)
	end
end)

-- ===== Source checks on the applied place scripts =====
test("HudClient: uses GuiTheme, scaled text, fitted root UIScale and real 3D unit models", function()
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	check(#hud > 10000, "HudClient source is present")
	contains(hud, 'require(ReplicatedStorage:WaitForChild("GuiTheme"))', "HudClient requires GuiTheme")
	contains(hud, "TextScaled = true", "labels use TextScaled")
	contains(hud, "UITextSizeConstraint", "labels use UITextSizeConstraint")
	contains(hud, "UIScale", "UIScale is used")
	contains(hud, "GuiTheme.virtualSize", "root scale is fitted to the viewport")
	contains(hud, 'Instance.new("ViewportFrame")', "unit cards keep a ViewportFrame")
	contains(hud, "GetBoundingBox", "unit preview camera frames the real model")
	contains(hud, "UnitPreviews", "unit preview templates come from the server")
	contains(hud, "WorldModel", "unit previews use a WorldModel")
end)

test("HudClient: UNITS spin loop exists only while the panel is open and is disconnected on close", function()
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	contains(hud, "RunService.Heartbeat:Connect", "one Heartbeat connection for spinning unit previews")
	contains(hud, "unitSpinConn:Disconnect()", "spinner stops when the panel closes")
	contains(
		hud,
		'if not overlay.Visible or panelKind ~= "units" or not unitsView.Visible then',
		"spinner guards on panel visibility"
	)
	check(not string.find(hud, "RenderStepped", 1, true), "no RenderStepped loop")
	-- 0.44.0: the second Heartbeat is the FPS sampler. It only runs while the meter is on or the
	-- auto SLOW MODE hint is undecided and disconnects itself after the player answers.
	contains(hud, "PerfLogic.needsSampler", "fps sampler stops when not needed")
	contains(hud, "stopPerfSampler()", "fps sampler disconnect helper")
	contains(hud, "slowHint.Visible = true", "auto SLOW MODE hint banner")
	local _, heartbeatCount = string.gsub(hud, "RunService.Heartbeat:Connect", "")
	-- 0.122.0: the third gated Heartbeat is the carrying countdown (only while CarryingCardId is set).
	eq(heartbeatCount, 3, "three gated Heartbeat connections in the HUD (spin + fps sampler + carrying countdown)")
end)

test("HudClient: all panels, buttons and remote names are kept", function()
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	for _, name in ipairs({
		"GetState",
		"PackOpened",
		"Notify",
		"StateChanged",
		"BuyUpgrade",
		"Rebirth",
		"BuyHelper",
		"UpgradeTreadmill",
		"SetAudioSettings",
		"SetUnitHidden",
		"SellUnit",
		"GetLeaderboard",
	}) do
		contains(hud, 'Remotes:WaitForChild("' .. name .. '")', "remote " .. name)
	end
	for _, kind in ipairs({
		"pack",
		"shop",
		"index",
		"units",
		"inv",
		"rebirth",
		"helpers",
		"treadmill",
		"upgrades",
		"settings",
	}) do
		contains(hud, 'kind == "' .. kind .. '"', "panel " .. kind)
	end
	for _, name in ipairs({
		"SpeedValue",
		"SpeedPlus",
		"CashValue",
		"IncomeValue",
		"HelperIncomeValue",
		"SmallButton",
		"PackButton",
		"UnitsButton",
		"DailyButton",
		"LeaderboardButton",
		"DailyDot",
		"ClaimDaily_",
		"InvButton",
		"ShopButton",
		"IndexButton",
		"RebirthButton",
		"SlowSwitch",
		"FriendPlus",
		"X2Button",
		"TimerRow1",
		"TimerRow2",
		'"Slot" .. info[1]',
		"ToolName",
		"ConfirmRebirth",
		'Buy_" .. name',
		'BuyHelper_" .. i',
		"BuyTreadmillLevel",
		"OpenBoard",
		"HideBtn",
		"SellBtn",
		"SellDup_",
		"MuteToggle",
		"MusicSlider",
		"EffectsSlider",
		"AmbienceSlider",
		"ResClose",
		"ResTitle",
		"ResSub",
	}) do
		contains(hud, name, "widget " .. name)
	end
	for _, sound in ipairs({ "ui_click", "ui_open", "ui_close", "ui_buy", "ui_error", "coin" }) do
		contains(hud, sound, "sound " .. sound)
	end
	contains(hud, "AudioController.playMusicMoment", "pack open music moment")
	contains(hud, "changeAudioSettings = function(muted, musicBalance, effectsBalance, ambienceBalance)", "audio settings handler")
	contains(hud, "ProximityPrompt", "altar, board and helper prompts open their panels")
end)

test("HudClient: no old Gotham fonts and no leftover System-window palette names", function()
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	check(not string.find(hud, "Enum.Font.Gotham", 1, true), "Gotham fonts replaced")
	check(not string.find(hud, "FredokaOne", 1, true), "Fredoka replaced")
	check(not string.find(hud, "addScanlines", 1, true), "scanlines removed")
	contains(hud, "FONT_HEADING", "heading font constant")
	contains(hud, "FONT_BODY", "body font constant")
end)

test("touch GUIs: HatchGui, TreadmillGui and MovementGui restyled with new fonts and positions", function()
	local hatch = readExtracted("StarterPlayer.StarterPlayerScripts.HatchClient.luau")
	contains(hatch, "-- GUI polish: heading font", "HatchClient countdown font patch")
	local tread = readExtracted("StarterPlayer.StarterPlayerScripts.TreadmillClient.luau")
	contains(tread, "-- GUI polish: title font", "Treadmill billboard title font patch")
	contains(tread, "-- GUI polish: info font", "Treadmill billboard info font patch")
	contains(tread, "-- GUI polish: bar font", "Treadmill billboard bar font patch")
	local move = readExtracted("StarterPlayer.StarterPlayerScripts.MovementClient.luau")
	contains(move, "-- GUI polish: navy glass idle", "MovementClient paintButton patch")
	contains(move, 'button:FindFirstChild("Gradient")', "paintButton updates the gradient")
	contains(move, "Color3.fromRGB(10, 25, 50)", "navy glass idle colour")
end)

-- ===== System window look (docs/HUD_LOOK.md) =====
test("look: GuiTheme.Look keeps the exact palette and five states", function()
	local L = GuiTheme.Look
	rgbEq(L.glassTop, 10, 25, 50, "glassTop #0a1932")
	rgbEq(L.glassBottom, 5, 20, 40, "glassBottom #051428")
	rgbEq(L.edge, 0, 212, 255, "edge #00d4ff")
	check(L.cornerRadius == 3, "sharp 3 px corner")
	check(L.tickLength == 10 and L.tickThickness == 2, "corner tick size")
	check(L.scanlineTransparency == 0.92 and L.scanlineMax == 7, "faint scanline")
	local states = L.States
	rgbEq(states.normal.edge, 0, 212, 255, "normal cyan edge")
	rgbEq(states.normal.fillTop, 14, 34, 64, "normal fill #0e2240")
	rgbEq(states.hovered.fillTop, 20, 54, 98, "hovered fill #143662")
	check(states.hovered.edgeTransparency == 0, "hovered full edge")
	rgbEq(states.active.fillTop, 30, 144, 255, "active blue #1e90ff")
	rgbEq(states.active.fillBottom, 12, 62, 140, "active blue deep #0c3e8c")
	rgbEq(states.disabled.edge, 84, 110, 150, "disabled slate edge")
	rgbEq(states.rare.edge, 168, 85, 247, "rare purple #a855f7")
end)

test("look: buttonColors maps style and state to one accent", function()
	local normal = GuiTheme.buttonColors("primary", "normal")
	local hovered = GuiTheme.buttonColors("primary", "hovered")
	local active = GuiTheme.buttonColors("primary", "active")
	local disabled = GuiTheme.buttonColors("primary", "disabled")
	local rare = GuiTheme.buttonColors("primary", "rare")
	local danger = GuiTheme.buttonColors("danger", "normal")
	rgbEq(normal.edge, 0, 212, 255, "primary normal edge")
	rgbEq(hovered.edge, 0, 212, 255, "primary hovered edge")
	check(hovered.edgeTransparency < normal.edgeTransparency, "hovered edge is brighter")
	rgbEq(active.top, 30, 144, 255, "active fill blue")
	rgbEq(disabled.edge, 84, 110, 150, "disabled edge")
	rgbEq(disabled.label, 140, 156, 184, "disabled text")
	rgbEq(rare.edge, 168, 85, 247, "rare edge purple")
	rgbEq(danger.edge, 255, 70, 90, "danger edge red")
	local unknown = GuiTheme.buttonColors("missing_style", "missing_state")
	rgbEq(unknown.edge, 0, 212, 255, "unknown style falls back to primary normal")
	rgbEq(GuiTheme.stateColors("rare").edge, 168, 85, 247, "stateColors rare")
	rgbEq(GuiTheme.stateColors("nope").edge, 0, 212, 255, "stateColors unknown falls back to normal")
end)

test("look: type sizes for phone and tablet keep the 13 px floor", function()
	check(GuiTheme.typeSize("PanelTitle", false) == 18, "phone panel title 18")
	check(GuiTheme.typeSize("PanelTitle", true) == 20, "tablet panel title 20")
	check(GuiTheme.typeSize("Button", false) == 15, "phone button 15")
	check(GuiTheme.typeSize("Button", true) == 16, "tablet button 16")
	for group, tbl in pairs(GuiTheme.Type) do
		for role, size in pairs(tbl) do
			check(type(size) == "number" and size >= 13, group .. "." .. role .. " is at least 13 px")
		end
	end
	check(GuiTheme.typeSize("unknown_role", false) == GuiTheme.Type.Phone.Body, "unknown role falls back to Body")
end)

test("look: HudClient draws the glass with GuiTheme.Look, ticks, scanlines and no drop shadow", function()
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	contains(hud, "local L = GuiTheme.Look", "HudClient reads GuiTheme.Look")
	contains(hud, "local function addSystemTicks", "corner ticks helper")
	contains(hud, "local function addSystemScanlines", "scanline helper")
	contains(hud, "GuiTheme.buttonColors(style, stateName)", "buttons use state colours from GuiTheme")
	contains(hud, "addSystemTicks(b, nil, L.tickSmall, L.tickThin, 0.12)", "buttons get corner ticks")
	contains(hud, "addSystemTicks(panel, L.edge, 14, L.tickThickness, 0.05)", "panel gets corner ticks")
	contains(hud, "addSystemScanlines(panel, panelH)", "panel gets the scanline")
	contains(hud, "addSystemScanlines(resPanel, resH)", "results panel gets the scanline")
	contains(hud, "addGradient(panel, L.glassTop, L.glassBottom, 90)", "panel fill gradient from the theme")
	contains(hud, 'GetAttributeChangedSignal("SlowMode"):Connect(applyScanlineVisibility)', "SLOW MODE hides scanlines")
	contains(hud, "b.MouseEnter:Connect(function()", "hover state wired")
	contains(hud, "b:SetAttribute(\"Pressed\", true)", "pressed state wired")
	check(not string.find(hud, "addScanlines", 1, true), "old scanline helper stays removed")
	check(not string.find(hud, "sh.BackgroundTransparency = 0.5", 1, true), "drop shadow frame is gone")
	check(not string.find(hud, "UIBlurEffect", 1, true), "no blur tricks")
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
