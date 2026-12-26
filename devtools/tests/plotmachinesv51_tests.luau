--!strict
-- plotmachinesv51_tests.luau: 0.51.0 (Roblox v51) Plot Machines pass.
-- Covers machine placement and clearances in the place, prompt label text, the new helper
-- numbers and old-save compatibility. Run from devtools/: lune run tests/plotmachinesv51_tests.luau

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local process = require("@lune/process")

local OUT_DIR = "extracted/"
local BASE = getfenv(0)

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

local function near(actual, expected, tolerance, label)
	if type(actual) ~= "number" or math.abs(actual - expected) > tolerance then
		error(
			string.format("%s: expected %.3f +/- %.3f, got %s", label or "value", expected, tolerance, tostring(actual)),
			2
		)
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

local PlotMachineLogic = loadModule(OUT_DIR .. "ReplicatedStorage.PlotMachineLogic.luau", sandbox({}))
local GameConfig = loadModule(OUT_DIR .. "ReplicatedStorage.GameConfig.luau", sandbox({ Color3 = { fromRGB = function() return {} end } }))
local CardData = loadModule(OUT_DIR .. "ReplicatedStorage.CardData.luau", sandbox({}))
local TrailsLogic = loadModule(OUT_DIR .. "ReplicatedStorage.TrailsLogic.luau", sandbox({}))
local SummonsLogic = loadModule(OUT_DIR .. "ReplicatedStorage.SummonsLogic.luau", sandbox({}))
local GameLogic = loadModule(OUT_DIR .. "ReplicatedStorage.GameLogic.luau", sandbox({
	game = {
		GetService = function()
			return {
				WaitForChild = function(_, name)
					return name
				end,
			}
		end,
	},
	require = function(name)
		if name == "GameConfig" then
			return GameConfig
		elseif name == "CardData" then
			return CardData
		elseif name == "TrailsLogic" then
			return TrailsLogic
		elseif name == "SummonsLogic" then
			return SummonsLogic
		end
		return nil
	end,
}))
local HatchMath = loadModule(OUT_DIR .. "ReplicatedStorage.HatchMath.luau", sandbox({}))
local place = roblox.deserializePlace(fs.readFile("../Place1.rbxl"))
local MapAdditions = place:FindFirstChild("Workspace"):FindFirstChild("MapAdditions")
local PlotYard = MapAdditions:FindFirstChild("PlotYard")

local Layout = PlotMachineLogic.Layout
local PLOT_CENTERS = { -200, -152, -104, -56, -8 }

local function findPlot(i)
	local plot = PlotYard:FindFirstChild("Plot" .. i)
	check(plot ~= nil, "Plot" .. i .. " exists")
	return plot
end

local function partBounds(part)
	local cf = part.CFrame
	local pos = cf.Position
	local size = part.Size
	local right = cf:VectorToWorldSpace(roblox.Vector3.new(1, 0, 0))
	local up = cf:VectorToWorldSpace(roblox.Vector3.new(0, 1, 0))
	local look = cf:VectorToWorldSpace(roblox.Vector3.new(0, 0, 1))
	local ex = math.abs(right.X) * size.X / 2 + math.abs(up.X) * size.Y / 2 + math.abs(look.X) * size.Z / 2
	local ez = math.abs(right.Z) * size.X / 2 + math.abs(up.Z) * size.Y / 2 + math.abs(look.Z) * size.Z / 2
	return { xMin = pos.X - ex, xMax = pos.X + ex, zMin = pos.Z - ez, zMax = pos.Z + ez }
end

local function clusterBounds(i)
	local plot = findPlot(i)
	local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
	local function add(r)
		minX = math.min(minX, r.xMin)
		maxX = math.max(maxX, r.xMax)
		minZ = math.min(minZ, r.zMin)
		maxZ = math.max(maxZ, r.zMax)
	end
	for _, name in ipairs({ "Treadmill", "SpeedRing", "HelperRing", "HelperStation" }) do
		local model = plot:FindFirstChild(name)
		check(model ~= nil, "Plot" .. i .. "." .. name .. " exists")
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("BasePart") and d.Transparency < 1 then
				add(partBounds(d))
			end
		end
	end
	return { xMin = minX, xMax = maxX, zMin = minZ, zMax = maxZ }
