-- scale_v80: PropServer anchors follow ScaleV80 (treadmill x1.6, altar x1.6, stall x1.6; guide spots z x1.6)
-- PropServer: replaces the plain-part plot props with the uploaded prop models at runtime.
-- Started by GameServer with PropServer.init(ctx) after the map exists and before TreadmillServer.init.
-- Models load through ServerStorage.PropManifest -> ServerStorage.Pack_<id> / ServerStorage.Unit_<id>.
-- If a model fails (missing entry, module, asset, part or clip) the old plain-part model (or the
-- LaneProps plain anchor) stays in place and one warning per key is logged. Never throws.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local PropCatalog = require(ReplicatedStorage:WaitForChild("PropCatalog"))
local AssetCache = require(ReplicatedStorage:WaitForChild("AssetCache"))
local RigCache = require(script.Parent:WaitForChild("RigCache"))

local PropServer = {}

local NAVY = Color3.fromRGB(5, 20, 40)
local CYAN = Color3.fromRGB(0, 212, 255)
local WHITE = Color3.fromRGB(235, 248, 255)
local MINT = Color3.fromRGB(120, 255, 210)
local TITLE_FONT = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.SemiBold)
local BODY_FONT = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Medium)

-- Foot spots for the three display helpers in front of the helper stand stall (local to the stall).
local GUIDE_SPOTS = {
-- scale-v80: helper guide spots in front of the 1.6x stall (x 2.9 -> 3.3 for wider helpers, z offsets x1.6)
	{ key = "helper_intern", offset = Vector3.new(-3.3, 0, -4.16) },
	{ key = "helper_editor", offset = Vector3.new(0, 0, -4.48) },
	{ key = "helper_producer", offset = Vector3.new(3.3, 0, -4.16) },
}
-- The stall is 1.4 studs deeper than the old counter so the display helpers stand clear in front.
local HELPER_STALL_Z_OFFSET = 1.4

-- Treadmill standing plate anchor: above the old deck centre (same place as the plain-part PlateAnchor).
local PLATE_ANCHOR_OFFSET = Vector3.new(0, 8.32, -0.32) -- scale-v80: treadmill x1.6 (was 0, 5.2, -0.2)

