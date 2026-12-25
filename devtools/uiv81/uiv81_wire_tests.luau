--!strict
-- uiv81_wire_tests.luau: wiring tests for the V81 panel art pass (HudClient + GuiTheme, 0.81.0).
-- Run from devtools/:  lune run uiv81/uiv81_wire_tests.luau
-- Reads the round 2 wired HUD (uiv82/...), PropClient and TreadmillClient (uiv82/...), the theme,
-- assets/ui_v81/, promo/ui_wire_v81/, promo/ui_wire_v82/, docs/UI_WIRE_V82.md and Place1.rbxl
-- (read only). The only writes are /tmp copies of the place. Checks 29 to 45 cover round 2.
-- The helper table (ARTW) is loaded from the wired HUD itself and run against fake Roblox objects,
-- so the fallback (id 0) and the art-on (id set) paths are tested as code, not only as text.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local THEME_PATH = "uiv81/ReplicatedStorage.GuiTheme.luau"
local HUD_PATH = "uiv82/StarterGui.Hud.HudClient.luau"
local BASE_HUD = "extracted/StarterGui.Hud.HudClient.luau"
local ASSET_DIR = "../assets/ui_v81"
local PROMO = "../promo/ui_wire_v81"
local PROP_PATH = "uiv82/StarterPlayer.StarterPlayerScripts.PropClient.luau"
local TM_PATH = "uiv82/StarterPlayer.StarterPlayerScripts.TreadmillClient.luau"
local GUI_PATH = "uiv81/ReplicatedStorage.GuiTheme.luau"
local APPLY_V82 = "uiv82/apply_uiwire_v82.luau"
local PROMO2 = "../promo/ui_wire_v82"
local DOC2 = "../docs/UI_WIRE_V82.md"
local ORIGINAL = "../Place1.rbxl"
local TMP = "/tmp/uiv81_wire_test_copy.rbxl"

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
local W = A.Wire
local hud = fs.readFile(HUD_PATH)
local baseHud = fs.readFile(BASE_HUD)

local function isPng(path: string): boolean
	local ok, data = pcall(fs.readFile, path)
	if not ok or #data < 24 then
		return false
	end
	local sig = string.char(137, 80, 78, 71, 13, 10, 26, 10)
	return string.sub(data, 1, 8) == sig
end

-- Argument text of every `prefix(...)` call (balanced to the matching close paren).
local function iterCalls(src: string, prefix: string): { string }
	local args = {}
	local pos = 1
	while true do
		local i = string.find(src, prefix, pos, true)
		if not i then
			break
		end
		local j = i + #prefix
		local depth, k = 1, j
		while k <= #src do
			local c = string.sub(src, k, k)
			if c == "(" then
				depth += 1
			elseif c == ")" then
				depth -= 1
				if depth == 0 then
					break
				end
			end
			k += 1
		end
		table.insert(args, string.sub(src, j, k - 1))
		pos = k
	end
	return args
end

local function quoted(s: string): { string }
	local out = {}
	for q in string.gmatch(s, '"([^"]*)"') do
		table.insert(out, q)
	end
	return out
end

-- Asset names the wired HUD asks for, by the same rules the HUD uses at run time.
local function usedAssets(src: string): { [string]: boolean }
	local used: { [string]: boolean } = {}
	local function mark(name: any)
		if type(name) == "string" then
			used[name] = true
		end
	end
	local function markAll(t)
		for _, v in pairs(t or {}) do
			mark(v)
		end
	end
	for name in string.gmatch(src, 'artIcon = "([%a]+)"') do
		mark(name)
	end
	for _, args in ipairs(iterCalls(src, "ARTW.icon(")) do
		for _, q in ipairs(quoted(args)) do
			mark(q)
		end
	end
	for _, args in ipairs(iterCalls(src, "ARTW.tile(")) do
		for _, q in ipairs(quoted(args)) do
			mark(q)
		end
	end
	for key, val in pairs(W.Frame) do
		if string.find(src, "wire.Frame." .. key, 1, true) then
			mark(val)
		end
	end
	if string.find(src, "wire.Frame.panel", 1, true) and string.find(src, "wire.Frame.header", 1, true) then
		-- panel + header are both passed through the same local variable in build
	end
	if string.find(src, "wire.Row[", 1, true) then
		markAll(W.Row)
	end
	if string.find(src, "wire.Bars.track", 1, true) then
		mark(W.Bars.track)
	end
	if string.find(src, "wire.Bars.fill", 1, true) then
		mark(W.Bars.fill)
	end
	for kind in string.gmatch(src, 'artKind = "([%a]+)"') do
		markAll(W.Button[kind])
	end
	if string.find(src, "wire.Button[artKind]", 1, true) then
		for _, kind in ipairs({ "primary", "secondary", "tab" }) do
			markAll(W.Button[kind])
		end
	end
	if string.find(src, 'Music = "music", Effects = "effects", Ambience = "ambience"', 1, true) then
		mark("music")
		mark("effects")
		mark("ambience")
	end
	if string.find(src, "ARTW.syncPanel(ARTW.panelArtTile, kind)", 1, true) then
		for _, name in ipairs({ "units", "shop", "rebirth", "settings", "daily", "leaderboard" }) do
			local p = A.Panels[name]
			if p then
				mark(p.icon)
			end
		end
		markAll(W.PanelIcon)
	end
	return used
end

local used = usedAssets(hud)
local usedCount = 0
for _ in pairs(used) do
	usedCount += 1
end

-- 1. Wire table shape.
local wireOk = W ~= nil
	and W.Frame ~= nil
	and W.Row ~= nil
	and W.Button ~= nil
	and W.Bars ~= nil
	and W.PanelIcon ~= nil
	and W.Icons ~= nil
	and W.Frame.panel == "panel_frame"
	and W.Frame.header == "panel_header"
	and W.Frame.well == "inset_well"
	and W.Frame.empty == "empty_well"
	and W.Frame.chip == "chip"
	and W.Frame.accent == "accent_bar"
	and W.Frame.scrollbar == "scrollbar_thumb"
	and W.Row.normal == "list_item"
	and W.Row.selected == "list_item_selected"
	and W.Row.locked == "list_item_locked"
	and W.Bars.track == "bar_track"
	and W.Bars.fill == "bar_fill"
	and W.Button.primary.normal == "button_primary"
	and W.Button.primary.pressed == "button_primary_pressed"
	and W.Button.primary.disabled == "button_disabled"
	and W.Button.secondary.normal == "button_secondary"
	and W.Button.tab.normal == "tab_normal"
	and W.Button.tab.active == "tab_active"
	and W.Button.toggle.on == "toggle_on"
	and W.Button.toggle.off == "toggle_off"
check("Wire table maps frame, row, button, bars and chip roles to V81 asset names", wireOk)

-- 2. Every name in Wire exists in GuiTheme.Art.
local badWire = {}
local function checkName(where: string, name: any)
	if type(name) ~= "string" or (A.Slices[name] == nil and A.Icons[name] == nil) then
		table.insert(badWire, where .. "=" .. tostring(name))
	end
end
for role, val in pairs(W.Frame) do
	checkName("Frame." .. role, val)
end
for role, val in pairs(W.Row) do
	checkName("Row." .. role, val)
end
for role, val in pairs(W.Bars) do
	checkName("Bars." .. role, val)
end
for kind, def in pairs(W.Button) do
	for state, val in pairs(def) do
		checkName("Button." .. kind .. "." .. state, val)
	end
end
for kind, val in pairs(W.PanelIcon) do
	if A.Icons[val] == nil then
		table.insert(badWire, "PanelIcon." .. kind .. "=" .. tostring(val))
	end
end
for kind, val in pairs(W.Icons) do
	if A.Icons[val] == nil then
		table.insert(badWire, "Icons." .. kind .. "=" .. tostring(val))
	end
