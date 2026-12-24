-- validate_clips.luau: validates the shared R15 animation clips.
--   - local clips JSON (anim/clips/*.clips.json): joint names against the R15 set, rotation limits, loop closure
--   - generated .rbxmx files (anim/out/rbxmx/*.rbxmx) when present
--   - animation_ids.json consistency, and with --ids the uploaded Animation asset metadata via Open Cloud
--
-- Run from devtools/:
--   lune run anim/validate_clips.luau
--   ROBLOX_API_KEY=... lune run anim/validate_clips.luau --ids
-- Options: --root <repo root> (auto-detected: . or ..), --ids (check uploaded asset metadata)

local fs = require("@lune/fs")
local net = require("@lune/net")
local process = require("@lune/process")
local serde = require("@lune/serde")
local AnimClipCheck = require("./AnimClipCheck")

local args = process.args
local function has(name)
	for _, a in ipairs(args) do
		if a == name then
			return true
		end
	end
	return false
end

local function flag(name)
	for i, a in ipairs(args) do
		if a == name then
			return args[i + 1]
		end
	end
	return nil
end

local function fileExists(path)
	local ok = pcall(fs.readFile, path)
	return ok
end

local root = flag("--root")
if not root then
	if fileExists("animation_ids.json") then
		root = "."
	elseif fileExists("../animation_ids.json") then
		root = ".."
	else
		print("FAIL could not find the repository root (run from devtools/ or pass --root <dir>)")
		process.exit(1)
	end
end
root = string.gsub(root, "/+$", "")
local function repo(rel)
	return root .. "/" .. rel
end

local allOk = true
local function submit(report)
	print(AnimClipCheck.formatReport(report))
	if not report.ok then
		allOk = false
	end
end

-- 1. Local clips JSON.
local localByName = {}
for _, rel in ipairs({ "anim/clips/unit_animations.clips.json", "anim/clips/guardian_animations.clips.json", "anim/clips/player_animations.clips.json" }) do
	local path = repo(rel)
	if not fileExists(path) then
		print("FAIL missing clip file " .. rel)
		allOk = false
	else
		local ok, data = pcall(function()
			return serde.decode("json", fs.readFile(path))
		end)
		if not ok then
			print("FAIL could not decode " .. rel .. ": " .. tostring(data))
			allOk = false
		else
			submit(AnimClipCheck.checkLocalClips(data, rel))
			if type(data.clips) == "table" then
				for _, clip in ipairs(data.clips) do
					if type(clip) == "table" and type(clip.name) == "string" then
						localByName[clip.name] = clip
					end
				end
			end
		end
	end
end

-- 2. Generated .rbxmx files, when the uploader/preview build has written them.
local rbxmxChecked = 0
for _, name in ipairs(AnimClipCheck.OrderNames) do
	local rel = "anim/out/rbxmx/" .. name .. ".rbxmx"
	local path = repo(rel)
	if fileExists(path) then
		submit(AnimClipCheck.checkRbxmx(fs.readFile(path), rel))
		rbxmxChecked += 1
	end
end
if rbxmxChecked == 0 then
	print("NOTE no local anim/out/rbxmx/*.rbxmx files (run node anim/upload_animations.mjs --dry-run to build them)")
end

-- 3. Recorded ids (structure and agreement with the local clips).
local ids = nil
local idsPath = repo("animation_ids.json")
if fileExists(idsPath) then
	local ok, data = pcall(function()
		return serde.decode("json", fs.readFile(idsPath))
	end)
	if not ok then
		print("FAIL could not decode animation_ids.json: " .. tostring(data))
		allOk = false
	else
		ids = data
		submit(AnimClipCheck.checkIds(ids, localByName))
	end
else
	print("FAIL missing animation_ids.json")
	allOk = false
end

-- 4. Uploaded asset metadata (needs ROBLOX_API_KEY).
if has("--ids") then
	local key = process.env.ROBLOX_API_KEY
	if not key then
		print("FAIL --ids needs ROBLOX_API_KEY in the environment")
		allOk = false
	elseif ids and type(ids.clips) == "table" then
		for _, entry in ipairs(ids.clips) do
			local name = tostring(entry.name)
			local url = "https://apis.roblox.com/assets/v1/assets/" .. tostring(entry.id)
			local ok, res = pcall(net.request, {
				url = url,
				method = "GET",
				headers = { ["x-api-key"] = key },
			})
			if not ok then
				print(string.format("FAIL ids %s: request failed: %s", name, tostring(res)))
				allOk = false
			elseif not res.ok then
				print(string.format("FAIL ids %s: HTTP %s for asset %s", name, tostring(res.statusCode), tostring(entry.id)))
				allOk = false
			else
				local decoded, meta = pcall(function()
					return serde.decode("json", res.body)
				end)
				if not decoded or type(meta) ~= "table" then
					print(string.format("FAIL ids %s: could not decode metadata for asset %s", name, tostring(entry.id)))
					allOk = false
				else
					local expectedName = entry.displayName or ("SaMP R15 " .. name)
					local mod = meta.moderationResult and meta.moderationResult.moderationState or "Unknown"
					local problems = {}
					if tostring(meta.assetId) ~= tostring(entry.id) then
						table.insert(problems, string.format("assetId %s != recorded %s", tostring(meta.assetId), tostring(entry.id)))
					end
					if meta.assetType ~= "Animation" then
						table.insert(problems, string.format("assetType %s != Animation", tostring(meta.assetType)))
					end
					if meta.displayName ~= expectedName then
						table.insert(problems, string.format('displayName "%s" != "%s"', tostring(meta.displayName), expectedName))
					end
					if mod == "Rejected" then
						table.insert(problems, "moderation state is Rejected")
					end
					if #problems > 0 then
						print(string.format("FAIL ids %s (%s): %s", name, tostring(entry.id), table.concat(problems, "; ")))
						allOk = false
					else
						print(string.format('PASS ids %s -> %s Animation "%s" (%s)', name, tostring(entry.id), tostring(meta.displayName), mod))
					end
				end
			end
		end
	else
		print("FAIL --ids needs a readable animation_ids.json")
		allOk = false
	end
end

if allOk then
	print("ANIM CLIPS CHECK: PASS")
	process.exit(0)
else
	print("ANIM CLIPS CHECK: FAIL")
	process.exit(1)
end
