--!strict
-- phone_layout_tests.luau: layout tests for ReplicatedStorage.GuiLayout at 390x844, 320x568,
-- a tablet at 1024x768 and a wide desktop at 1920x1080. Loads GuiLayout from layout/ (staged,
-- not in Place1.rbxl yet) and GuiTheme from extracted/ (the placed copy), and checks that HUD
-- rows, touch targets, screen-fixed touch prompts, hints and panels stay inside the safe screen
-- area and at least 44 px to tap after the GuiLayout helpers are applied.
-- Run from devtools/:  lune run tests/phone_layout_tests.luau

local fs = require("@lune/fs")
local process = require("@lune/process")

local BASE = getfenv(0)
local OUT_DIR = "extracted/"
local LAYOUT_FILE = "layout/ReplicatedStorage.GuiLayout.luau"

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
local GuiLayout = loadModule(LAYOUT_FILE, sandbox({}))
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

local function rect(x, y, w, h)
	return { x = x, y = y, w = w, h = h }
end

local SCREENS = {
	{ name = "phone 390x844", w = 390, h = 844 },
	{ name = "small phone 320x568", w = 320, h = 568 },
	{ name = "landscape 640x360", w = 640, h = 360 },
	{ name = "landscape 844x390", w = 844, h = 390 },
	{ name = "landscape 667x375", w = 667, h = 375 },
	{ name = "tablet 1024x768", w = 1024, h = 768 },
	{ name = "desktop 1920x1080", w = 1920, h = 1080 },
}

-- Every screen-fixed touch target: name, width, height (screen pixels, as placed today),
-- scaled = true when it lives inside the HUD root UIScale, false for the raw ScreenGui buttons.
-- FriendPlus and X2Button are built but hidden in current main (HUD_FEATURES.FriendBoost and
-- HUD_FEATURES.X2Boost are false); they stay in the list so turning a flag on is still covered.
local TOUCH_TARGETS = {
	{ name = "SpeedPlus", w = 32, h = 32, scaled = true },
	{ name = "SettingsButton", w = 36, h = 36, scaled = true },
	{ name = "PackButton", w = 118, h = 50, scaled = true },
	{ name = "UnitsButton", w = 118, h = 50, scaled = true },
	{ name = "InvButton", w = 118, h = 50, scaled = true },
	{ name = "ShopButton", w = 118, h = 50, scaled = true },
	{ name = "IndexButton", w = 118, h = 50, scaled = true },
	{ name = "RebirthButton", w = 118, h = 50, scaled = true },
	{ name = "SlowSwitch", w = 52, h = 26, scaled = true },
	{ name = "FriendPlus", w = 28, h = 28, scaled = true },
	{ name = "X2Button", w = 46, h = 38, scaled = true },
	{ name = "CloseButton", w = 36, h = 36, scaled = true },
	{ name = "TabSpeed/TabUpgrades", w = 155, h = 38, scaled = true },
	{ name = "ResClose", w = 140, h = 42, scaled = true },
	{ name = "UnitHideSolo", w = 139, h = 30, scaled = true },
	{ name = "UnitHideDup", w = 66, h = 30, scaled = true },
	{ name = "UnitSellDup", w = 67, h = 30, scaled = true },
	{ name = "SellDup", w = 104, h = 36, scaled = true },
	{ name = "BuyHelper", w = 108, h = 40, scaled = true },
	{ name = "BuyUpgrade", w = 104, h = 42, scaled = true },
	{ name = "BuyTreadmillLevel", w = 286, h = 46, scaled = true },
	{ name = "OpenBoard", w = 302, h = 46, scaled = true },
	{ name = "ConfirmRebirth", w = 302, h = 50, scaled = true },
	{ name = "MuteToggle", w = 132, h = 42, scaled = true },
	{ name = "MusicSliderDown/Up, EffectsSliderDown/Up, AmbienceSliderDown/Up", w = 44, h = 44, scaled = true },
	{ name = "StealButton PULL", w = 88, h = 88, scaled = false },
	{ name = "TrainButton", w = 88, h = 88, scaled = false },
	{ name = "SprintButton", w = 68, h = 68, scaled = false },
	{ name = "SlideButton", w = 68, h = 68, scaled = false },
	{ name = "DodgeButton", w = 68, h = 68, scaled = false },
}

-- ===== Constants and pure helpers =====

test("constants: phone targets match docs/PHONE_LAYOUT.md", function()
	eq(GuiLayout.MIN_TOUCH, 44, "minimum touch target")
	eq(GuiLayout.MIN_TEXT, 12, "minimum text size")
	eq(GuiLayout.TOP_BAR, 36, "Roblox top bar inset")
	eq(GuiLayout.JUMP_SIZE, 70, "Roblox jump button size")
	check(GuiLayout.JUMP_MARGIN_RIGHT > 0 and GuiLayout.JUMP_MARGIN_BOTTOM > 0, "jump button margins are positive")
end)

