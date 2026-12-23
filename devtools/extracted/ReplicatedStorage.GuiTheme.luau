-- GuiTheme: palette, layout numbers, fonts and pure formatting / text fit helpers for the HUD.
-- Pure module: no services and no Roblox API calls at load time except Color3.fromRGB, so the
-- Lune tests load this exact file from devtools/extracted/.
--
-- Palette (owner's style guide):
--   bgDeep #051428, bgMid #0a1932  dark navy glass panels
--   cyan   #00d4ff                accents and hairlines
--   blue   #1e90ff                highlights and primary buttons
--   purple #a855f7                rare-tier accents (Epic and sell/rebirth highlights)
--   red    #ff465a                warnings, sell and rebirth accents
--
-- Fonts: body text is Rajdhani (Creator Store font family 12187375422, Light to Bold).
-- Roblox has no Orbitron font family asset (it is not a built-in or Roblox-published font),
-- so headings use Michroma, the closest built-in wide geometric face. The font specs live
-- here so one change swaps the heading face everywhere.

local GuiTheme = {}

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local function cleanNumber(n)
	n = tonumber(n)
	if n == nil or n ~= n or n == math.huge or n == -math.huge then
		return 0
	end
	return n
end

GuiTheme.cleanNumber = cleanNumber

-- ===== Palette =====
GuiTheme.Palette = {
	bgDeep = rgb(5, 20, 40), -- #051428
	bgMid = rgb(10, 25, 50), -- #0a1932
	bgPanel = rgb(8, 22, 44),
	bgCard = rgb(14, 34, 64),
	bgInner = rgb(4, 14, 30),
	bgRaised = rgb(20, 46, 86),
	bgChip = rgb(7, 22, 44),
	cyan = rgb(0, 212, 255), -- #00d4ff
	cyanSoft = rgb(120, 226, 255),
	blue = rgb(30, 144, 255), -- #1e90ff
	blueDeep = rgb(12, 62, 140),
	purple = rgb(168, 85, 247), -- #a855f7, rare-tier accent
	purpleDeep = rgb(98, 46, 176),
	red = rgb(255, 70, 90), -- #ff465a
	redDeep = rgb(112, 22, 40),
	gold = rgb(255, 182, 39),
	green = rgb(84, 230, 160),
	greenDeep = rgb(16, 92, 74),
	white = rgb(240, 248, 255),
	text = rgb(226, 240, 255),
	muted = rgb(142, 172, 208),
	dim = rgb(84, 110, 150),
	ink = rgb(5, 18, 36),
	shadow = rgb(0, 4, 12),
	disabled = rgb(38, 52, 78),
	disabledDeep = rgb(24, 36, 58),
	disabledText = rgb(140, 156, 184),
}

-- Order used for odds and summary lines.
GuiTheme.RarityOrder = { "Common", "Rare", "Epic", "Legendary", "Mythic" }

-- Rarity colours. Rare tiers (Epic and up) use purple and warmer colours; Mythic uses red.
GuiTheme.Rarity = {
	Common = rgb(143, 163, 191),
	Rare = rgb(30, 144, 255),
	Epic = rgb(168, 85, 247),
	Legendary = rgb(255, 182, 39),
	Mythic = rgb(255, 70, 90),
}

-- Zone accents for pack rows (1..6).
GuiTheme.Zones = {
	rgb(100, 220, 90),
	rgb(255, 215, 70),
	rgb(240, 200, 140),
	rgb(245, 245, 250),
	rgb(140, 200, 255),
	rgb(190, 120, 240),
}

-- Look up a palette entry by name. An unknown name returns the fallback (a colour or a
-- palette key) and finally plain white, so a typo never breaks the HUD.
function GuiTheme.color(name, fallback)
	if type(name) == "string" then
		local c = GuiTheme.Palette[name]
		if c ~= nil then
			return c
		end
	end
	if type(fallback) == "string" then
		return GuiTheme.Palette[fallback] or GuiTheme.Palette.white
	end
	return fallback or GuiTheme.Palette.white
end

function GuiTheme.rarityColor(rarity)
	if type(rarity) == "string" and GuiTheme.Rarity[rarity] ~= nil then
		return GuiTheme.Rarity[rarity]
	end
	return GuiTheme.Palette.white
end

function GuiTheme.zoneColor(zone)
	zone = tonumber(zone)
	if zone and GuiTheme.Zones[math.floor(zone)] ~= nil then
		return GuiTheme.Zones[math.floor(zone)]
	end
	return GuiTheme.Palette.white
end

-- ===== Fonts =====
-- family: Content uri passed to Font.new; weight: Enum.FontWeight key.
GuiTheme.Fonts = {
	Heading = { family = "rbxasset://fonts/families/Michroma.json", weight = "Regular" },
	Body = { family = "rbxassetid://12187375422", weight = "SemiBold" }, -- Rajdhani
	BodyBold = { family = "rbxassetid://12187375422", weight = "Bold" },
	BodyMedium = { family = "rbxassetid://12187375422", weight = "Medium" },
}

-- Text sizes in design pixels (the 390 px wide phone canvas is rendered 1:1 on a 390x844 phone).
GuiTheme.Text = {
	PanelTitle = 16,
	Title = 15,
	Button = 14,
	ButtonSmall = 12,
	Body = 14,
	BodySmall = 12,
	Hint = 11,
	ChipLabel = 9,
	ChipValue = 20,
	CardTitle = 13,
	CardInfo = 11,
	Rarity = 10,
}

-- ===== Layout (design pixels, phone portrait 390 wide) =====
GuiTheme.Design = {
	Width = 390, -- phone design width
	Height = 844, -- reference phone height (390x844)
	MinHeight = 620, -- shortest virtual canvas before the UIScale shrinks
	MaxScale = 1.35, -- UIScale cap on tablets and desktops
	SafeTop = 44, -- Roblox top bar inset (IgnoreGuiInset = true)
	Margin = 12,
	Gap = 8,
	Corner = 16, -- big glass panels
	CornerSmall = 12, -- buttons and cards
	CornerTiny = 8, -- inner tiles and bars
	Hairline = 1.5, -- cyan stroke thickness
	TopBarY = 44,
	TopBarHeight = 60,
	ActionsY = 110,
	ActionHeight = 50,
	ActionGap = 6,
	ActionCols = 3,
	UtilityY = 222,
	UtilityHeight = 38,
	StatusY = 266,
	StatusHeight = 74,
	ToastWidth = 366,
	ToastHeight = 40,
	ToastY = 368,
	ToastSeconds = 3.5,
	PanelHeader = 50,
	PanelPad = 12,
	PanelRowGap = 8,
	FooterSafe = 40, -- keeps HUD widgets out of the bottom thumb area
}

-- UNITS panel grid numbers.
GuiTheme.Units = {
	PhoneColumns = 2,
	DesktopColumns = 4,
	WideBreakpoint = 800,
	Gap = 8,
	ViewportHeight = 116,
	CardHeight = 250,
	TileHeight = 112,
	PreviewHeight = 128,
	PreviewViewport = 112,
	GridPad = 8,
	ScrollBar = 4,
}

-- Pack result popup rows.
GuiTheme.Results = {
	PhoneColumns = 1,
	DesktopColumns = 2,
	WideBreakpoint = 600,
	Gap = 8,
	RowHeight = 78,
}

-- First-session help and goal card (design pixels on the 390 px canvas).
-- Both sit in the free band below the utility row and above the hatch ring / toast / jump button.
GuiTheme.FirstHelp = {
	GuideY = 270,
	GuideWidth = 318,
	GuideHeight = 90,
	GuidePad = 12,
	SkipWidth = 76,
	ArrowSize = 34,
	GoalY = 270,
	GoalHeight = 62,
	GoalBarY = 46,
	GoalBarHeight = 8,
}

-- ===== UI scale and text fit =====

-- UIScale for the HUD root: fits the 390 px wide design to the viewport.
-- Phones fill the width (390x844 -> 1.0); short phones shrink a little; tablets/desktops
-- stop at MaxScale so text does not become huge.
function GuiTheme.fitScale(viewportW, viewportH)
	local w = cleanNumber(viewportW)
	local h = cleanNumber(viewportH)
	if w <= 0 then
		w = GuiTheme.Design.Width
	end
	if h <= 0 then
		h = GuiTheme.Design.Height
	end
	local s = math.min(GuiTheme.Design.MaxScale, w / GuiTheme.Design.Width, h / GuiTheme.Design.MinHeight)
	return math.max(0.1, s)
end

-- Virtual canvas size in design pixels and the scale that maps it to the viewport.
function GuiTheme.virtualSize(viewportW, viewportH)
	local w = cleanNumber(viewportW)
	local h = cleanNumber(viewportH)
	if w <= 0 then
		w = GuiTheme.Design.Width
	end
	if h <= 0 then
		h = GuiTheme.Design.Height
	end
	local s = GuiTheme.fitScale(w, h)
	return w / s, h / s, s
end

-- Panel size in virtual pixels: a tall sheet on phones, a wide window on desktop/landscape.
-- The panel always stays inside the virtual viewport with a margin on every side.
function GuiTheme.panelSize(virtualW, virtualH)
	local d = GuiTheme.Design
	local vw = math.max(d.Width, cleanNumber(virtualW))
	local vh = math.max(d.MinHeight, cleanNumber(virtualH))
	local w, h
	if vw >= 800 then
		w = math.clamp(vw * 0.62, 560, 860)
		h = math.clamp(vh - 96, 420, 640)
	else
		w = math.clamp(vw - d.Margin * 2, 320, 460)
		h = math.clamp(vh - 150, 400, 720)
	end
	w = math.min(w, vw - d.Margin)
	h = math.min(h, vh - d.Margin)
	return w, h
end

-- Text fit rules: estimate glyph width from TextSize, wrap by words, then shrink until the
-- text fits or the minimum size is reached. Used for button labels and wrapped card titles.
GuiTheme.TextFit = {
	HeadingCharWidth = 0.68, -- width of one heading glyph / TextSize
	BodyCharWidth = 0.52, -- width of one body glyph / TextSize
	LineHeight = 1.22,
}

function GuiTheme.estimateLines(text, boxWidth, textSize, charWidth)
	text = tostring(text or "")
	if text == "" then
		return 1
	end
	local size = math.max(1, cleanNumber(textSize))
	local glyph = math.max(1, size * (charWidth or GuiTheme.TextFit.BodyCharWidth))
	local perLine = math.max(1, math.floor(math.max(1, cleanNumber(boxWidth)) / glyph))
	local lines = 0
	for paragraph in string.gmatch(text .. "\n", "(.-)\n") do
		lines += math.max(1, math.ceil(#paragraph / perLine))
	end
	return math.max(1, lines)
end

function GuiTheme.textFits(text, boxWidth, boxHeight, textSize, charWidth)
	local size = math.max(1, cleanNumber(textSize))
	local lines = GuiTheme.estimateLines(text, boxWidth, size, charWidth)
	local needed = lines * size * GuiTheme.TextFit.LineHeight
	return needed <= math.max(1, cleanNumber(boxHeight))
end

-- Largest integer TextSize in [minSize, maxSize] that fits the box.
function GuiTheme.fitTextSize(text, boxWidth, boxHeight, maxSize, minSize, charWidth)
	local hi = math.max(1, math.floor(cleanNumber(maxSize)))
	local lo = math.max(1, math.min(hi, math.floor(cleanNumber(minSize))))
	local size = hi
	while size > lo and not GuiTheme.textFits(text, boxWidth, boxHeight, size, charWidth) do
		size -= 1
	end
	return size
end

-- TextScaled constraint pair for a label: returns fitted max size and the minimum size.
function GuiTheme.scaledBounds(text, boxWidth, boxHeight, maxSize, minSize, charWidth)
	local lo = math.max(1, math.min(math.floor(cleanNumber(maxSize)), math.floor(cleanNumber(minSize))))
	local hi = GuiTheme.fitTextSize(text, boxWidth, boxHeight, maxSize, lo, charWidth)
	return hi, lo
end

-- UNITS grid: 2 columns on phones, 4 on wide canvases.
function GuiTheme.unitsColumns(virtualW)
	if cleanNumber(virtualW) >= GuiTheme.Units.WideBreakpoint then
		return GuiTheme.Units.DesktopColumns
	end
	return GuiTheme.Units.PhoneColumns
end

-- Cell width for the UNITS grid inside a content area of contentWidth virtual pixels.
function GuiTheme.unitCellWidth(contentWidth, columns)
	columns = math.max(1, math.floor(cleanNumber(columns)))
	local u = GuiTheme.Units
	local inner = cleanNumber(contentWidth) - u.GridPad * 2 - u.ScrollBar
	local w = math.floor((inner - u.Gap * (columns - 1)) / columns)
	return math.max(96, w)
end

-- Pack result rows: 1 column on phones, 2 on wide canvases.
function GuiTheme.resultColumns(panelW)
	if cleanNumber(panelW) >= GuiTheme.Results.WideBreakpoint then
		return GuiTheme.Results.DesktopColumns
	end
	return GuiTheme.Results.PhoneColumns
end

function GuiTheme.resultCellWidth(panelW, columns)
	columns = math.max(1, math.floor(cleanNumber(columns)))
	local r = GuiTheme.Results
	local inner = cleanNumber(panelW) - 36 - 20 - 8
	local w = math.floor((inner - r.Gap * (columns - 1)) / columns)
	return math.max(180, w)
end

-- ===== Number and text formatting =====

-- Compact number: 999 -> "999", 1250 -> "1.2K", 12400 -> "12.4K", 1500000 -> "1.5M".
function GuiTheme.formatNumber(n)
	n = cleanNumber(n)
	if n >= 1e12 then
		return string.format("%.1fT", n / 1e12)
	elseif n >= 1e9 then
		return string.format("%.1fB", n / 1e9)
	elseif n >= 1e6 then
		return string.format("%.1fM", n / 1e6)
	elseif n >= 1e3 then
		return string.format("%.1fK", n / 1e3)
	end
	return tostring(math.floor(n))
end

-- Full number with commas: 50000 -> "50,000".
function GuiTheme.commaNumber(n)
	local v = math.floor(cleanNumber(n))
	local sign = ""
	if v < 0 then
		sign = "-"
		v = -v
	end
	local res = tostring(v)
	while true do
		local nextRes, count = string.gsub(res, "^(%d+)(%d%d%d)", "%1,%2")
		if count == 0 then
			break
		end
		res = nextRes
	end
	return sign .. res
end

-- Money with a dollar sign: 12400 -> "$12.4K", 0 -> "$0", -50 -> "-$50".
function GuiTheme.formatMoney(n)
	n = cleanNumber(n)
	if n < 0 then
		return "-$" .. GuiTheme.formatNumber(-n)
	end
	return "$" .. GuiTheme.formatNumber(n)
end

-- Speed readout: full digits with commas under one million ("1,250"), compact above.
function GuiTheme.formatSpeed(n)
	n = cleanNumber(n)
	if n < 0 then
		return "-" .. GuiTheme.formatSpeed(-n)
	end
	if n >= 1e6 then
		return GuiTheme.formatNumber(n)
	end
	return GuiTheme.commaNumber(n)
end

-- Income rate per second: one decimal under 10 (trailing .0 dropped), compact above.
function GuiTheme.formatRate(n)
	n = cleanNumber(n)
	if n > 0 and n < 10 then
		local txt = string.format("%.1f", n)
		return (string.gsub(txt, "%.0$", ""))
	end
	return GuiTheme.formatNumber(n)
end

-- Multiplier: 1.5 -> "1.5", 1.25 -> "1.25", 2 -> "2.0".
function GuiTheme.formatMult(n)
	local v = tonumber(n)
	if v == nil or v ~= v or v == math.huge or v == -math.huge then
		v = 1
	end
	local s = string.format("%.2f", v)
	s = string.gsub(s, "0$", "")
	if string.sub(s, -1) == "." then
		s = s .. "0"
	end
	return s
end

-- Countdown text: "In 12m 30s" or "In 1h 5m 12s".
function GuiTheme.formatTime(sec)
	sec = math.max(0, math.floor(cleanNumber(sec)))
	local h = math.floor(sec / 3600)
	local m = math.floor((sec % 3600) / 60)
	local s = sec % 60
	if h > 0 then
		return "In " .. h .. "h " .. m .. "m " .. s .. "s"
	end
	return "In " .. m .. "m " .. s .. "s"
end

-- Fill ratio (0..1) to a rounded percent string: 0.644 -> "64%".
function GuiTheme.formatPercent(ratio)
	local v = math.clamp(cleanNumber(ratio), 0, 1)
	return tostring(math.floor(v * 100 + 0.5)) .. "%"
end

-- Rank stars: (3, 5) -> "★★★☆☆".
function GuiTheme.formatStars(rank, maxRank)
	maxRank = math.max(1, math.floor(cleanNumber(maxRank or 5)))
	rank = math.clamp(math.floor(cleanNumber(rank)), 0, maxRank)
	return string.rep("★", rank) .. string.rep("☆", maxRank - rank)
end

return GuiTheme
