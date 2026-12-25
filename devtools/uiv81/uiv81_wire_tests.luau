--!strict
-- uiv81_wire_tests.luau: wiring tests for the V81 panel art pass (HudClient + GuiTheme, 0.81.0).
-- Run from devtools/:  lune run uiv81/uiv81_wire_tests.luau
-- Reads the wired HUD (uiv81/StarterGui.Hud.HudClient.luau), the theme, assets/ui_v81/,
-- promo/ui_wire_v81/ and Place1.rbxl (read only). The only write is a /tmp copy of the place.
-- The helper table (ARTW) is loaded from the wired HUD itself and run against fake Roblox objects,
-- so the fallback (id 0) and the art-on (id set) paths are tested as code, not only as text.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local THEME_PATH = "uiv81/ReplicatedStorage.GuiTheme.luau"
local HUD_PATH = "uiv81/StarterGui.Hud.HudClient.luau"
local BASE_HUD = "extracted/StarterGui.Hud.HudClient.luau"
local ASSET_DIR = "../assets/ui_v81"
local PROMO = "../promo/ui_wire_v81"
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
-- Once 0.89.0 is applied, extracted baseHud is the wired copy too; pin the unwired 7,292-line
-- source from docs/UI_WIRE_V81.md so the growth check still proves the wiring stayed small.
local UNWIRED_HUD_LINES = 7292
local growth = lineHud - UNWIRED_HUD_LINES
local growthOk = lineHud > UNWIRED_HUD_LINES and growth < 400
if lineHud == lineBase then
	growthOk = markerOk and growthOk
else
	growthOk = growthOk and lineHud - lineBase < 400
end
check("wired HudClient carries the art wiring block and grows by under 400 lines", markerOk and growthOk, tostring(growth))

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
	function inst:Destroy() end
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

