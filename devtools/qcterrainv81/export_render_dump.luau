--!strict
-- export_render_dump.luau: part dump that render_qcterrain.py reads (Ground and Terrain QC V81).
-- Same fields as terrain_v78/export_render_dump.luau plus Texture OffsetStudsU/V (ou, ov).
-- Read-only on the place. Run from the repo root:
--   lune run devtools/qcterrainv81/export_render_dump.luau Place1.rbxl /tmp/qct_before.json
--   lune run devtools/qcterrainv81/export_render_dump.luau /tmp/Place_qct.rbxl /tmp/qct_after.json

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local placePath = if process.args[1] then process.args[1] else "Place1.rbxl"
local outPath = if process.args[2] then process.args[2] else "devtools/qcterrainv81/render_dump.json"

local game = roblox.deserializePlace(fs.readFile(placePath))
local Workspace = game:GetService("Workspace")
local out = {}
for _, d in ipairs(Workspace:GetDescendants()) do
	if d:IsA("BasePart") and d.ClassName ~= "Terrain" then
		local pos, size = d.CFrame.Position, d.Size
		local full = d:GetFullName()
		local parent = string.match(full, "^(.*)%.[^%.]+$") or ""
		parent = string.gsub(parent, "^Workspace%.?", "")
		local cx0, cy0, cz0, r00, r01, r02, r10, r11, r12, r20, r21, r22 = d.CFrame:GetComponents()
		local tx = nil
		for _, ch in ipairs(d:GetChildren()) do
			if ch:IsA("Texture") or ch:IsA("Decal") then
				local content = ""
				local okC, c = pcall(function()
					return (ch :: any).TextureContent
				end)
				if okC and c then
					content = tostring(c)
				else
					local okD, c2 = pcall(function()
						return (ch :: any).ColorMapContent
					end)
					if okD and c2 then
						content = tostring(c2)
					end
				end
				tx = {
					k = ch:GetAttribute("TextureKey") or "",
					n = ch.Name,
					u = (ch :: any).StudsPerTileU or 0,
					v = (ch :: any).StudsPerTileV or 0,
					ou = (ch :: any).OffsetStudsU or 0,
					ov = (ch :: any).OffsetStudsV or 0,
					tr = (ch :: any).Transparency or 0,
					col = { (ch :: any).Color3.R, (ch :: any).Color3.G, (ch :: any).Color3.B },
					content = content,
				}
				break
			end
		end
		table.insert(out, {
			n = d.Name,
			p = parent,
			c = d.ClassName,
			pos = { pos.X, pos.Y, pos.Z },
			rm = { r00, r01, r02, r10, r11, r12, r20, r21, r22 },
			sz = { size.X, size.Y, size.Z },
			col = { d.Color.R, d.Color.G, d.Color.B },
			m = string.gsub(tostring(d.Material), "Enum%.Material%.", ""),
			t = d.Transparency,
			sh = string.gsub(tostring((d :: any).Shape), "Enum%.PartType%.", ""),
			tx = tx,
		})
	end
end
fs.writeFile(outPath, serde.encode("json", out))
local textured = 0
for _, p in ipairs(out) do
	if p.tx then
		textured += 1
	end
end
print(string.format("[qcterrainv81] dump %s: %d parts (%d textured) -> %s", placePath, #out, textured, outPath))
