--!strict
-- GuiLayout: pure phone-layout maths for Steal a Manhwa Pack screens.
-- No instances and no Roblox API calls: every function takes numbers or plain rect tables
-- ({ x, y, w, h } in screen pixels) and returns numbers or rects, so Lune tests can load it.
-- GuiTheme keeps the design numbers; GuiLayout keeps content on screen around Roblox's own
-- UI (top bar, jump button) and keeps touch targets at 44 px or more after the HUD UIScale.
--
-- Lives in the place as ReplicatedStorage.GuiLayout (source: devtools/layout/ReplicatedStorage.GuiLayout.luau).
-- HudClient requires it for panel placement above the jump button and 44 px touch targets.

export type Rect = {
	x: number,
	y: number,
	w: number,
	h: number,
}

export type Insets = {
	top: number?,
	right: number?,
	bottom: number?,
	left: number?,
}

export type JumpSpec = {
	size: number?,
	marginRight: number?,
	marginBottom: number?,
}

local GuiLayout = {}

-- Owner targets (docs/PHONE_LAYOUT.md; docs/ROBLOX_PLAYBOOK.md UI-3 safe areas and UI-4 touch):
-- Roblox top bar about 36 px, jump button about a 70 px circle at the bottom right,
-- touch targets at least 44 px wide and tall, text at least 12 px.
GuiLayout.MIN_TOUCH = 44
GuiLayout.MIN_TEXT = 13
GuiLayout.TOP_BAR = 36
GuiLayout.JUMP_SIZE = 70
GuiLayout.JUMP_MARGIN_RIGHT = 16
GuiLayout.JUMP_MARGIN_BOTTOM = 24

local function cleanNumber(value: unknown, fallback: number): number
	local n = tonumber(value)
	if n == nil or n ~= n or n == math.huge or n == -math.huge then
		return fallback
	end
	return n
end

local function nonNegative(value: unknown, fallback: number): number
	return math.max(0, cleanNumber(value, fallback))
end

-- Safe rectangle of the screen that game UI may use, in screen pixels. The Roblox top bar
-- (36 px) is removed from the top by default; left, right and bottom follow the insets passed
-- in (device safe area, or bottom = jump circle + margin when a panel must clear the jump button).
function GuiLayout.safeBounds(viewportW: number, viewportH: number, insets: Insets?): Rect
	local vw = nonNegative(viewportW, 0)
	local vh = nonNegative(viewportH, 0)
	local spec: Insets = insets or {}
	local top = nonNegative(spec.top, GuiLayout.TOP_BAR)
	local right = nonNegative(spec.right, 0)
	local bottom = nonNegative(spec.bottom, 0)
	local left = nonNegative(spec.left, 0)
	local x = math.min(left, vw)
	local y = math.min(top, vh)
	return {
		x = x,
		y = y,
		w = math.max(0, vw - x - right),
		h = math.max(0, vh - y - bottom),
	}
end

-- Bounding square of the Roblox jump button: a 70 px circle in the bottom-right corner,
-- 16 px from the right edge and 24 px from the bottom edge by default. Always inside the screen.
function GuiLayout.jumpZone(viewportW: number, viewportH: number, spec: JumpSpec?): Rect
	local vw = nonNegative(viewportW, 0)
	local vh = nonNegative(viewportH, 0)
	local jump: JumpSpec = spec or {}
	local size = nonNegative(jump.size, GuiLayout.JUMP_SIZE)
	local marginRight = nonNegative(jump.marginRight, GuiLayout.JUMP_MARGIN_RIGHT)
	local marginBottom = nonNegative(jump.marginBottom, GuiLayout.JUMP_MARGIN_BOTTOM)
	local side = math.min(size, vw, vh)
	return {
		x = math.max(0, vw - marginRight - side),
		y = math.max(0, vh - marginBottom - side),
		w = side,
		h = side,
	}
end

-- True when two rects share more than an edge. A positive gap means they must be at least
-- that many pixels apart. Touching edges do not count as an overlap.
function GuiLayout.overlaps(a: Rect, b: Rect, gap: number?): boolean
	local pad = math.max(0, cleanNumber(gap, 0))
	return a.x < b.x + b.w + pad and b.x < a.x + a.w + pad and a.y < b.y + b.h + pad and b.y < a.y + a.h + pad
end