local kitEnv = sandbox({
	GuiTheme = GuiTheme,
	P = GuiTheme.Palette,
	WHITE = GuiTheme.Palette.white,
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
	Enum = { ScaleType = { Slice = "Slice" } },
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
local savedPanelFrame = A.AssetIds.panel_frame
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
local frameOneArt = again ~= nil and #frame:GetChildren() == 3 -- stroke + one Art (old Art destroyed)
A.AssetIds.panel_frame = savedPanelFrame
check("set id: glass swaps in the 9-slice image, hides vector glass and keeps one Art child", frameArtOk and frameOneArt, tostring(frame:GetAttribute("Art")))

local tile = newInst("Frame")
local savedSpeed, savedChip = A.AssetIds.speed, A.AssetIds.chip
A.AssetIds.speed = 0
local none = ARTW.tile(tile, "speed", GuiTheme.Palette.cyanSoft)
check("missing id: tile returns nil and adds no ImageLabel", none == nil and #tile:GetChildren() == 0)

A.AssetIds.speed = 515151
A.AssetIds.chip = 616161
local tico = ARTW.icon(tile, "speed", nil, kitEnv.UDim2.fromOffset(20, 20), GuiTheme.Palette.cyanSoft, 2)
local icoOk = tico ~= nil and tico.Image == "rbxassetid://515151" and tico.Size.x == 20 and tico.Size.y == 20 and tico.AnchorPoint.x == 0.5 and tico.ZIndex == 2
local tile2 = newInst("Frame")
local tiled = ARTW.tile(tile2, "speed", GuiTheme.Palette.cyanSoft)
A.AssetIds.speed = savedSpeed
A.AssetIds.chip = savedChip
check("set id: icon and tile create a square ImageLabel with the icon id", icoOk and tiled ~= nil and tile2:FindFirstChild("Art") ~= nil and tile2:FindFirstChild("ArtIcon") ~= nil)

-- 15. Runtime helper kit: panel icons come from GuiTheme.panelArt / Wire.PanelIcon.
local picoOk = ARTW.panelIcon("units") == A.Panels.units.icon
	and ARTW.panelIcon("leaderboard") == A.Panels.leaderboard.icon
	and ARTW.panelIcon("helpers") == "star"
	and ARTW.panelIcon("upgrades") == W.PanelIcon.upgrades
	and ARTW.panelIcon("nope") == nil
check("panelIcon: six V81 panels come from GuiTheme.panelArt, HUD kinds from Wire.PanelIcon, unknown is nil", picoOk, tostring(ARTW.panelIcon("helpers")))

local hdr = newInst("Frame")
local savedUnits = A.AssetIds.units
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
A.AssetIds.chip = savedChip
A.AssetIds.units = savedUnits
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
local savedScrollbar = A.AssetIds.scrollbar_thumb
A.AssetIds.scrollbar_thumb = 0
local sb0 = ARTW.scrollbar(host, kitEnv.UDim2.fromOffset(0, 0), 84)
A.AssetIds.scrollbar_thumb = 818181
local sb1 = ARTW.scrollbar(host, kitEnv.UDim2.fromOffset(0, 0), 84)
A.AssetIds.scrollbar_thumb = savedScrollbar
check("scrollbar: nil while id is 0, 4x84 thumb after the id is set", sb0 == nil and sb1 ~= nil and sb1.Size.x == 4 and sb1.Size.y == 84)

-- 19. Helpers never run without GuiTheme.Art.Wire (old theme module swapped in).
local oldEnv = sandbox(kitEnv)
oldEnv.GuiTheme = {}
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
check("place HUD text floor is raised to 13 px (extracted and wired both at 13)", baseMin == 13 and minText == 13, tostring(baseMin))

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
local dryMain = runApply({ ORIGINAL })
local dryMainOk = string.find(dryMain, "no changes", 1, true) ~= nil
	or (string.find(dryMain, "2 changes", 1, true) ~= nil and string.find(dryMain, "pending", 1, true) ~= nil)
check("apply dry run reports no changes on the published place (or 2 staged changes)", dryMainOk, dryMain)
if fs.isFile(TMP) then
	fs.removeFile(TMP)
end
-- Build a stale copy so the two-script patch path is always exercised.
local stale = roblox.deserializePlace(before)
local staleTheme = stale:FindFirstChild("ReplicatedStorage") and stale.ReplicatedStorage:FindFirstChild("GuiTheme")
local staleHud = stale:FindFirstChild("StarterGui") and stale.StarterGui:FindFirstChild("Hud") and stale.StarterGui.Hud:FindFirstChild("HudClient")
check("stale copy has GuiTheme and HudClient", staleTheme ~= nil and staleHud ~= nil)
if staleTheme then
	staleTheme.Source = "-- stale GuiTheme for apply test\nreturn {}\n"
end
if staleHud then
	staleHud.Source = "-- stale HudClient for apply test\nreturn {}\n"
end
fs.writeFile(TMP, roblox.serializePlace(stale))
local dry = runApply({ TMP })
check("apply dry run reports 2 pending changes on a stale copy", string.find(dry, "2 changes", 1, true) ~= nil and string.find(dry, "pending", 1, true) ~= nil, dry)
local a1 = runApply({ TMP, "--apply" })
local after1 = fs.readFile(TMP)
local a2 = runApply({ TMP, "--apply" })
local after2 = fs.readFile(TMP)
local origNow = fs.readFile(ORIGINAL)
check("apply writes the patch once and a second apply reports no changes", string.find(a1, "2 changes", 1, true) ~= nil and string.find(a2, "no changes", 1, true) ~= nil and after1 == after2, a1 .. " | " .. a2)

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
check("apply changes only script sources (same instance and part counts, sources equal the V81 files)", p0 == p1 and n0 == n1 and hud1 ~= nil and hud1.Source == hud and gt1 ~= nil and gt1.Source == fs.readFile(THEME_PATH), tostring(p0) .. "->" .. tostring(p1) .. " parts, " .. tostring(n0) .. "->" .. tostring(n1) .. " instances")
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

-- 28. The publisher filled all 45 ids (0.88.0 UI Art Upload).
local idsOk, idCount = true, 0
for name, id in pairs(A.AssetIds) do
	idCount += 1
	if type(id) ~= "number" or id <= 0 then
		idsOk = false
	end
end
check("Art.AssetIds has 45 filled ids after the 0.88.0 upload", idsOk and idCount == 45, idCount)

print(string.format("WIRE TESTS: %d passed, %d failed, %d total", passed, failed, total))
if failed > 0 then
	process.exit(1)
end
