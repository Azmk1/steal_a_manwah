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
-- Fonts: one family, two weights. Montserrat SemiBold for headings, labels and buttons;
-- Montserrat Medium for body text and hints. The font specs live here so one change
-- swaps the face everywhere.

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
-- Look spec: docs/HUD_LOOK.md.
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

-- ===== System window look (docs/HUD_LOOK.md) =====
-- Exact values from the 0.39.0 look spec: navy glass (#0a1932 -> #051428), thin cyan light
-- edges, sharp corners with corner ticks, a faint cyan scanline, and one accent per state.
-- Pure data: HudClient and apply_gui.luau read these; no screen hard-codes its own colours.
GuiTheme.Look = {
	-- Panel glass fill (top to bottom, 90 degrees).
	glassTop = rgb(10, 25, 50), -- #0a1932
	glassBottom = rgb(5, 20, 40), -- #051428
	glassTransparency = 0.06, -- cards over the world
	cardTransparency = 0.04, -- cards nested inside a panel
	cornerRadius = 3, -- sharp corner bevel on panels, cards, rows and buttons
	cornerRadiusTiny = 2, -- accent bar and small tags
	-- Thin cyan light edge.
	edge = rgb(0, 212, 255), -- #00d4ff
	edgeThickness = 1.5,
	edgeTransparency = 0.14, -- panels
	cardEdgeTransparency = 0.22, -- cards and rows
	wellEdgeTransparency = 0.7, -- inner scroll well
	-- Corner ticks: two thin bars per corner, pointing inward.
	tickLength = 10,
	tickSmall = 7,
	tickThickness = 2,
	tickThin = 1.5,
	tickTransparency = 0.08,
	-- Inner scanline: 1 px cyan lines, 8% ink, up to 7 per panel, hidden in SLOW MODE.
	scanlineColor = rgb(0, 212, 255),
	scanlineTransparency = 0.92,
	scanlineThickness = 1,
	scanlineSpacing = 14,
	scanlineMax = 7,
	scanlineMinHeight = 96,
	-- Header strip.
	headerTop = rgb(12, 34, 64),
	headerBottom = rgb(10, 25, 50),
	headerLineTop = rgb(0, 212, 255),
	headerLineBottom = rgb(30, 144, 255),
	-- Outer rim instead of a drop shadow.
	shadowTransparency = 0.38,
	glowTransparency = 0.88,
	-- Five states, one accent each: normal (cyan), hovered (cyan soft), active (blue),
	-- disabled (slate), rare (purple). Warning uses red.
	States = {
		normal = {
			fillTop = rgb(14, 34, 64), -- #0e2240
			fillBottom = rgb(5, 20, 40), -- #051428
			edge = rgb(0, 212, 255), -- #00d4ff
			edgeTransparency = 0.22,
			label = rgb(240, 248, 255),
			accent = rgb(0, 212, 255),
		},
		hovered = {
			fillTop = rgb(20, 54, 98), -- #143662
			fillBottom = rgb(6, 22, 46), -- #06162e
			edge = rgb(0, 212, 255), -- #00d4ff
			edgeTransparency = 0,
			label = rgb(255, 255, 255),
			accent = rgb(120, 226, 255), -- #78e2ff
		},
		active = {
			fillTop = rgb(30, 144, 255), -- #1e90ff
			fillBottom = rgb(12, 62, 140), -- #0c3e8c
			edge = rgb(120, 226, 255), -- #78e2ff
			edgeTransparency = 0,
			label = rgb(255, 255, 255),
			accent = rgb(0, 212, 255),
		},
		disabled = {
			fillTop = rgb(24, 36, 58), -- #18243a
			fillBottom = rgb(12, 20, 38), -- #0c1426
			edge = rgb(84, 110, 150), -- #546e96
			edgeTransparency = 0.45,
			label = rgb(140, 156, 184), -- #8c9cb8
			accent = rgb(84, 110, 150),
		},
		rare = {
			fillTop = rgb(42, 21, 80), -- #2a1550
			fillBottom = rgb(10, 12, 34), -- #0a0c22
			edge = rgb(168, 85, 247), -- #a855f7
			edgeTransparency = 0.05,
			label = rgb(243, 232, 255),
			accent = rgb(168, 85, 247),
		},
	},
	-- Button styles: normal / hovered / active fills; disabled and rare come from States.
	ButtonStyles = {
		primary = {
			normal = {
				top = rgb(22, 62, 114),
				bottom = rgb(6, 22, 46),
				edge = rgb(0, 212, 255),
				edgeTransparency = 0.16,
			},
			hovered = { top = rgb(28, 82, 150), bottom = rgb(8, 28, 58), edge = rgb(0, 212, 255), edgeTransparency = 0 },
			active = {
				top = rgb(30, 144, 255),
				bottom = rgb(12, 62, 140),
				edge = rgb(120, 226, 255),
				edgeTransparency = 0,
			},
		},
		secondary = {
			normal = {
				top = rgb(14, 34, 64),
				bottom = rgb(5, 20, 40),
				edge = rgb(0, 212, 255),
				edgeTransparency = 0.42,
			},
			hovered = { top = rgb(18, 46, 84), bottom = rgb(6, 22, 46), edge = rgb(0, 212, 255), edgeTransparency = 0 },
			active = {
				top = rgb(30, 144, 255),
				bottom = rgb(12, 62, 140),
				edge = rgb(120, 226, 255),
				edgeTransparency = 0,
			},
		},
		danger = {
			normal = { top = rgb(64, 18, 32), bottom = rgb(20, 8, 16), edge = rgb(255, 70, 90), edgeTransparency = 0.2 },
			hovered = { top = rgb(96, 26, 44), bottom = rgb(26, 10, 20), edge = rgb(255, 70, 90), edgeTransparency = 0 },
			active = {
				top = rgb(210, 54, 76),
				bottom = rgb(112, 22, 40),
				edge = rgb(255, 140, 152),
				edgeTransparency = 0,
			},
		},
		purple = {
			normal = {
				top = rgb(38, 20, 72),
				bottom = rgb(14, 10, 36),
				edge = rgb(168, 85, 247),
				edgeTransparency = 0.2,
			},
			hovered = {
				top = rgb(54, 28, 104),
				bottom = rgb(18, 12, 44),
				edge = rgb(168, 85, 247),
				edgeTransparency = 0,
			},
			active = {
				top = rgb(168, 85, 247),
				bottom = rgb(98, 46, 176),
				edge = rgb(216, 180, 254),
				edgeTransparency = 0,
			},
		},
		teal = {
			normal = {
				top = rgb(16, 52, 56),
				bottom = rgb(5, 22, 32),
				edge = rgb(84, 230, 160),
				edgeTransparency = 0.28,
			},
			hovered = { top = rgb(20, 74, 76), bottom = rgb(6, 26, 36), edge = rgb(84, 230, 160), edgeTransparency = 0 },
			active = {
				top = rgb(84, 230, 160),
				bottom = rgb(16, 92, 74),
				edge = rgb(190, 255, 225),
				edgeTransparency = 0,
			},
		},
		glass = {
			normal = { top = rgb(14, 34, 64), bottom = rgb(5, 20, 40), edge = rgb(0, 212, 255), edgeTransparency = 0.4 },
			hovered = { top = rgb(20, 54, 98), bottom = rgb(6, 22, 46), edge = rgb(0, 212, 255), edgeTransparency = 0 },
			active = {
				top = rgb(30, 144, 255),
				bottom = rgb(12, 62, 140),
				edge = rgb(120, 226, 255),
				edgeTransparency = 0,
			},
		},
		tab = {
			normal = { top = rgb(8, 22, 44), bottom = rgb(5, 20, 40), edge = rgb(30, 144, 255), edgeTransparency = 0.5 },
			hovered = {
				top = rgb(14, 34, 64),
				bottom = rgb(6, 22, 46),
				edge = rgb(0, 212, 255),
				edgeTransparency = 0.12,
			},
			active = {
				top = rgb(30, 144, 255),
				bottom = rgb(12, 62, 140),
				edge = rgb(120, 226, 255),
				edgeTransparency = 0,
			},
		},
	},
}

-- Colours for a button style in a state: normal, hovered, active, disabled or rare.
-- Unknown style falls back to primary; unknown state falls back to normal.
function GuiTheme.buttonColors(style, stateName)
	local look = GuiTheme.Look
	local states = look.States
	if stateName == "disabled" then
		local s = states.disabled
		return {
			top = s.fillTop,
			bottom = s.fillBottom,
			edge = s.edge,
			edgeTransparency = s.edgeTransparency,
			label = s.label,
			accent = s.accent,
		}
	end
	if stateName == "rare" then
		local s = states.rare
		return {
			top = s.fillTop,
			bottom = s.fillBottom,
			edge = s.edge,
			edgeTransparency = s.edgeTransparency,
			label = s.label,
			accent = s.accent,
		}
	end
	local styles = look.ButtonStyles
	local entry = styles[style] or styles.primary
	local c = entry[stateName] or entry.normal
	return {
		top = c.top,
		bottom = c.bottom,
		edge = c.edge,
		edgeTransparency = c.edgeTransparency,
		label = states.normal.label,
		accent = c.edge,
	}
end

-- Look state colours for a card, chip or row (normal, hovered, active, disabled, rare).
function GuiTheme.stateColors(stateName)
	local states = GuiTheme.Look.States
	return states[stateName] or states.normal
end

-- Type sizes in design pixels for phone (390 wide) and tablet (virtualW >= 800) canvases.
GuiTheme.Type = {
	Phone = {
		PanelTitle = 18,
		PanelSubtitle = 13,
		SectionTitle = 13,
		Button = 15,
		ButtonSmall = 13,
		Body = 15,
		BodySmall = 13,
		Caption = 13,
		ChipValue = 18,
		CardTitle = 13,
		Rarity = 13,
		Toast = 15,
	},
	Tablet = {
		PanelTitle = 20,
		PanelSubtitle = 15,
		SectionTitle = 13,
		Button = 16,
		ButtonSmall = 13,
		Body = 16,
		BodySmall = 14,
		Caption = 13,
		ChipValue = 20,
		CardTitle = 15,
		Rarity = 13,
		Toast = 15,
	},
}

-- Look up a type role for phone or tablet. Unknown roles fall back to Body.
function GuiTheme.typeSize(role, isTablet)
	local group = if isTablet == true then GuiTheme.Type.Tablet else GuiTheme.Type.Phone
	return group[role] or group.Body
end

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
	Heading = { family = "rbxasset://fonts/families/Montserrat.json", weight = "SemiBold" },
	Body = { family = "rbxasset://fonts/families/Montserrat.json", weight = "Medium" },
	BodyBold = { family = "rbxasset://fonts/families/Montserrat.json", weight = "SemiBold" },
	BodyMedium = { family = "rbxasset://fonts/families/Montserrat.json", weight = "Medium" },
}