-- True when `rect` sits completely inside `bounds` (with an optional pixel tolerance).
function GuiLayout.contains(bounds: Rect, rect: Rect, tolerance: number?): boolean
	local eps = math.max(0, cleanNumber(tolerance, 0))
	return rect.w >= 0
		and rect.h >= 0
		and rect.x >= bounds.x - eps
		and rect.y >= bounds.y - eps
		and rect.x + rect.w <= bounds.x + bounds.w + eps
		and rect.y + rect.h <= bounds.y + bounds.h + eps
end

-- Smallest design size whose on-screen size is at least `minimum` pixels (44 by default) after
-- the HUD UIScale is applied. Never shrinks a target that is already big enough.
function GuiLayout.touchTargetSize(designSize: number, uiScale: number, minimum: number?): number
	local design = nonNegative(designSize, 0)
	local scale = cleanNumber(uiScale, 1)
	if scale <= 0 then
		scale = 1
	end
	local floorPx = nonNegative(minimum, GuiLayout.MIN_TOUCH)
	if floorPx <= 0 then
		floorPx = GuiLayout.MIN_TOUCH
	end
	return math.max(design, floorPx / scale)
end

-- Move and, if needed, shrink a panel rect so it sits completely inside `bounds`.
function GuiLayout.clampPanel(panel: Rect, bounds: Rect): Rect
	local bw = math.max(0, cleanNumber(bounds.w, 0))
	local bh = math.max(0, cleanNumber(bounds.h, 0))
	local w = math.min(math.max(0, cleanNumber(panel.w, 0)), bw)
	local h = math.min(math.max(0, cleanNumber(panel.h, 0)), bh)
	local minX = cleanNumber(bounds.x, 0)
	local minY = cleanNumber(bounds.y, 0)
	return {
		x = math.clamp(cleanNumber(panel.x, 0), minX, minX + bw - w),
		y = math.clamp(cleanNumber(panel.y, 0), minY, minY + bh - h),
		w = w,
		h = h,
	}
end

-- Centered panel inside `bounds`, shrunk if needed and clamped with clampPanel.
function GuiLayout.centerPanel(panelW: number, panelH: number, bounds: Rect): Rect
	local bw = math.max(0, cleanNumber(bounds.w, 0))
	local bh = math.max(0, cleanNumber(bounds.h, 0))
	local w = math.min(nonNegative(panelW, 0), bw)
	local h = math.min(nonNegative(panelH, 0), bh)
	local bx = cleanNumber(bounds.x, 0)
	local by = cleanNumber(bounds.y, 0)
	return GuiLayout.clampPanel({ x = bx + (bw - w) / 2, y = by + (bh - h) / 2, w = w, h = h }, bounds)
end

-- Width for a fixed-pixel world sign (billboard) so it never hangs off a narrow phone.
function GuiLayout.worldSignWidth(viewportW: number, fixedWidth: number, margin: number?): number
	local vw = nonNegative(viewportW, 0)
	local edge = nonNegative(margin, 12)
	return math.max(0, math.min(nonNegative(fixedWidth, 0), vw - edge * 2))
end

-- ===== HUD layout for portrait and small landscape phones =====
-- Returns design-pixel sizes and positions for the HUD rows at a viewport, plus the scale used.
-- The eight action buttons use a 4 x 2 grid on every screen so the HUD column stays narrow enough
-- for the toast, hatch ring and hints beside it on small landscape phones.
function GuiLayout.hudLayout(
	viewportW: number,
	viewportH: number
): {
	scale: number,
	compact: boolean,
	width: number,
	hudRight: number,
	actionW: number,
	topBarY: number,
	topBarH: number,
	actionsY: number,
	actionH: number,
	actionCols: number,
	actionRows: number,
	actionsH: number,
	utilityY: number,
	utilH: number,
	slowSwitchH: number,
	hudBottom: number,
	goalY: number,
}
	local vw = nonNegative(viewportW, 0)
	local vh = nonNegative(viewportH, 0)
	local s = math.clamp(math.min(vw / 390, vh / 620), 0.1, 1.35)
	local compact = vw > vh and vh <= 500
	local topBarY = math.max(44, math.ceil((GuiLayout.TOP_BAR + 8) / s))
	local topBarH = math.max(60, math.ceil(GuiLayout.touchTargetSize(32, s)) + 10)
	local actionH = math.ceil(GuiLayout.touchTargetSize(50, s))
	local actionCols = 4
	local actionRows = 2
	-- The phone canvas is 390 design px wide; 4 columns keep every action cell >= 44 px after UIScale
	-- and leave the centre gap free for the toast, hatch ring and hints in landscape.
	local margin = 12
	local gap = 6
	local width = 390
	local actionW = math.floor((width - margin * 2 - gap * (actionCols - 1)) / actionCols)
	local actionsY = topBarY + topBarH + 6
	local actionsH = actionH * actionRows + gap * (actionRows - 1)
	local utilH = math.ceil(GuiLayout.touchTargetSize(38, s))
	local utilityY = actionsY + actionsH + 6
	local slowSwitchH = math.ceil(GuiLayout.touchTargetSize(26, s))
	return {
		scale = s,
		compact = compact,
		width = width,
		hudRight = width * s,
		actionW = actionW,
		topBarY = topBarY,
		topBarH = topBarH,
		actionsY = actionsY,
		actionH = actionH,
		actionCols = actionCols,
		actionRows = actionRows,
		actionsH = actionsH,
		utilityY = utilityY,
		utilH = utilH,
		slowSwitchH = slowSwitchH,
		hudBottom = utilityY + utilH,
		goalY = utilityY + utilH + 6,
	}
