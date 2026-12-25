-- inspect_atmos.luau: read-only place scanner for the 0.78.0 lighting and atmosphere pass.
-- Reads Place1.rbxl bytes and prints Lighting, sky, post effects, spawn, safe zone, zones, lights.
-- It never writes the place file. Run from devtools/: lune run atmosv78/inspect_atmos.luau

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local placePath = process.args[1] or "../Place1.rbxl"
local game = roblox.deserializePlace(fs.readFile(placePath))

local function num(v: number): string
	return tostring(math.floor(v * 1000 + 0.5) / 1000)
end

local function fmt(v: any): string
	local t = typeof(v)
	if t == "Color3" then
		return string.format("#%02X%02X%02X", math.floor(v.R * 255 + 0.5), math.floor(v.G * 255 + 0.5), math.floor(v.B * 255 + 0.5))
	elseif t == "Vector3" then
		return "(" .. num(v.X) .. ", " .. num(v.Y) .. ", " .. num(v.Z) .. ")"
	elseif t == "EnumItem" then
		return tostring(v.Name)
	elseif t == "CFrame" then
		return "pos" .. fmt(v.Position)
	elseif t == "number" then
		return num(v)
	end
	return tostring(v)
end

local function safe(fn: () -> any): any
	local ok, v = pcall(fn)
	if ok then
		return v
	end
	return nil
end

local function partPos(p: any): string
	local cf = safe(function()
		return p.CFrame
	end)
	if cf then
		return fmt(cf.Position)
	end
	local pos = safe(function()
		return p.Position
	end)
	if pos then
		return fmt(pos)
	end
	return "?"
end

local PROPS = {
	"ClockTime", "TimeOfDay", "Brightness", "Ambient", "OutdoorAmbient", "FogColor", "FogStart", "FogEnd",
	"GeographicLatitude", "ExposureCompensation", "EnvironmentDiffuseScale", "EnvironmentSpecularScale",
	"GlobalShadows", "ShadowSoftness", "Technology", "PrioritizeLightingQuality", "LightingStyle",
	"AmbientOcclusionIntensity", "CelestialBodiesShown", "SunAngularSize", "MoonAngularSize", "StarCount",
	"SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp", "SunTextureId", "MoonTextureId",
	"Density", "Offset", "Glare", "Haze", "Color", "Decay", "Enabled", "Intensity", "Size", "Threshold",
	"Spread", "Contrast", "Saturation", "TintColor", "Near", "Far", "FocusDistance", "InFocusRadius",
	"Cover", "Coverage", "Sharpness",
}

local function dumpInstance(inst: any, indent: string)
	print(indent .. inst.ClassName .. " [" .. tostring(inst.Name) .. "]")
	for _, p in ipairs(PROPS) do
		local ok, v = pcall(function()
			return (inst :: any)[p]
		end)
		if ok and v ~= nil then
			print(indent .. "  " .. p .. " = " .. fmt(v))
		end
	end
end

local Lighting = game:GetService("Lighting")
print("=== LIGHTING ===")
dumpInstance(Lighting, "")
for _, c in ipairs(Lighting:GetChildren()) do
	dumpInstance(c, "  ")
end

local Workspace = game:GetService("Workspace")
print("=== WORKSPACE CHILDREN ===")
for _, c in ipairs(Workspace:GetChildren()) do
	print("  " .. c.ClassName .. " " .. c.Name)
end

print("=== SPAWN + SAFE ZONE ===")
for _, d in ipairs(Workspace:GetDescendants()) do
	local lower = string.lower(d.Name)
	if d:IsA("BasePart") and (d.Name == "SpawnLocation" or lower == "safezonetext" or lower == "spawnplazaborder_n" or lower == "spawnplazaborder_s" or lower == "spawnplazaborder_e" or lower == "spawnplazaborder_w" or lower == "pavespawnplaza") then
		local size = safe(function()
			return fmt(d.Size)
		end) or "?"
		local color = safe(function()
			return fmt(d.Color)
		end) or "?"
		local material = safe(function()
			return tostring(d.Material)
		end) or "?"
		print(string.format("  %s [%s] pos=%s size=%s color=%s material=%s", d.ClassName, d.Name, partPos(d), size, color, material))
	end