end

-- ===== 1. Placement and clearances =====
test("v51 placement: every plot has the front cluster in the right pocket", function()
	for i = 1, 5 do
		local c = PLOT_CENTERS[i]
		local plot = findPlot(i)
		local tm = plot:FindFirstChild("Treadmill")
		check(tm and tm:IsA("Model"), "Plot" .. i .. " Treadmill model")
		local deck = tm:FindFirstChild("TreadmillDeck")
		check(deck and deck:IsA("BasePart"), "Plot" .. i .. " TreadmillDeck")
		near(deck.CFrame.Position.X, c + Layout.Treadmill.OffsetX, 0.05, "Plot" .. i .. " treadmill X")
		near(deck.CFrame.Position.Z, Layout.Treadmill.Z, 0.05, "Plot" .. i .. " treadmill Z")
		near(deck.CFrame.Position.Y, Layout.FloorY + Layout.Treadmill.DeckHeight / 2, 0.05, "Plot" .. i .. " deck Y")
		-- Yaw +90: the old long axis (local +Z) now points east (+X).
		local axis = deck.CFrame:VectorToWorldSpace(roblox.Vector3.new(0, 0, 1))
		near(axis.X, 1, 0.01, "Plot" .. i .. " treadmill yaw X axis")
		near(axis.Z, 0, 0.01, "Plot" .. i .. " treadmill yaw Z axis")
		local console = tm:FindFirstChild("Console")
		local screen = tm:FindFirstChild("ConsoleScreen")
		if console == nil and screen == nil then
			-- Perf Headroom V81 deletes the runtime-replaced fallback Console/ConsoleScreen from the saved place.
			check(plot.Parent.Parent:GetAttribute("PerfV81") ~= nil, "Plot" .. i .. " fallback console/screen absent without PerfV81 marker")
		else
			check(console and screen, "Plot" .. i .. " treadmill console and screen")
			check(console.CFrame.Position.X > deck.CFrame.Position.X, "Plot" .. i .. " console sits at east end")
			check(screen.CFrame.Position.X < console.CFrame.Position.X, "Plot" .. i .. " console screen faces west to gate")
		end

		local speed = plot:FindFirstChild("SpeedRing")
		check(speed and speed:IsA("Model"), "Plot" .. i .. " SpeedRing model")
		local speedGlow = speed:FindFirstChild("RingGlow")
		local speedInner = speed:FindFirstChild("RingInner")
		check(speedGlow and speedInner, "Plot" .. i .. " SpeedRing parts")
		near(speedGlow.CFrame.Position.X, c + Layout.SpeedRing.OffsetX, 0.05, "Plot" .. i .. " speed ring X")
		near(speedGlow.CFrame.Position.Z, Layout.SpeedRing.Z, 0.05, "Plot" .. i .. " speed ring Z")
		near(speedGlow.CFrame.Position.Y, Layout.FloorY + Layout.SpeedRing.Height / 2, 0.05, "Plot" .. i .. " speed ring Y")
		eq(speedGlow.Shape, roblox.Enum.PartType.Cylinder, "speed ring glow is a cylinder")
		near(speedGlow.Size.Y, Layout.SpeedRing.Radius * 2, 0.05, "speed ring diameter")
		eq(speedGlow.Material, roblox.Enum.Material.Neon, "speed ring glow is neon")
		eq(speedGlow.CanCollide, false, "speed ring does not collide")
		eq(speedGlow.CanQuery, false, "speed ring is not raycastable")
		eq(speedGlow.CanTouch, false, "speed ring does not touch")

		local helperRing = plot:FindFirstChild("HelperRing")
		check(helperRing and helperRing:IsA("Model"), "Plot" .. i .. " HelperRing model")
		local helperGlow = helperRing:FindFirstChild("RingGlow")
		check(helperGlow, "Plot" .. i .. " helper ring glow")
		near(helperGlow.CFrame.Position.X, c + Layout.HelperRing.OffsetX, 0.05, "Plot" .. i .. " helper ring X")
		near(helperGlow.CFrame.Position.Z, Layout.HelperRing.Z, 0.05, "Plot" .. i .. " helper ring Z")
		eq(helperGlow.Shape, roblox.Enum.PartType.Cylinder, "helper ring glow is a cylinder")
		eq(helperGlow.CanCollide, false, "helper ring does not collide")
		eq(helperGlow.Material, roblox.Enum.Material.Neon, "helper ring glow is neon")

		local station = plot:FindFirstChild("HelperStation")
		check(station and station:IsA("Model"), "Plot" .. i .. " HelperStation model")
		local base = station:FindFirstChild("Base")
		local panel = station:FindFirstChild("BackPanel")
		check(base and panel, "Plot" .. i .. " HelperStation base and back panel")
		near(base.CFrame.Position.X, c + Layout.HelperStation.OffsetX, 0.05, "Plot" .. i .. " station X")
		near(base.CFrame.Position.Z, Layout.HelperStation.Z, 0.05, "Plot" .. i .. " station Z")
		near(base.Size.X, Layout.HelperStation.HalfX * 2, 0.05, "Plot" .. i .. " station width")
		near(base.Size.Z, Layout.HelperStation.HalfZ * 2, 0.05, "Plot" .. i .. " station depth")
		near(base.CFrame.Position.Y + base.Size.Y / 2, Layout.HelperStation.TopY, 0.05, "Plot" .. i .. " station top")
		eq(base.CanCollide, true, "station base is solid")
		near(panel.CFrame.Position.Y, Layout.HelperStation.BackPanelY, 0.05, "Plot" .. i .. " panel Y")
		near(panel.Size.X, Layout.HelperStation.BackPanelSize.X, 0.05, "Plot" .. i .. " panel width")
		near(panel.Size.Y, Layout.HelperStation.BackPanelSize.Y, 0.05, "Plot" .. i .. " panel height")
	end
end)