end

-- Screen rects for the raw touch buttons: PULL, TRAIN and the three movement buttons.
-- The movement row sits below PULL/TRAIN, in the band above the jump button, on every screen.
-- That keeps it off the HUD rows, the hatch prompts and the left thumbstick area.
function GuiLayout.rawControlRects(
	viewportW: number,
	viewportH: number
): {
	pull: Rect,
	train: Rect,
	sprint: Rect,
	slide: Rect,
	dodge: Rect,
}
	local vw = nonNegative(viewportW, 0)
	local vh = nonNegative(viewportH, 0)
	local pull = { x = vw - 14 - 88, y = vh - 176 - 88, w = 88, h = 88 }
	local train = { x = vw - 110 - 88, y = vh - 176 - 88, w = 88, h = 88 }
	local jump = GuiLayout.jumpZone(vw, vh)
	local moveAboveY = vh - 272 - 68
	local moveBelowY = pull.y + pull.h + 8
	local moveY = moveAboveY
	if moveBelowY >= GuiLayout.TOP_BAR and moveBelowY + 68 <= jump.y then
		moveY = moveBelowY
	end
	return {
		pull = pull,
		train = train,
		sprint = { x = vw - 14 - 68, y = moveY, w = 68, h = 68 },
		slide = { x = vw - 88 - 68, y = moveY, w = 68, h = 68 },
		dodge = { x = vw - 162 - 68, y = moveY, w = 68, h = 68 },
	}
end

-- Screen rect for the HUD toast: above PULL/TRAIN on portrait, or in the free centre gap
-- between the HUD column and the raw buttons on a short landscape screen.
-- 0.115.0 First 30 seconds stage 2: the result is kept clear of the goal card, so the two never
-- overlap on any screen (for example the 320 x 568 phone).
function GuiLayout.toastAbovePull(
	viewportW: number,
	viewportH: number,
	designW: number,
	designH: number,
	uiScale: number,
	gap: number?
): Rect
	local vw = nonNegative(viewportW, 0)
	local vh = nonNegative(viewportH, 0)
	local scale = math.max(0.01, cleanNumber(uiScale, 1))
	local layout = GuiLayout.hudLayout(vw, vh)
	local w = math.min(nonNegative(designW, 0), math.max(0, vw - 24 * scale))
	local h = nonNegative(designH, 0) * scale
	local clearance = nonNegative(gap, 8)
	local pullTop = vh - 176 - 88
	local topBarBottom = (layout.topBarY + layout.topBarH) * layout.scale
	local roomForPortrait = pullTop - topBarBottom >= h + clearance + 8
	local result: Rect
	if roomForPortrait then
		local y = math.max(GuiLayout.TOP_BAR, pullTop - clearance - h)
		if y < topBarBottom then
			y = topBarBottom + 6
		end
		result = { x = (vw - w) / 2, y = y, w = w, h = h }
	else
		local raw = GuiLayout.rawControlRects(vw, vh)
		local hudRight = layout.hudRight
		-- The toast sits in the top band, where only PULL and TRAIN can reach; the movement row is lower.
		local rightLeft = math.min(raw.pull.x, raw.train.x)
		local gapLeft = hudRight + 8
		local gapRight = rightLeft - 8
		local availW = math.max(0, gapRight - gapLeft)
		if availW >= 80 then
			w = math.min(w, availW)
			h = math.max(h, 56 * layout.scale)
			result = { x = gapLeft + (availW - w) / 2, y = topBarBottom + 6, w = w, h = h }
		else
			local x = math.clamp((vw - w) / 2, 12, math.max(12, vw - w - 12))
			result = { x = x, y = topBarBottom + 6, w = w, h = h }
		end
	end
	local goal = GuiLayout.goalCardRect(vw, vh, 366, 72, scale)
	return GuiLayout.keepClearOfGoal(goal, result, 6 * scale, topBarBottom)
