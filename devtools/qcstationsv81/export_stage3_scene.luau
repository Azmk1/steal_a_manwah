--!strict
-- export_stage3_scene.luau: read-only scene dump for the stage 3 phone renders.
-- Run from devtools/:
--   lune run qcstationsv81/export_stage3_scene.luau ../Place1.rbxl qcstationsv81/stage3_scene_before.json
--   lune run qcstationsv81/export_stage3_scene.luau /tmp/place_s3.rbxl qcstationsv81/stage3_scene_after.json
-- Dumps, for 8 sign views at phone eye height (ground + 5.0) and 11 studs in front of the sign face:
--   * the visible BaseParts around the sign (box proxy input for render_qcstations_v81.render)
--   * every GUI root that draws text there: billboards (adornee centre, offset, UDim2 size) and
--     SurfaceGui faces (part, face), with each Frame / TextLabel chain from the root down (raw
--     UDim2 position and size, colours, alpha, text, TextScaled, TextWrapped). No layout maths
--     happens here: render_stage3_v81.py applies the same phone model as the Luau check.
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local placePath = process.args[1] or "../Place1.rbxl"
local outPath = process.args[2] or "qcstationsv81/stage3_scene.json"
local game = roblox.deserializePlace(fs.readFile(placePath))
local ws = game:GetService("Workspace")
local MA = "Workspace.MapAdditions."

local function resolve(path: string): any?
	local cur: any = game
	for seg in string.gmatch(path, "[^%.]+") do
		if cur == nil then
			return nil
		end
		cur = cur:FindFirstChild(seg)
	end
	return cur
end

local function faceName(inst: any): string
	local f = tostring(inst.Face)
	if string.find(f, "Front", 1, true) then
		return "Front"
	end
	if string.find(f, "Back", 1, true) then
		return "Back"
	end
	return f
end

local function vec(v: any): { number }
	return { v.X, v.Y, v.Z }
end

local function rgbOf(c: any): { number }
	return { math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5) }
end

local function udim(u: any): { number }
	return { u.X.Scale, u.X.Offset, u.Y.Scale, u.Y.Offset }
end

local function partRec(c: any): any
	local cf = c.CFrame
	local p = cf.Position
	local shape = "Block"
	if c:IsA("Part") then
		local sh = tostring(c.Shape)
		if string.find(sh, "Cylinder") then
			shape = "Cylinder"
		elseif string.find(sh, "Ball") then
			shape = "Ball"
		end
	end
	return {
		name = c.Name,
		x = p.X,
		y = p.Y,
		z = p.Z,
		sx = c.Size.X,
		sy = c.Size.Y,
		sz = c.Size.Z,
		right = vec(cf.RightVector),
		up = vec(cf.UpVector),
		look = vec(cf.LookVector),
		r = math.floor(c.Color.R * 255 + 0.5),
		g = math.floor(c.Color.G * 255 + 0.5),
		b = math.floor(c.Color.B * 255 + 0.5),
		transparency = c.Transparency,
		material = (string.gsub(tostring(c.Material), "^Enum%.Material%.", "")),
		shape = shape,
	}
end

local GUI_CLASSES: { [string]: boolean } = { Frame = true, TextLabel = true, TextButton = true, ImageLabel = true, ImageButton = true }

local function collectItems(root: any): { any }
	local items: { any } = {}
	local function walk(inst: any, chain: { any })
		for _, c in ipairs(inst:GetChildren()) do
			if GUI_CLASSES[c.ClassName] then
				local link = { pos = udim(c.Position), size = udim(c.Size) }
				local nextChain: { any } = table.clone(chain)
				table.insert(nextChain, link)
				local visible = true
				if c.ClassName == "Frame" or c.ClassName == "ImageLabel" or c.ClassName == "ImageButton" then
					visible = c.Visible == true and c.BackgroundTransparency < 0.98
				end
				if visible then
					local rec: any = { chain = nextChain, cls = c.ClassName }
					if c.ClassName == "TextLabel" or c.ClassName == "TextButton" then
						rec.text = c.Text
						rec.textScaled = c.TextScaled == true
						rec.textWrapped = c.TextWrapped == true
						rec.textColor3 = rgbOf(c.TextColor3)
						rec.textSize = c.TextSize
					else
						rec.bgColor3 = rgbOf(c.BackgroundColor3)
						rec.alpha = 1 - c.BackgroundTransparency
					end
					table.insert(items, rec)
				end
				walk(c, nextChain)
			end
		end
	end
	walk(root, {})
	return items