test("v51 placement: machines do not overlap each other or plot props", function()
	local tmRect = PlotMachineLogic.treadmillRect()
	local stationRect = PlotMachineLogic.helperStationRect()
	local sr = Layout.SpeedRing
	local hr = Layout.HelperRing
	check(not PlotMachineLogic.circleOverlapsRect(sr.OffsetX, sr.Z, sr.Radius, tmRect), "speed ring clear of treadmill")
	check(not PlotMachineLogic.circleOverlapsRect(hr.OffsetX, hr.Z, hr.Radius, tmRect), "helper ring clear of treadmill")
	check(not PlotMachineLogic.circleOverlapsRect(hr.OffsetX, hr.Z, hr.Radius, stationRect), "helper ring clear of station")
	check(not PlotMachineLogic.circleOverlapsRect(sr.OffsetX, sr.Z, sr.Radius, stationRect), "speed ring clear of station")
	check(not PlotMachineLogic.circlesOverlap(sr.OffsetX, sr.Z, sr.Radius, hr.OffsetX, hr.Z, hr.Radius), "rings clear of each other")
	local cluster = clusterBounds(1)
	local c1 = PLOT_CENTERS[1]
	-- QcStationsV81S2 adds QcS2_TreadmillConsolePost at c+9.20 (xMin c+8.975), 0.475 studs clear of the 8.5 gate edge.
	check(cluster.xMin - c1 >= Layout.EntryHalfWidth + 0.4, "cluster stays clear of the gate edge")
	check(cluster.xMax - c1 <= 20, "cluster stays inside the plot width")
	check(cluster.zMin >= Layout.WalkwayEdgeZ - 0.02, "cluster does not enter the plot lane")
	check(cluster.zMax <= Layout.PlotFrontZ - 0.5, "cluster clears the front fence")
	for i = 1, 5 do
		local c = PLOT_CENTERS[i]
		local plot = findPlot(i)
		-- Gate path and doormat stay clear.
		local gate = { xMin = -Layout.EntryHalfWidth, xMax = Layout.EntryHalfWidth, zMin = Layout.WalkwayEdgeZ, zMax = Layout.PlotFrontZ }
		check(not PlotMachineLogic.restsOverlap(PlotMachineLogic.treadmillRect(), gate, 0.5), "Plot" .. i .. " treadmill clear of gate")
		check(not PlotMachineLogic.restsOverlap(PlotMachineLogic.helperStationRect(), gate, 0.5), "Plot" .. i .. " station clear of gate")
		-- Hatch ring and pedestal inside the plot stay clear.
		local hatch = Layout.HatchRing
		local pedestal = Layout.Pedestal
		local hatchNearX = math.clamp(hatch.OffsetX, tmRect.xMin, tmRect.xMax)
		local hatchNearZ = math.clamp(hatch.Z, tmRect.zMin, tmRect.zMax)
		check(hatch.OffsetX - hatchNearX == 0 or (hatch.OffsetX - hatchNearX) ^ 2 + (hatch.Z - hatchNearZ) ^ 2 > hatch.Radius ^ 2, "Plot" .. i .. " treadmill clear of hatch ring")
		local pedRect = {
			xMin = pedestal.OffsetX - pedestal.HalfX,
			xMax = pedestal.OffsetX + pedestal.HalfX,
			zMin = pedestal.Z - pedestal.HalfZ,
			zMax = pedestal.Z + pedestal.HalfZ,
		}
		check(not PlotMachineLogic.restsOverlap(tmRect, pedRect, 0), "Plot" .. i .. " treadmill clear of pedestal")
		check(not PlotMachineLogic.circleOverlapsRect(sr.OffsetX, sr.Z, sr.Radius, pedRect), "Plot" .. i .. " speed ring clear of pedestal")
		-- Pedestal and hatch pad in the place match the layout constants.
		local pad = plot:FindFirstChild("Pad")
		local ped = plot:FindFirstChild("Pedestal")
		check(pad and ped, "Plot" .. i .. " pad and pedestal exist")
		near(pad.CFrame.Position.X, c, 0.05, "Plot" .. i .. " pad center")
		near(ped.CFrame.Position.X, c + pedestal.OffsetX, 0.05, "Plot" .. i .. " pedestal X")
		near(ped.CFrame.Position.Z, pedestal.Z, 0.05, "Plot" .. i .. " pedestal Z")
	end
	-- Base board is far from the plot front strip (near spawn, east side).
	local social = MapAdditions:FindFirstChild("SocialBoard")
	if social then
		for _, d in ipairs(social:GetDescendants()) do
			if d:IsA("BasePart") then
				local b = partBounds(d)
				check(b.xMin > 20 or b.xMax < -220 or b.zMax < Layout.WalkwayEdgeZ or b.zMin > Layout.PlotFrontZ, "base board clear of plot front strip")
			end
		end
	end
end)