end

-- 0.115.0 First 30 seconds stage 2: keep the toast off the goal card. If they overlap, sit the
-- toast just above the goal card when there is room, otherwise just below it.
function GuiLayout.keepClearOfGoal(goal: Rect, toast: Rect, gap: number?, topLimit: number?): Rect
	local pad = math.max(0, cleanNumber(gap, 6))
	if not GuiLayout.overlaps(goal, toast) then
		return toast
	end
	local limit = cleanNumber(topLimit, 0)
	local aboveY = goal.y - pad - toast.h
	if aboveY >= limit then
		return { x = toast.x, y = aboveY, w = toast.w, h = toast.h }
	end
	return { x = toast.x, y = goal.y + goal.h + pad, w = toast.w, h = toast.h }
end

-- 0.115.0 First 30 seconds stage 2: while the guide runs, the toast sits directly under the
-- full-width guide card. Same width and x as the guide card, with a small gap.
function GuiLayout.toastUnderGuide(
	guide: Rect,
	viewportW: number,
	viewportH: number,
	designW: number,
	designH: number,
	uiScale: number,
	gap: number?
): Rect
	local vw = nonNegative(viewportW, 0)
	local vh = nonNegative(viewportH, 0)
	local scale = math.max(0.01, cleanNumber(uiScale, 1))
	local pad = nonNegative(gap, 6)
	local w = math.min(nonNegative(designW, 366) * scale, math.max(0, vw - 24 * scale), guide.w)
	local h = nonNegative(designH, 42) * scale
	local x = guide.x + math.max(0, (guide.w - w) / 2)
	local y = math.min(guide.y + guide.h + pad, math.max(0, vh - h))
	return { x = x, y = y, w = w, h = h }
end

-- Hatch steal ring rect: between the HUD rows above and the PULL/TRAIN band below on portrait,
-- or in the free centre gap on a short landscape screen. Shrinks so it never sits behind the HUD,
-- the raw tap buttons or the jump button.
function GuiLayout.ringRect(viewportW: number, viewportH: number, preferredSize: number?): Rect
	local vw = nonNegative(viewportW, 0)
	local vh = nonNegative(viewportH, 0)
	local layout = GuiLayout.hudLayout(vw, vh)
	local raw = GuiLayout.rawControlRects(vw, vh)
	local jump = GuiLayout.jumpZone(vw, vh)
	local topBarBottom = (layout.topBarY + layout.topBarH) * layout.scale
	local preferred = nonNegative(preferredSize, 124)
	if vw > vh and not layout.compact then
		-- Tablet/desktop landscape: free space between the HUD column and right-side buttons.
		local rightLeft = math.min(raw.pull.x, raw.train.x, raw.sprint.x, raw.slide.x, raw.dodge.x)
		local gapLeft = layout.hudRight + 8
		local gapRight = rightLeft - 8
		local availW = math.max(0, gapRight - gapLeft)
		local top = topBarBottom + 8
		local bottom = math.min(vh - 94, jump.y)
		local availH = math.max(0, bottom - top)
		local size = math.min(preferred, availW, availH, math.max(0, vw - 24))
		return {
			x = gapLeft + math.max(0, (availW - size) / 2),
			y = top + math.max(0, (availH - size) / 2),
			w = size,
			h = size,
		}
	end
	if layout.compact then
		local rightLeft = math.min(raw.pull.x, raw.train.x, raw.sprint.x, raw.slide.x, raw.dodge.x)
		local gapLeft = layout.hudRight + 8
		local gapRight = rightLeft - 8
		local availW = math.max(0, gapRight - gapLeft)
		local top = topBarBottom + 8
		local bottom = vh - 24
		local availH = math.max(0, bottom - top)
		local size = math.min(preferred, availW, availH, math.max(0, vw - 24))
		return {
			x = gapLeft + math.max(0, (availW - size) / 2),
			y = top,
			w = size,
			h = size,
		}
	end
	local top = math.max(topBarBottom, layout.hudBottom * layout.scale) + 8
	local bottom = raw.pull.y - 8
	local available = math.max(0, bottom - top)
	local size = math.min(preferred, available, math.max(0, vw - 24))
	return {
		x = (vw - size) / 2,
		y = top + math.max(0, (available - size) / 2),
		w = size,
		h = size,
	}