end

local GATES = {
	{ 1, "ZoneGate_1_The_Sound_of_Your_Heart", 366.0 },
	{ 2, "ZoneGate_2_Lookism", 166.0 },
	{ 3, "ZoneGate_3_Wind_Breaker", -34.0 },
	{ 4, "ZoneGate_4_Noblesse", -234.0 },
	{ 5, "ZoneGate_5_Tower_of_God", -434.0 },
	{ 6, "ZoneGate_6_Solo_Leveling", -634.0 },
}

local function gateView(n: number): any
	for _, gt in ipairs(GATES) do
		if gt[1] == n then
			return { n = gt[1], gname = gt[2], gz = gt[3] }
		end
	end
	return nil
end

-- Each view: camera = 11 studs horizontally in front of the sign face at eye height (ground + 5.0),
-- aimed at the text centre; FOV 70 (Roblox default phone vertical field of view).
local VIEWS: { any } = {}
-- two zone gates (1 = mixed text, 2 = longest speed line "NEEDS 100 SPEED")
for _, n in ipairs({ 1, 2 }) do
	local g = gateView(n)
	local gz = g.gz
	table.insert(VIEWS, {
		key = "gate" .. n .. "_speed",
		label = "Zone " .. n .. " gate: speed plate + banner strip",
		ground = 16.2,
		cam = { pos = { -183.5, 21.2, gz + 11.9 }, target = { -183.5, 34.6, gz + 0.9 }, fov = 70 },
		box = { -183.5, 37.0, gz + 1.0, 82, 13, 3.5 },
		guis = {
			{ kind = "billboard", paths = { MA .. "Gates." .. g.gname .. ".SpeedReqAnchor.Label", MA .. "Gates." .. g.gname .. ".QcS2_GateSpeedPlate.Label" } },
		},
	})
end
-- two zone signs (zone 1 = longest title, zone 2 = second zone)
for _, n in ipairs({ 1, 2 }) do
	local g = gateView(n)
	local z0 = g.gz - 76.0
	table.insert(VIEWS, {
		key = "zone" .. n .. "_sign",
		label = "Zone " .. n .. " sign",
		ground = 16.22,
		cam = { pos = { -183.5, 21.22, z0 + 11.55 }, target = { -183.5, 24.2, z0 + 0.4 }, fov = 70 },
		box = { -183.5, 24.2, z0 + 0.35, 17, 8, 1.6 },
		guis = {
			{ kind = "billboard", paths = { MA .. "Signs.Label_ZoneLabel_p" .. n } },
		},
	})
end
table.insert(VIEWS, {
	key = "altar_sign",
	label = "Rebirth altar sign",
	ground = 16.16,
	cam = { pos = { 72, 21.16, 703.35 - 11.2 }, target = { 72, 24.3, 703.35 }, fov = 70 },
	box = { 72, 24.1, 703.35, 8, 5.5, 1.6 },
	guis = {
		{ kind = "billboard", paths = { MA .. "RebirthAltar.AltarSignAnchor.AltarSign" } },
	},
})
table.insert(VIEWS, {
	key = "upgrade_board",
	label = "Upgrade board",
	ground = 16.16,
	cam = { pos = { -262, 21.16, 655.92 - 11.0 }, target = { -262, 25.26, 656 }, fov = 70 },
	box = { -262, 25.26, 656, 5, 4, 1.2 },
	guis = {
		{ kind = "billboard", paths = { MA .. "Yard.Props.UpgradeBoardModel.BoardSign.Label" } },
	},
})
table.insert(VIEWS, {
	key = "spawn_sign",
	label = "Spawn sign header",
	ground = 16.16,
	cam = { pos = { -188, 21.16, 422.5 - 0.35 - 11.0 }, target = { -188, 24.4, 422.5 }, fov = 70 },
	box = { -188, 24.46, 422.5, 8.5, 2.6, 1.2 },
	guis = {
		{ kind = "surface", part = MA .. "SectionsV78.SafeZone.SpawnFrame.SpawnFrame_Header", gui = "V78SpanHeaderFront", face = "Front" },
	},
})
table.insert(VIEWS, {
	key = "helper_stand",
	label = "Helper stand board",
	ground = 16.16,
	cam = { pos = { 42, 21.16, 690.9 - 0.2 - 11.0 }, target = { 42, 21.5, 690.9 }, fov = 70 },
	box = { 42, 21.51, 690.9, 6.8, 3.2, 1.0 },
	guis = {
		{ kind = "surface", part = MA .. "HelperStand.Board", gui = "WindowGui", face = "Front" },
	},
})