-- ===== 2. Prompt labels and ring triggers =====
test("v51 labels: speed ring shows level, next Speed upgrade and coin price", function()
	local a = PlotMachineLogic.speedLabel(0, 170, 31)
	eq(a.title, "SPEED UPGRADE · LV 0", "speed title")
	eq(a.info, "NEXT $170  +31 SPEED", "speed info")
	eq(a.hint, "STEP INTO THE RING", "speed hint")
	local b = PlotMachineLogic.speedLabel(4, 1370, 95)
	eq(b.title, "SPEED UPGRADE · LV 4", "speed title 4")
	eq(b.info, "NEXT $1,370  +95 SPEED", "speed info 4")
	local maxed = PlotMachineLogic.speedLabel(GameConfig.Treadmill.MaxLevel, 0, 0)
	eq(maxed.title, "SPEED UPGRADE · MAX", "max title")
	eq(maxed.info, "TREADMILL MAX LEVEL", "max info")
end)

test("v51 labels: helper station shows tier, income, next price and what it adds", function()
	local H = GameConfig.Helpers
	local none = PlotMachineLogic.helperLabel(0, H)
	eq(none.title, "HELPER · NONE", "none title")
	eq(none.nowLine, "NOW +$0/s", "none now")
	eq(none.nextLine, "NEXT INTERN $1,000", "none next")
	eq(none.addLine, "ADDS +$1/s · STEP IN", "none add")
	local intern = PlotMachineLogic.helperLabel(1, H)
	eq(intern.title, "HELPER · INTERN", "intern title")
	eq(intern.nowLine, "NOW +$1/s", "intern now")
	eq(intern.nextLine, "NEXT EDITOR $14,000", "intern next")
	eq(intern.addLine, "ADDS +$9/s · STEP IN", "intern add")
	local editor = PlotMachineLogic.helperLabel(2, H)
	eq(editor.title, "HELPER · EDITOR", "editor title")
	eq(editor.nowLine, "NOW +$10/s", "editor now")
	eq(editor.nextLine, "NEXT PRODUCER $265,000", "editor next")
	eq(editor.addLine, "ADDS +$20/s · STEP IN", "editor add")
	local producer = PlotMachineLogic.helperLabel(3, H)
	eq(producer.title, "HELPER · PRODUCER", "producer title")
	eq(producer.nowLine, "NOW +$30/s", "producer now")
	eq(producer.nextLine, "MAX TIER", "producer max line")
	eq(producer.addLine, "NO MORE UPGRADES", "producer max add")
	local visitor = PlotMachineLogic.visitorHelperLabel(2, H)
	eq(visitor.title, "HELPER STATION · EDITOR", "visitor title")
	eq(visitor.nowLine, "OWN PLOT TO UPGRADE", "visitor line")
end)