end

-- Hatch raw prompt rects (StealHint, PlaceHint, RingRoot) inside the safe screen area at any viewport.
function GuiLayout.promptRects(viewportW: number, viewportH: number): { place: Rect, steal: Rect, ring: Rect }
	local vw = nonNegative(viewportW, 0)
	local vh = nonNegative(viewportH, 0)
	local layout = GuiLayout.hudLayout(vw, vh)
	local raw = GuiLayout.rawControlRects(vw, vh)
	local safe = GuiLayout.safeBounds(vw, vh, { bottom = GuiLayout.JUMP_SIZE + GuiLayout.JUMP_MARGIN_BOTTOM })
	local ring = GuiLayout.ringRect(vw, vh)
	local topBarBottom = (layout.topBarY + layout.topBarH) * layout.scale
	local width = GuiLayout.worldSignWidth(vw, 340, 12)
	if vw > vh then
		-- Landscape: keep hints in the centre gap under the ring, clear of the HUD column and raw buttons.
		local hudRight = layout.hudRight
		local rightLeft = math.min(raw.pull.x, raw.train.x, raw.sprint.x, raw.slide.x, raw.dodge.x)
		local gapLeft = hudRight + 8
		local gapRight = rightLeft - 8
		local gapW = math.max(40, gapRight - gapLeft)
		local hintW = math.min(width, gapW)
		local hintX = math.max(12, math.min(vw - hintW - 12, gapLeft + (gapW - hintW) / 2))
		local stealH = 36
		local placeH = 52
		local stealY = math.min(ring.y + ring.h + 6, math.max(topBarBottom, vh - 24 - stealH))
		local placeY = math.min(stealY + stealH + 4, math.max(topBarBottom, vh - 24 - placeH))
		local steal = { x = hintX, y = stealY, w = hintW, h = stealH }
		local place = { x = hintX, y = placeY, w = hintW, h = placeH }
		return { place = place, steal = steal, ring = ring }
	end
	local widthPortrait = width
	local hudBottom = layout.hudBottom * layout.scale
	local placeH = 44
	local placeY = math.clamp(vh - 176 - 88 - 8 - placeH, safe.y, math.max(safe.y, safe.y + safe.h - placeH))
	if placeY < hudBottom then
		placeY = math.min(hudBottom, math.max(safe.y, safe.y + safe.h - placeH))
	end
	local place = { x = (vw - widthPortrait) / 2, y = placeY, w = widthPortrait, h = placeH }
	local stealH = 30
	local aboveY = ring.y - stealH - 6
	local stealY = aboveY
	if aboveY < math.max(hudBottom, topBarBottom) then
		stealY = ring.y + ring.h - stealH - 2
	end
	stealY = math.clamp(stealY, safe.y, math.max(safe.y, safe.y + safe.h - stealH))
	local steal = { x = (vw - widthPortrait) / 2, y = stealY, w = widthPortrait, h = stealH }
	return { place = place, steal = steal, ring = ring }
end

-- Settings GAME VERSION block layout in design pixels relative to the version row inner box.
-- Caption, version value and game link stack on separate lines so they never overlap or leave
-- the edge on a narrow phone panel.
function GuiLayout.settingsVersionRects(rowWidth: number): { caption: Rect, version: Rect, link: Rect, height: number }
	local w = math.max(140, nonNegative(rowWidth, 290))
	local inner = math.max(120, w - 28)
	return {
		caption = { x = 14, y = 3, w = math.min(160, inner), h = 18 },
		version = { x = 14, y = 22, w = math.min(200, inner), h = 24 },
		link = { x = 14, y = 50, w = inner, h = 24 },
		height = 82,
	}
end

