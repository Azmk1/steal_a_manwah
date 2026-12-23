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
GuiLayout.MIN_TEXT = 12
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

-- Screen rect for the HUD toast, placed above the raw PULL/TRAIN buttons so it never covers a tap target.
-- designW / designH are the toast size in HUD design pixels; uiScale is the HUD UIScale.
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
	local w = math.min(nonNegative(designW, 0), math.max(0, vw - 24 * scale))
	local h = nonNegative(designH, 0) * scale
	local pullTop = vh - 176 - 88
	local clearance = nonNegative(gap, 8)
	local y = math.max(GuiLayout.TOP_BAR, pullTop - clearance - h)
	return { x = (vw - w) / 2, y = y, w = w, h = h }
end

-- Hatch steal ring rect: between the HUD rows above and the PULL/TRAIN band below.
-- Shrinks on short screens so it never sits behind the HUD or the tap buttons.
function GuiLayout.ringRect(viewportW: number, viewportH: number, preferredSize: number?): Rect
	local vw = nonNegative(viewportW, 0)
	local vh = nonNegative(viewportH, 0)
	local scale = math.clamp(math.min(vw / 390, vh / 620), 0.5, 1.35)
	local top = 285 * scale
	local bottom = vh - 176 - 88 - 8
	local available = math.max(0, bottom - top)
	local size = math.min(nonNegative(preferredSize, 124), available, math.max(0, vw - 24))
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
	local safe = GuiLayout.safeBounds(vw, vh, { bottom = GuiLayout.JUMP_SIZE + GuiLayout.JUMP_MARGIN_BOTTOM })
	local ring = GuiLayout.ringRect(vw, vh)
	local scale = math.clamp(math.min(vw / 390, vh / 620), 0.5, 1.35)
	local hudBottom = 285 * scale
	local width = GuiLayout.worldSignWidth(vw, 340, 12)
	local placeH = 44
	local placeY = math.clamp(vh - 176 - 88 - 8 - placeH, safe.y, math.max(safe.y, safe.y + safe.h - placeH))
	local place = { x = (vw - width) / 2, y = placeY, w = width, h = placeH }
	local stealH = 30
	local aboveY = ring.y - stealH - 6
	local stealY = aboveY
	if aboveY < hudBottom then
		stealY = ring.y + ring.h - stealH - 2
	end
	stealY = math.clamp(stealY, safe.y, math.max(safe.y, safe.y + safe.h - stealH))
	local steal = { x = (vw - width) / 2, y = stealY, w = width, h = stealH }
	return { place = place, steal = steal, ring = ring }
end

return GuiLayout