test("v51 triggers: step ring is finite, bounded and only accepts real numbers", function()
	check(PlotMachineLogic.insideRing(0, 0, 1.6), "center inside")
	check(PlotMachineLogic.insideRing(1.6, 0, 1.6), "edge inside")
	check(not PlotMachineLogic.insideRing(1.61, 0, 1.6), "outside rejected")
	check(not PlotMachineLogic.insideRing(0 / 0, 0, 1.6), "NaN rejected")
	check(not PlotMachineLogic.insideRing(math.huge, 0, 1.6), "infinity rejected")
	check(not PlotMachineLogic.insideRing("1" :: any, 0, 1.6), "string rejected")
	eq(PlotMachineLogic.Layout.SpeedRing.TriggerRadius, 1.6, "speed trigger radius")
	eq(PlotMachineLogic.Layout.HelperRing.TriggerRadius, 1.6, "helper trigger radius")
end)

test("v51 wiring: client labels and server step rings use PlotMachineLogic", function()
	local treadClient = readExtracted("StarterPlayer.StarterPlayerScripts.TreadmillClient.luau")
	contains(treadClient, "PlotMachineLogic.speedLabel", "speed label source")
	contains(treadClient, "PlotMachineLogic.helperLabel", "helper label source")
	contains(treadClient, "PlotMachineLogic.visitorHelperLabel", "visitor label source")
	contains(treadClient, "SpeedRingLabel", "speed label BillboardGui")
	contains(treadClient, "HelperStationLabel", "helper label BillboardGui")
	contains(treadClient, "OwnTreadmillLevel", "own treadmill attribute")
	contains(treadClient, "HelperTier", "helper tier attribute")
	contains(treadClient, "tm.deckCF", "slats follow model rotation")
	local treadServer = readExtracted("ServerScriptService.TreadmillServer.luau")
	contains(treadServer, "PlotMachineLogic.insideRing", "server speed ring step check")
	contains(treadServer, "SpeedRing", "server finds SpeedRing")
	contains(treadServer, "speedRingInside", "speed ring enter edge")
	local gameServer = readExtracted("ServerScriptService.GameServer.luau")
	contains(gameServer, "PlotMachineLogic.insideRing", "server helper ring step check")
	contains(gameServer, "HelperRing", "server finds HelperRing")
	contains(gameServer, "HelperStation", "server finds HelperStation")
	contains(gameServer, "helperRingInside", "helper ring enter edge")
	contains(gameServer, "OwnTreadmillLevel", "server publishes own treadmill level")
	contains(gameServer, "HelperNextPrice", "server publishes helper next price")
end)

