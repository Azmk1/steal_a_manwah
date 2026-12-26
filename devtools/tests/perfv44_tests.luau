--!strict
-- perfv44_tests.luau: 0.44.0 (Roblox v44) performance guard pass.
-- Covers the FPS meter, the auto SLOW MODE hint rule (once per session, answer respected),
-- the budgets per category measured from Place1.rbxl, the startup guard, the ring merge
-- and that every unit, guardian and zone prop id referenced by code exists in the place.
-- Run from devtools/:  lune run tests/perfv44_tests.luau

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local process = require("@lune/process")
local serde = require("@lune/serde")

local BASE = getfenv(0)
local OUT_DIR = "extracted/"

local function sandbox(extra)
	return setmetatable(extra or {}, { __index = BASE })
end

local function loadModule(path, env)
	local src = fs.readFile(path)
	local chunk, err = loadstring(src, "@" .. path)
	if not chunk then
		error("Could not compile " .. path .. ": " .. tostring(err))
	end
	setfenv(chunk, env)
	return chunk()
end

local function readExtracted(name)
	return fs.readFile(OUT_DIR .. name)
end

local passed, failed = 0, 0
local failures = {}

local function check(cond, msg)
	if not cond then
		error(msg or "check failed", 2)
	end
end

local function eq(actual, expected, label)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", label or "value", tostring(expected), tostring(actual)), 2)
	end
end

local function contains(haystack, needle, label)
	if type(haystack) ~= "string" or string.find(haystack, needle, 1, true) == nil then
		error((label or "text") .. ": missing " .. tostring(needle), 2)
	end
end

local function test(name, fn)
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		failed += 1
		table.insert(failures, name .. " -> " .. tostring(err))
		print("FAIL  " .. name .. " -> " .. tostring(err))
	end
end

local PerfLogic = loadModule(OUT_DIR .. "ReplicatedStorage.PerfLogic.luau", sandbox({}))
local LoopScanner = loadModule("perf/LoopScanner.luau", sandbox({}))
local place = roblox.deserializePlace(fs.readFile("../Place1.rbxl"))
local MapAdditions = place:FindFirstChild("Workspace"):FindFirstChild("MapAdditions")
local ServerStorage = place:FindFirstChild("ServerStorage")

-- ===== 1. FPS meter =====
test("fps meter: counts frames and reports rounded fps once per second", function()
	local meter = PerfLogic.newMeter()
	local fps = nil
	for _ = 1, 59 do
		fps = PerfLogic.markFrame(meter, 1 / 60)
		check(fps == nil, "no readout before one second")
	end
	fps = PerfLogic.markFrame(meter, 1 / 60)
	eq(fps, 60, "60 frames in 1 s reports 60 fps")
	eq(meter.fps, 60, "meter keeps the last fps")
	eq(meter.samples, 1, "one sample")
	-- 8 fps: 8 frames over one second.
	for _ = 1, 7 do
		check(PerfLogic.markFrame(meter, 0.125) == nil, "still counting")
	end
	eq(PerfLogic.markFrame(meter, 0.125), 8, "8 fps sample")
	eq(meter.samples, 2, "two samples")
end)

test("fps meter: ignores bad delta times and formats fps with the current mode", function()
	local meter = PerfLogic.newMeter()
	eq(PerfLogic.markFrame(meter, 0), nil, "zero dt ignored")
	eq(PerfLogic.markFrame(meter, -1), nil, "negative dt ignored")
	eq(PerfLogic.markFrame(meter, 0 / 0), nil, "NaN dt ignored")
	eq(meter.frames, 0, "no frames counted")
	eq(PerfLogic.meterText(58, false), "58 FPS · FULL", "full mode text")
	eq(PerfLogic.meterText(27.4, true), "27 FPS · SLOW MODE", "slow mode text")
	eq(PerfLogic.meterText(-3, false), "0 FPS · FULL", "negative fps clamps to 0")
	eq(PerfLogic.modeText(false), "FULL", "mode full")
	eq(PerfLogic.modeText(true), "SLOW MODE", "mode slow")
	eq(PerfLogic.MeterSeconds, 1, "updates about once a second")
end)