test("safeBounds: removes the top bar and follows insets at every screen", function()
	for _, vp in ipairs(SCREENS) do
		local bounds = GuiLayout.safeBounds(vp.w, vp.h)
		eq(bounds.x, 0, vp.name .. " x")
		eq(bounds.y, 36, vp.name .. " y")
		eq(bounds.w, vp.w, vp.name .. " width")
		eq(bounds.h, vp.h - 36, vp.name .. " height")
		check(GuiLayout.contains(rect(0, 0, vp.w, vp.h), bounds, 1e-6), vp.name .. " safe area inside screen")

		local inset = GuiLayout.safeBounds(vp.w, vp.h, { top = 36, left = 12, right = 12, bottom = 30 })
		eq(inset.x, 12, vp.name .. " left inset")
		eq(inset.y, 36, vp.name .. " top inset")
		eq(inset.w, vp.w - 24, vp.name .. " inset width")
		eq(inset.h, vp.h - 66, vp.name .. " inset height")

		local jumpClear = GuiLayout.safeBounds(vp.w, vp.h, {
			bottom = GuiLayout.JUMP_SIZE + GuiLayout.JUMP_MARGIN_BOTTOM,
		})
		eq(jumpClear.y, 36, vp.name .. " jump-clear top")
		eq(jumpClear.h, vp.h - 36 - GuiLayout.JUMP_SIZE - GuiLayout.JUMP_MARGIN_BOTTOM, vp.name .. " jump-clear height")
		check(
			not GuiLayout.overlaps(jumpClear, GuiLayout.jumpZone(vp.w, vp.h)),
			vp.name .. " jump-clear area must not cover the jump button"
		)
	end
end)

test("safeBounds: bad or oversized insets never give negative sizes or NaN", function()
	local zero = GuiLayout.safeBounds(0, 0)
	eq(zero.x, 0, "zero viewport x")
	eq(zero.y, 0, "zero viewport y")
	eq(zero.w, 0, "zero viewport width")
	eq(zero.h, 0, "zero viewport height")

	local negative = GuiLayout.safeBounds(-100, -50)
	eq(negative.w, 0, "negative viewport width clamps to 0")
	eq(negative.h, 0, "negative viewport height clamps to 0")

	local huge = GuiLayout.safeBounds(320, 568, { top = 999, left = 999, right = 999, bottom = 999 })
	check(huge.w == 0 and huge.h == 0, "insets larger than the screen leave no safe area")
	check(huge.x == 320 and huge.y == 568, "oversized inset origin clamps to the viewport edge")

	local bad = GuiLayout.safeBounds(390, 844, { top = 0 / 0, right = math.huge, bottom = -20, left = nil })
	check(bad.x == 0 and bad.y == 36 and bad.w == 390 and bad.h == 808, "NaN, infinity and negative insets fall back")
	for _, v in ipairs({ bad.x, bad.y, bad.w, bad.h, huge.x, huge.y, huge.w, huge.h }) do
		check(v == v and v ~= math.huge and v ~= -math.huge, "layout numbers must stay finite")
	end
end)

test("jumpZone: 70 px circle in the bottom-right corner inside every screen", function()
	for _, vp in ipairs(SCREENS) do
		local jump = GuiLayout.jumpZone(vp.w, vp.h)
		eq(jump.w, 70, vp.name .. " jump width")
		eq(jump.h, 70, vp.name .. " jump height")
		eq(jump.x + jump.w, vp.w - GuiLayout.JUMP_MARGIN_RIGHT, vp.name .. " jump right edge")
		eq(jump.y + jump.h, vp.h - GuiLayout.JUMP_MARGIN_BOTTOM, vp.name .. " jump bottom edge")
		check(GuiLayout.contains(rect(0, 0, vp.w, vp.h), jump, 1e-6), vp.name .. " jump circle inside screen")
	end
	local tiny = GuiLayout.jumpZone(60, 40)
	check(tiny.w == 40 and tiny.h == 40, "jump circle shrinks to fit a tiny viewport")
	check(tiny.x >= 0 and tiny.y >= 0 and tiny.x + tiny.w <= 60 and tiny.y + tiny.h <= 40, "tiny jump circle on screen")
	local custom = GuiLayout.jumpZone(390, 844, { size = 56, marginRight = 10, marginBottom = 12 })
	eq(custom.w, 56, "custom jump size")
	eq(custom.x + custom.w, 380, "custom jump right edge")
	eq(custom.y + custom.h, 832, "custom jump bottom edge")
end)