-- ===== 3. Helper rebalance and old-save compatibility =====
test("v51 helpers: new prices, incomes, upgrade costs and flat income", function()
	local rows = {
		{ "Intern", 1000, 1 },
		{ "Editor", 15000, 10 },
		{ "Producer", 280000, 30 },
	}
	for i, row in ipairs(rows) do
		eq(GameConfig.Helpers[i].Name, row[1], row[1] .. " name")
		eq(GameConfig.Helpers[i].Price, row[2], row[1] .. " price")
		eq(GameConfig.Helpers[i].Income, row[3], row[1] .. " income")
	end
	eq(GameLogic.helperUpgradeCost({ helpers = { tier = 0 } }, 1), 1000, "Intern from none")
	eq(GameLogic.helperUpgradeCost({ helpers = { tier = 1 } }, 2), 14000, "Editor from Intern")
	eq(GameLogic.helperUpgradeCost({ helpers = { tier = 2 } }, 3), 265000, "Producer from Editor")
	eq(GameLogic.helperUpgradeCost({ helpers = { tier = 1 } }, 3), 279000, "Producer straight from Intern")
	eq(GameLogic.helperUpgradeCost({ helpers = { tier = 2 } }, 2), nil, "same tier cannot be bought again")
	eq(GameLogic.helperUpgradeCost({ helpers = { tier = 2 } }, 1), nil, "cannot downgrade")
	eq(GameLogic.helperIncome({ helpers = { tier = 3 } }), 30, "Producer flat income")
	local income = GameLogic.incomePerSecond({ cards = { ["p1-09"] = 1 }, helpers = { tier = 3 }, rebirths = 5 })
	eq(income, 15 * (1 + 0.25 * 5) + 30, "helper is not multiplied by rebirth")
end)

test("v51 helpers: payback is long compared with hatching", function()
	local H = GameConfig.Helpers
	local floorFull = 33 * HatchMath.IncubateSeconds
	local floorUpgrade = 50 * HatchMath.IncubateSeconds
	eq(HatchMath.IncubateSeconds, 4, "hatch timer (0.113.0)")
	local full = { H[1].Price / H[1].Income, H[2].Price / H[2].Income, H[3].Price / H[3].Income }
	for i, seconds in ipairs(full) do
		check(seconds >= floorFull, "full payback tier " .. i .. " >= 33 hatches")
		check(seconds >= 1000, "full payback tier " .. i .. " >= 1000 s")
	end
	local upEditor = (H[2].Price - H[1].Price) / (H[2].Income - H[1].Income)
	local upProducer = (H[3].Price - H[2].Price) / (H[3].Income - H[2].Income)
	check(upEditor >= floorUpgrade and upEditor >= 1500, "Editor upgrade payback long")
	check(upProducer >= floorUpgrade and upProducer >= 1500, "Producer upgrade payback long")
	check(H[3].Income <= 30, "top helper stays a small flat bonus")
end)

test("v51 saves: old helper saves keep their tier and pay the new rate", function()
	local oldIntern = { helpers = { tier = 1 }, coins = 5000, treadmillLevel = 7 }
	local oldEditor = { helpers = { tier = 2 }, coins = 20000, treadmillLevel = 4 }
	local oldProducer = { helpers = { tier = 3 }, coins = 75000, treadmillLevel = 2 }
	local bad = { helpers = { tier = 99 } }
	eq(GameLogic.helperTier(oldIntern), 1, "old Intern save keeps tier")
	eq(GameLogic.helperTier(oldEditor), 2, "old Editor save keeps tier")
	eq(GameLogic.helperTier(oldProducer), 3, "old Producer save keeps tier")
	eq(GameLogic.helperIncome(oldIntern), 1, "old Intern save pays new rate")
	eq(GameLogic.helperIncome(oldEditor), 10, "old Editor save pays new rate")
	eq(GameLogic.helperIncome(oldProducer), 30, "old Producer save pays new rate")
	eq(GameLogic.helperTier(bad), 3, "bad tier clamps to Producer")
	eq(GameLogic.treadmillLevel(oldIntern), 7, "saved treadmill level untouched")
end)

print()
print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, passed + failed))
if failed > 0 then
	for _, f in ipairs(failures) do
		print("  FAILED: " .. f)
	end
	process.exit(1)
end
