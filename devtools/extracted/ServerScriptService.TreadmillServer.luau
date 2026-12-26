-- TreadmillServer: server authority for each plot's treadmill (training Speed and treadmill levels).
-- Started by GameServer with TreadmillServer.init(ctx). Pure numbers come from GameConfig and GameLogic.
-- The treadmill Level, Training and TrainProgress attributes drive the client visuals and the bar above the deck.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local GameLogic = require(ReplicatedStorage:WaitForChild("GameLogic"))
local NetGuard = require(ReplicatedStorage:WaitForChild("NetGuard"))
local PlotMachineLogic = require(ReplicatedStorage:WaitForChild("PlotMachineLogic"))

-- Real treadmill model: PropCatalog picks which Tier1_ / Tier2_ / Tier3_ parts show at a level.
local okPropCatalog, PropCatalog = pcall(function()
	return require(ReplicatedStorage:WaitForChild("PropCatalog", 10))
end)
if not okPropCatalog or type(PropCatalog) ~= "table" then
	PropCatalog = nil
	warn("[TreadmillServer] PropCatalog missing: " .. tostring(okPropCatalog) .. " - tier parts stay as placed.")
end
local propManifest = nil
if PropCatalog then
	pcall(function()
		propManifest = require(ServerStorage:WaitForChild("PropManifest", 10))
	end)
end

local TreadmillServer = {}

local function commaNumber(n)
	local res = tostring(math.floor(tonumber(n) or 0))
	while true do
		local nextRes, count = string.gsub(res, "^(%d+)(%d%d%d)", "%1,%2")
		if count == 0 then
			break
		end
		res = nextRes
	end
	return res
end