test("fps meter: SETTINGS has a toggle and a hidden readout wired in the HUD", function()
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	contains(hud, 'require(ReplicatedStorage:WaitForChild("PerfLogic"))', "HUD requires PerfLogic")
	contains(hud, '"FpsMeterSettingLabel"', "settings row label")
	contains(hud, '"FpsMeterToggle"', "settings toggle button")
	contains(hud, '"FpsMeterValue"', "meter readout label")
	contains(hud, "if fpsMeterOn then", "readout built only when the meter is on")
	contains(hud, "local fpsMeterOn = false", "off by default")
	contains(hud, "PerfLogic.meterText(fps, slowMode)", "readout shows fps and mode")
	contains(hud, "PerfLogic.markFrame(perfMeter, dt)", "meter counts frames")
	contains(hud, 'local slowHint = Instance.new("Frame")', "auto hint banner built")
end)

-- ===== 2. Auto SLOW MODE hint =====
test("hint: shows once after about ten seconds of low fps", function()
	local hint = PerfLogic.newHint()
	for _ = 1, 9 do
		eq(PerfLogic.feedHint(hint, 18, false), false, "no hint before ten seconds")
	end
	eq(PerfLogic.feedHint(hint, 18, false), true, "hint at ten seconds")
	eq(hint.shown, true, "marked shown")
	for _ = 1, 30 do
		eq(PerfLogic.feedHint(hint, 12, false), false, "never shown a second time")
	end
	eq(PerfLogic.HintSeconds, 10, "ten second window")
	eq(PerfLogic.LowFps, 24, "low fps threshold")
end)

test("hint: a recovered frame rate resets the low streak", function()
	local hint = PerfLogic.newHint()
	for _ = 1, 9 do
		PerfLogic.feedHint(hint, 20, false)
	end
	eq(PerfLogic.feedHint(hint, 30, false), false, "good fps resets")
	eq(hint.lowSeconds, 0, "low streak cleared")
	for _ = 1, 9 do
		eq(PerfLogic.feedHint(hint, 20, false), false, "streak restarts from zero")
	end
	eq(PerfLogic.feedHint(hint, 20, false), true, "shows after a full ten seconds again")
end)

test("hint: never shows while SLOW MODE is on", function()
	local hint = PerfLogic.newHint()
	for _ = 1, 20 do
		eq(PerfLogic.feedHint(hint, 10, true), false, "slow mode suppresses the hint")
	end
	eq(hint.shown, false, "not shown")
	eq(hint.lowSeconds, 0, "streak stays empty")
end)

test("hint: answer respected, never shows again, sampler stops", function()
	local hint = PerfLogic.newHint()
	check(PerfLogic.needsSampler(hint, false, false) == true, "sampler needed before the hint is decided")
	for _ = 1, 10 do
		PerfLogic.feedHint(hint, 15, false)
	end
	eq(hint.shown, true, "hint shown")
	eq(PerfLogic.answerHint(hint, "maybe"), false, "only on/off are valid answers")
	eq(hint.decided, false, "invalid answer changes nothing")
	eq(PerfLogic.answerHint(hint, "off"), true, "first answer accepted")
	eq(hint.decided, true, "decided")
	eq(hint.answered, "off", "answer stored")
	eq(PerfLogic.answerHint(hint, "on"), false, "a second answer is ignored")
	eq(PerfLogic.answerHint(hint, "off"), false, "repeat answer ignored")
	eq(hint.answered, "off", "first answer stays")
	eq(PerfLogic.feedHint(hint, 12, false), false, "never shows again after the answer")
	eq(PerfLogic.needsSampler(hint, false, false), false, "sampler stops after the answer")
	eq(PerfLogic.needsSampler(hint, true, false), true, "meter keeps the sampler while it is on")
	local hint2 = PerfLogic.newHint()
	for _ = 1, 10 do
		PerfLogic.feedHint(hint2, 15, false)
	end
	eq(PerfLogic.answerHint(hint2, "on"), true, "turn on answer accepted")
	eq(hint2.answered, "on", "on stored")
	eq(PerfLogic.feedHint(hint2, 10, false), false, "never shows again after turning it on")
end)