test("touchTargetSize: every target renders at 44 px or more after HUD scale", function()
	local sizes = { 20, 26, 28, 30, 32, 36, 38, 40, 42, 44, 46, 50, 68, 88 }
	for _, vp in ipairs(SCREENS) do
		local s = GuiTheme.fitScale(vp.w, vp.h)
		for _, d in ipairs(sizes) do
			local fitted = GuiLayout.touchTargetSize(d, s)
			check(fitted >= d - 1e-9, vp.name .. ": touchTargetSize never shrinks a target")
			check(
				fitted * s >= 44 - 1e-6,
				string.format("%s: design %d at scale %.3f is %.2f px", vp.name, d, s, fitted * s)
			)
		end
	end
	eq(GuiLayout.touchTargetSize(28, 1), 44, "28 px target grows to 44 px at scale 1")
	eq(GuiLayout.touchTargetSize(28, 1, 48), 48, "custom minimum 48")
	check(approx(GuiLayout.touchTargetSize(28, 0.8205), 44 / 0.8205, 1e-6), "28 px target grows by the HUD scale")
	eq(GuiLayout.touchTargetSize(60, 0.8205), 60, "already-big target is not changed by touch scaling")
	check(
		approx(GuiLayout.touchTargetSize(50, 0.8205), 44 / 0.8205, 1e-6),
		"50 px design target grows at 0.82 scale because it is only 41 px real"
	)
	eq(GuiLayout.touchTargetSize(0, 1), 44, "zero-size target grows to the minimum")
	eq(GuiLayout.touchTargetSize(28, 0), 44, "zero scale falls back to 1")
	eq(GuiLayout.touchTargetSize(0 / 0, 0 / 0), 44, "NaN inputs fall back to the minimum")
	eq(GuiLayout.touchTargetSize(28, 1, 0), 44, "zero minimum falls back to 44")
	check(GuiLayout.touchTargetSize(-5, 0.8205) * 0.8205 >= 44 - 1e-6, "negative design size still meets 44 px")
end)

test("clampPanel: panels stay inside the safe area and clear the jump button at all four screens", function()
	for _, vp in ipairs(SCREENS) do
		local vw, vh, s = GuiTheme.virtualSize(vp.w, vp.h)
		local panelW, panelH = GuiTheme.panelSize(vw, vh)
		local realW, realH = panelW * s, panelH * s
		local safe = GuiLayout.safeBounds(vp.w, vp.h, {
			bottom = GuiLayout.JUMP_SIZE + GuiLayout.JUMP_MARGIN_BOTTOM,
		})
		local raw = rect((vp.w - realW) / 2, (vp.h - realH) / 2, realW, realH)
		local clamped = GuiLayout.clampPanel(raw, safe)
		check(GuiLayout.contains(safe, clamped, 1e-6), vp.name .. ": clamped panel inside safe bounds")
		check(GuiLayout.contains(rect(0, 0, vp.w, vp.h), clamped, 1e-6), vp.name .. ": clamped panel inside screen")
		check(
			not GuiLayout.overlaps(clamped, GuiLayout.jumpZone(vp.w, vp.h)),
			vp.name .. ": panel must clear the jump button"
		)
		check(clamped.w > 0 and clamped.h > 0, vp.name .. ": panel keeps a positive size")
		check(clamped.y >= GuiLayout.TOP_BAR - 1e-6, vp.name .. ": panel clears the top bar")

		local centered = GuiLayout.centerPanel(realW, realH, safe)
		local expectW = math.min(realW, safe.w)
		local expectH = math.min(realH, safe.h)
		check(GuiLayout.contains(safe, centered, 1e-6), vp.name .. ": centerPanel inside safe bounds")
		check(approx(centered.w, expectW, 1e-6) and approx(centered.h, expectH, 1e-6), vp.name .. ": centerPanel size")
		check(approx(centered.x, safe.x + (safe.w - expectW) / 2, 1e-6), vp.name .. ": centerPanel is centered in x")
		check(approx(centered.y, safe.y + (safe.h - expectH) / 2, 1e-6), vp.name .. ": centerPanel is centered in y")
		local contentH = (panelH - 70) * s
		check(contentH >= 200, vp.name .. ": panel scroll area stays usable for rows")
	end

	local bounds = rect(0, 36, 390, 714)
	local big = GuiLayout.clampPanel(rect(-500, -200, 400, 900), bounds)
	eq(big.x, 0, "oversized panel x")
	eq(big.y, 36, "oversized panel y")
	eq(big.w, 390, "oversized panel shrinks to bounds width")
	eq(big.h, 714, "oversized panel shrinks to bounds height")
	local corner = GuiLayout.clampPanel(rect(500, 900, 100, 100), bounds)
	eq(corner.x, 290, "off-screen panel moves inside on the right")
	eq(corner.y, 650, "off-screen panel moves inside at the bottom")
	local empty = GuiLayout.clampPanel(rect(10, 20, 50, 60), rect(0, 0, 0, 0))
	check(empty.w == 0 and empty.h == 0 and empty.x == 0 and empty.y == 0, "empty bounds give an empty panel")
end)

test("overlaps and contains: touching edges are not an overlap", function()
	check(not GuiLayout.overlaps(rect(0, 0, 10, 10), rect(10, 0, 10, 10)), "edge touch is not an overlap")
	check(GuiLayout.overlaps(rect(0, 0, 10, 10), rect(9, 0, 10, 10)), "one shared column is an overlap")
	check(not GuiLayout.overlaps(rect(0, 0, 10, 10), rect(11, 0, 10, 10), 1), "one pixel gap satisfies gap 1")
	check(GuiLayout.overlaps(rect(0, 0, 10, 10), rect(11, 0, 10, 10), 2), "one pixel gap fails gap 2")
	check(GuiLayout.contains(rect(0, 0, 100, 100), rect(10, 10, 80, 80)), "inside rect is contained")
	check(not GuiLayout.contains(rect(0, 0, 100, 100), rect(10, 10, 91, 80)), "overhanging rect is not contained")
end)