function TreadmillServer.init(ctx)
	local playerData = ctx.playerData
	local notify = ctx.notify
	local pushState = ctx.pushState
	local pushDelta = ctx.pushDelta
	local saveData = ctx.saveData
	local updateStats = ctx.updateStats
	local getPlotModel = ctx.getPlotModel
	local advanceGuide = ctx.advanceGuide
	local onDailyEvent = ctx.onDailyEvent

	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local trainRemote = remotes:WaitForChild("TrainTreadmill")
	local upgradeRemote = remotes:WaitForChild("UpgradeTreadmill")
	local audioCueRemote = remotes:WaitForChild("AudioCue")

	local function fireAudioCue(player, name, payload)
		pcall(function()
			audioCueRemote:FireClient(player, name, payload)
		end)
	end

	-- [player] = { holding, progress, pushAccum }
	local sessions = {}

	local function plotTreadmill(plotIndex)
		if type(plotIndex) ~= "number" or plotIndex <= 0 then
			return nil
		end
		local model = getPlotModel(plotIndex)
		return model and model:FindFirstChild("Treadmill") or nil
	end

	local function deckStanding(player, treadmill)
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not hrp or not hum or hum.Health <= 0 then
			return false
		end
		-- Deck part of the plain-part treadmill (TreadmillDeck) or the real model (Belt / DeckFrame).
		local deck = treadmill:FindFirstChild("TreadmillDeck")
			or treadmill:FindFirstChild("Belt")
			or treadmill:FindFirstChild("DeckFrame")
		if not deck then
			return false
		end
		local dp = deck.Position
		local _, ry = deck.CFrame:ToOrientation()
		local topY = dp.Y + deck.Size.Y / 2
		return GameLogic.onTreadmillDeck(
			hrp.Position.X - dp.X,
			hrp.Position.Z - dp.Z,
			hrp.Position.Y,
			topY,
			math.deg(ry)
		)
	end

	-- Lit step ring on the floor next to the treadmill (Plot.SpeedRing). The player steps in once
	-- to buy the next treadmill level; they must leave and step in again for another level.
	local function standingInRing(player, plotIndex, ringName, triggerRadius)
		local plotModel = getPlotModel(plotIndex)
		local ring = plotModel and plotModel:FindFirstChild(ringName)
		local part = ring and (ring:FindFirstChild("RingGlow") or ring:FindFirstChild("RingInner"))
		if not part then
			return false
		end
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not hrp or not hum or hum.Health <= 0 then
			return false
		end
		local pos = part.CFrame.Position
		if math.abs(hrp.Position.Y - pos.Y) > 6 then
			return false
		end
		return PlotMachineLogic.insideRing(hrp.Position.X - pos.X, hrp.Position.Z - pos.Z, triggerRadius)
	end

	-- Show the treadmill tier parts for a level: Tier1_ at level 1+, Tier2_ at level 4+, Tier3_ at level 8+; none at 0.
	-- Hidden parts go back to Transparency 1 and shown parts return to their saved BaseTransparency.
	local function applyTreadmillTiers(treadmill, level)
		if not PropCatalog then
			return
		end
		local plan = PropCatalog.treadmillTierPlan(propManifest, level)
		for _, c in ipairs(treadmill:GetChildren()) do
			if c:IsA("BasePart") then
				local visible = PropCatalog.tierPartVisible(plan, c.Name)
				if visible ~= nil then
					local base = tonumber(c:GetAttribute("BaseTransparency")) or 0
					c.Transparency = if visible then base else 1
					c.CastShadow = visible
				end
			end
		end
	end

	-- The model shows the level of the players on that plot (the highest level when a plot is shared).
	local function refreshPlotTreadmill(plotIndex)
		local treadmill = plotTreadmill(plotIndex)
		if not treadmill then
			return
		end
		local best = 0
		local owners = 0
		for _, data in pairs(playerData) do
			if (data.plot or 0) == plotIndex then
				owners += 1
				best = math.max(best, GameLogic.treadmillLevel(data))
			end
		end
		treadmill:SetAttribute("Level", best)
		treadmill:SetAttribute("HasOwner", owners > 0)
		local nextCost = GameLogic.treadmillCost(best)
		treadmill:SetAttribute("NextCost", nextCost or 0)
		treadmill:SetAttribute("NextGain", nextCost and GameLogic.treadmillSpeedGain(best + 1) or 0)
		applyTreadmillTiers(treadmill, best)
	end

	local function refreshAllTreadmills()
		for i = 1, GameConfig.PlotCount do
			refreshPlotTreadmill(i)
		end
	end

	local function clearTrainState(player, treadmill)
		local session = sessions[player]
		if session then
			session.holding = false
			session.progress = 0
		end
		player:SetAttribute("TreadmillProgress", nil)
		player:SetAttribute("TreadmillTraining", nil)
		if treadmill and treadmill:GetAttribute("TrainerUserId") == player.UserId then
			treadmill:SetAttribute("TrainerUserId", nil)
			treadmill:SetAttribute("Training", false)
			treadmill:SetAttribute("TrainProgress", 0)
			treadmill:SetAttribute("TrainRate", 0)
		end
	end

	-- 0.68.0 fair play: the plot treadmill prompt needs the owner at their own treadmill.
	-- 0.111.0 Retention stage 4: the SPEED panel's UpgradeTreadmill remote buys a level anywhere
	-- (fromPanel = true). The ring step-in (fromRing = true) still only runs from the SpeedRing
	-- check, and the plot prompt still requires atOwnTreadmill.
	local function atOwnTreadmill(player, data)
		local treadmill = plotTreadmill(data.plot or 0)
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not treadmill or not hrp or not hum or hum.Health <= 0 then
			return false
		end
		local deck = treadmill:FindFirstChild("TreadmillDeck")
			or treadmill:FindFirstChild("Belt")
			or treadmill:FindFirstChild("DeckFrame")
		if not deck then
			return false
		end
		local p = hrp.Position
		local d = deck.Position
		return GameLogic.withinReach(
			p.X,
			p.Y,
			p.Z,
			d.X,
			d.Y,
			d.Z,
			GameLogic.Reach.PlotMachine,
			GameLogic.Reach.Vertical
		)
	end

	-- Coins to level up: level + 1, and the new level's Speed is added at once.
	local function upgradeTreadmill(player, fromRing, fromPanel)
		local data = playerData[player]
		if not data then
			return false, "Your data is still loading."
		end
		if fromRing ~= true and fromPanel ~= true and not atOwnTreadmill(player, data) then
			return false, "Stand at the treadmill in the Safe Zone to upgrade it."
		end
		local level = GameLogic.treadmillLevel(data)
		local cost = GameLogic.treadmillCost(level)
		if not cost then
			return false, "Treadmill is at max level."
		end
		if (data.coins or 0) < cost then
			return false, "Needs $" .. commaNumber(cost) .. " coins."
		end
		local gain = GameLogic.treadmillSpeedGain(level + 1)
		data.coins = data.coins - cost
		data.treadmillLevel = level + 1
		if onDailyEvent then
			onDailyEvent(player, "treadmill")
		end
		data.speed = (data.speed or 0) + gain
		if updateStats then
			updateStats(player)
		end
		refreshPlotTreadmill(data.plot or 0)
		pushState(player)
		local text = "Treadmill level " .. (level + 1) .. ": +" .. gain .. " Speed"
		notify(player, text)
		-- First Minute pass (0.108.0): guide step 3 "buy Speed" advances on a treadmill level purchase.
		if advanceGuide then
			advanceGuide(player, "speed")
		end
		task.spawn(function()
			saveData(player, { critical = true, reason = "treadmill" })
		end)
		local treadmill = plotTreadmill(data.plot or 0)
		local deck = treadmill
			and (
				treadmill:FindFirstChild("TreadmillDeck")
				or treadmill:FindFirstChild("Belt")
				or treadmill:FindFirstChild("DeckFrame")
			)
		if deck then
			fireAudioCue(
				player,
				"vfx81",
				{ effect = "station_train_spark_v81", position = deck.Position + Vector3.new(0, 0.4, 0) }
			)
		end
		return true, text
	end

	-- ===== Training: hold on your own plot treadmill =====
	trainRemote.OnServerEvent:Connect(function(player, holding)
		if not NetGuard.check(player, "TrainTreadmill", holding) then
			return
		end
		local data = playerData[player]
		if not data then
			return
		end
		local treadmill = plotTreadmill(data.plot or 0)
		local session = sessions[player]
		if not session then
			session = { holding = false, progress = 0, pushAccum = 0, speedRingInside = false, attrAccum = 0 }
			sessions[player] = session
		end
		if not holding then
			clearTrainState(player, treadmill)
			return
		end
		if session.holding then
			return
		end
		if not treadmill then
			notify(player, "You have no plot treadmill yet.")
			return
		end
		if not deckStanding(player, treadmill) then
			notify(player, "Stand on the treadmill in the Safe Zone to train.")
			return
		end
		local trainer = treadmill:GetAttribute("TrainerUserId")
		if trainer ~= nil and trainer ~= player.UserId then
			notify(player, "Someone else is training on this treadmill.")
			return
		end
		session.holding = true
		session.progress = 0
		session.pushAccum = 0
		treadmill:SetAttribute("TrainerUserId", player.UserId)
		treadmill:SetAttribute("Training", true)
		treadmill:SetAttribute("TrainProgress", 0)
		treadmill:SetAttribute("TrainRate", GameLogic.speedPerSecond(data))
		player:SetAttribute("TreadmillTraining", true)
		player:SetAttribute("TreadmillProgress", 0)
	end)

	upgradeRemote.OnServerInvoke = function(player)
		if not NetGuard.check(player, "UpgradeTreadmill") then
			return false, "Request rejected."
		end
		if not playerData[player] then
			return false, "Your data is still loading."
		end
		-- 0.111.0 Retention stage 4: the SPEED panel buys a level from anywhere.
		return upgradeTreadmill(player, false, true)
	end

	-- Treadmill upgrade prompts on the plots (press F on PC, tap the prompt on phone).
	for i = 1, GameConfig.PlotCount do
		local treadmill = plotTreadmill(i)
		if treadmill then
			treadmill:SetAttribute("Level", 0)
			treadmill:SetAttribute("HasOwner", false)
			treadmill:SetAttribute("Training", false)
			treadmill:SetAttribute("TrainProgress", 0)
			-- No owner yet: hide every tier part (the real model ships with Tier1..3 visible).
			applyTreadmillTiers(treadmill, 0)
			local prompt = treadmill:FindFirstChild("TreadmillUpgradePrompt", true)
			if prompt and prompt:IsA("ProximityPrompt") then
				prompt.Triggered:Connect(function(player)
					if not playerData[player] then
						return
					end
					if not NetGuard.check(player, "UpgradeTreadmill") then
						return
					end
					local ok = upgradeTreadmill(player)
					fireAudioCue(player, if ok then "level_up" else "ui_error")
				end)
			end
		end
	end

	-- 0.67.0 perf pass: 20 Hz timer instead of a 60 Hz Heartbeat.
	-- The old loop wrote 6 attributes on every frame (360 attribute writes per second per training
	-- player, and every attribute replicates to every client). Static fields are set when training
	-- starts and in clearTrainState; the two progress attributes sync at 10 Hz; TrainRate refreshes
	-- only when Speed changes.
	local LOOP_HZ = 20
	local ATTR_HZ = 10
	local LOOP_STEP = 1 / LOOP_HZ
	local ATTR_STEP = 1 / ATTR_HZ
	task.spawn(function()
		while true do
			task.wait(LOOP_STEP)
			local dt = LOOP_STEP
			for player, session in pairs(sessions) do
				if not player.Parent or not playerData[player] then
					sessions[player] = nil
				else
					local data = playerData[player]
					-- Speed upgrade ring: one upgrade per step-in, then the player steps out and back in.
					local insideRing = standingInRing(
						player,
						data.plot or 0,
						"SpeedRing",
						PlotMachineLogic.Layout.SpeedRing.TriggerRadius
					)
					if insideRing and not session.speedRingInside then
						local ok = upgradeTreadmill(player, true)
						fireAudioCue(player, if ok then "level_up" else "ui_error")
					end
					session.speedRingInside = insideRing
					if session.holding then
						local treadmill = plotTreadmill(data.plot or 0)
						if not treadmill or not deckStanding(player, treadmill) then
							clearTrainState(player, treadmill)
							notify(player, "Stand on the treadmill in the Safe Zone to train.")
						else
							local trainer = treadmill:GetAttribute("TrainerUserId")
							if trainer ~= nil and trainer ~= player.UserId then
								clearTrainState(player, treadmill)
							else
								session.progress += dt / GameConfig.Treadmill.TrainSeconds
								local gained = 0
								while session.progress >= 1 do
									session.progress -= 1
									local gain = GameLogic.treadmillTrainGain(data)
									data.speed = (data.speed or 0) + gain
									gained += gain
								end
								if gained > 0 then
									if updateStats then
										updateStats(player)
									end
									notify(player, "+" .. gained .. " Speed")
									local deck = treadmill:FindFirstChild("TreadmillDeck")
										or treadmill:FindFirstChild("Belt")
										or treadmill:FindFirstChild("DeckFrame")
									if deck then
										fireAudioCue(
											player,
											"vfx81",
											{
												effect = "station_train_spark_v81",
												position = deck.Position + Vector3.new(0, 0.4, 0),
											}
										)
									end
									treadmill:SetAttribute("TrainRate", GameLogic.speedPerSecond(data))
									-- Speed is the only scalar changed by training: send a small delta, not the full table.
									session.pushAccum = 0
									if pushDelta then
										-- 0.111.0: bestSpeed can rise with training, so it rides the same delta.
										pushDelta(player, { speed = data.speed, bestSpeed = data.bestSpeed })
									else
										pushState(player)
									end
								end
								session.pushAccum += dt
								session.attrAccum += dt
								if session.attrAccum >= ATTR_STEP then
									session.attrAccum -= ATTR_STEP
									-- training-sync-start
									treadmill:SetAttribute("TrainProgress", session.progress)
									player:SetAttribute("TreadmillProgress", session.progress)
									-- training-sync-end
								end
							end
						end
					else
						session.attrAccum = 0
					end
				end
			end
		end
	end)

	-- ===== Public hooks for GameServer =====
	local api = {}

	api.onPlayerAdded = function(player)
		sessions[player] = { holding = false, progress = 0, pushAccum = 0, speedRingInside = false, attrAccum = 0 }
		local data = playerData[player]
		if data then
			refreshPlotTreadmill(data.plot or 0)
		end
	end

	api.onPlotAssigned = function(player)
		refreshAllTreadmills()
		local data = playerData[player]
		if data then
			refreshPlotTreadmill(data.plot or 0)
		end
	end

	api.onCharacterAdded = function(player)
		local session = sessions[player]
		if session and session.holding then
			local data = playerData[player]
			clearTrainState(player, data and plotTreadmill(data.plot or 0) or nil)
		end
	end

	api.onPlayerRemoving = function(player)
		local data = playerData[player]
		local treadmill = data and plotTreadmill(data.plot or 0) or nil
		clearTrainState(player, treadmill)
		sessions[player] = nil
		task.defer(refreshAllTreadmills)
	end

	api.upgradeTreadmill = upgradeTreadmill
	api.refreshAllTreadmills = refreshAllTreadmills
	api.refreshPlotTreadmill = refreshPlotTreadmill

	return api
end

return TreadmillServer