test("hint: HUD wiring shows one banner, answers once and turns SLOW MODE on", function()
	local hud = readExtracted("StarterGui.Hud.HudClient.luau")
	contains(hud, "PerfLogic.newHint()", "one hint state")
	contains(hud, 'PerfLogic.answerHint(perfHint, "on")', "turn on answer")
	contains(hud, 'PerfLogic.answerHint(perfHint, "off")', "dismiss answer")
	contains(hud, "PerfLogic.feedHint(perfHint, fps, slowMode)", "hint fed by the meter sample")
	contains(hud, "if not slowMode then", "only switches SLOW MODE when it is off")
end)

-- ===== 3. Budgets per category =====
local function countWorkspace()
	local parts, transparent, lights, emitters, surfaceGuis, billboardGuis, images = 0, 0, 0, 0, 0, 0, 0
	for _, d in ipairs(place:FindFirstChild("Workspace"):GetDescendants()) do
		if d:IsA("BasePart") then
			parts += 1
			if d.Transparency < 1 then
				transparent += 1
			end
		elseif d:IsA("Light") then
			lights += 1
		elseif d:IsA("ParticleEmitter") and d.Enabled then
			emitters += 1
		elseif d:IsA("SurfaceGui") then
			surfaceGuis += 1
		elseif d:IsA("BillboardGui") then
			billboardGuis += 1
		elseif d:IsA("ImageLabel") or d:IsA("ImageButton") then
			images += 1
		end
	end
	return {
		parts = parts,
		visible = transparent,
		lights = lights,
		emitters = emitters,
		guis = surfaceGuis + billboardGuis + images,
	}
end

local function measuredBudgets(): { [string]: number }
	local ZoneDetail = loadModule(OUT_DIR .. "ReplicatedStorage.ZoneDetailCatalog.luau", sandbox({}))
	local repeatPropParts, oldZoneArtParts, landmarkParts = 0, 0, 0
	for _, z in ipairs(ZoneDetail.ZoneList) do
		local c = ZoneDetail.Counts[z.id]
		repeatPropParts += c.repeatPropParts
		oldZoneArtParts += c.oldZoneArtParts
		landmarkParts += c.landmarkParts
	end
	-- Runtime parts: repeat props + old zone art + landmarks + base props (8 + 8 + 5) +
	-- prop swap net + 3 display helper rigs (254, from docs/PERFORMANCE_AUDIT.md and PropManifest).
	-- QC Pickup V81 (0.106.0): the carried pack model adds 3 runtime parts.
	local runtimeParts = repeatPropParts + oldZoneArtParts + landmarkParts + 21 + 254 + 3
	local ws = countWorkspace()
	-- Textures: unique image asset ids in replicated place content + hatch/movement/feel scripts.
	local imageIds: { [string]: boolean } = {}
	local function addIds(source: string)
		for id in string.gmatch(source, "rbxassetid://(%d+)") do
			imageIds[id] = true
		end
	end
	addIds(readExtracted("StarterPlayer.StarterPlayerScripts.HatchClient.luau"))
	addIds(readExtracted("StarterPlayer.StarterPlayerScripts.MovementVfx.MovementVfx.luau"))
	addIds(readExtracted("StarterPlayer.StarterPlayerScripts.MovementVfx.AmbientWind.luau"))
	addIds(readExtracted("ReplicatedStorage.FeelLogic.luau"))
	-- Remove the 6 hatch sound ids (Hum, Tick, Rattle, Rip, Burst, Appear): not textures.
	for _, soundId in ipairs({
		"140154812867827",
		"97874412510930",
		"102010471451614",
		"77367033604365",
		"128683805480339",
		"103634509110748",
	}) do
		imageIds[soundId] = nil
	end
	-- One extra unique image in the saved place (the sky; the card back is already in HatchClient).
	imageIds["place_sky"] = true
	local textureCount = 0
	for _ in pairs(imageIds) do
		textureCount += 1
	end
	-- Per-frame scripts: every RunService hook in the active scripts minus the gated ones.
	local hookTotal = 0
	local gated = 0
	for _, name in ipairs(fs.readDir(OUT_DIR)) do
		if string.sub(name, -5) == ".luau" then
			local source = readExtracted(name)
			local count = LoopScanner.countHooks(LoopScanner.scan(source, name)).runService
			hookTotal += count
			if
				name == "StarterGui.Hud.HudClient.luau"
				or name == "StarterPlayer.StarterPlayerScripts.FirstHelpClient.luau"
				or name == "ReplicatedStorage.FeelController.luau"
			then
				gated += count
			end
		end
	end
	local perFrameScripts = hookTotal - gated
	-- Active emitters at rest: saved place emitters + the 2 ambient breeze emitters.
	local emitters = ws.emitters + 2
	-- Draw calls: visible saved parts + runtime parts + GUI panels/images + 9 runtime art panels.
	local runtimePanels = 9
	local drawCalls = ws.visible + runtimeParts + ws.guis + runtimePanels
	return {
		parts = ws.parts + runtimeParts,
		drawCalls = drawCalls,
		textures = textureCount,
		lights = ws.lights,
		particleEmitters = emitters,
		perFrameScripts = perFrameScripts,
	}