-- ===== HUD rows at the real GuiTheme design numbers =====

test("HUD rows stack from GuiLayout.hudLayout and clear the top bar at every screen", function()
	local D = GuiTheme.Design
	for _, vp in ipairs(SCREENS) do
		local hl = GuiLayout.hudLayout(vp.w, vp.h)
		local s = hl.scale
		local screen = rect(0, 0, vp.w, vp.h)
		local safe = GuiLayout.safeBounds(vp.w, vp.h)
		local jump = GuiLayout.jumpZone(vp.w, vp.h)
		local topBar = rect(D.Margin * s, hl.topBarY * s, (hl.width - D.Margin * 2) * s, hl.topBarH * s)
		check(GuiLayout.contains(screen, topBar, 1e-6), vp.name .. ": top bar on screen")
		check(topBar.y >= safe.y - 1e-6, vp.name .. ": top bar clears the Roblox top bar")
		check(not GuiLayout.overlaps(topBar, jump), vp.name .. ": top bar clears jump")

		local cells = {}
		for index = 0, 6 do
			local col = index % hl.actionCols
			local row = math.floor(index / hl.actionCols)
			local cell = rect(
				(D.Margin + col * (hl.actionW + D.ActionGap)) * s,
				(hl.actionsY + row * (hl.actionH + D.ActionGap)) * s,
				hl.actionW * s,
				hl.actionH * s
			)
			check(GuiLayout.contains(screen, cell, 1e-6), vp.name .. ": action button " .. index .. " on screen")
			check(cell.y >= safe.y - 1e-6, vp.name .. ": action button " .. index .. " clears the top bar")
			check(cell.w >= 44 - 1e-6 and cell.h >= 44 - 1e-6, vp.name .. ": action button " .. index .. " is at least 44 px")
			for _, other in ipairs(cells) do
				check(not GuiLayout.overlaps(cell, other, 1e-6), vp.name .. ": action buttons do not overlap")
			end
			table.insert(cells, cell)
		end

		local rows = {
			rect(D.Margin * s, hl.utilityY * s, 150 * s, hl.utilH * s),
			rect((D.Margin + 156) * s, hl.utilityY * s, 146 * s, hl.utilH * s),
			rect((D.Margin + 308) * s, hl.utilityY * s, 46 * s, hl.utilH * s),
			rect(D.Margin * s, hl.goalY * s, (hl.width - D.Margin * 2) * s, GuiTheme.FirstHelp.GoalHeight * s),
		}
		for index, row in ipairs(rows) do
			check(GuiLayout.contains(screen, row, 1e-6), vp.name .. ": HUD row " .. index .. " on screen")
			check(row.y >= safe.y - 1e-6, vp.name .. ": HUD row " .. index .. " clears the top bar")
		end
		if hl.compact then
			check(hl.actionCols == 7 and hl.actionRows == 1, vp.name .. ": landscape uses one row of seven actions")
							check(
					hl.hudBottom * s <= GuiLayout.jumpZone(vp.w, vp.h).y + 1e-6,
					vp.name .. ": compact HUD ends above the jump button"
				)
		end
	end
end)

test("HUD and touch-GUI targets meet 44 px after GuiLayout at every screen", function()
	for _, vp in ipairs(SCREENS) do
		local s = GuiTheme.fitScale(vp.w, vp.h)
		for _, target in ipairs(TOUCH_TARGETS) do
			local scale = if target.scaled then s else 1
			local fittedW = GuiLayout.touchTargetSize(target.w, scale)
			local fittedH = GuiLayout.touchTargetSize(target.h, scale)
			check(
				fittedW >= target.w - 1e-9 and fittedH >= target.h - 1e-9,
				vp.name .. ": " .. target.name .. " is not shrunk"
			)
			check(
				fittedW * scale >= 44 - 1e-6 and fittedH * scale >= 44 - 1e-6,
				string.format("%s: %s renders %.1fx%.1f px", vp.name, target.name, fittedW * scale, fittedH * scale)
			)
		end
	end
end)

-- ===== Screen-fixed touch GUIs: PULL, TRAIN, movement, hatch ring and hints =====

local function rawButtonRightBottom(vp, width, height, offsetX, offsetY)
	return rect(vp.w - offsetX - width, vp.h - offsetY - height, width, height)
end

local function vhMinusJumpTop(vp)
	return GuiLayout.jumpZone(vp.w, vp.h).y
end