local function prepareHelperRig(rig, humanoid)
	local root = rig:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid:IsA("Humanoid") then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.AutoRotate = false
		humanoid.WalkSpeed = 0
		humanoid.JumpPower = 0
		humanoid.JumpHeight = 0
		pcall(function()
			humanoid.BreakJointsOnDeath = false
			humanoid.EvaluateStateMachine = false
		end)
	end
	for _, d in ipairs(rig:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = (d == root)
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
		end
	end
	if root and rig.PrimaryPart == nil then
		rig.PrimaryPart = root
	end
end

function PropServer.init(ctx)
	ctx = ctx or {}
	local mapAdditions = ctx.mapAdditions
	local warned = {}
	local propModels = {}
	local helperModules = {}

	local function warnOnce(key, message)
		if warned[key] then
			return
		end
		warned[key] = true
		warn("[PropServer] " .. message .. " - using the plain-part fallback.")
	end

	local function getManifest()
		local ok, manifest = pcall(function()
			return require(ServerStorage:WaitForChild("PropManifest", 10))
		end)
		if not ok or type(manifest) ~= "table" then
			warnOnce("manifest", "PropManifest missing: " .. tostring(manifest))
			return nil
		end
		local missing = PropCatalog.missingKeys(manifest)
		if #missing > 0 then
			warnOnce("manifest:" .. table.concat(missing, ","), "PropManifest is incomplete (" .. table.concat(missing, ", ") .. ")")
		end
		return manifest
	end
	local manifest = getManifest()

	local function moduleLoader(moduleName)
		local mod = ServerStorage:FindFirstChild(moduleName)
		if not mod then
			error("missing ServerStorage." .. moduleName)
		end
		return require(mod)
	end

	-- Spawn one prop model from the shared RigCache template. The first build loads the model once;
	-- every plot, spot and later join clones that template with no extra InsertService call.
	local function spawnProp(key, cf, parent)
		if not manifest then
			return nil
		end
		local function buildProp(parent, cf)
			local model, err = PropCatalog.spawnProp(manifest, key, moduleLoader, parent, cf)
			if not model then
				error(tostring(err))
			end
			return model
		end
		local cacheKey = AssetCache.propKey(key)
		local ok, model = pcall(function()
			return RigCache.spawn(cacheKey, buildProp, parent, cf)
		end)
		if ok and model then
			return model
		end
		local err = if ok then "builder failed or timed out" else model
		warnOnce(key, "Prop model " .. key .. " failed: " .. tostring(err))
		return nil
	end

	local function setSolid(model, names)
		for _, partName in ipairs(names) do
			local part = model:FindFirstChild(partName)
			if part and part:IsA("BasePart") then
				part.CanCollide = true
				part.CanTouch = true
				part.CanQuery = true
			end
		end
	end

	local function addPlateAnchor(model, cf)
		local anchor = Instance.new("Part")
		anchor.Name = "PlateAnchor"
		anchor.Anchored = true
		anchor.CanCollide = false
		anchor.CanTouch = false
		anchor.CanQuery = false
		anchor.Massless = true
		anchor.Transparency = 1
		anchor.Size = Vector3.new(1, 1, 1)
		anchor.CFrame = cf * CFrame.new(PLATE_ANCHOR_OFFSET)
		anchor.Parent = model
		return anchor
	end

	local function loadHelperModule(key)
		if not manifest then
			return nil
		end
		if helperModules[key] == nil then
			local loaded, err = PropCatalog.loadHelperModule(manifest, key, moduleLoader)
			if not loaded then
				warnOnce(key, "Helper model " .. key .. " failed: " .. tostring(err))
				helperModules[key] = false
			else
				helperModules[key] = loaded
			end
		end
		if helperModules[key] == false then
			return nil
		end
		return helperModules[key]
	end

	-- Plot helper: feetCFrame = ground point under the helper. Returns rig, humanoid, tracks or nil.
	-- The helper rig is built once through RigCache; later helpers are clones of that template.
	local function spawnHelperModel(parent, key, feetCFrame, clip)
		local mod = loadHelperModule(key)
		if not mod then
			return nil
		end
		local rootCF = feetCFrame * CFrame.new(0, PropCatalog.rootHeight(mod), 0)
		local cacheKey = AssetCache.helperKey(key)
		local ok, rig, humanoid, tracks = pcall(function()
			return RigCache.spawn(cacheKey, function(folder, buildCF)
				return mod.spawn(folder, buildCF)
			end, parent, rootCF)
		end)
		if not ok or not rig then
			warnOnce(key, "Helper model " .. key .. " failed: " .. tostring(rig))
			return nil
		end
		local okPlay, playErr = pcall(mod.play, tracks, clip or PropCatalog.HelperClip)
		if not okPlay then
			warnOnce(key, "Helper model " .. key .. " failed: " .. tostring(playErr))
			pcall(function()
				rig:Destroy()
			end)
			return nil
		end
		prepareHelperRig(rig, humanoid)
		rig:SetAttribute("PropModel", true)
		rig:SetAttribute("PropKey", key)
		return rig, humanoid, tracks
	end

	local function buildHelperStandIn(parent, key, feetCF)
		-- Small plain block so a failed display helper still marks its spot in front of the stall.
		local entry = manifest and PropCatalog.helperEntry(manifest, key) or nil
		local def = entry and GameConfig.Helpers[entry.tier] or nil
		local part = Instance.new("Part")
		part.Name = "HelperStandIn_" .. key
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.Size = Vector3.new(1.7, 4.1, 1.1)
		part.CFrame = feetCF * CFrame.new(0, 2.05, 0)
		part.Color = def and def.Body or Color3.fromRGB(40, 120, 235)
		part.Material = Enum.Material.SmoothPlastic
		part.Parent = parent
		return part
	end

	-- ===== 1. Per-plot treadmills =====
	local function replacePlotTreadmills()
		local plotYard = mapAdditions and mapAdditions:FindFirstChild("PlotYard")
		if not plotYard then
			return
		end
		for i = 1, GameConfig.PlotCount do
			local plot = plotYard:FindFirstChild("Plot" .. i)
			local old = plot and plot:FindFirstChild("Treadmill")
			if old and old:IsA("Model") and not old:GetAttribute("PropReplaced") then
				local deck = old:FindFirstChild("TreadmillDeck")
				if deck and deck:IsA("BasePart") then
					-- Same spot and facing as the plain-part treadmill: origin on the plot floor under the old deck centre.
					local rot = deck.CFrame - deck.CFrame.Position
					local cf = CFrame.new(deck.Position.X, deck.Position.Y - deck.Size.Y / 2, deck.Position.Z) * rot
					local newModel = spawnProp("treadmill", cf, mapAdditions)
					if newModel then
						newModel.Name = "Treadmill"
						for attrName, attrValue in pairs(old:GetAttributes()) do
							newModel:SetAttribute(attrName, attrValue)
						end
						setSolid(newModel, { "DeckFrame", "Belt", "Rail_L", "Rail_R", "ConsoleBody" })
						addPlateAnchor(newModel, cf)
						local prompt = old:FindFirstChild("TreadmillUpgradePrompt", true)
						if prompt then
							prompt.Parent = newModel:FindFirstChild("DeckFrame") or newModel:FindFirstChild("Belt") or newModel
						end
						newModel:SetAttribute("PropKey", "treadmill")
						newModel:SetAttribute("PropReplaced", true)
						newModel.Parent = plot
						propModels[i] = newModel
						old:Destroy()
					else
						old:SetAttribute("PropFallback", true)
					end
				end
			end
		end
	end

	-- ===== 2. Rebirth altar =====
	local function replaceAltar()
		local altar = mapAdditions and mapAdditions:FindFirstChild("RebirthAltar")
		if not (altar and altar:IsA("Model")) or altar:GetAttribute("PropReplaced") then
			return
		end
		local base = altar:FindFirstChild("DaisStep1")
		if not (base and base:IsA("BasePart")) then
			altar:SetAttribute("PropFallback", true)
			return
		end
		local rot = base.CFrame - base.CFrame.Position
		local cf = CFrame.new(base.Position.X, base.Position.Y - base.Size.Y / 2, base.Position.Z) * rot
		local newModel = spawnProp("rebirth_altar", cf, mapAdditions)
		if not newModel then
			altar:SetAttribute("PropFallback", true)
			return
		end
		newModel.Name = "RebirthAltar"
		setSolid(newModel, { "StepBase", "StepMid", "StepTop", "AltarDrum", "AltarBowl" })
		local prompt = altar:FindFirstChild("RebirthAltarPrompt", true)
		if prompt then
			prompt.Parent = newModel:FindFirstChild("CoreGem") or newModel:FindFirstChild("AltarBowl") or newModel
		end
		local signAnchor = altar:FindFirstChild("AltarSignAnchor")
		if signAnchor then
			-- Keep the ALTAR billboard from the old arch, now hovering just above the new altar ring.
			if signAnchor:IsA("BasePart") then
				signAnchor.Anchored = true
				signAnchor.CanCollide = false
				signAnchor.CanQuery = false
				signAnchor.CFrame = cf * CFrame.new(0, 12.16, 0) -- scale-v80: altar x1.6 (was 7.6)
			end
			signAnchor.Parent = newModel
		end
		newModel:SetAttribute("PropKey", "rebirth_altar")
		newModel:SetAttribute("PropReplaced", true)
		newModel.Parent = mapAdditions
		altar:Destroy()
	end

	-- ===== 3. Upgrade board =====
	local function replaceUpgradeBoard()
		local yard = mapAdditions and mapAdditions:FindFirstChild("Yard")
		local props = yard and yard:FindFirstChild("Props")
		local board = props and props:FindFirstChild("UpgradeBoardModel")
		if not (board and board:IsA("Model")) or board:GetAttribute("PropReplaced") then
			return
		end
		local post = board:FindFirstChild("BoardPost")
		if not (post and post:IsA("BasePart")) then
			board:SetAttribute("PropFallback", true)
			return
		end
		-- Old board centre on the lane edge; the screen now faces +X toward the plot lane (yaw -90 degrees).
		local groundY = post.Position.Y - post.Size.Y / 2
		local cf = CFrame.new(post.Position.X, groundY, post.Position.Z) * CFrame.Angles(0, -math.pi / 2, 0)
		local newModel = spawnProp("upgrade_board", cf, mapAdditions)
		if not newModel then
			board:SetAttribute("PropFallback", true)
			return
		end
		newModel.Name = "UpgradeBoardModel"
		setSolid(newModel, { "BoardLeg_L", "BoardFoot_L", "BoardLeg_R", "BoardFoot_R", "BoardBody" })
		local screen = newModel:FindFirstChild("BoardScreen")
		local prompt = board:FindFirstChild("UpgradeBoardPrompt", true)
		if prompt and screen then
			prompt.Parent = screen
		end
		newModel:SetAttribute("PropKey", "upgrade_board")
		newModel:SetAttribute("PropReplaced", true)
		newModel.Parent = props
		board:Destroy()
	end

	-- ===== 4. Helper stand stall + display helpers =====
	local function addHelperSign(model)
		if not manifest then
			return
		end
		local info = PropCatalog.helperBoardText(manifest, GameConfig)
		if #info.rows == 0 then
			return
		end
		local anchor = model:FindFirstChild("RidgeBook") or model:FindFirstChild("BackBeam") or model.PrimaryPart
		if not (anchor and anchor:IsA("BasePart")) then
			return
		end
		local bb = Instance.new("BillboardGui")
		bb.Name = "HelperSign"
		bb.Adornee = anchor
		bb.StudsOffset = Vector3.new(0, 1.6, 0)
		bb.Size = UDim2.fromScale(11.2, 4.0)
		bb.MaxDistance = 90
		bb.AlwaysOnTop = false
		bb.LightInfluence = 0
		bb.Parent = model

		local panel = Instance.new("Frame")
		panel.Name = "Panel"
		panel.Size = UDim2.fromScale(1, 1)
		panel.BackgroundColor3 = NAVY
		panel.BackgroundTransparency = 0.08
		panel.BorderSizePixel = 0
		panel.Parent = bb
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 12)
		corner.Parent = panel
		local stroke = Instance.new("UIStroke")
		stroke.Color = CYAN
		stroke.Thickness = 1.8
		stroke.Transparency = 0.1
		stroke.Parent = panel

		local function label(name, y, height, font, color, text)
			local l = Instance.new("TextLabel")
			l.Name = name
			l.BackgroundTransparency = 1
			l.AnchorPoint = Vector2.new(0.5, 0.5)
			l.Position = UDim2.fromScale(0.5, y + height / 2)
			l.Size = UDim2.fromScale(0.92, height)
			l.FontFace = font
			l.TextScaled = true
			l.TextColor3 = color
			l.TextXAlignment = Enum.TextXAlignment.Center
			l.Text = text
			l.Parent = panel
			return l
		end

		label("Title", 0.035, 0.22, TITLE_FONT, WHITE, info.title)
		for i, row in ipairs(info.rows) do
			label("Row" .. i, 0.29 + (i - 1) * 0.17, 0.15, BODY_FONT, CYAN, row.text)
		end
		label("Hint", 0.855, 0.11, BODY_FONT, MINT, info.hint)
	end

	local function replaceHelperStand()
		local stand = mapAdditions and mapAdditions:FindFirstChild("HelperStand")
		if not (stand and stand:IsA("Model")) or stand:GetAttribute("PropReplaced") then
			return
		end
		local counter = stand:FindFirstChild("Counter")
		if not (counter and counter:IsA("BasePart")) then
			stand:SetAttribute("PropFallback", true)
			return
		end
		local groundY = counter.Position.Y - counter.Size.Y / 2
		local cf = CFrame.new(counter.Position.X, groundY, counter.Position.Z + HELPER_STALL_Z_OFFSET)
		local newModel = spawnProp("manhwa_stall", cf, mapAdditions)
		if not newModel then
			stand:SetAttribute("PropFallback", true)
			return
		end
		newModel.Name = "HelperStand"
		setSolid(newModel, { "CounterBase", "CounterTop", "PostFL", "PostFR", "PostBL", "PostBR", "FrontBeam", "BackBeam", "BackPanel" })
		local prompt = stand:FindFirstChild("HelperStandPrompt", true)
		local host = newModel:FindFirstChild("CounterTop") or newModel:FindFirstChild("CounterBase")
		if prompt and host then
			prompt.MaxActivationDistance = math.max(prompt.MaxActivationDistance, 11)
			prompt.Parent = host
		end
		newModel:SetAttribute("PropKey", "manhwa_stall")
		newModel:SetAttribute("PropRole", "helper_stand")
		newModel:SetAttribute("PropReplaced", true)
		newModel.Parent = mapAdditions
		addHelperSign(newModel)
		for _, spot in ipairs(GUIDE_SPOTS) do
			local feetCF = cf * CFrame.new(spot.offset)
			local rig = spawnHelperModel(newModel, spot.key, feetCF, PropCatalog.HelperClip)
			if rig then
				rig.Name = "Guide_" .. string.upper(string.gsub(spot.key, "helper_", ""))
			else
				buildHelperStandIn(newModel, spot.key, feetCF)
			end
		end
		stand:Destroy()
	end

	-- ===== 5. Lane lamp posts and manhwa stalls (plain fallback anchors live in MapAdditions.LaneProps) =====
	local function placeLaneProps()
		local folder = mapAdditions and mapAdditions:FindFirstChild("LaneProps")
		if not folder then
			return
		end
		for _, anchor in ipairs(folder:GetChildren()) do
			if anchor:IsA("Model") and not anchor:GetAttribute("PropReplaced") then
				local key = anchor:GetAttribute("PropKey")
				local x = tonumber(anchor:GetAttribute("PropX"))
				local y = tonumber(anchor:GetAttribute("PropY"))
				local z = tonumber(anchor:GetAttribute("PropZ"))
				local yaw = tonumber(anchor:GetAttribute("PropYaw")) or 0
				if type(key) == "string" and x and y and z then
					local cf = CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(yaw), 0)
					local newModel = spawnProp(key, cf, folder)
					if newModel then
						newModel.Name = anchor.Name
						if key == "lamp_post" then
							setSolid(newModel, { "LampBase", "Post" })
						elseif key == "manhwa_stall" then
							setSolid(newModel, { "CounterBase", "CounterTop", "PostFL", "PostFR", "PostBL", "PostBR", "FrontBeam", "BackBeam" })
						end
						newModel:SetAttribute("PropKey", key)
						newModel:SetAttribute("PropReplaced", true)
						anchor:Destroy()
					else
						anchor:SetAttribute("PropFallback", true)
					end
				end
			end
		end
	end

	-- Preload every prop and helper rig in parallel at server start (one LoadAsset per asset, all concurrent).
	for _, key in ipairs(PropCatalog.PropKeys or {}) do
		local propName = key
		RigCache.preload(AssetCache.propKey(propName), function(folder, buildCF)
			local model, err = PropCatalog.spawnProp(manifest, propName, moduleLoader, folder, buildCF)
			if not model then
				error(tostring(err))
			end
			return model
		end)
	end
	for _, key in ipairs(PropCatalog.HelperKeys or {}) do
		local helperName = key
		RigCache.preload(AssetCache.helperKey(helperName), function(folder, buildCF)
			local mod = loadHelperModule(helperName)
			if not mod then
				error("helper module missing for " .. tostring(helperName))
			end
			return mod.spawn(folder, buildCF)
		end)
	end

	if mapAdditions then
		replacePlotTreadmills()
		replaceAltar()
		replaceUpgradeBoard()
		replaceHelperStand()
		placeLaneProps()
	end

	return {
		manifest = manifest,
		spawnProp = spawnProp,
		spawnHelperModel = spawnHelperModel,
		hasPropModel = function(key)
			return RigCache.getTemplate(AssetCache.propKey(key)) ~= nil
		end,
		warned = warned,
	}
end

return PropServer