-- Text sizes in design pixels (the 390 px wide phone canvas is rendered 1:1 on a 390x844 phone).
GuiTheme.Text = {
	PanelTitle = 18,
	Title = 18,
	Button = 15,
	ButtonSmall = 13,
	Body = 15,
	BodySmall = 13,
	Hint = 13,
	ChipLabel = 13,
	ChipValue = 18,
	CardTitle = 13,
	CardInfo = 13,
	Rarity = 13,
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
	Corner = 4, -- big glass panels (sharp system-window corner)
	CornerSmall = 3, -- buttons and cards
	CornerTiny = 2, -- inner tiles and bars
	Hairline = 1.5, -- cyan stroke thickness
	TopBarY = 44,
	TopBarHeight = 60,
	ActionsY = 110,
	ActionHeight = 50,
	ActionGap = 6,
	ActionCols = 4,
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
	ViewportHeight = 96,
	CardHeight = 240,
	TileHeight = 112,
	PreviewHeight = 296,
	PreviewViewport = 196,
	DetailViewerMin = 120,
	DetailViewerMax = 196,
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
	-- 0.117.0 First 30 seconds stage 4: BEST tag and plain summary line on the pack panel.
	BestTagWidth = 50,
	BestTagHeight = 20,
	SummaryHeight = 18,
	SummaryTextSize = 13,
}