test("screen-fixed prompts, movement buttons and ring stay on screen and clear the jump button", function()
	for _, vp in ipairs(SCREENS) do
		local screen = rect(0, 0, vp.w, vp.h)
		local safe = GuiLayout.safeBounds(vp.w, vp.h)
		local jump = GuiLayout.jumpZone(vp.w, vp.h)

		local raw = GuiLayout.rawControlRects(vp.w, vp.h)
		local pull, train, sprint, slide, dodge = raw.pull, raw.train, raw.sprint, raw.slide, raw.dodge
		local ring = GuiLayout.promptRects(vp.w, vp.h).ring
		local hl = GuiLayout.hudLayout(vp.w, vp.h)
		local s = hl.scale

		local controls = {
			{ name = "PULL", r = pull },
			{ name = "TRAIN", r = train },
			{ name = "SPRINT", r = sprint },
			{ name = "SLIDE", r = slide },
			{ name = "DODGE", r = dodge },
		}
		for _, c in ipairs(controls) do
			check(GuiLayout.contains(screen, c.r, 1e-6), vp.name .. ": " .. c.name .. " on screen")
			check(GuiLayout.contains(safe, c.r, 1e-6), vp.name .. ": " .. c.name .. " clears the top bar")
			check(not GuiLayout.overlaps(c.r, jump), vp.name .. ": " .. c.name .. " must not cover the jump button")
			check(c.r.w >= 44 and c.r.h >= 44, vp.name .. ": " .. c.name .. " is at least 44 px")
			if hl.compact then
				check(c.r.x >= hl.hudRight - 1e-6, vp.name .. ": " .. c.name .. " clears the HUD column")
			else
				check(c.r.y >= hl.hudBottom * hl.scale - 1e-6, vp.name .. ": " .. c.name .. " sits below the HUD rows")
			end
		end
		check(not GuiLayout.overlaps(pull, train), vp.name .. ": PULL and TRAIN do not overlap")
		for _, move in ipairs({ sprint, slide, dodge }) do
			check(not GuiLayout.overlaps(pull, move), vp.name .. ": PULL clears the movement buttons")
			check(not GuiLayout.overlaps(train, move), vp.name .. ": TRAIN clears the movement buttons")
		end
		check(
			not GuiLayout.overlaps(sprint, slide) and not GuiLayout.overlaps(slide, dodge),
			vp.name .. ": movement buttons do not overlap"
		)
		check(GuiLayout.contains(screen, ring, 1e-6), vp.name .. ": hatch ring on screen")
		check(not GuiLayout.overlaps(ring, jump), vp.name .. ": hatch ring clears the jump button")
		for _, move in ipairs({ sprint, slide, dodge, pull, train }) do
			check(not GuiLayout.overlaps(ring, move), vp.name .. ": hatch ring clears raw buttons")
		end
		if hl.compact then
			check(ring.x >= hl.hudRight - 1e-6, vp.name .. ": hatch ring clears the HUD column")
		end
		for _, move in ipairs({ sprint, slide, dodge }) do
			check(move.y >= pull.y + pull.h - 1e-6, vp.name .. ": movement row sits below PULL/TRAIN")
			check(move.y + move.h <= jump.y + 1e-6, vp.name .. ": movement row clears the jump button")
		end
	end
end)

test("hatch hints clamp inside the safe area at every screen, even at 320 wide", function()
	for _, vp in ipairs(SCREENS) do
		local safe = GuiLayout.safeBounds(vp.w, vp.h)
		local jump = GuiLayout.jumpZone(vp.w, vp.h)
		local placeRaw = rect(vp.w / 2 - 170, 120, 340, 42)
		local stealRaw = rect(vp.w / 2 - 170, vp.h - 364 - 30, 340, 30)
		for name, raw in pairs({ PlaceHint = placeRaw, StealHint = stealRaw }) do
			local fitted = GuiLayout.clampPanel(raw, safe)
			check(GuiLayout.contains(safe, fitted, 1e-6), vp.name .. ": " .. name .. " clamped inside the safe area")
			check(GuiLayout.contains(rect(0, 0, vp.w, vp.h), fitted, 1e-6), vp.name .. ": " .. name .. " on screen")
			check(fitted.y >= GuiLayout.TOP_BAR - 1e-6, vp.name .. ": " .. name .. " clears the top bar")
			check(not GuiLayout.overlaps(fitted, jump), vp.name .. ": " .. name .. " clears the jump button")
			check(
				fitted.w <= vp.w and fitted.h == raw.h,
				vp.name .. ": " .. name .. " keeps its height and fits the width"
			)
		end
		if vp.w < 340 then
			local fitted = GuiLayout.clampPanel(placeRaw, safe)
			check(fitted.w == vp.w and fitted.x == 0, vp.name .. ": 340 px hint shrinks to the screen width")
		end
	end
end)

-- ===== HUD visibility in the current place =====

test("HUD flags: hidden HUD rows match this report and stay covered by the touch tests", function()
	local src = fs.readFile(OUT_DIR .. "StarterGui.Hud.HudClient.luau")
	local function enabled(flag)
		return string.find(src, flag .. " = true", 1, true) ~= nil
	end
	check(enabled("SlowMode"), "SlowMode row must be visible in the current place")
	for _, flag in ipairs({ "FriendBoost", "X2Boost", "RestockTimer", "DailyTimer", "Tools" }) do
		check(not enabled(flag), flag .. " is hidden in current main; update docs/PHONE_LAYOUT.md if it is turned on")
	end
end)


-- ===== Remaining PHONE_LAYOUT.md rows (v33 fixes) =====

