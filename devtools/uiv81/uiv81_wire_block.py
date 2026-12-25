#!/usr/bin/env python3
"""uiv81_wire_block.py - the Luau helper table that wire_uiv81.py inserts into HudClient.

Every image lookup goes through GuiTheme (imageUrl, slice, panelArt, Art.Wire). When an asset id is 0,
imageUrl returns "" and each helper returns nil, so the vector glass look stays as the fallback.
The helpers live in one table (ARTW) so the top-level local count of HudClient barely changes.
"""

BLOCK = '''-- ===== V81 panel art wiring (0.81.0) =====
-- 9-slice frames and icons from assets/ui_v81. Every lookup goes through GuiTheme
-- (GuiTheme.imageUrl, GuiTheme.slice, GuiTheme.panelArt, GuiTheme.Art.Wire). While an asset id is 0
-- imageUrl returns "", every helper returns nil and the vector glass look stays as the fallback.
local ARTW = (function()
\tlocal ART = GuiTheme.Art
\tlocal wire = if ART then ART.Wire else nil
\tlocal kit = { wire = wire, panelArtTile = nil }

\tlocal function sliceRect(name)
\t\tlocal s = GuiTheme.slice(name)
\t\tif not s then
\t\t\treturn nil
\t\tend
\t\treturn Rect.new(s.center[1], s.center[2], s.center[3], s.center[4])
\tend

\t-- Hide the vector glass parts of a frame when its art image is on screen.
\tlocal function quiet(frame)
\t\tframe.BackgroundTransparency = 1
\t\tlocal stroke = frame:FindFirstChildOfClass("UIStroke")
\t\tif stroke then
\t\t\tstroke.Transparency = 1
\t\tend
\t\tlocal grad = frame:FindFirstChild("Gradient")
\t\tif grad and grad:IsA("UIGradient") then
\t\t\tgrad.Enabled = false
\t\tend
\t\tfor _, c in ipairs(frame:GetChildren()) do
\t\t\tif c:IsA("Frame") and (string.sub(c.Name, 1, 4) == "Tick" or string.sub(c.Name, 1, 4) == "Scan") then
\t\t\t\tc.Visible = false
\t\t\tend
\t\tend
\tend

\t-- Roblox image URL for an asset stem; "" while the id is 0 (vector fallback stays).
\tfunction kit.url(name)
\t\tif not wire or type(name) ~= "string" then
\t\t\treturn ""
\t\tend
\t\treturn GuiTheme.imageUrl(name)
\tend

\t-- 9-slice image child over an existing frame. Returns nil when the id is 0.
\tfunction kit.glass(frame, name, fixed)
\t\tlocal url = kit.url(name)
\t\tlocal sliceCenter = if url ~= "" then sliceRect(name) else nil
\t\tif url == "" or not sliceCenter then
\t\t\treturn nil
\t\tend
\t\tlocal prev = frame:FindFirstChild("Art")
\t\tif prev then
\t\t\tprev:Destroy()
\t\tend
\t\tlocal img = Instance.new("ImageLabel")
\t\timg.Name = "Art"
\t\timg.BackgroundTransparency = 1
\t\timg.BorderSizePixel = 0
\t\timg.Image = url
\t\timg.ScaleType = Enum.ScaleType.Slice
\t\timg.SliceCenter = sliceCenter
\t\tif fixed then
\t\t\timg.AnchorPoint = Vector2.new(0.5, 0.5)
\t\t\timg.Position = UDim2.fromScale(0.5, 0.5)
\t\t\timg.Size = UDim2.fromOffset(fixed.X, fixed.Y)
\t\telse
\t\t\timg.Position = UDim2.fromOffset(0, 0)
\t\t\timg.Size = UDim2.fromScale(1, 1)
\t\tend
\t\timg.ZIndex = 0
\t\timg.Parent = frame
\t\tquiet(frame)
\t\tframe:SetAttribute("Art", name)
\t\treturn img
\tend

\t-- Square icon image (1:1). Returns nil when the icon id is 0 (the glyph text stays).
\tfunction kit.icon(parent, name, pos, size, tint, zIndex, anchor)
\t\tlocal url = kit.url(name)
\t\tif url == "" then
\t\t\treturn nil
\t\tend
\t\tlocal img = Instance.new("ImageLabel")
\t\timg.Name = "ArtIcon"
\t\timg.BackgroundTransparency = 1
\t\timg.BorderSizePixel = 0
\t\timg.Image = url
\t\timg.ImageColor3 = tint or WHITE
\t\timg.Position = pos or UDim2.fromScale(0.5, 0.5)
\t\timg.Size = size or UDim2.fromOffset(18, 18)
\t\timg.AnchorPoint = anchor or Vector2.new(0.5, 0.5)
\t\timg.ZIndex = zIndex or 2
\t\timg.Parent = parent
\t\treturn img
\tend

\t-- Small tile: chip 9-slice plus a centred icon inside an existing glass frame.
\tfunction kit.tile(frame, iconName, tint)
\t\tif kit.url(iconName) == "" then
\t\t\treturn nil
\t\tend
\t\tkit.glass(frame, wire.Frame.chip)
\t\treturn kit.icon(frame, iconName, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.62, 0.62), tint, 2)
\tend

\t-- Scroll edge thumb (4 x 84) on a panel or list frame.
\tfunction kit.scrollbar(parent, pos, height)
\t\tlocal name = wire and wire.Frame.scrollbar or nil
\t\tlocal img = if name then kit.glass(parent, name) else nil
\t\tif not img then
\t\t\treturn nil
\t\tend
\t\timg.AnchorPoint = Vector2.new(1, 0)
\t\timg.Position = pos
\t\timg.Size = UDim2.fromOffset(4, height or 84)
\t\timg.ZIndex = 2
\t\treturn img
\tend

\t-- Header icon for a panel kind: the six V81 panel maps (GuiTheme.panelArt) first, then Wire.PanelIcon.
\tfunction kit.panelIcon(kind)
\t\tif not wire then
\t\t\treturn nil
\t\tend
\t\tlocal p = GuiTheme.panelArt(kind)
\t\tif p and p.icon then
\t\t\treturn p.icon
\t\tend
\t\treturn wire.PanelIcon[kind]
\tend

\t-- Header icon tile: chip 9-slice plus the icon for the open panel kind.
\tfunction kit.syncPanel(tile, kind)
\t\tif not wire or not tile then
\t\t\treturn nil
\t\tend
\t\tlocal icoName = kit.panelIcon(kind)
\t\tif not icoName then
\t\t\treturn nil
\t\tend
\t\tkit.glass(tile, wire.Frame.chip)
\t\tlocal old = tile:FindFirstChild("ArtIcon")
\t\tif old then
\t\t\told:Destroy()
\t\tend
\t\treturn kit.icon(tile, icoName, UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.62, 0.62), P.cyanSoft, 4)
\tend

\t-- Toggle state for a button whose art is a toggle (on / off).
\tfunction kit.setToggle(button, on)
\t\tif button then
\t\t\tbutton:SetAttribute("ArtOn", on == true)
\t\tend
\tend

\t-- Asset name for a button in a given look state.
\tfunction kit.buttonAsset(button, stateName)
\t\tlocal kind = button:GetAttribute("ArtKind")
\t\tif not wire or not kind then
\t\t\treturn nil
\t\tend
\t\tlocal def = wire.Button[kind]
\t\tif not def then
\t\t\treturn nil
\t\tend
\t\tif def.on or def.off then
\t\t\treturn if button:GetAttribute("ArtOn") == true then def.on else def.off
\t\tend
\t\tif stateName == "disabled" then
\t\t\treturn def.disabled or def.normal
\t\telseif stateName == "active" or (def.active and button:GetAttribute("ArtOn") == true) then
\t\t\treturn def.pressed or def.active or def.normal
\t\tend
\t\treturn def.normal
\tend

\treturn kit
end)()

'''
