-- inspect_layout.luau: read-only layout dump for the 0.78.0 lighting pass.
-- Prints the yard, safe zone, spawn plaza, zone deco and zone art positions and sizes.
-- Run from devtools/: lune run atmosv78/inspect_layout.luau

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local game = roblox.deserializePlace(fs.readFile("../Place1.rbxl"))

local function vec(v: any): string
	return string.format("(%.1f, %.1f, %.1f)", v.X, v.Y, v.Z)
end

local function pos(p: any): string
	local ok, cf = pcall(function()
		return p.CFrame
	end)
	if ok then
		return vec(cf.Position)
	end
	return "?"
end

local function size(p: any): string
	local ok, s = pcall(function()
		return p.Size
	end)
	if ok then
		return vec(s)
	end
	return "?"
end

local WS = game:GetService("Workspace")
local MA = WS:FindFirstChild("MapAdditions")

for _, folderName in ipairs({ "Yard", "Zones" }) do
	local f = MA:FindFirstChild(folderName)
	print("== " .. folderName .. " ==")
	for _, c in ipairs(f:GetChildren()) do
		if c:IsA("Folder") then
			print(" FOLDER " .. c.Name .. " children=" .. #c:GetChildren())
			if folderName == "Yard" then
				local n = 0
				for _, d in ipairs(c:GetDescendants()) do
					if d:IsA("BasePart") and n < 26 then
						n += 1
						print(string.format("   %s [%s] pos=%s size=%s", d.ClassName, d.Name, pos(d), size(d)))
					end
				end
			elseif c.Name == "ZoneDeco_p1" then
				local n = 0
				for _, d in ipairs(c:GetDescendants()) do
					if d:IsA("BasePart") and n < 16 then
						n += 1
						print(string.format("   %s [%s] pos=%s size=%s", d.ClassName, d.Name, pos(d), size(d)))
					end
				end
			end
		elseif c:IsA("BasePart") then
			print(string.format(" %s [%s] pos=%s size=%s", c.ClassName, c.Name, pos(c), size(c)))
		end
	end
end

local YA = MA:FindFirstChild("ZoneArt")
if YA then
	for _, folder in ipairs(YA:GetChildren()) do
		print("ZoneArt." .. folder.Name .. " children=" .. #folder:GetChildren())
		local n = 0
		for _, m in ipairs(folder:GetChildren()) do
			if n < 9 then
				n += 1
				for _, d in ipairs(m:GetDescendants()) do
					if d:IsA("BasePart") then
						print(string.format("   %s [%s] pos=%s", m.Name, d.Name, pos(d)))
						break
					end
				end
			end
		end
	end
end