test("phone layout rows: world signs shrink to fit narrow phones with margins", function()
	for _, vp in ipairs(SCREENS) do
		local boardW = GuiLayout.worldSignWidth(vp.w, 360, 12)
		check(boardW <= vp.w - 24 + 1e-6, vp.name .. ": board sign fits with 12 px margins")
		check(boardW == math.min(360, vp.w - 24), vp.name .. ": board sign width")
		check(GuiLayout.worldSignWidth(vp.w, 320, 12) <= vp.w - 24 + 1e-6, vp.name .. ": gate label fits")
		check(GuiLayout.worldSignWidth(vp.w, 340, 12) <= vp.w - 24 + 1e-6, vp.name .. ": hatch hint fits")
	end
	eq(GuiLayout.worldSignWidth(390, 360, 12), 360, "390 wide board is full width")
	eq(GuiLayout.worldSignWidth(320, 360, 12), 296, "320 wide board shrinks")
	eq(GuiLayout.worldSignWidth(1920, 360, 12), 360, "desktop keeps fixed width")
end)

test("phone layout rows: toast clears PULL/TRAIN and the jump button at every screen", function()
	local D = GuiTheme.Design
	for _, vp in ipairs(SCREENS) do
		local s = GuiTheme.fitScale(vp.w, vp.h)
		local hl = GuiLayout.hudLayout(vp.w, vp.h)
		local raw = GuiLayout.rawControlRects(vp.w, vp.h)
		local toast = GuiLayout.toastAbovePull(vp.w, vp.h, math.min(D.ToastWidth, vp.w / s - D.Margin * 2), 42, s)
		local pull = raw.pull
		local train = raw.train
		local screen = rect(0, 0, vp.w, vp.h)
		local jump = GuiLayout.jumpZone(vp.w, vp.h)
		check(GuiLayout.contains(screen, toast, 1e-6), vp.name .. ": toast on screen")
		check(not GuiLayout.overlaps(toast, pull), vp.name .. ": toast clears PULL")
		check(not GuiLayout.overlaps(toast, train), vp.name .. ": toast clears TRAIN")
		for _, move in ipairs({ raw.sprint, raw.slide, raw.dodge }) do
			check(not GuiLayout.overlaps(toast, move), vp.name .. ": toast clears movement buttons")
		end
		check(not GuiLayout.overlaps(toast, jump), vp.name .. ": toast clears jump")
		check(toast.y >= (hl.topBarY + hl.topBarH) * hl.scale - 1e-6, vp.name .. ": toast clears the top bar")
		if hl.compact then
			check(toast.x >= hl.hudRight - 1e-6, vp.name .. ": landscape toast clears the HUD column")
		else
			local safe = GuiLayout.safeBounds(vp.w, vp.h)
			check(GuiLayout.contains(safe, toast, 1e-6), vp.name .. ": toast inside safe area")
			check(toast.y + toast.h <= pull.y - 8 + 1e-6, vp.name .. ": toast has 8 px clearance above PULL")
		end
	end
end)

test("phone layout rows: hatch ring and hints clear the HUD rows, raw buttons and jump at every screen", function()
	for _, vp in ipairs(SCREENS) do
		local rects = GuiLayout.promptRects(vp.w, vp.h)
		local screen = rect(0, 0, vp.w, vp.h)
		local safe = GuiLayout.safeBounds(vp.w, vp.h, { bottom = GuiLayout.JUMP_SIZE + GuiLayout.JUMP_MARGIN_BOTTOM })
		local jump = GuiLayout.jumpZone(vp.w, vp.h)
		local raw = GuiLayout.rawControlRects(vp.w, vp.h)
		local hl = GuiLayout.hudLayout(vp.w, vp.h)
		local hudBottom = hl.hudBottom * hl.scale
		for name, r in pairs(rects) do
			check(GuiLayout.contains(screen, r, 1e-6), vp.name .. ": " .. name .. " on screen")
			check(not GuiLayout.overlaps(r, jump), vp.name .. ": " .. name .. " clears jump")
			for _, cname in ipairs({ "pull", "train", "sprint", "slide", "dodge" }) do
				-- The hatch ring and hints sit in the centre gap; on landscape they may end level with the
				-- raw button band, so only the buttons themselves must not overlap.
				check(not GuiLayout.overlaps(r, raw[cname]), vp.name .. ": " .. name .. " clears " .. cname)
			end
			if hl.compact then
				check(r.x >= hl.hudRight - 1e-6, vp.name .. ": " .. name .. " clears the HUD column")
				check(GuiLayout.contains(screen, r, 1e-6), vp.name .. ": " .. name .. " stays on screen")
			else
				check(GuiLayout.contains(safe, r, 1e-6), vp.name .. ": " .. name .. " inside safe area")
			end
		end
		if not hl.compact then
			check(rects.ring.y >= hudBottom - 1e-6, vp.name .. ": ring starts below the HUD action/utility rows")
			check(rects.steal.y >= hudBottom - 1e-6, vp.name .. ": steal hint below the HUD rows or inside the ring")
			check(rects.place.y >= hudBottom - 1e-6, vp.name .. ": place hint below the HUD rows")
		end
		check(rects.ring.w > 0 and rects.ring.h > 0, vp.name .. ": ring has a positive size")
		check(rects.ring.y >= (hl.topBarY + hl.topBarH) * hl.scale - 1e-6, vp.name .. ": ring clears the top bar")
	end
end)