-- Screen rect for the HUD goal card. On compact landscape it sits in the free top gap between
-- the HUD column and PULL/TRAIN, clear of the left thumbstick and the movement row. Other
-- screens keep the old left-column spot just under the HUD buttons.
function GuiLayout.goalCardRect(
	viewportW: number,
	viewportH: number,
	designW: number,
	designH: number,
	uiScale: number
): Rect
	local vw = nonNegative(viewportW, 0)
	local vh = nonNegative(viewportH, 0)
	local scale = math.max(0.01, cleanNumber(uiScale, 1))
	local layout = GuiLayout.hudLayout(vw, vh)
	local w = math.min(nonNegative(designW, 366) * scale, math.max(0, vw - 24 * scale))
	local h = nonNegative(designH, 72) * scale
	local topBarBottom = (layout.topBarY + layout.topBarH) * layout.scale
	if layout.compact then
		local raw = GuiLayout.rawControlRects(vw, vh)
		local gapLeft = layout.hudRight + 8
		local gapRight = math.min(raw.pull.x, raw.train.x) - 8
		local availW = math.max(0, gapRight - gapLeft)
		if availW >= 120 * scale then
			w = math.min(w, availW)
			-- The toast uses this top gap too; sit just under it so both can show together.
			local toastH = 56 * layout.scale
			return { x = gapLeft + (availW - w) / 2, y = topBarBottom + 6 + toastH + 6, w = w, h = h }
		end
	end
	return { x = 12 * scale, y = layout.goalY * scale, w = w, h = h }
end

-- Screen rect for the first-run guide card. 0.115.0 First 30 seconds stage 2: on portrait and
-- wide screens the card spans the full content width under the top bar (366 design px, 12 px
-- side margins). Compact landscape keeps the free top gap so it clears PULL and TRAIN.
function GuiLayout.guideCardRect(
	viewportW: number,
	viewportH: number,
	designW: number,
	designH: number,
	uiScale: number,
	designY: number?
): Rect
	local vw = nonNegative(viewportW, 0)
	local vh = nonNegative(viewportH, 0)
	local scale = math.max(0.01, cleanNumber(uiScale, 1))
	local layout = GuiLayout.hudLayout(vw, vh)
	local w = math.min(nonNegative(designW, 366) * scale, math.max(0, vw - 24 * scale))
	local h = nonNegative(designH, 100) * scale
	local topBarBottom = (layout.topBarY + layout.topBarH) * layout.scale
	if layout.compact then
		local raw = GuiLayout.rawControlRects(vw, vh)
		local gapLeft = layout.hudRight + 8
		local gapRight = math.min(raw.pull.x, raw.train.x) - 8
		local availW = math.max(0, gapRight - gapLeft)
		if availW >= 120 * scale then
			w = math.min(w, availW)
			return { x = gapLeft + (availW - w) / 2, y = topBarBottom + 6, w = w, h = h }
		end
	end
	return { x = (vw - w) / 2, y = topBarBottom + 6 * scale, w = w, h = h }
end

-- 0.116.0 First 30 seconds stage 3: TRY A STEAL offer card. Centered in the free area below the
-- top HUD rows and above Roblox's jump button, so it never sits on the guide card or raw controls.
function GuiLayout.stealOfferCardRect(
	viewportW: number,
	viewportH: number,
	designW: number,
	designH: number,
	uiScale: number
): Rect
	local vw = nonNegative(viewportW, 0)
	local vh = nonNegative(viewportH, 0)
	local scale = math.max(0.01, cleanNumber(uiScale, 1))
	local bounds = GuiLayout.safeBounds(vw, vh, { bottom = GuiLayout.JUMP_SIZE + GuiLayout.JUMP_MARGIN_BOTTOM })
	local layout = GuiLayout.hudLayout(vw, vh)
	local topLimit = math.max(bounds.y, layout.hudBottom * layout.scale + 8)
	local availH = math.max(0, bounds.y + bounds.h - topLimit)
	local w = math.min(nonNegative(designW, 366) * scale, math.max(0, vw - 24 * scale), bounds.w)
	local h = math.min(nonNegative(designH, 184) * scale, math.max(0, availH))
	local x = bounds.x + (bounds.w - w) / 2
	local y = topLimit + math.max(0, (availH - h) / 2)
	return { x = x, y = y, w = w, h = h }
end

-- Returning-player card (0.55.0): fixed screen pixels, centered in the safe bounds above the jump button.
function GuiLayout.returnCardRect(viewportW: number, viewportH: number): Rect
	local vw = nonNegative(viewportW, 0)
	local vh = nonNegative(viewportH, 0)
	local bounds = GuiLayout.safeBounds(vw, vh, { bottom = GuiLayout.JUMP_SIZE + GuiLayout.JUMP_MARGIN_BOTTOM })
	local w = math.min(340, math.max(0, vw - 24), bounds.w)
	local h = math.min(168, math.max(0, bounds.h - 8))
	return { x = bounds.x + (bounds.w - w) / 2, y = bounds.y + (bounds.h - h) / 2, w = w, h = h }
end

return GuiLayout