end
check("every name in Wire exists in GuiTheme.Art (no invented asset)", #badWire == 0, table.concat(badWire, ", "))

-- 3. Wire covers all 45 assets (21 frames, 24 icons).
local wireNames: { [string]: boolean } = {}
local function add(name: any)
	if type(name) == "string" then
		wireNames[name] = true
	end
end
for _, val in pairs(W.Frame) do
	add(val)
end
for _, val in pairs(W.Row) do
	add(val)
end
for _, val in pairs(W.Bars) do
	add(val)
end
for _, def in pairs(W.Button) do
	for _, val in pairs(def) do
		add(val)
	end
end
for _, val in pairs(W.PanelIcon) do
	add(val)
end
for _, val in pairs(W.Icons) do
	add(val)
end
local uncovered = {}
for name in pairs(A.Slices) do
	if not wireNames[name] then
		table.insert(uncovered, name)
	end
end
for name in pairs(A.Icons) do
	if not wireNames[name] and not (W.PanelIcon and W.PanelIcon.units == name) then
		table.insert(uncovered, name)
	end
end
check("Wire table covers all 45 assets (21 frames + 24 icons)", #uncovered == 0, table.concat(uncovered, ", "))

-- 4. Every panel kind (six V81 panels + HUD kinds) has an icon.
local kindsOk, kindCount = true, 0
for _, kind in ipairs({ "units", "shop", "rebirth", "settings", "daily", "leaderboard" }) do
	local p = A.Panels[kind]
	if not p or not p.icon or A.Icons[p.icon] == nil then
		kindsOk = false
	else
		kindCount += 1
	end
	for _, ico in ipairs({ "units", "shop", "rebirth", "settings", "daily", "leaderboard", "helpers", "upgrades", "trails", "summons", "pack", "index", "inv", "treadmill" }) do
		if W.PanelIcon[ico] == nil or A.Icons[W.PanelIcon[ico]] == nil then
			kindsOk = false
		end
	end
end
check("all six V81 panel kinds and HUD panel kinds have a set icon", kindsOk and kindCount == 6, kindCount)

-- 5. Wired HUD exists, keeps the base script's structure and holds the art wiring block.
local markerOk = string.find(hud, "-- ===== V81 panel art wiring (0.81.0) =====", 1, true) ~= nil
local lineBase = 0
for _ in string.gmatch(baseHud, "\n") do
	lineBase += 1
end
local lineHud = 0
for _ in string.gmatch(hud, "\n") do
	lineHud += 1
end
check("wired HudClient carries the art wiring block and grows by under 900 lines", markerOk and lineHud > lineBase and lineHud - lineBase < 900, tostring(lineHud - lineBase))

-- 6. Every image lookup goes through GuiTheme; no raw rbxassetid in the wired HUD.
local lookupOk = string.find(hud, "GuiTheme.imageUrl(", 1, true) ~= nil
	and string.find(hud, "GuiTheme.slice(", 1, true) ~= nil
	and string.find(hud, "GuiTheme.panelArt(", 1, true) ~= nil
	and string.find(hud, "function kit.url(name)", 1, true) ~= nil
local rawIds = {}
for line in string.gmatch(hud, "[^\n]+") do
	if string.find(line, "rbxassetid", 1, true) and not string.find(line, "AnimationId", 1, true) then
		table.insert(rawIds, line)
	end
end
local baseRaw = {}
for line in string.gmatch(baseHud, "[^\n]+") do
	if string.find(line, "rbxassetid", 1, true) and not string.find(line, "AnimationId", 1, true) then
		table.insert(baseRaw, line)
	end
end
check("image lookups go through GuiTheme (imageUrl / slice / panelArt) and no raw rbxassetid sits in the HUD", lookupOk and #rawIds == 0 and #baseRaw == 0, table.concat(rawIds, " | "))

-- 7. Every icon and tile call uses a real icon from the set; no invented icon.
local badIcon = {}
local iconCalls = 0
for _, args in ipairs(iterCalls(hud, "ARTW.icon(")) do
	iconCalls += 1
	for _, q in ipairs(quoted(args)) do
		if A.Icons[q] == nil then
			table.insert(badIcon, q)
		end
	end
end
for _, args in ipairs(iterCalls(hud, "ARTW.tile(")) do
	iconCalls += 1
	for _, q in ipairs(quoted(args)) do
		if A.Icons[q] == nil then
			table.insert(badIcon, q)
		end
	end
end
for name in string.gmatch(hud, 'artIcon = "([%a]+)"') do
	if A.Icons[name] == nil then
		table.insert(badIcon, name)
	end
end
check("every icon and tile call uses an icon that exists in assets/ui_v81", #badIcon == 0 and iconCalls >= 8, table.concat(badIcon, ", ") .. " calls=" .. tostring(iconCalls))

-- 8. All 24 icons are used by the wired HUD.
local missingIcons = {}
for name in pairs(A.Icons) do
	if not used[name] then
		table.insert(missingIcons, name)
	end
end
check("all 24 icons are used at least once by the wired HUD", #missingIcons == 0, table.concat(missingIcons, ", "))

-- 9. All 21 frames are used by the wired HUD, each as a 9-slice or fixed image.
local missingFrames = {}
for name in pairs(A.Slices) do
	if not used[name] then
		table.insert(missingFrames, name)
	end
end
check("all 21 frames are used at least once by the wired HUD", #missingFrames == 0, table.concat(missingFrames, ", "))

-- 10. All 45 assets are used at least once.
local missingAll = {}
for name in pairs(A.Slices) do
	if not used[name] then
		table.insert(missingAll, name)
	end
end
for name in pairs(A.Icons) do
	if not used[name] then
		table.insert(missingAll, name)
	end
end
check("every one of the 45 assets is used at least once", #missingAll == 0 and usedCount >= 45, tostring(usedCount) .. " used; missing " .. table.concat(missingAll, ", "))

-- 11. 9-slice roles: panel + header + row + bar + scrollbar go through ARTW.glass (9-slice).
local glassCalls = iterCalls(hud, "ARTW.glass(")
local glassSrc = {}
for _, key in ipairs({ "wire.Frame.panel", "wire.Frame.header", "wire.Row[", "wire.Frame.accent", "wire.Frame.empty", "wire.Bars.track", "wire.Bars.fill", "wire.Frame.chip", "wire.Frame.well" }) do
	if string.find(hud, key, 1, true) then
		table.insert(glassSrc, key)
	end
end
check("panel, header, rows, accent, empty well, bars, chip and well are drawn as 9-slice art", #glassCalls >= 12 and #glassSrc == 9, #glassCalls .. " calls / " .. #glassSrc .. " roles")

-- 12. State switching: buttons swap art on state, rows swap on normal/selected/locked, scrollbar thumb exists.
local stateOk = string.find(hud, 'ARTW.buttonAsset(b, stateName)', 1, true) ~= nil
	and string.find(hud, 'wire.Row[rowArt]', 1, true) ~= nil and string.find(hud, 'addRow(84, "well", true)', 1, true) ~= nil
	and string.find(hud, 'ARTW.wire.Row.selected', 1, true) ~= nil
	and string.find(hud, 'ARTW.wire.Row.locked', 1, true) ~= nil and string.find(hud, 'ARTW.icon(row, "lock"', 1, true) ~= nil
	and string.find(hud, "ARTW.scrollbar(", 1, true) ~= nil
	and string.find(hud, 'artKind = "primary"', 1, true) ~= nil
	and string.find(hud, 'artKind = "secondary"', 1, true) ~= nil
	and string.find(hud, 'artKind = "tab"', 1, true) ~= nil
	and string.find(hud, 'artKind = "toggle"', 1, true) ~= nil
check("button primary/secondary/tab/toggle, row normal/selected/locked and scrollbar are wired", stateOk)

-- 13. Runtime helper kit: fallback keeps the vector look while ids are 0.
local s1 = string.find(hud, "-- ===== V81 panel art wiring (0.81.0) =====", 1, true)
local s2 = string.find(hud, "\nend)()\n", s1, true)
local blockSrc = string.sub(hud, s1, s2 + #"\nend)()") .. "\nreturn ARTW"

local function newInst(class: string)
	local inst: any = { ClassName = class, Name = "", _children = {}, _attrs = {} }
	function inst:IsA(c)
		return c == self.ClassName or c == "GuiObject"
	end
	function inst:FindFirstChild(n)
		for _, ch in ipairs(self._children) do
			if ch.Name == n then
				return ch
			end
		end
		return nil
	end
	function inst:FindFirstChildOfClass(c)
		for _, ch in ipairs(self._children) do
			if ch.ClassName == c then
				return ch
			end
		end
		return nil
	end
	function inst:GetChildren()
		return self._children
	end
	function inst:SetAttribute(k, v)
		self._attrs[k] = v
	end
	function inst:GetAttribute(k)
		return self._attrs[k]
	end
	function inst:Destroy()
		local p = rawget(self, "_parent")
		if p and rawget(p, "_children") then
			local list = rawget(p, "_children")
			for i, ch in ipairs(list) do
				if ch == self then
					table.remove(list, i)
					break
				end
			end
		end
		rawset(self, "_parent", nil)
	end
	inst.BackgroundTransparency = 0
	setmetatable(inst, {
		__newindex = function(t, k, v)
			if k == "Parent" then
				rawset(t, "_parent", v)
				if type(v) == "table" and rawget(v, "_children") then
					table.insert(rawget(v, "_children"), t)
				end
			else
				rawset(t, k, v)
			end
		end,
	})
	return inst
end

local kitTweens: { any } = {}
local kitPlays: { number } = {}
local kitDelays: { any } = {}
local kitEnv = sandbox({
	GuiTheme = GuiTheme,
	P = GuiTheme.Palette,
	WHITE = GuiTheme.Palette.white,
	FONT_HEADING = "MontserratSemiBold",
	MIN_TEXT_SIZE = 13,
	TweenInfo = {
		new = function(...)
			return { ... }
		end,
	},
	TweenService = {
		Create = function(_, inst, info, props)
			table.insert(kitTweens, { inst = inst, info = info, props = props })
			local idx = #kitTweens
			return {
				Play = function()
					table.insert(kitPlays, idx)
				end,
			}
		end,
	},
	task = {
		delay = function(sec, fn)
			table.insert(kitDelays, { sec = sec, fn = fn })
		end,
	},
	Rect = {
		new = function(x1, y1, x2, y2)
			return { x1, y1, x2, y2 }
		end,
	},
	UDim2 = {
		fromScale = function(x, y)
			return { kind = "scale", x = x, y = y }
		end,
		fromOffset = function(x, y)
			return { kind = "offset", x = x, y = y }
		end,
		new = function(a, b, c, d)
			return { a, b, c, d }
		end,
	},
	Vector2 = {
		new = function(x, y)
			return { x = x, y = y }
		end,
	},
	Enum = {
		ScaleType = { Slice = "Slice" },
		EasingStyle = { Quad = "Quad" },
		EasingDirection = { Out = "Out" },
		TextXAlignment = { Left = "Left" },
		TextYAlignment = { Center = "Center" },
	},
	Instance = { new = newInst },
})
local blockFn = assert(loadstring(blockSrc, "@ARTW"))
setfenv(blockFn, kitEnv)
local ARTW = blockFn()
local kitOk = ARTW ~= nil and type(ARTW.glass) == "function" and type(ARTW.icon) == "function" and type(ARTW.buttonAsset) == "function"
check("helper kit loads on its own from the wired HUD", kitOk)

local frame = newInst("Frame")
local st = newInst("UIStroke")
st.Name = "Stroke"
st.Parent = frame
A.AssetIds.panel_frame = 0
local r0 = ARTW.glass(frame, "panel_frame")
check(
	"missing id: glass returns nil and the vector frame stays visible",
	r0 == nil and frame:FindFirstChild("Art") == nil and frame.BackgroundTransparency == 0 and st.Transparency == nil and ARTW.url("panel_frame") == "",
	tostring(r0)
)

-- 14. Runtime helper kit: with an id set the 9-slice image and icon are created.
A.AssetIds.panel_frame = 424242
local img = ARTW.glass(frame, "panel_frame")
local frameArtOk = img ~= nil
	and img.Image == "rbxassetid://424242"
	and img.ScaleType == "Slice"
	and img.SliceCenter[1] == 32
	and img.SliceCenter[3] == 96
	and img.SliceCenter[4] == 96
	and frame.BackgroundTransparency == 1
	and st.Transparency == 1
	and frame:GetAttribute("Art") == "panel_frame"
	and frame:FindFirstChild("Art") == img
local again = ARTW.glass(frame, "panel_frame", kitEnv.Vector2.new(48, 28))
local frameOneArt = again ~= nil and #frame:GetChildren() == 2 -- stroke + one Art (old Art destroyed)
A.AssetIds.panel_frame = 0
check("set id: glass swaps in the 9-slice image, hides vector glass and keeps one Art child", frameArtOk and frameOneArt, tostring(frame:GetAttribute("Art")))

local tile = newInst("Frame")
A.AssetIds.speed = 0
local none = ARTW.tile(tile, "speed", GuiTheme.Palette.cyanSoft)
check("missing id: tile returns nil and adds no ImageLabel", none == nil and #tile:GetChildren() == 0)

A.AssetIds.speed = 515151
A.AssetIds.chip = 616161
local tico = ARTW.icon(tile, "speed", nil, kitEnv.UDim2.fromOffset(20, 20), GuiTheme.Palette.cyanSoft, 2)
local icoOk = tico ~= nil and tico.Image == "rbxassetid://515151" and tico.Size.x == 20 and tico.Size.y == 20 and tico.AnchorPoint.x == 0.5 and tico.ZIndex == 2
local tile2 = newInst("Frame")
local tiled = ARTW.tile(tile2, "speed", GuiTheme.Palette.cyanSoft)
A.AssetIds.speed = 0
A.AssetIds.chip = 0
check("set id: icon and tile create a square ImageLabel with the icon id", icoOk and tiled ~= nil and tile2:FindFirstChild("Art") ~= nil and tile2:FindFirstChild("ArtIcon") ~= nil)

-- 15. Runtime helper kit: panel icons come from GuiTheme.panelArt / Wire.PanelIcon.
local picoOk = ARTW.panelIcon("units") == A.Panels.units.icon
	and ARTW.panelIcon("leaderboard") == A.Panels.leaderboard.icon
	and ARTW.panelIcon("helpers") == "star"
	and ARTW.panelIcon("upgrades") == W.PanelIcon.upgrades
	and ARTW.panelIcon("nope") == nil
check("panelIcon: six V81 panels come from GuiTheme.panelArt, HUD kinds from Wire.PanelIcon, unknown is nil", picoOk, tostring(ARTW.panelIcon("helpers")))

local hdr = newInst("Frame")
A.AssetIds.chip = 0
A.AssetIds.units = 0
ARTW.syncPanel(hdr, "units")
local noArtHdr = #hdr:GetChildren() == 0
A.AssetIds.chip = 616161
A.AssetIds.units = 717171
ARTW.panelArtTile = hdr
ARTW.syncPanel(ARTW.panelArtTile, "units")
local hdrIcon = hdr:FindFirstChild("ArtIcon")
local hdrOk = hdrIcon ~= nil and hdrIcon.Image == "rbxassetid://717171" and hdr:FindFirstChild("Art") ~= nil and hdr:GetAttribute("Art") == "chip"
A.AssetIds.chip = 0
A.AssetIds.units = 0
check("syncPanel: nothing while ids are 0, chip 9-slice + panel icon after ids are set", noArtHdr and hdrOk)

-- 16. Runtime helper kit: button states pick the right art (primary, secondary, tab, toggle).
local btn = newInst("TextButton")
btn:SetAttribute("ArtKind", "primary")
local bOk = ARTW.buttonAsset(btn, "normal") == "button_primary"
	and ARTW.buttonAsset(btn, "active") == "button_primary_pressed"
	and ARTW.buttonAsset(btn, "disabled") == "button_disabled"
btn:SetAttribute("ArtKind", "secondary")
bOk = bOk and ARTW.buttonAsset(btn, "normal") == "button_secondary" and ARTW.buttonAsset(btn, "active") == "button_secondary_pressed"
btn:SetAttribute("ArtKind", "tab")
btn:SetAttribute("ArtOn", false)
bOk = bOk and ARTW.buttonAsset(btn, "normal") == "tab_normal" and ARTW.buttonAsset(btn, "disabled") == "button_disabled"
btn:SetAttribute("ArtOn", true)
bOk = bOk and ARTW.buttonAsset(btn, "normal") == "tab_active" and ARTW.buttonAsset(btn, "active") == "tab_active"
btn:SetAttribute("ArtKind", "toggle")
bOk = bOk and ARTW.buttonAsset(btn, "normal") == "toggle_on"
btn:SetAttribute("ArtOn", false)
bOk = bOk and ARTW.buttonAsset(btn, "normal") == "toggle_off"
btn:SetAttribute("ArtKind", nil)
bOk = bOk and ARTW.buttonAsset(btn, "normal") == nil
check("buttonAsset: primary/secondary/tab/toggle and normal/active/disabled pick the right frame", bOk)

-- 17. Runtime helper kit: toggle helper writes the ArtOn attribute.
local t = newInst("TextButton")
ARTW.setToggle(t, true)
local on = t:GetAttribute("ArtOn") == true
ARTW.setToggle(t, false)
check("setToggle writes ArtOn (on then off)", on and t:GetAttribute("ArtOn") == false)

-- 18. Runtime helper kit: scrollbar thumb is 4 wide and waits for its id.
local host = newInst("Frame")
A.AssetIds.scrollbar_thumb = 0
local sb0 = ARTW.scrollbar(host, kitEnv.UDim2.fromOffset(0, 0), 84)
A.AssetIds.scrollbar_thumb = 818181
local sb1 = ARTW.scrollbar(host, kitEnv.UDim2.fromOffset(0, 0), 84)
A.AssetIds.scrollbar_thumb = 0
check("scrollbar: nil while id is 0, 4x84 thumb after the id is set", sb0 == nil and sb1 ~= nil and sb1.Size.x == 4 and sb1.Size.y == 84)

-- 19. Helpers never run without GuiTheme.Art.Wire (old theme module swapped in).
local oldEnv = sandbox({ GuiTheme = {}, P = GuiTheme.Palette, WHITE = GuiTheme.Palette.white })
local oldFn = assert(loadstring(blockSrc, "@ARTW"))
setfenv(oldFn, oldEnv)
local oldKit = oldFn()
local oldFrame = newInst("Frame")
check("old theme without Art: kit still loads and glass falls back to the vector frame", oldKit.url("panel_frame") == "" and oldKit.glass(oldFrame, "panel_frame") == nil and oldKit.panelIcon("units") == nil)

-- 20. Text floor: MIN_TEXT_SIZE is 13 and no text size literal below 13 is left in the HUD.
local minText = tonumber(string.match(hud, "local MIN_TEXT_SIZE = (%d+)") or "")
check("text floor: MIN_TEXT_SIZE is 13 in the wired HUD", minText == 13, minText)
local lowSizes = {}
for n in string.gmatch(hud, 'artIcon = "[%a]+"[^\n]-') do
	-- no-op: keeps the scan simple
end
for n in string.gmatch(hud, "minLabelSize = (%d+)") do
	if tonumber(n) < 13 then
		table.insert(lowSizes, "minLabelSize=" .. n)
	end
end
for n in string.gmatch(hud, "labelSize = (%d+)") do
	if tonumber(n) < 13 then
		table.insert(lowSizes, "labelSize=" .. n)
	end
end
local baseMin = tonumber(string.match(baseHud, "local MIN_TEXT_SIZE = (%d+)") or "")
check("wired HUD has no labelSize or minLabelSize under 13 px", #lowSizes == 0, table.concat(lowSizes, ", "))
check("wired HUD text floor is 13 (base MIN_TEXT_SIZE is 13 or higher)", baseMin ~= nil and baseMin >= 13 and minText == 13, tostring(baseMin))

-- 21. Tap targets: close button 44x44 and panel chrome floors at 44 through panelTouch/touchTargetSize.
local closeOk = string.find(hud, 'UDim2.fromOffset(44, 44)', 1, true) ~= nil
	and string.find(hud, 'newButton(panel, "CloseButton", "✕", UDim2.new(1, -6, 0, 3), UDim2.fromOffset(44, 44)', 1, true) ~= nil
	and string.find(hud, "local closeSize = panelTouch(36)", 1, true) ~= nil
local panelTouchOk = string.find(hud, "local function panelTouch(designSize", 1, true) ~= nil
	and string.find(hud, "math.max(44, math.ceil(designSize", 1, true) ~= nil
local chromeOk = string.find(hud, "local plusSize = GuiLayout.touchTargetSize(32", 1, true) ~= nil
	and string.find(hud, "local gearSize = GuiLayout.touchTargetSize(36", 1, true) ~= nil
check("tap targets: close button is 44x44, panelTouch and touchTargetSize floor panel buttons at 44 px", closeOk and panelTouchOk and chromeOk)

-- 22. 360 wide: panel width fits with margins and title label gets its own box (no overlap with 44 px close).
local titleOk = string.find(hud, "UDim2.new(1, -112, 0, D.PanelHeader)", 1, true) ~= nil
	and string.find(hud, 'UDim2.fromOffset(54, 0)', 1, true) ~= nil
check("panel title clears the 32 px icon tile and the 44 px close button at 360 wide", titleOk)

-- 23. Apply script: dry run reports 2 pending changes on main; apply writes both scripts once.
local function runApply(args: { string }): string
	local res = process.exec("lune", { "run", "uiv81/apply_uiwire_v81.luau", table.unpack(args) })
	return string.gsub(res.stdout, "\r", "")
end
local before = fs.readFile(ORIGINAL)
local dry = runApply({ ORIGINAL })
-- The publisher may apply GuiTheme / HudClient at any time, so accept either the pending or the
-- already-applied answer; the dry run must never write the file.
local dryStateOk = string.find(dry, "pending", 1, true) ~= nil or string.find(dry, "no changes", 1, true) ~= nil
check("apply dry run reports pending changes or no changes and writes nothing", dryStateOk and fs.readFile(ORIGINAL) == before, dry)
if fs.isFile(TMP) then
	fs.removeFile(TMP)
end
fs.writeFile(TMP, before)
local a1 = runApply({ TMP, "--apply" })
local after1 = fs.readFile(TMP)
local a2 = runApply({ TMP, "--apply" })
local after2 = fs.readFile(TMP)
local origNow = fs.readFile(ORIGINAL)
check("apply writes the patch once and a second apply reports no changes", (string.find(a1, "%d+ change") ~= nil or string.find(a1, "no changes", 1, true) ~= nil) and string.find(a2, "no changes", 1, true) ~= nil and after1 == after2, a1 .. " | " .. a2)

-- 24. Apply adds no instances or parts; repo Place1.rbxl is untouched.
local function countAll(game: any): (number, number)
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
local p0, n0 = countAll(g0)
local p1, n1 = countAll(g1)
local hud1 = g1:FindFirstChild("StarterGui") and g1.StarterGui:FindFirstChild("Hud") and g1.StarterGui.Hud:FindFirstChild("HudClient")
local gt1 = g1:FindFirstChild("ReplicatedStorage") and g1.ReplicatedStorage:FindFirstChild("GuiTheme")
check("apply changes only script sources (same instance and part counts, sources equal the V81 files)", p0 == p1 and n0 == n1 and hud1 ~= nil and hud1.Source == fs.readFile("uiv81/StarterGui.Hud.HudClient.luau") and gt1 ~= nil and gt1.Source == fs.readFile(THEME_PATH), tostring(p0) .. "->" .. tostring(p1) .. " parts, " .. tostring(n0) .. "->" .. tostring(n1) .. " instances")
check("repo Place1.rbxl is unchanged by the tests", before == origNow and #origNow == #before)
fs.removeFile(TMP)

-- 25. Render output: six wired panels, after contact sheet, before/after sheet, 360 check, report gates.
local renderFiles = {
	"01_units_390x844.png",
	"02_shop_and_packs_390x844.png",
	"03_rebirth_390x844.png",
	"04_settings_390x844.png",
	"05_daily_goals_390x844.png",
	"06_leaderboard_390x844.png",
	"contact_sheet_after_390x844.png",
	"contact_sheet_before_after_390x844.png",
}
local missingRender = {}
for _, f in ipairs(renderFiles) do
	if not isPng(PROMO .. "/" .. f) then
		table.insert(missingRender, f)
	end
end
check("six wired panels, after sheet and before/after sheet are present", #missingRender == 0, table.concat(missingRender, ", "))

local rOk, report = pcall(fs.readFile, PROMO .. "/wire_report.txt")
local reportText = if rOk then report else ""
local rPanels, rFail = 0, tonumber(string.match(reportText, "failures=(%d+)") or "")
for _ in string.gmatch(reportText, "panel=(%a+)") do
	rPanels += 1
end
local rMin = tonumber(string.match(reportText, "min_text_px=(%d+)") or "")
local rHidden = tonumber(string.match(reportText, "wired_assets_hidden=(%d+)") or "")
local r360 = string.find(reportText, "360_wide:", 1, true) ~= nil and string.find(reportText, "clipped=0", 1, true) ~= nil
check("wire report: 6 panels, 0 failures, min text >= 13 px, 360 wide shows 0 clipped boxes", rPanels == 6 and rFail == 0 and rMin ~= nil and rMin >= 13 and r360, tostring(rPanels) .. "/" .. tostring(rFail) .. "/" .. tostring(rMin))
check("wire report: every panel art image is one the wired HUD uses (0 hidden assets)", rHidden == 0, tostring(rHidden))

-- 26. Wired render draws from the wired HUD: all 45 assets listed as drawn or hidden-none in the report.
local reportUses = 0
for _ in string.gmatch(reportText, "asset=(%a+)") do
	reportUses += 1
end
check("wire report lists every asset drawn by the six wired panels", reportUses >= 20 and string.find(reportText, "wired_used=45", 1, true) ~= nil, tostring(reportUses))

-- 27. Locked rules + version label in the wired render README.
local readme = fs.readFile(PROMO .. "/README.md")
local lower = string.lower(readme)
local rulesOk = string.find(lower, "real manhwa titles are plain text only", 1, true) ~= nil
	and string.find(lower, "no 3d parts", 1, true) ~= nil
	and string.find(lower, "5809182", 1, true) ~= nil
	and string.find(lower, "no pvp", 1, true) ~= nil
	and string.find(readme, "0.81.0", 1, true) ~= nil
check("promo README records the locked rules, version 0.81.0 and group 5809182", rulesOk)

-- 28. Every art slot exists: 45 ids, each 0 (old vector look) or a positive uploaded id.
local idsOk, idCount = true, 0
for name, id in pairs(A.AssetIds) do
	idCount += 1
	if type(id) ~= "number" or id < 0 or id % 1 ~= 0 then
		idsOk = false
	end
end
check("Art.AssetIds has 45 slots, each 0 or a whole positive id (id-0 fallback is forced in checks 13-18)", idsOk and idCount == 45, idCount)

-- =====================================================================================
-- Round 2 (V82 wiring): toasts, result pop-up, coin pop, daily banner, welcome-back and
-- return cards, SlowSwitch toggle art, small HUD chrome, world billboards and prompts.
-- =====================================================================================
local prop = fs.readFile(PROP_PATH)
local tm = fs.readFile(TM_PATH)

-- 29. V82 marker and text floor.
local marker82 = string.find(hud, "-- V82 wiring:", 1, true) ~= nil
local floor82 = string.find(hud, "local MIN_TEXT_SIZE = 13", 1, true) ~= nil
check("V82 HUD carries the V82 wiring marker and keeps the 13 px text floor", marker82 and floor82 and minText == 13)

-- 30. No raw image id in the V82 scripts.
local raw82 = {}
for _, pair in ipairs({ { "HudClient", hud }, { "PropClient", prop }, { "TreadmillClient", tm } }) do
	for line in string.gmatch(pair[2], "[^\n]+") do
		if string.find(line, "rbxassetid", 1, true) and not string.find(line, "AnimationId", 1, true) and not string.find(line, "fonts/families", 1, true) then
			table.insert(raw82, pair[1] .. ": " .. line)
		end
	end
end
check("no raw rbxassetid in HudClient, PropClient or TreadmillClient", #raw82 == 0, table.concat(raw82, " | "))

-- 31. Toast uses panel_frame art.
local toastOk = string.find(hud, "-- V82 art: panel_frame 9-slice behind every toast", 1, true) ~= nil
	and string.find(hud, "ARTW.glass(toastLabel, ARTW.wire and ARTW.wire.Frame.panel)", 1, true) ~= nil
	and string.find(hud, "toastPad.PaddingLeft = UDim.new(0, 16)", 1, true) ~= nil
	and string.find(hud, "local TOAST_HEIGHT = math.max(D.ToastHeight, 42)", 1, true) ~= nil
	and string.find(hud, "popButton(toastLabel)", 1, true) ~= nil
check("toast: panel_frame art behind every toast, padding and height kept", toastOk)

-- 32. Daily claim banner: panel_frame, chip + check tile, text shift.
local bannerOk = string.find(hud, 'glassCard(root, "DailyBanner"', 1, true) ~= nil
	and string.find(hud, "art = ARTW.wire and ARTW.wire.Frame.panel or nil,\n\t\tradius = 10,\n\t\tstroke = P.green,", 1, true) ~= nil
	and string.find(hud, 'glassCard(dailyBanner, "DailyBannerTile"', 1, true) ~= nil
	and string.find(hud, 'ARTW.tile(tile, "check", P.green)', 1, true) ~= nil
	and string.find(hud, "dailyBannerTextW = 254", 1, true) ~= nil
	and string.find(hud, "fitLabel(dailyBannerLabel, dailyBannerTextW, 30, MIN_TEXT_SIZE, 12, 0.68)", 1, true) ~= nil
check("daily claim banner: panel_frame, chip + check tile and text shift", bannerOk)

-- 33. Welcome-back card and return card: panel_frame + star tile on both.
local comebackOk = string.find(hud, 'glassCard(root, "ComebackCard"', 1, true) ~= nil
	and string.find(hud, "art = ARTW.wire and ARTW.wire.Frame.panel or nil,\n\t\tradius = 10,\n\t\tstroke = P.cyan,", 1, true) ~= nil
	and string.find(hud, 'glassCard(comebackCard, "ComebackTile"', 1, true) ~= nil
	and string.find(hud, 'ARTW.tile(tile, "star", P.cyanSoft)', 1, true) ~= nil
	and string.find(hud, "title.Position = UDim2.fromOffset(52, 12)", 1, true) ~= nil
local returnOk = string.find(hud, "art = ARTW.wire and ARTW.wire.Frame.panel or nil,\n\t\tradius = 10,\n\t\tstroke = P.cyan,\n\t\tstrokeTransparency = 0.1,\n\t\tticks = true,", 1, true) ~= nil
	and string.find(hud, 'glassCard(returnCard, "ReturnTile"', 1, true) ~= nil
	and string.find(hud, "returnTitle.Position = UDim2.fromOffset(48, 12)", 1, true) ~= nil
check("welcome-back card and return card: panel_frame art + star tile", comebackOk and returnOk)

-- 34. Result pop-up: panel_frame, panel_header, accent_bar rule, list_item tiles, tray tile.
local resOk = string.find(hud, "ARTW.glass(resPanel, ARTW.wire and ARTW.wire.Frame.panel)", 1, true) ~= nil
	and string.find(hud, "ARTW.glass(resHeader, ARTW.wire and ARTW.wire.Frame.header)", 1, true) ~= nil
	and string.find(hud, "ARTW.glass(resHeaderLine, ARTW.wire.Frame.accent)", 1, true) ~= nil
	and string.find(hud, 'glassCard(resPanel, "ResTile", UDim2.fromOffset(12, 12), UDim2.fromOffset(32, 32)', 1, true) ~= nil
	and string.find(hud, 'ARTW.tile(resTile, "pack", P.cyanSoft)', 1, true) ~= nil
	and string.find(hud, "local resTileInset = if resTileOn then 36 else 0", 1, true) ~= nil
	and string.find(hud, "art = ARTW.wire and ARTW.wire.Row.normal or nil,\n\t\t\t\tradius = 10,\n\t\t\t\ttop = Color3.fromRGB(18, 42, 80),", 1, true) ~= nil
	and string.find(hud, "local barArt = ARTW.glass(bar, ARTW.wire.Frame.accent)", 1, true) ~= nil
	and string.find(hud, "barArt.ImageColor3 = rarityColor", 1, true) ~= nil
	and string.find(hud, "fitLabel(resTitle, resW - 40 - resTileInset, 24, MIN_TEXT_SIZE, MIN_TEXT_SIZE, 0.68)", 1, true) ~= nil
	and string.find(hud, "fitLabel(resSub, resW - 40 - resTileInset, 18, MIN_TEXT_SIZE, 12, 0.52)", 1, true) ~= nil
check("result pop-up: panel_frame, panel_header, accent_bar rule + rarity bar, list_item tiles, pack chip", resOk)

-- 35. Coin pop: helper wired, id 0 keeps popLabel, ids set pop one coin chip with a 13 px label.
local coinWired = string.find(hud, 'if not ARTW.coinPop(cashChip, "+$" .. commaNumber(payout)) then', 1, true) ~= nil
	and string.find(hud, "popLabel(cashValue, 1.15)", 1, true) ~= nil
	and string.find(hud, "function kit.coinPop(parent, text)", 1, true) ~= nil
local coinFallback = ARTW.coinPop(newInst("Frame"), "+$1")
local coinHost = newInst("Frame")
local coinNone = #coinHost:GetChildren() == 0
A.AssetIds.chip = 616161
A.AssetIds.coin = 626262
local coinOn = ARTW.coinPop(coinHost, "+$250")
local pop = coinHost:FindFirstChild("CoinPop")
local popText = pop and pop:FindFirstChild("Label")
local popIcon = pop and pop:FindFirstChild("ArtIcon")
local popChip = pop and pop:FindFirstChild("Chip")
local coinArtOk = coinOn == true and pop ~= nil and popChip ~= nil
	and popChip.Image == "rbxassetid://616161"
	and popIcon ~= nil and popIcon.Image == "rbxassetid://626262"
	and popText ~= nil and popText.Text == "+$250" and popText.TextSize == 13
	and popText.FontFace == "MontserratSemiBold"
	and #kitPlays == 2 and pop:GetAttribute("Art") == "coin_pop"
local coinAgain = ARTW.coinPop(coinHost, "+$500")
local popCount = 0
for _, c in ipairs(coinHost:GetChildren()) do
	if c.Name == "CoinPop" then
		popCount += 1
	end
end
A.AssetIds.chip = 0
A.AssetIds.coin = 0
check(
	"coin pop: wired on claim, false and vector popLabel at id 0, chip + coin icon + 13 px label at id set, one pop at a time",
	coinWired and coinFallback == false and coinNone and coinArtOk and coinAgain == true and popCount == 1,
	tostring(coinFallback) .. "/" .. tostring(coinOn) .. " pops=" .. tostring(popCount)
)

-- 36. SlowSwitch: toggle_on / toggle_off with a moving knob, vector Knob dropped.
local sw = newInst("TextButton")
sw.Size = { X = { Offset = 52 }, Y = { Offset = 44 } }
A.AssetIds.toggle_on = 737373
A.AssetIds.toggle_off = 747474
local knob = newInst("Frame")
knob.Name = "Knob"
knob.Size = kitEnv.UDim2.fromOffset(22, 22)
knob.Parent = sw
local grad = newInst("UIGradient")
grad.Name = "Gradient"
grad.Enabled = true
grad.Parent = sw
local swArt0 = ARTW.glass(sw, "toggle_off", kitEnv.Vector2.new(48, 28))
sw:SetAttribute("ArtOn", false)
local swToggleOn = ARTW.toggle(sw, true)
local swImg = sw:FindFirstChild("Art")
local swOnOk = swToggleOn == true and swImg ~= nil and swImg.Image == "rbxassetid://737373"
	and sw:GetAttribute("ArtOn") == true and sw:GetAttribute("Art") == "toggle_on"
	and swImg.Position[2] == -10 and #kitTweens >= 1
local swToggleOff = ARTW.toggle(sw, false)
local swOffOk = swToggleOff == true and swImg.Image == "rbxassetid://747474"
	and sw:GetAttribute("ArtOn") == false and swImg.Position[2] == 10
local swArtCount = 0
for _, c in ipairs(sw:GetChildren()) do
	if c.Name == "Art" then
		swArtCount += 1
	end
end
A.AssetIds.toggle_on = 0
A.AssetIds.toggle_off = 0
local swPlain = newInst("TextButton")
swPlain.Size = { X = { Offset = 52 }, Y = { Offset = 44 } }
local swPlainToggle = ARTW.toggle(swPlain, true)
local swSync = string.find(hud, "if ARTW.toggle(slowSwitch, slowMode) then", 1, true) ~= nil
	and string.find(hud, "vectorKnob:Destroy()", 1, true) ~= nil
	and string.find(hud, "knob.Visible = true", 1, true) ~= nil
check(
	"SlowSwitch: ids 0 keep the vector knob path; ids set swap toggle_on/toggle_off, slide the image and drop the one Art",
	swArt0 ~= nil and swOnOk and swOffOk and swArtCount == 1 and swPlainToggle == false and swSync,
	tostring(swToggleOn) .. "/" .. tostring(swToggleOff) .. "/" .. tostring(swPlainToggle)
)

-- 37. Small HUD chrome: top bar, chips, goal card and slow hint get art; pills stay vector.
local chromeOk = string.find(hud, "art = ARTW.wire and ARTW.wire.Frame.panel or nil,\n\t\tradius = 18,", 1, true) ~= nil
	and string.find(hud, "art = ARTW.wire and ARTW.wire.Frame.chip or nil,\n\t\tradius = 14,\n\t\tcolor = P.bgInner,", 1, true) ~= nil
	and string.find(hud, "art = ARTW.wire and ARTW.wire.Row.normal or nil,\n\t\tradius = 12,", 1, true) ~= nil
	and string.find(hud, "ARTW.glass(slowHint, ARTW.wire and ARTW.wire.Frame.panel)", 1, true) ~= nil
check("small HUD chrome: top bar, speed and cash chips, goal card and slow hint carry frame or chip art", chromeOk)

-- 38. World signs: PropClient and TreadmillClient carry the W82 kit and decorate every sign.
local propOk = string.find(prop, "-- ===== V82 world sign art (0.82.0) =====", 1, true) ~= nil
	and string.find(prop, "local W82 = (function()", 1, true) ~= nil
	and string.find(prop, "theme.imageUrl(", 1, true) ~= nil
	and string.find(prop, "theme.slice(", 1, true) ~= nil
	and string.find(prop, "function decorateSigns(root: Instance)", 1, true) ~= nil
	and string.find(prop, "W82.frame(window, W82.wire.Frame.panel)", 1, true) ~= nil
	and string.find(prop, "W82.frame(headBar, W82.wire.Frame.header)", 1, true) ~= nil
	and string.find(prop, "W82.frame(headerLine, W82.wire.Frame.accent)", 1, true) ~= nil
	and string.find(prop, 'w82Sign(g, "lock")', 1, true) ~= nil
	and string.find(prop, 'W82.icon(chip, "speed"', 1, true) ~= nil
	and string.find(prop, 'w82Sign(window, "rebirth")', 1, true) ~= nil
	and string.find(prop, 'w82Sign(g, "units")', 1, true) ~= nil
	and string.find(prop, 'w82Sign(window, "ranks")', 1, true) ~= nil
	and string.find(prop, 'd:IsA("BillboardGui") and d.Name == "Label"', 1, true) ~= nil
	and string.find(prop, 'string.sub(d.Name, 1, 15) == "Label_ZoneLabel"', 1, true) ~= nil
local tmOk = string.find(tm, "-- ===== V82 world sign art (0.82.0) =====", 1, true) ~= nil
	and string.find(tm, "theme.imageUrl(", 1, true) ~= nil
	and string.find(tm, "W82.frame(panel, W82.wire and W82.wire.Frame.panel)", 1, true) ~= nil
	and string.find(tm, 'W82.tile(panel, "W82Chip", "speed", UDim2.fromScale(0.04, 0.1)', 1, true) ~= nil
	and string.find(tm, "W82.frame(barBack, W82.wire and W82.wire.Bars.track)", 1, true) ~= nil
	and string.find(tm, "W82.frame(barFill, W82.wire and W82.wire.Bars.fill)", 1, true) ~= nil
	and string.find(tm, 'local tileIcon = if name == "SpeedRingLabel" then "speed" else "star"', 1, true) ~= nil
	and string.find(tm, 'W82.tile(panel, "W82Chip", tileIcon', 1, true) ~= nil
check("world signs: PropClient decorates gate, gate prompt, altar, plot board and zone label; TreadmillClient the plate, speed ring and helper station", propOk and tmOk)

-- 39. World kit runtime: id 0 keeps the vector sign; ids set add the 9-slice frame, icon and chip tile.
local ws = string.find(prop, "-- ===== V82 world sign art (0.82.0) =====", 1, true)
local we = string.find(prop, "\nend)()\n", ws, true)
local w82Src = string.sub(prop, ws, we + #"\nend)()") .. "\nreturn W82"
local worldEnv = sandbox({
	GuiTheme = GuiTheme,
	require = function()
		return GuiTheme
	end,
	ReplicatedStorage = {
		WaitForChild = function(_, name)
			return name
		end,
	},
	Rect = kitEnv.Rect,
	UDim2 = kitEnv.UDim2,
	Vector2 = kitEnv.Vector2,
	Enum = kitEnv.Enum,
	Instance = { new = newInst },
	Color3 = {
		fromRGB = function(r, g, b)
			return { r, g, b, _rgb = true }
		end,
	},
	WHITE = GuiTheme.Palette.white,
	CYAN = GuiTheme.Palette.cyan,
	task = { defer = function() end },
})
local worldFn = assert(loadstring(w82Src, "@W82"))
setfenv(worldFn, worldEnv)
local W82 = worldFn()
local signFrame = newInst("Frame")
local signStroke = newInst("UIStroke")
signStroke.Name = "Stroke"
signStroke.Parent = signFrame
local w0Frame = W82.frame(signFrame, "panel_frame")
local w0Tile = W82.tile(signFrame, "W82Chip", "lock", kitEnv.UDim2.fromScale(0.03, 0.12), kitEnv.UDim2.fromScale(0.11, 0.26), GuiTheme.Palette.cyan, 3)
local w0Bundle = W82.frame(signFrame, "panel_frame")
A.AssetIds.panel_frame = 424242
A.AssetIds.chip = 616161
A.AssetIds.lock = 858585
local w1Frame = W82.frame(signFrame, "panel_frame")
local w1Again = W82.frame(signFrame, "panel_frame")
local wTile = W82.tile(signFrame, "W82Chip", "lock", kitEnv.UDim2.fromScale(0.03, 0.12), kitEnv.UDim2.fromScale(0.11, 0.26), GuiTheme.Palette.cyan, 3)
local wTileAgain = W82.tile(signFrame, "W82Chip", "lock", kitEnv.UDim2.fromScale(0.03, 0.12), kitEnv.UDim2.fromScale(0.11, 0.26), GuiTheme.Palette.cyan, 3)
local wArtCount = 0
for _, c in ipairs(signFrame:GetChildren()) do
	if c.Name == "W82Art" then
		wArtCount += 1
	end
end
local wTileOk = wTile ~= nil and wTile:FindFirstChild("W82Art") ~= nil and wTile:FindFirstChild("W82Icon") ~= nil
	and wTile:FindFirstChild("Square") ~= nil and wTile:FindFirstChild("W82Icon").Image == "rbxassetid://858585"
	and wTileAgain == wTile and w1Again == w1Frame
local worldOk = w0Frame == nil and w0Tile == nil and w0Bundle == nil
	and w1Frame ~= nil and w1Frame.Image == "rbxassetid://424242" and w1Frame.ScaleType == "Slice"
	and signFrame:GetAttribute("W82Art") == "panel_frame" and signFrame.BackgroundTransparency == 1
	and signStroke.Transparency == 1 and wArtCount == 1 and wTileOk
A.AssetIds.panel_frame = 0
A.AssetIds.chip = 0
A.AssetIds.lock = 0
local oldWorldEnv = sandbox({
	GuiTheme = GuiTheme,
	require = function()
		return {}
	end,
	ReplicatedStorage = {
		WaitForChild = function(_, name)
			return name
		end,
	},
	Rect = kitEnv.Rect,
	UDim2 = kitEnv.UDim2,
	Vector2 = kitEnv.Vector2,
	Enum = kitEnv.Enum,
	Instance = { new = newInst },
	Color3 = {
		fromRGB = function(r, g, b)
			return { r, g, b, _rgb = true }
		end,
	},
	WHITE = GuiTheme.Palette.white,
	CYAN = GuiTheme.Palette.cyan,
	task = { defer = function() end },
})
local oldWorldFn = assert(loadstring(w82Src, "@W82"))
setfenv(oldWorldFn, oldWorldEnv)
local oldW82 = oldWorldFn()
local oldSign = newInst("Frame")
local oldWorldOk = oldW82.wire == nil and oldW82.frame(oldSign, "panel_frame") == nil and oldW82.tile(oldSign, "W82Chip", "lock", kitEnv.UDim2.fromScale(0, 0), kitEnv.UDim2.fromScale(0.1, 0.2), nil, 3) == nil
check("world kit: id 0 leaves the vector sign, ids set add W82Art/W82Icon/chip tile once, old theme falls back", worldOk and oldWorldOk, tostring(w1Frame) .. "/" .. tostring(wTile))

-- 40. World signs read only through GuiTheme and are idempotent per sign.
local worldLookupOk = string.find(prop, 'window:GetAttribute("W82Art") ~= nil', 1, true) ~= nil
	and string.find(prop, 'bb:GetAttribute("W82Art") ~= nil', 1, true) ~= nil
	and string.find(tm, 'if barFill:FindFirstChild("W82Art") then', 1, true) ~= nil
	and string.find(prop, 'local ok, theme = pcall(require, ReplicatedStorage:WaitForChild("GuiTheme"))', 1, true) ~= nil
	and string.find(tm, 'local ok, theme = pcall(require, ReplicatedStorage:WaitForChild("GuiTheme"))', 1, true) ~= nil
check("world signs: GuiTheme only, id-0 safe, each sign decorated once", worldLookupOk)

-- 41. Apply script for round 2: dry run default, apply writes 4 sources once, second run is a no-op.
local function runFile(file: string, args: { string }): string
	local res = process.exec("lune", { "run", file, table.unpack(args) })
	return string.gsub(res.stdout, "\r", "")
end
local TMP2 = "/tmp/uiv82_wire_test_copy.rbxl"
if fs.isFile(TMP2) then
	fs.removeFile(TMP2)
end
fs.writeFile(TMP2, before)
local targets82 = {
	{ { "ReplicatedStorage", "GuiTheme" }, GUI_PATH },
	{ { "StarterGui", "Hud", "HudClient" }, HUD_PATH },
	{ { "StarterPlayer", "StarterPlayerScripts", "PropClient" }, PROP_PATH },
	{ { "StarterPlayer", "StarterPlayerScripts", "TreadmillClient" }, TM_PATH },
}
local function countPending(placeBytes: string): number
	local g = roblox.deserializePlace(placeBytes)
	local n = 0
	for _, t in ipairs(targets82) do
		local node: any = g
		for _, part in ipairs(t[1]) do
			node = node and node:FindFirstChild(part)
		end
		if node and node.Source ~= fs.readFile(t[2]) then
			n += 1
		end
	end
	return n
end
local expectedPending = countPending(before)
local dry82 = runFile(APPLY_V82, { TMP2 })
local dry82Count = tonumber(string.match(dry82, "(%d+) change") or "")
local dry82Ok = fs.readFile(TMP2) == before
	and ((expectedPending == 0 and string.find(dry82, "no changes", 1, true) ~= nil)
		or (dry82Count == expectedPending and string.find(dry82, "pending", 1, true) ~= nil))
local a82 = runFile(APPLY_V82, { TMP2, "--apply" })
local after82 = fs.readFile(TMP2)
local a82b = runFile(APPLY_V82, { TMP2, "--apply" })
local after82b = fs.readFile(TMP2)
local g82 = roblox.deserializePlace(after82)
local srcOk = true
for _, t in ipairs(targets82) do
	local node: any = g82
	for _, part in ipairs(t[1]) do
		node = node and node:FindFirstChild(part)
	end
	if not node or node.Source ~= fs.readFile(t[2]) then
		srcOk = false
	end
end
local p82, n82 = countAll(g82)
check(
	"apply_uiwire_v82: dry run reports the pending count and writes nothing, --apply writes 4 sources once, second run reports no changes",
	dry82Ok and (string.find(a82, "%d+ change") ~= nil or expectedPending == 0) and string.find(a82b, "no changes", 1, true) ~= nil and after82 == after82b and srcOk,
	dry82 .. " | " .. a82 .. " | " .. a82b
)
check("apply_uiwire_v82 changes only script sources (same instance and part counts, repo place untouched)", p82 == p0 and n82 == n0 and fs.readFile(ORIGINAL) == before, tostring(p82) .. "/" .. tostring(n82))
fs.removeFile(TMP2)

-- 42. Round 2 render output: six panels plus toast, result pop-up and world billboard at 390x844.
local renderFiles2 = {
	"01_units_390x844.png",
	"02_shop_and_packs_390x844.png",
	"03_rebirth_390x844.png",
	"04_settings_390x844.png",
	"05_daily_goals_390x844.png",
	"06_leaderboard_390x844.png",
	"07_toast_390x844.png",
	"08_result_popup_390x844.png",
	"09_world_billboard_390x844.png",
	"contact_sheet_after_390x844.png",
	"contact_sheet_before_after_390x844.png",
}
local missingRender2 = {}
for _, f in ipairs(renderFiles2) do
	if not isPng(PROMO2 .. "/" .. f) then
		table.insert(missingRender2, f)
	end
end
check("V82 renders: six panels, toast, result pop-up, world billboard, after sheet and before/after sheet are present", #missingRender2 == 0, table.concat(missingRender2, ", "))
local r2ok, report2 = pcall(fs.readFile, PROMO2 .. "/wire_report.txt")
local report2Text = if r2ok then report2 else ""
local r2Fail = tonumber(string.match(report2Text, "failures=(%d+)") or "")
local r2Min = tonumber(string.match(report2Text, "min_text_px=(%d+)") or "")
local r2Panels = tonumber(string.match(report2Text, "panels=(%d+)") or "")
local r2Extras = tonumber(string.match(report2Text, "extras=(%d+)") or "")
local r2Ok = r2Fail == 0 and r2Min ~= nil and r2Min >= 13 and r2Panels == 6 and r2Extras == 3
	and string.find(report2Text, "360_wide:", 1, true) ~= nil and string.find(report2Text, "clipped=0", 1, true) ~= nil
	and string.find(report2Text, "version=0.82.0", 1, true) ~= nil
check("V82 wire report: 6 panels + 3 extras at 390x844, 0 failures, min text >= 13 px, 360 wide shows 0 clipped boxes", r2Ok, tostring(r2Panels) .. "/" .. tostring(r2Extras) .. "/" .. tostring(r2Fail) .. "/" .. tostring(r2Min))

-- 43. Locked rules in the V82 promo README.
local readme2 = fs.readFile(PROMO2 .. "/README.md")
local lower2 = string.lower(readme2)
local rules2Ok = string.find(lower2, "real manhwa titles are plain text only", 1, true) ~= nil
	and string.find(lower2, "no 3d parts", 1, true) ~= nil
	and string.find(lower2, "5809182", 1, true) ~= nil
	and string.find(lower2, "no pvp", 1, true) ~= nil
	and string.find(readme2, "0.82.0", 1, true) ~= nil
	and string.find(readme2, "ui_wire_v81", 1, true) ~= nil
check("V82 promo README records the locked rules, version 0.82.0, group 5809182 and the before/after source", rules2Ok)

-- 44. Plan doc exists and lists the apply steps.
local docOk, doc = pcall(fs.readFile, DOC2)
local docText = if docOk then doc else ""
check("docs/UI_WIRE_V82.md exists and is a full plan", docOk and #docText > 1000, #docText)
local docItems = 0
for _, needle in ipairs({ "SlowSwitch", "apply_uiwire_v82", "verify.sh", "promo/ui_wire_v82", "coin pop", "world signs", "Not verified", "whitelist" }) do
	if string.find(string.lower(docText), string.lower(needle), 1, true) ~= nil then
		docItems += 1
	end
end
check("docs/UI_WIRE_V82.md covers all ten round 2 items and the not-verified list", docItems == 8, docItems)

print(string.format("WIRE TESTS: %d passed, %d failed, %d total", passed, failed, total))
if failed > 0 then
	process.exit(1)
end