test("settings: GAME VERSION caption, version and link stack with no overlap on a narrow panel", function()
	local version = tostring(GameConfig.Version or "")
	local link = tostring(GameConfig.GameLink or "")
	local layout = GuiLayout.settingsVersionRects(290)
	local inner = 290 - 28
	local rects = { layout.caption, layout.version, layout.link }
	for index, r in ipairs(rects) do
		check(r.x >= 14 and r.x + r.w <= 14 + inner + 1e-6, "settings row " .. index .. " fits the narrow panel")
		check(r.h >= 18, "settings row " .. index .. " has a stable line height")
	end
	check(not GuiLayout.overlaps(layout.caption, layout.version, 1e-6), "caption clears version")
	check(not GuiLayout.overlaps(layout.version, layout.link, 1e-6), "version clears game link")
	check(not GuiLayout.overlaps(layout.caption, layout.link, 1e-6), "caption clears game link")
	check(layout.height >= layout.link.y + layout.link.h, "row height covers the stacked lines")
	check(version ~= "" and string.match(version, "^%d+%.%d+%.%d+$") ~= nil, "version is major.minor.patch")
	check(#version * 14 * 0.54 <= layout.version.w + 1e-6, "version fits its line")
	check(#link * 12 * 0.54 <= layout.link.w + 1e-6, "game link fits its line")
	local hud = fs.readFile(OUT_DIR .. "StarterGui.Hud.HudClient.luau")
	for _, needle in ipairs({
		"local versionLayout = GuiLayout.settingsVersionRects(290)",
		"tostring(GameConfig.Version or \"0.0.0\")",
		"fitLabel(versionLabel, 260, versionLayout.version.h, 14, 12, 0.54)",
		"fitLabel(linkLabel, 260, versionLayout.link.h, 12, 12, 0.54)",
	}) do
		check(string.find(hud, needle, 1, true) ~= nil, "settings source missing: " .. needle)
	end
	check(string.find(hud, "UDim2.new(1, -100, 0, 24)", 1, true) == nil, "old side-by-side link box is gone")
end)

test("phone layout rows: source fixes cover prompts, toasts, text floor, targets and signs", function()
	local hud = fs.readFile(OUT_DIR .. "StarterGui.Hud.HudClient.luau")
	local hatch = fs.readFile(OUT_DIR .. "StarterPlayer.StarterPlayerScripts.HatchClient.luau")
	local movement = fs.readFile(OUT_DIR .. "StarterPlayer.StarterPlayerScripts.MovementClient.luau")
	local propClient = fs.readFile(OUT_DIR .. "StarterPlayer.StarterPlayerScripts.PropClient.luau")
	local layoutSource = fs.readFile(LAYOUT_FILE)
	local applyPlace = fs.readFile("apply_slowmode.luau")
	local checks = {
		{ "HUD label text floor", hud, "local MIN_TEXT_SIZE = 12" },
		{ "HUD fitLabel floor", hud, "local floorSize = math.max(MIN_TEXT_SIZE, tonumber(minSize) or MIN_TEXT_SIZE)" },
		{ "HUD toast wraps", hud, "toastLabel.TextWrapped = true" },
		{ "HUD toast above PULL", hud, "GuiLayout.toastAbovePull(vw, vh, toastW, TOAST_HEIGHT, hudScale)" },
		{ "HUD row layout", hud, "local hl = GuiLayout.hudLayout(vw, vh)" },
		{ "HUD action buttons 44 px", layoutSource, "local actionH = math.ceil(GuiLayout.touchTargetSize(50, s))" },
		{ "HUD slow switch 44 px", hud, "local switchH = math.max(26, math.ceil(GuiLayout.touchTargetSize(26, hudScale)))" },
		{ "HUD slow switch size", hud, "slowSwitch.Size = UDim2.fromOffset(switchW, switchH)" },
		{ "HUD hidden FriendLabel 12 px", hud, "fitLabel(friendLabel, 86, 30, 12, 12, 0.7)" },
		{ "HUD hidden FriendPlus 44 px", hud, "local fp = math.ceil(GuiLayout.touchTargetSize(28, hudScale))" },
		{ "HUD hidden X2Button 44 px", hud, "x2Button.Size = UDim2.fromOffset(46, math.max(38, math.ceil(GuiLayout.touchTargetSize(38, hudScale))))" },
		{ "HUD hidden timer value 12 px", hud, "fitLabel(value, 126, 22, 12, 12, 0.52)" },
		{ "HUD hidden tool name 12 px", hud, "fitLabel(toolName, 78, 16, 12, 12, 0.68)" },
		{"HUD units SELL label 12 px", hud, '"SELL",\n\t\t\t\t\tUDim2.fromOffset(8 + hideW + 6, btnY)'},
		{ "Movement Client layout", movement, "local rects = GuiLayout.rawControlRects(vp.X, vp.Y)" },
		{ "Movement Client relayout", movement, 'GetPropertyChangedSignal("ViewportSize"):Connect(layoutMovementButtons)' },
		{ "Movement Client GuiLayout require", movement, 'local GuiLayout = require(ReplicatedStorage:WaitForChild("GuiLayout"))' },
		{ "GuiLayout landscape raw buttons", layoutSource, "function GuiLayout.rawControlRects(" },
		{ "HUD settings slow label", hud, "SLOW MODE - less graphics, same speed" },
		{ "HUD tabs 44 px", hud, "local tabH = math.ceil(GuiLayout.touchTargetSize(38, hudScale))" },
		{ "HUD BuyTreadmill 44 px", hud, "local treadBtnH = math.ceil(GuiLayout.touchTargetSize(46, hudScale))" },
		{ "HUD OpenBoard 44 px", hud, "local openH = math.ceil(GuiLayout.touchTargetSize(46, hudScale))" },
		{ "HUD Buy upgrade 44 px", hud, "GuiLayout.touchTargetSize(42, hudScale)" },
		{ "HUD BuyHelper 44 px", hud, "GuiLayout.touchTargetSize(40, hudScale)" },
		{ "HUD ConfirmRebirth 44 px", hud, "local rebirthH = math.ceil(GuiLayout.touchTargetSize(50, hudScale))" },
		{ "HUD res close 44 px", hud, "GuiLayout.touchTargetSize(42, hudScale)" },
		{ "HUD units tile 12 px + 44 px", hud, "local function unitTileHeight()" },
		{ "HUD units sell min 12", hud, "fitLabel(title, 160, 34, 12, 12, 0.52)" },
		{ "HUD rebirth hero note 12 px wrap", hud, "note.TextWrapped = true" },
		{ "HUD inventory note wraps", hud, "fitLabel(noteLabel, 286, 74, 12, 12, 0.5)" },
		{ "HUD top bar income min 12", hud, "fitLabel(incomeValue, 92, 14, 12, 12, 0.52)" },
		{ "HUD settings captions 12", hud, "VolumeCaption" },
		{ "HUD section rows 12", hud, "fitLabel(label, 280, rowHeight, 12, 12, 0.68)" },
		{ "HUD panels clear jump button", hud, "GuiLayout.centerPanel(panelW * hudScale, panelH * hudScale, safe)" },
		{ "Hatch prompt layout", hatch, "local rects = GuiLayout.promptRects(vp.X, vp.Y)" },
		{ "Hatch prompt HUD flag", hatch, 'player:SetAttribute("HatchPrompt", promptVisible or nil)' },
		{ "HUD goal card yields to hatch prompt", hud, 'player:GetAttribute("HatchPrompt") == true' },
		{ "Hatch viewport relayout", hatch, 'GetPropertyChangedSignal("ViewportSize"):Connect(layoutPromptGui)' },
		{ "Hatch hint text floor", hatch, "limit.MinTextSize = GuiLayout.MIN_TEXT" },
		{ "PropClient board sign clamp", propClient, "updateHelperStandBoard" },
		{ "Place sign widths", applyPlace, "d.Size = roblox.UDim2.fromOffset(300, 60)" },
		{ "Place helper sign price from GameConfig", applyPlace, "GameConfig%.Helpers" },
		{ "Place helper prompts preserved", applyPlace, 'd.ActionText = "Hire or Upgrade"' },
	}
	for _, item in ipairs(checks) do
		local found = string.find(item[2], item[3], 1, true) ~= nil
		check(found, item[1] .. ": missing " .. item[3])
	end
end)

test("phone layout rows: helper exports include new v33 placement functions", function()
	for _, name in ipairs({
		"worldSignWidth",
		"toastAbovePull",
		"ringRect",
		"promptRects",
		"hudLayout",
		"rawControlRects",
		"settingsVersionRects",
	}) do
		check(type(GuiLayout[name]) == "function", "GuiLayout exports " .. name)
	end
end)

-- ===== Staged module stays pure and outside extracted =====

test("GuiLayout: staged module is pure and sits outside extracted", function()
	local source = fs.readFile(LAYOUT_FILE)
	check(#source > 1000, "GuiLayout source is present")
	check(string.find(source, "--!strict", 1, true) == 1, "GuiLayout starts with --!strict")
	check(not string.find(source, "Instance.new", 1, true), "GuiLayout has no instances")
	check(not string.find(source, "game:GetService", 1, true), "GuiLayout has no services")
	for _, name in ipairs({
		"safeBounds",
		"jumpZone",
		"touchTargetSize",
		"clampPanel",
		"centerPanel",
		"overlaps",
		"contains",
	}) do
		check(type(GuiLayout[name]) == "function", "GuiLayout exports " .. name)
	end
	local ok, placed = pcall(fs.readFile, OUT_DIR .. "ReplicatedStorage.GuiLayout.luau")
	check(ok, "GuiLayout is in the place and extracted as ReplicatedStorage.GuiLayout")
	check(string.find(placed, "function GuiLayout.centerPanel", 1, true) ~= nil, "placed GuiLayout has centerPanel")
	check(
		string.find(placed, "function GuiLayout.touchTargetSize", 1, true) ~= nil,
		"placed GuiLayout has touchTargetSize"
	)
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