end

print("=== MAPADDITIONS TOP ===")
local mapAdd = Workspace:FindFirstChild("MapAdditions")
local function dumpPart(p: any)
	local size = safe(function()
		return fmt(p.Size)
	end) or "?"
	local color = safe(function()
		return fmt(p.Color)
	end) or "?"
	local material = safe(function()
		return tostring(p.Material)
	end) or "?"
	print(string.format("  %s [%s] pos=%s size=%s color=%s material=%s", p.ClassName, p.Name, partPos(p), size, color, material))
end
local function modelPos(model: any): string
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			return partPos(d)
		end
	end
	return "?"
end

if mapAdd then
	for _, c in ipairs(mapAdd:GetChildren()) do
		if c:IsA("BasePart") then
			dumpPart(c)
		elseif c:IsA("Model") then
			print(string.format("  %s %s pos=%s", c.ClassName, c.Name, modelPos(c)))
		else
			print("  " .. c.ClassName .. " " .. c.Name)
		end
	end

	for _, folderName in ipairs({ "Zones", "Yard", "Gates", "PlotYard", "SkyClouds", "BaseFx" }) do
		local folder = mapAdd:FindFirstChild(folderName)
		if folder then
			print("=== MapAdditions." .. folderName .. " ===")
			for _, c in ipairs(folder:GetChildren()) do
				if c:IsA("BasePart") then
					dumpPart(c)
				elseif c:IsA("Model") then
					local parts = {}
					for _, d in ipairs(c:GetDescendants()) do
						if d:IsA("BasePart") and #parts < 2 then
							table.insert(parts, d.Name .. " " .. partPos(d))
						end
					end
					print(string.format("  %s %s pos=%s parts=%s", c.ClassName, c.Name, modelPos(c), table.concat(parts, "; ")))
				else
					print("  " .. c.ClassName .. " " .. c.Name)
				end
			end
		end
	end
end

print("=== LIGHTS IN WORKSPACE ===")
for _, d in ipairs(Workspace:GetDescendants()) do
	if d:IsA("Light") then
		local parent = d.Parent
		local pos = "(0, 0, 0)"
		if parent and parent:IsA("BasePart") then
			pos = partPos(parent)
		end
		local angle: any = -1
		local face: any = "-"
		if d:IsA("SpotLight") then
			angle = safe(function()
				return (d :: any).Angle
			end) or -1
		elseif d:IsA("SurfaceLight") then
			face = safe(function()
				return tostring((d :: any).Face)
			end) or "-"
		end
		local color = safe(function()
			return fmt((d :: any).Color)
		end) or "?"
		local brightness = safe(function()
			return string.format("%.2f", (d :: any).Brightness)
		end) or "?"
		local range = safe(function()
			return string.format("%.1f", (d :: any).Range)
		end) or "?"
		local shadows = safe(function()
			return tostring((d :: any).Shadows)
		end) or "?"
		local pname = safe(function()
			return parent and parent.Name or "?"
		end) or "?"
		local pclass = safe(function()
			return parent and parent.ClassName or "?"
		end) or "?"
		print(string.format("  %s in %s [%s] pos=%s color=%s bright=%s range=%s shadows=%s angle=%s face=%s", d.ClassName, pclass, pname, pos, color, brightness, range, shadows, tostring(angle), tostring(face)))
	end
end

print("=== EMITTERS / ATMOSPHERE-RELATED ===")
local counts = {}
for _, d in ipairs(Workspace:GetDescendants()) do
	if d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Beam") or d:IsA("Atmosphere") or d:IsA("Sky") or d:IsA("Clouds") or d:IsA("PostEffect") then
		counts[d.ClassName] = (counts[d.ClassName] or 0) + 1
	end
end
for k, v in pairs(counts) do
	print("  " .. k .. " = " .. v)
end