end

test("budgets: the place is inside every per-category budget", function()
	local measured = measuredBudgets()
	local violations = PerfLogic.budgetViolations(measured)
	eq(#violations, 0, "budget violations: " .. table.concat(violations, "; "))
	eq(measured.parts, 2864, "rendered parts (saved 1,967 + runtime 896 + Terrain 1)")
	eq(measured.drawCalls, 2888, "draw call estimate (plus 1 transient pickup ring host = 2,889 peak)")
	eq(measured.textures, 30, "unique image assets")
	eq(measured.lights, 41, "Workspace lights (13 + 28 ZoneAtmos glow hosts off at rest)")
	eq(measured.particleEmitters, 2, "active emitters at rest")
	eq(measured.perFrameScripts, 5, "unconditional per-frame hooks (0.67.0: 7 -> 5)")
	-- Owner decision 0.44.0 budgets.
	eq(PerfLogic.Budget.parts, 3000, "parts budget")
	eq(PerfLogic.Budget.drawCalls, 3000, "draw calls budget")
	eq(PerfLogic.Budget.textures, 30, "textures budget")
	eq(PerfLogic.Budget.lights, 41, "lights budget")
	eq(PerfLogic.Budget.particleEmitters, 2, "emitter budget")
	eq(PerfLogic.Budget.perFrameScripts, 5, "per-frame script budget")
end)

test("budgets: budgetViolations reports every category over its budget", function()
	local over = {
		parts = 4000,
		drawCalls = 9999,
		textures = 10,
		lights = 99,
		particleEmitters = 0,
		perFrameScripts = 10,
	}
	local violations = PerfLogic.budgetViolations(over)
	eq(#violations, 4, "four violations")
	local found = {}
	for _, item in ipairs(violations) do
		found[string.match(item, "^(%a+)")] = true
	end
	check(found.parts and found.lights and found.perFrameScripts and found.drawCalls, "named categories")
	check(found.textures == nil and found.particleEmitters == nil, "categories inside budget are not listed")
end)

test("budgets: per-zone lights and gates keep their positions, rings merged into fewer parts", function()
	local zoneDetail = MapAdditions:FindFirstChild("ZoneDetail")
	check(zoneDetail ~= nil, "ZoneDetail exists")
	for _, zoneFolder in ipairs(zoneDetail:GetChildren()) do
		local lights = 0
		for _, d in ipairs(zoneFolder:GetDescendants()) do
			if d:IsA("Light") then
				lights += 1
			end
		end
		check(lights <= PerfLogic.MaxZoneLights, zoneFolder.Name .. " at most " .. PerfLogic.MaxZoneLights .. " light")
	end
	-- Guardian QC V81 stage 3 (0.107.0): nests rebuilt 10 -> 9 parts each (-1 part per zone).
	local expectDeco = { p1 = 76, p2 = 67, p3 = 81, p4 = 76, p5 = 102, p6 = 76 }
	local zones = MapAdditions:FindFirstChild("Zones")
	for zone, expected in pairs(expectDeco) do
		local folder = zones:FindFirstChild("ZoneDeco_" .. zone)
		check(folder ~= nil, "ZoneDeco_" .. zone .. " exists")
		local count = 0
		for _, d in ipairs(folder:GetDescendants()) do
			if d:IsA("BasePart") then
				count += 1
			end
		end
		eq(count, expected, "ZoneDeco_" .. zone .. " merged part count")
		eq(folder:GetAttribute("PerfV44RingMerge"), true, "ZoneDeco_" .. zone .. " ring merge marker")
	end
	local gates = MapAdditions:FindFirstChild("Gates")
	check(gates ~= nil and #gates:GetChildren() > 0, "gates folder kept")
end)

-- ===== 4. Startup guard =====
local function mockInstance(name: string, className: string, children: { any }?)
	local inst: any = { Name = name, ClassName = className, _children = children or {} }
	function inst:FindFirstChild(childName: string, recursive: boolean?)
		for _, child in ipairs(self._children) do
			if child.Name == childName then
				return child
			end
			if recursive == true then
				local deep = child:FindFirstChild(childName, true)
				if deep then
					return deep
				end
			end
		end
		return nil
	end
	function inst:IsA(want: string)
		return self.ClassName == want
	end
	return inst
end

test("startup guard: logs and skips a missing model or GUI object instead of erroring", function()
	local logs = {}
	local log = function(message: string)
		table.insert(logs, message)
	end
	local root = mockInstance("MapAdditions", "Model", { mockInstance("ZoneArt", "Folder") })
	eq(PerfLogic.guardChild(root, "ZoneArt", "Folder", log), root._children[1], "found object is returned")
	eq(#logs, 0, "no log for a found object")
	eq(PerfLogic.guardChild(root, "MissingModel", "Model", log), nil, "missing child returns nil")
	eq(#logs, 1, "one warning logged")
	contains(logs[1], "missing MapAdditions.MissingModel, skipped", "log names the missing object")
	eq(PerfLogic.guardChild(root, "ZoneArt", "Model", log), nil, "wrong class returns nil")
	eq(#logs, 2, "one warning for the wrong class")
	contains(logs[2], "is not a Model, skipped", "log names the class")
	eq(PerfLogic.guardChild(nil, "ZoneArt", "Folder", log), nil, "missing parent returns nil")
	eq(#logs, 3, "missing parent logged")
	eq(PerfLogic.guardDescendant(root, "ZoneArt", "Folder", log), root._children[1], "descendant found")
	eq(PerfLogic.guardDescendant(root, "Nope", nil, log), nil, "missing descendant returns nil")
	eq(#logs, 4, "missing descendant logged")
end)

test("startup guard: script exists in place and the GUI objects it checks exist", function()
	local scripts = place:FindFirstChild("StarterPlayer"):FindFirstChild("StarterPlayerScripts")
	local guard = scripts:FindFirstChild("PerfStartupGuard")
	check(guard ~= nil and guard:IsA("LocalScript"), "PerfStartupGuard LocalScript in place")
	local source = guard.Source
	contains(source, "PerfLogic.guardChild", "guard uses PerfLogic.guardChild")
	contains(source, '"Hud"', "checks HUD GUI")
	contains(source, '"HatchGui"', "checks hatch GUI")
	contains(source, '"MovementGui"', "checks movement GUI")
	contains(source, '"TreadmillGui"', "checks treadmill GUI")
	contains(readExtracted("ServerScriptService.ZoneArtServer.luau"), "PerfLogic.guardChild", "zone art startup guard")
	local starterGui = place:FindFirstChild("StarterGui")
	for _, name in ipairs({ "Hud", "HatchGui", "MovementGui", "TreadmillGui" }) do
		local gui = starterGui:FindFirstChild(name)
		check(gui ~= nil and gui:IsA("ScreenGui"), "GUI object " .. name .. " exists in StarterGui")
	end
	local map = place:FindFirstChild("Workspace"):FindFirstChild("MapAdditions")
	for _, name in ipairs({ "ZoneArt", "ZoneDetail", "BuriedCards", "Hatches", "Units", "PlotYard", "Gates" }) do
		check(map:FindFirstChild(name) ~= nil, "map folder " .. name .. " exists")
	end
end)

-- ===== 5. Every referenced unit, guardian and zone prop id exists in the place =====
test("ids: every unit id in UnitManifest exists as a ServerStorage module in the place", function()
	local UnitManifest = loadModule(OUT_DIR .. "ServerStorage.UnitManifest.luau", sandbox({}))
	local cards, ids = 0, {}
	local function collect(entry: any)
		if type(entry) ~= "table" then
			return
		end
		if type(entry.modelAssetId) == "string" then
			ids[entry.modelAssetId] = true
		end
		for _, value in pairs(entry) do
			if type(value) == "table" then
				collect(value)
			end
		end
	end
	for _, entry in pairs(UnitManifest) do
		if type(entry) == "table" then
			cards += 1
			collect(entry)
		end
	end
	eq(cards, 55, "55 unit cards")
	local checked = 0
	for id in pairs(ids) do
		checked += 1
		local mod = ServerStorage:FindFirstChild("Unit_" .. id)
		check(mod ~= nil and mod:IsA("ModuleScript"), "ServerStorage.Unit_" .. id .. " exists")
	end
	check(checked >= 55, "all unit model ids checked")
end)

test("ids: every guardian and pack id in GuardianManifest exists in the place", function()
	local GuardianManifest = loadModule(OUT_DIR .. "ServerStorage.GuardianManifest.luau", sandbox({}))
	local guardians, packs = 0, 0
	local function collect(entry: any, prefix: string, seen: { [string]: boolean })
		if type(entry) ~= "table" then
			return 0
		end
		local count = 0
		if type(entry.modelAssetId) == "string" then
			count += 1
			local mod = ServerStorage:FindFirstChild(prefix .. entry.modelAssetId)
			check(mod ~= nil and mod:IsA("ModuleScript"), "ServerStorage." .. prefix .. entry.modelAssetId .. " exists")
		end
		for _, value in pairs(entry) do
			if type(value) == "table" then
				count += collect(value, prefix, seen)
			end
		end
		return count
	end
	for _, entry in pairs(GuardianManifest) do
		if type(entry) == "table" and entry.guardian then
			guardians += 1
			collect(entry.guardian, "Guardian_", {})
			check(type(entry.pack) == "table", "pack record for " .. tostring(entry.packId))
			packs += 1
			collect(entry.pack, "Pack_", {})
		end
	end
	eq(guardians, 6, "6 guardians")
	eq(packs, 6, "6 buried card packs")
end)

test("ids: every prop kit model and helper id used at runtime exists in the place", function()
	local PropManifest = loadModule(OUT_DIR .. "ServerStorage.PropManifest.luau", sandbox({}))
	local props, helpers = 0, 0
	for key, entry in pairs(PropManifest.props) do
		props += 1
		check(
			ServerStorage:FindFirstChild(entry.moduleName) ~= nil,
			"prop " .. key .. " module " .. tostring(entry.moduleName) .. " exists"
		)
	end
	for key, entry in pairs(PropManifest.helpers) do
		helpers += 1
		check(
			ServerStorage:FindFirstChild(entry.moduleName) ~= nil,
			"helper " .. key .. " module " .. tostring(entry.moduleName) .. " exists"
		)
	end
	eq(props, 5, "5 prop kit models")
	eq(helpers, 3, "3 helper rigs")
end)

test("ids: every zone prop, base prop and landmark id exists in the place and the asset lists", function()
	local ZoneArtCatalog = loadModule(OUT_DIR .. "ReplicatedStorage.ZoneArtCatalog.luau", sandbox({}))
	local ZoneDetailCatalog = loadModule(OUT_DIR .. "ReplicatedStorage.ZoneDetailCatalog.luau", sandbox({}))
	local zoneProps = serde.decode("json", fs.readFile("../zoneprops/asset_ids.json"))
	local landmarks = serde.decode("json", fs.readFile("../landmarks/asset_ids.json"))
	local known: { [string]: boolean } = {}
	local function collectIds(value: any)
		if type(value) ~= "table" then
			return
		end
		if type(value.modelAssetId) == "string" then
			known[value.modelAssetId] = true
		end
		for _, child in pairs(value) do
			if type(child) == "table" then
				collectIds(child)
			end
		end
	end
	local PropManifest = loadModule(OUT_DIR .. "ServerStorage.PropManifest.luau", sandbox({}))
	collectIds(zoneProps)
	collectIds(landmarks)
	collectIds(PropManifest)
	local function anchorExists(key: string): boolean
		local zoneArt = MapAdditions:FindFirstChild("ZoneArt")
		for _, folderName in ipairs({ "Landmarks", "ZoneProps", "BaseProps" }) do
			local folder = zoneArt:FindFirstChild(folderName)
			if folder and folder:FindFirstChild(key) then
				return true
			end
		end
		local detail = MapAdditions:FindFirstChild("ZoneDetail")
		for _, zoneFolder in ipairs(detail:GetChildren()) do
			local props = zoneFolder:FindFirstChild("Props")
			if props and props:FindFirstChild(key) then
				return true
			end
		end
		return false
	end
	local placements = ZoneArtCatalog.placements()
	check(#placements >= 33, "at least 33 zone art placements")
	local checked = 0
	for _, entry in ipairs(placements) do
		checked += 1
		check(anchorExists(entry.key), "zone art anchor " .. entry.key .. " exists in the place")
		check(
			known[entry.assetId] == true,
			"zone art id " .. entry.assetId .. " (" .. entry.key .. ") is in the asset lists"
		)
	end
	local repeatCount = 0
	for _, zone in ipairs(ZoneDetailCatalog.ZoneList) do
		for _, entry in ipairs(zone.repeatProps) do
			repeatCount += 1
			check(anchorExists(entry.key), "zone detail anchor " .. entry.key .. " exists in the place")
			check(
				known[entry.assetId] == true,
				"zone prop id " .. entry.assetId .. " (" .. entry.key .. ") is in the asset lists"
			)
		end
	end
	eq(repeatCount, 36, "36 zone detail repeat prop anchors")
	eq(checked, 33, "33 zone art placements checked")
end)

test("ids: locked R15 clips and the 0.44.0 version stay in the place", function()
	for _, name in ipairs({ "ServerStorage.UnitManifest.luau", "ServerStorage.GuardianManifest.luau" }) do
		local source = readExtracted(name)
		contains(source, 'idle = "507766666"', name .. " idle clip")
		contains(source, 'walk = "507777826"', name .. " walk clip")
		contains(source, 'run = "507767714"', name .. " run clip")
	end
	contains(readExtracted("ReplicatedStorage.GameConfig.luau"), 'GameConfig.Version = "0.119.0"', "GameConfig version")
end)

print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, passed + failed))
if failed > 0 then
	for _, item in ipairs(failures) do
		print("  FAILED: " .. item)
	end
	process.exit(1)
end
