-- Read-only place dump for sections_v78. Run: lune run sections_v78/dump_place.luau
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local game = roblox.deserializePlace(fs.readFile("Place1.rbxl"))
local function find(p, n)
	for _, c in ipairs(p:GetChildren()) do if c.Name == n then return c end end
end
local ws = find(game, "Workspace")
local map = find(ws, "MapAdditions")
local out = {}
local function line(s) table.insert(out, s) end
local function walk(inst, depth, maxDepth)
	local kids = inst:GetChildren()
	table.sort(kids, function(a, b) return a.Name < b.Name end)
	for _, c in ipairs(kids) do
		local extra = ""
		if c:IsA("BasePart") then
			local p, s = c.CFrame.Position, c.Size
			local rx, ry, rz = c.CFrame:ToOrientation()
			extra = string.format(" pos=(%.2f,%.2f,%.2f) size=(%.2f,%.2f,%.2f) yaw=%.0f col=(%d,%d,%d) tr=%.2f collide=%s %s", p.X, p.Y, p.Z, s.X, s.Y, s.Z, math.deg(ry), c.Color.R*255, c.Color.G*255, c.Color.B*255, c.Transparency, tostring(c.CanCollide), c.ClassName)
			for _, d in ipairs(c:GetDescendants()) do
				if d:IsA("ProximityPrompt") then
					extra = extra .. string.format(" [PROMPT %s action='%s' obj='%s' key=%s dist=%.1f]", d.Name, d.ActionText, d.ObjectText, tostring(d.KeyboardKeyCode), d.MaxActivationDistance)
				elseif d:IsA("BillboardGui") then
					extra = extra .. string.format(" [BILLBOARD %s]", d.Name)
				end
			end
		else
			extra = " [" .. c.ClassName .. "]"
			for _, d in ipairs(c:GetDescendants()) do
				if d:IsA("ProximityPrompt") then
					extra = extra .. string.format(" [PROMPT %s action='%s' obj='%s' key=%s dist=%.1f]", d.Name, d.ActionText, d.ObjectText, tostring(d.KeyboardKeyCode), d.MaxActivationDistance)
				end
			end
		end
		line(string.rep("  ", depth) .. c.Name .. extra)
		if depth < maxDepth then walk(c, depth + 1, maxDepth) end
	end
end
line("== MapAdditions top ==")
for _, c in ipairs(map:GetChildren()) do line("  " .. c.Name .. " [" .. c.ClassName .. "]") end
line("== FULL TREE (depth 5) ==")
walk(map, 0, 5)
-- also list workspace non-map children
line("== Workspace children ==")
for _, c in ipairs(ws:GetChildren()) do line("  " .. c.Name .. " [" .. c.ClassName .. "]") end
line("== SpawnLocation ==")
local sp = find(ws, "SpawnLocation") or find(map, "SpawnLocation")
if sp then
	local p = sp.CFrame.Position
	line(string.format("SpawnLocation pos=(%.2f,%.2f,%.2f) size=(%.2f,%.2f,%.2f)", p.X, p.Y, p.Z, sp.Size.X, sp.Size.Y, sp.Size.Z))
end
fs.writeFile("sections_v78/place_dump.txt", table.concat(out, "\n"))
print("lines", #out)