local parts: { any } = {}
for _, c in ipairs(ws:GetDescendants()) do
	if c:IsA("BasePart") and c.ClassName ~= "Terrain" and c.Transparency < 0.98 then
		table.insert(parts, c)
	end
end

local viewsOut: { any } = {}
for _, v in ipairs(VIEWS) do
	local bx, by, bz, hx, hy, hz = v.box[1], v.box[2], v.box[3], v.box[4], v.box[5], v.box[6]
	local pv: { any } = {}
	-- synthetic ground slab so the sign has a floor line in the frame
	table.insert(pv, {
		name = "Stage3Ground",
		x = bx,
		y = v.ground - 0.1,
		z = bz,
		sx = 90,
		sy = 0.2,
		sz = 60,
		right = { 1, 0, 0 },
		up = { 0, 1, 0 },
		look = { 0, 0, -1 },
		r = 10,
		g = 25,
		b = 50,
		transparency = 0,
		material = "SmoothPlastic",
		shape = "Block",
	})
	for _, c in ipairs(parts) do
		local p = c.CFrame.Position
		if math.abs(p.X - bx) <= hx and math.abs(p.Y - by) <= hy and math.abs(p.Z - bz) <= hz then
			table.insert(pv, partRec(c))
		end
	end
	local guisOut: { any } = {}
	for _, gs in ipairs(v.guis) do
		if gs.kind == "billboard" then
			local root: any = nil
			for _, path in ipairs(gs.paths) do
				local r = resolve(path)
				if r ~= nil and r:IsA("BillboardGui") then
					root = r
					break
				end
			end
			if root ~= nil then
				local ad = root.Adornee
				if ad == nil or not ad:IsA("BasePart") then
					error("billboard adornee missing: " .. root:GetFullName())
				end
				local off = root.StudsOffset
				if math.abs(off.X) + math.abs(off.Y) + math.abs(off.Z) < 1e-9 then
					off = root.StudsOffsetWorldSpace
				end
				table.insert(guisOut, {
					kind = "billboard",
					adornee = vec(ad.CFrame.Position),
					offset = vec(off),
					size = udim(root.Size),
					items = collectItems(root),
				})
			end
		else
			local part = resolve(gs.part)
			if part ~= nil and part:IsA("BasePart") then
				for _, c in ipairs(part:GetChildren()) do
					if c:IsA("SurfaceGui") and c.Name == gs.gui and faceName(c) == gs.face then
						local cf = part.CFrame
						table.insert(guisOut, {
							kind = "surface",
							centre = vec(cf.Position),
							right = vec(cf.RightVector),
							up = vec(cf.UpVector),
							faceW = part.Size.X,
							faceH = part.Size.Y,
							items = collectItems(c),
						})
					end
				end
			end
		end
	end
	table.insert(viewsOut, {
		key = v.key,
		label = v.label,
		ground = v.ground,
		cam = v.cam,
		parts = pv,
		guis = guisOut,
	})
end

fs.writeFile(outPath, serde.encode("json", { source = placePath, views = viewsOut }, true))
print(string.format("[qcstationsv81] stage 3 scene %s: %d views from %s", outPath, #viewsOut, placePath))