-- First-session help and goal card (design pixels on the 390 px canvas).
-- 0.115.0 First 30 seconds stage 2: the guide card is full width under the top bar (366 px,
-- 12 px side margins) with 16 px step text; the toast sits under it at 15 px. The goal card
-- stays in the band below the utility row after the guide ends.
GuiTheme.FirstHelp = {
	GuideY = 110,
	GuideWidth = 366,
	GuideHeight = 100,
	GuidePad = 12,
	GuideTextY = 28,
	GuideTextHeight = 54,
	GuideTextSize = 16,
	ToastTextSize = 15,
	SkipWidth = 76,
	ArrowSize = 34,
	GoalY = 270,
	-- 0.118.0 First 30 seconds stages 1 and 2 (docs/MIN2TO12_V118.md): owner decision raises the
	-- goal title and detail to 15 design px and the goal card to 72 high so it reads on a
	-- 320-wide phone.
	GoalHeight = 72,
	GoalBarY = 56,
	GoalBarHeight = 8,
	GoalTitleSize = 15,
	GoalDetailSize = 15,
	-- 0.118.0 stage 2: zone chapter banner and card (one per gate opening, session only).
	ChapterY = 110,
	ChapterWidth = 366,
	ChapterHeight = 96,
	ChapterBannerSize = 13,
	ChapterTitleSize = 18,
	ChapterLineSize = 14,
	-- 0.116.0 First 30 seconds stage 3: TRY A STEAL offer card (guide and toast sizes unchanged).
	OfferWidth = 366,
	OfferHeight = 184,
	OfferTitleSize = 16,
	OfferTextSize = 15,
	OfferButtonHeight = 44,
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

-- Text width for the pack summary line in real screen pixels, inside the result header.
function GuiTheme.resultSummaryWidth(panelW, tileInset)
	return math.max(80, cleanNumber(panelW) - 32 - cleanNumber(tileInset))
end

-- ===== Number and text formatting =====

-- Number with commas under 10,000 and compact above with carry:
-- 999 -> "999", 1250 -> "1,250", 12400 -> "12.4K", 123456 -> "123K",
-- 999999 -> "1M", 1500000 -> "1.5M", 10000 -> "10K".
local function commasInt(v)
	local res = tostring(v)
	while true do
		local nextRes, count = string.gsub(res, "^(%d+)(%d%d%d)", "%1,%2")
		if count == 0 then
			break
		end
		res = nextRes
	end
	return res
end

local function formatCompactAbs(n)
	if n < 9999.5 then
		return commasInt(math.floor(n + 0.5))
	end
	for _, pair in ipairs({ { 1e12, "T" }, { 1e9, "B" }, { 1e6, "M" }, { 1e3, "K" } }) do
		local div, suf = pair[1], pair[2]
		if n >= div then
			local v = n / div
			if v < 99.95 then
				local r = math.floor(v * 10 + 0.5) / 10
				if r >= 100 then
					return string.format("%d%s", math.floor(r + 0.5), suf)
				end
				local s = string.format("%.1f", r)
				if string.sub(s, -2) == ".0" then
					s = string.sub(s, 1, #s - 2)
				end
				return s .. suf
			end
			local r = math.floor(v + 0.5)
			if r >= 1000 then
				return formatCompactAbs(r * div)
			end
			return tostring(r) .. suf
		end
	end
	return commasInt(math.floor(n + 0.5))
end

function GuiTheme.formatNumber(n)
	n = cleanNumber(n)
	if n < 0 then
		if n > -0.5 then
			return "0"
		end
		return "-" .. formatCompactAbs(-n)
	end
	return formatCompactAbs(n)
end

-- Full number with commas: 50000 -> "50,000".
function GuiTheme.commaNumber(n)
	local v = math.floor(cleanNumber(n))
	local sign = ""
	if v < 0 then
		sign = "-"
		v = -v
	end
	return sign .. commasInt(v)
end

-- Money with a dollar sign: 12400 -> "$12.4K", 999 -> "$999", 0 -> "$0", -50 -> "-$50".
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
	if n <= 0 then
		return "0"
	end
	if n < 9.95 then
		local r = math.floor(n * 10 + 0.5) / 10
		local txt = string.format("%.1f", r)
		if string.sub(txt, -2) == ".0" then
			return string.sub(txt, 1, #txt - 2)
		end
		return txt
	end
	return GuiTheme.formatNumber(n)
end

-- Multiplier: 1.5 -> "×1.5", 1.25 -> "×1.25", 2 -> "×2.0".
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
	return "×" .. s
end

-- Countdown text: "12m 30s" or "1h 5m" (seconds are dropped from an hour and up).
function GuiTheme.formatTime(sec)
	sec = math.max(0, math.floor(cleanNumber(sec)))
	local h = math.floor(sec / 3600)
	local m = math.floor((sec % 3600) / 60)
	local s = sec % 60
	if h > 0 then
		return h .. "h " .. m .. "m"
	end
	return m .. "m " .. s .. "s"
end

-- Payback countdown used by the helper rows: 1000 -> "16:40", 3661 -> "1:01:01".
function GuiTheme.formatPayback(sec)
	sec = math.max(0, math.floor(cleanNumber(sec)))
	local h = math.floor(sec / 3600)
	local m = math.floor((sec % 3600) / 60)
	local s = sec % 60
	if h > 0 then
		return string.format("%d:%02d:%02d", h, m, s)
	end
	return string.format("%d:%02d", m, s)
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

-- ===== V81 panel art (0.81.0) =====
-- Image assets live in assets/ui_v81/ (9-slice PNG frames at 2x plus a 24-icon set, each under 60 KB).
-- Reference sheet: promo/uip_art_v81/00_reference_sheet.png. Every number below matches that sheet and
-- devtools/uiv81/make_uiv81_art.py. The palette stays navy glass (#051428 to #0a1932, cyan #00d4ff,
-- blue #1e90ff). Assets upload to Roblox group 5809182; put the returned ids in Art.AssetIds.
-- ImageUrl(name) returns an empty string while an id is 0, so HudClient can keep its vector fallback.
GuiTheme.Art = {
	Version = "0.81.0",
	AssetDir = "assets/ui_v81",
	AssetScale = 2, -- every PNG is drawn at 2x design pixels
	GroupId = "5809182",
	Colors = {
		glassDeep = "#051428",
		glassMid = "#0a1932",
		cardTop = "#0e2240",
		cardBottom = "#07182f",
		well = "#04101f",
		line = "#1d3a63",
		cyan = "#00d4ff",
		cyanSoft = "#78e2ff",
		blue = "#1e90ff",
		blueDeep = "#0c3e8c",
		purple = "#a855f7",
		gold = "#ffc95c",
		green = "#54e6a0",
		red = "#ff465a",
		textHi = "#f0f8ff",
		text = "#dbe9fb",
		muted = "#9db4d4",
		disabled = "#8c9cb8",
	},
	Radius = { panel = 16, card = 12, button = 10, chip = 8, well = 12, toggle = 14 },
	Border = { panel = 1.5, card = 1.0, button = 1.5, hairline = 1.5, highlight = 1.0 },
	Glow = { width = 8, alpha = 0.12, topHighlight = 0.30, bottomShadow = 0.28 },
	Spacing = { 4, 8, 12, 16, 20, 24 },
	Layout = {
		panelX = 12,
		panelY = 44,
		panelW = 366,
		panelH = 696,
		panelPad = 16,
		rowGap = 8,
		sectionGap = 16,
		headerHeight = 60,
		rowHeight = 68,
		rowPadX = 12,
		buttonHeight = 48,
		tapMin = 44,
	},
	Icon = { grid = 24, stroke = 2, display = 20, tile = 36, accentWidth = 3 },
	Type = { display = 30, title = 18, body = 15, label = 13, hint = 13, min = 13 },
	-- Roblox image ids from the group 5809182 upload (stage-art upload ledger). 0 = not uploaded yet.
	AssetIds = {
		panel_frame = 106501818389398,
		panel_header = 118219279798303,
		list_item = 92946751350197,
		list_item_selected = 92745400002822,
		list_item_locked = 135726075856326,
		button_primary = 139051218510019,
		button_primary_pressed = 130058408742741,
		button_secondary = 79277451214922,
		button_secondary_pressed = 118101312341622,
		button_disabled = 108642804867563,
		tab_normal = 119657393129084,
		tab_active = 90642564382354,
		inset_well = 92654955304479,
		empty_well = 137482746625628,
		chip = 70700707674195,
		bar_track = 137999201699638,
		bar_fill = 109098640977058,
		toggle_off = 84206718443446,
		toggle_on = 117142428703002,
		accent_bar = 100011380704342,
		scrollbar_thumb = 96757154383400,
		pack = 124391523494722,
		units = 106551017784868,
		shop = 81849665767609,
		rebirth = 109677187316994,
		settings = 120375426210450,
		daily = 130539498344610,
		ranks = 138791777518135,
		close = 71165872154391,
		chevron = 86719988321767,
		lock = 107342729390171,
		check = 136167932467505,
		plus = 118202945328112,
		eye = 102190442283244,
		coin = 89062747327246,
		speed = 139013606115147,
		info = 128332209697580,
		star = 137323640368826,
		bag = 130206755869723,
		cardlist = 105969569955608,
		trails = 133627426659638,
		summon = 112555184148695,
		music = 81793994311533,
		effects = 137340564613397,
		ambience = 84828917938060,
	},
	-- 9-slice PNG frames: file name, nominal size in design px, slice margin in design px.
	Slices = {
		panel_frame = {
			file = "panel_frame.png",
			w = 64,
			h = 64,
			slice = 16,
			note = "Panel glass frame: navy gradient, inner cyan glow, 1.5 px cyan edge, radius 16",
		},
		panel_header = {
			file = "panel_header.png",
			w = 64,
			h = 40,
			slice = 16,
			note = "Panel header band: lighter navy, bottom cyan hairline, top corners radius 16",
		},
		list_item = { file = "list_item.png", w = 40, h = 40, slice = 12, note = "Scroll list row, normal state" },
		list_item_selected = {
			file = "list_item_selected.png",
			w = 40,
			h = 40,
			slice = 12,
			note = "Scroll list row, selected state (cyan edge 88%, stronger inner glow)",
		},
		list_item_locked = {
			file = "list_item_locked.png",
			w = 40,
			h = 40,
			slice = 12,
			note = "Scroll list row, locked state (slate fill, no glow)",
		},
		button_primary = { file = "button_primary.png", w = 40, h = 40, slice = 10, note = "Primary button, normal" },
		button_primary_pressed = {
			file = "button_primary_pressed.png",
			w = 40,
			h = 40,
			slice = 10,
			note = "Primary button, pressed",
		},
		button_secondary = {
			file = "button_secondary.png",
			w = 40,
			h = 40,
			slice = 10,
			note = "Secondary glass button, normal",
		},
		button_secondary_pressed = {
			file = "button_secondary_pressed.png",
			w = 40,
			h = 40,
			slice = 10,
			note = "Secondary glass button, pressed",
		},
		button_disabled = { file = "button_disabled.png", w = 40, h = 40, slice = 10, note = "Button, disabled" },
		tab_normal = { file = "tab_normal.png", w = 40, h = 36, slice = 10, note = "Tab, normal" },
		tab_active = { file = "tab_active.png", w = 40, h = 36, slice = 10, note = "Tab, active (cyan edge and glow)" },
		inset_well = {
			file = "inset_well.png",
			w = 32,
			h = 32,
			slice = 10,
			note = "Inset well for stat boxes and scroll wells",
		},
		empty_well = { file = "empty_well.png", w = 32, h = 32, slice = 10, note = "Empty-state well" },
		chip = { file = "chip.png", w = 24, h = 24, slice = 8, note = "Chip, tag and icon tile" },
		bar_track = { file = "bar_track.png", w = 24, h = 12, slice = 6, note = "Progress bar track" },
		bar_fill = { file = "bar_fill.png", w = 24, h = 12, slice = 6, note = "Progress bar fill (cyan to blue)" },
		toggle_off = { file = "toggle_off.png", w = 48, h = 28, slice = 14, note = "Toggle, off" },
		toggle_on = { file = "toggle_on.png", w = 48, h = 28, slice = 14, note = "Toggle, on" },
		accent_bar = {
			file = "accent_bar.png",
			w = 12,
			h = 24,
			slice = 4,
			note = "Selected row accent bar (cyan to blue)",
		},
		scrollbar_thumb = { file = "scrollbar_thumb.png", w = 12, h = 24, slice = 6, note = "Scrollbar thumb" },
	},
	-- Icon PNGs: 24 px grid, 2 px stroke, white, tinted with ImageColor3.
	Icons = {
		pack = { file = "pack.png", w = 24, h = 24, ratio = 1.0 },
		units = { file = "units.png", w = 24, h = 24, ratio = 1.0 },
		shop = { file = "shop.png", w = 24, h = 24, ratio = 1.0 },
		rebirth = { file = "rebirth.png", w = 24, h = 24, ratio = 1.0 },
		settings = { file = "settings.png", w = 24, h = 24, ratio = 1.0 },
		daily = { file = "daily.png", w = 24, h = 24, ratio = 1.0 },
		ranks = { file = "ranks.png", w = 24, h = 24, ratio = 1.0 },
		close = { file = "close.png", w = 24, h = 24, ratio = 1.0 },
		chevron = { file = "chevron.png", w = 24, h = 24, ratio = 1.0 },
		lock = { file = "lock.png", w = 24, h = 24, ratio = 1.0 },
		check = { file = "check.png", w = 24, h = 24, ratio = 1.0 },
		plus = { file = "plus.png", w = 24, h = 24, ratio = 1.0 },
		eye = { file = "eye.png", w = 24, h = 24, ratio = 1.0 },
		coin = { file = "coin.png", w = 24, h = 24, ratio = 1.0 },
		speed = { file = "speed.png", w = 24, h = 24, ratio = 1.0 },
		info = { file = "info.png", w = 24, h = 24, ratio = 1.0 },
		star = { file = "star.png", w = 24, h = 24, ratio = 1.0 },
		bag = { file = "bag.png", w = 24, h = 24, ratio = 1.0 },
		cardlist = { file = "cardlist.png", w = 24, h = 24, ratio = 1.0 },
		trails = { file = "trails.png", w = 24, h = 24, ratio = 1.0 },
		summon = { file = "summon.png", w = 24, h = 24, ratio = 1.0 },
		music = { file = "music.png", w = 24, h = 24, ratio = 1.0 },
		effects = { file = "effects.png", w = 24, h = 24, ratio = 1.0 },
		ambience = { file = "ambience.png", w = 24, h = 24, ratio = 1.0 },
	},
	-- Six panels at 390x844. Every panel names its frame assets, header icon, row states, empty well and buttons.
	Panels = {
		units = {
			title = "Units",
			icon = "units",
			frame = "panel_frame",
			header = "panel_header",
			list = "list_item",
			selected = "list_item_selected",
			locked = "list_item_locked",
			empty = "empty_well",
			button = "button_secondary",
			buttonAlt = "button_secondary",
			states = "header, scroll list item, selected, locked, empty",
		},
		shop = {
			title = "Shop and packs",
			icon = "shop",
			frame = "panel_frame",
			header = "panel_header",
			list = "list_item",
			selected = "list_item_selected",
			locked = "list_item_locked",
			empty = "empty_well",
			button = "button_primary",
			buttonAlt = "tab_normal",
			states = "header, tabs, scroll list item, selected, locked, empty",
		},
		rebirth = {
			title = "Rebirth",
			icon = "rebirth",
			frame = "panel_frame",
			header = "panel_header",
			list = "list_item",
			selected = "list_item_selected",
			locked = "list_item_locked",
			empty = "empty_well",
			button = "button_primary",
			buttonAlt = "inset_well",
			states = "header, stat well, scroll list item, selected, locked, empty",
		},
		settings = {
			title = "Settings",
			icon = "settings",
			frame = "panel_frame",
			header = "panel_header",
			list = "list_item",
			selected = "list_item_selected",
			locked = "list_item_locked",
			empty = "empty_well",
			button = "button_secondary",
			buttonAlt = "toggle_on",
			states = "header, scroll list item, selected, toggles, locked, empty",
		},
		daily = {
			title = "Daily goals",
			icon = "daily",
			frame = "panel_frame",
			header = "panel_header",
			list = "list_item",
			selected = "list_item_selected",
			locked = "list_item_locked",
			empty = "empty_well",
			button = "button_primary",
			buttonAlt = "button_primary",
			states = "header, scroll list item, selected, locked, empty",
		},
		leaderboard = {
			title = "Leaderboard",
			icon = "ranks",
			frame = "panel_frame",
			header = "panel_header",
			list = "list_item",
			selected = "list_item_selected",
			locked = "list_item_locked",
			empty = "empty_well",
			button = "button_secondary",
			buttonAlt = "list_item",
			states = "header, scroll list item, selected, locked, empty",
		},
	},
	-- Every image the six panels draw (name, kind, size in design px, ratio). Icons are 1:1; 9-slices stretch.
	Uses = {
		{ panel = "units", name = "accent_bar", kind = "9slice", w = 4, h = 44, ratio = false },
		{ panel = "rebirth", name = "bar_fill", kind = "9slice", w = 300, h = 8, ratio = false },
		{ panel = "rebirth", name = "bar_track", kind = "9slice", w = 300, h = 8, ratio = false },
		{ panel = "shop", name = "button_primary", kind = "9slice", w = 328, h = 48, ratio = false },
		{ panel = "units", name = "button_primary_pressed", kind = "9slice", w = 36, h = 36, ratio = false },
		{ panel = "units", name = "button_secondary", kind = "9slice", w = 44, h = 44, ratio = false },
		{ panel = "units", name = "button_secondary", kind = "9slice", w = 163, h = 48, ratio = false },
		{ panel = "settings", name = "button_secondary", kind = "9slice", w = 328, h = 48, ratio = false },
		{ panel = "units", name = "chip", kind = "9slice", w = 36, h = 36, ratio = false },
		{ panel = "units", name = "chip", kind = "9slice", w = 40, h = 40, ratio = false },
		{ panel = "leaderboard", name = "chip", kind = "9slice", w = 42, h = 22, ratio = false },
		{ panel = "settings", name = "chip", kind = "9slice", w = 44, h = 22, ratio = false },
		{ panel = "shop", name = "chip", kind = "9slice", w = 53, h = 22, ratio = false },
		{ panel = "daily", name = "chip", kind = "9slice", w = 55, h = 22, ratio = false },
		{ panel = "rebirth", name = "chip", kind = "9slice", w = 58, h = 22, ratio = false },
		{ panel = "units", name = "chip", kind = "9slice", w = 62, h = 22, ratio = false },
		{ panel = "units", name = "chip", kind = "9slice", w = 97, h = 22, ratio = false },
		{ panel = "units", name = "empty_well", kind = "9slice", w = 328, h = 282, ratio = false },
		{ panel = "rebirth", name = "inset_well", kind = "9slice", w = 328, h = 96, ratio = false },
		{ panel = "units", name = "list_item", kind = "9slice", w = 328, h = 60, ratio = false },
		{ panel = "units", name = "list_item_locked", kind = "9slice", w = 328, h = 60, ratio = false },
		{ panel = "units", name = "list_item_selected", kind = "9slice", w = 328, h = 60, ratio = false },
		{ panel = "units", name = "panel_frame", kind = "9slice", w = 366, h = 696, ratio = false },
		{ panel = "units", name = "panel_header", kind = "9slice", w = 366, h = 60, ratio = false },
		{ panel = "units", name = "scrollbar_thumb", kind = "9slice", w = 4, h = 84, ratio = false },
		{ panel = "shop", name = "tab_active", kind = "9slice", w = 104, h = 40, ratio = false },
		{ panel = "shop", name = "tab_normal", kind = "9slice", w = 104, h = 40, ratio = false },
		{ panel = "settings", name = "toggle_off", kind = "9slice", w = 48, h = 28, ratio = false },
		{ panel = "settings", name = "toggle_on", kind = "9slice", w = 48, h = 28, ratio = false },
		{ panel = "settings", name = "ambience", kind = "icon", w = 20, h = 20, ratio = 1.0 },
		{ panel = "rebirth", name = "check", kind = "icon", w = 20, h = 20, ratio = 1.0 },
		{ panel = "daily", name = "check", kind = "icon", w = 22, h = 22, ratio = 1.0 },
		{ panel = "units", name = "chevron", kind = "icon", w = 16, h = 16, ratio = 1.0 },
		{ panel = "units", name = "close", kind = "icon", w = 18, h = 18, ratio = 1.0 },
		{ panel = "units", name = "coin", kind = "icon", w = 18, h = 18, ratio = 1.0 },
		{ panel = "daily", name = "daily", kind = "icon", w = 20, h = 20, ratio = 1.0 },
		{ panel = "settings", name = "effects", kind = "icon", w = 20, h = 20, ratio = 1.0 },
		{ panel = "units", name = "eye", kind = "icon", w = 18, h = 18, ratio = 1.0 },
		{ panel = "units", name = "eye", kind = "icon", w = 20, h = 20, ratio = 1.0 },
		{ panel = "settings", name = "info", kind = "icon", w = 18, h = 18, ratio = 1.0 },
		{ panel = "units", name = "lock", kind = "icon", w = 18, h = 18, ratio = 1.0 },
		{ panel = "units", name = "lock", kind = "icon", w = 20, h = 20, ratio = 1.0 },
		{ panel = "settings", name = "music", kind = "icon", w = 20, h = 20, ratio = 1.0 },
		{ panel = "shop", name = "pack", kind = "icon", w = 18, h = 18, ratio = 1.0 },
		{ panel = "shop", name = "pack", kind = "icon", w = 20, h = 20, ratio = 1.0 },
		{ panel = "shop", name = "pack", kind = "icon", w = 22, h = 22, ratio = 1.0 },
		{ panel = "leaderboard", name = "ranks", kind = "icon", w = 20, h = 20, ratio = 1.0 },
		{ panel = "leaderboard", name = "ranks", kind = "icon", w = 22, h = 22, ratio = 1.0 },
		{ panel = "rebirth", name = "rebirth", kind = "icon", w = 18, h = 18, ratio = 1.0 },
		{ panel = "rebirth", name = "rebirth", kind = "icon", w = 20, h = 20, ratio = 1.0 },
		{ panel = "rebirth", name = "rebirth", kind = "icon", w = 22, h = 22, ratio = 1.0 },
		{ panel = "settings", name = "settings", kind = "icon", w = 20, h = 20, ratio = 1.0 },
		{ panel = "settings", name = "settings", kind = "icon", w = 22, h = 22, ratio = 1.0 },
		{ panel = "shop", name = "shop", kind = "icon", w = 20, h = 20, ratio = 1.0 },
		{ panel = "units", name = "star", kind = "icon", w = 20, h = 20, ratio = 1.0 },
		{ panel = "units", name = "units", kind = "icon", w = 20, h = 20, ratio = 1.0 },
		{ panel = "units", name = "units", kind = "icon", w = 22, h = 22, ratio = 1.0 },
	},
}

-- Roblox image URL for an asset stem, or an empty string when its id has not been set yet.
function GuiTheme.imageUrl(name)
	local id = GuiTheme.Art.AssetIds[name]
	if type(id) ~= "number" or id <= 0 then
		return ""
	end
	return "rbxassetid://" .. tostring(math.floor(id))
end

-- 9-slice description for a frame: file, nominal size, slice margin and the SliceCenter numbers.
-- HudClient turns these into a ScaleType.Slice ImageLabel: SliceCenter = Rect.new(slice*2, slice*2, w*2 - slice*2, h*2 - slice*2).
function GuiTheme.slice(name)
	local s = GuiTheme.Art.Slices[name]
	if s == nil then
		return nil
	end
	local px = s.slice * GuiTheme.Art.AssetScale
	return {
		file = s.file,
		url = GuiTheme.imageUrl(name),
		slice = px,
		center = { px, px, s.w * GuiTheme.Art.AssetScale - px, s.h * GuiTheme.Art.AssetScale - px },
	}
end

-- Panel art map for one of the six V81 panels, or nil.
function GuiTheme.panelArt(kind)
	return GuiTheme.Art.Panels[kind]
end

-- ===== V81 wiring map (0.81.0) =====
-- Role -> asset name for the wired HudClient. Every name here exists in Art.Slices or Art.Icons above.
-- HudClient never writes a raw image id: it calls GuiTheme.imageUrl / GuiTheme.slice / GuiTheme.panelArt.
GuiTheme.Art.Wire = {
	Frame = {
		panel = "panel_frame",
		header = "panel_header",
		well = "inset_well",
		empty = "empty_well",
		chip = "chip",
		accent = "accent_bar",
		scrollbar = "scrollbar_thumb",
	},
	Row = {
		normal = "list_item",
		selected = "list_item_selected",
		locked = "list_item_locked",
	},
	Button = {
		primary = { normal = "button_primary", pressed = "button_primary_pressed", disabled = "button_disabled" },
		secondary = { normal = "button_secondary", pressed = "button_secondary_pressed", disabled = "button_disabled" },
		tab = { normal = "tab_normal", active = "tab_active", disabled = "button_disabled" },
		toggle = { on = "toggle_on", off = "toggle_off" },
	},
	Bars = {
		track = "bar_track",
		fill = "bar_fill",
	},
	-- Header icon per panel kind: the six V81 panel maps (Art.Panels) first, then the other panel kinds.
	PanelIcon = {
		pack = "pack",
		shop = "shop",
		index = "cardlist",
		units = "units",
		inv = "bag",
		rebirth = "rebirth",
		helpers = "star",
		treadmill = "speed",
		upgrades = "plus",
		settings = "settings",
		daily = "daily",
		leaderboard = "ranks",
		trails = "trails",
		summons = "summon",
	},
	Icons = {
		units = "units",
		pack = "pack",
		shop = "shop",
		rebirth = "rebirth",
		settings = "settings",
		daily = "daily",
		ranks = "ranks",
		close = "close",
		chevron = "chevron",
		lock = "lock",
		check = "check",
		plus = "plus",
		eye = "eye",
		coin = "coin",
		speed = "speed",
		info = "info",
		star = "star",
		bag = "bag",
		cardlist = "cardlist",
		trails = "trails",
		summon = "summon",
		music = "music",
		effects = "effects",
		ambience = "ambience",
	},
}

return GuiTheme
