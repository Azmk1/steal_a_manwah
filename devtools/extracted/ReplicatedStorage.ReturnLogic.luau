--!strict
-- ReturnLogic: pure rules for the quiet returning-player card (0.55.0).
-- No Roblox APIs, so the Lune tests load this exact file.
-- Reuses existing saved profile data only: units, cards, coins, speed, helpers, upgrades, rebirths.
-- The card shows after a day or more away, once per return, and is suppressed when the daily
-- welcome-back gift card is due, so the two cards never stack. The existing daily.lastSeen field
-- records the join and leave time, so a same-day rejoin does not show the card again.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))

local ReturnLogic = {}

-- Owner rule 0.55.0: "a day or more away" = one full UTC day in seconds.
ReturnLogic.MinAwaySeconds = 86400
-- Screen-pixel card size (see refsheets/out/v55_return.md); the card draws in screen space.
ReturnLogic.CardWidth = 340
ReturnLogic.CardHeight = 168
ReturnLogic.Title = "WELCOME BACK"
ReturnLogic.DismissLabel = "GOT IT"

local function finite(value: any): number?
	if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
		return nil
	end
	return value
end

local function wholeNonNeg(value: any): number
	local n = finite(value)
	if n == nil or n < 0 then
		return 0
	end
	return math.floor(n)
end

local function commaNumber(value: number): string
	local text = tostring(math.floor(math.max(0, value)))
	local out = text
	while true do
		local nextOut, count = string.gsub(out, "^(%d+)(%d%d%d)", "%1,%2")
		if count == 0 then
			break
		end
		out = nextOut
	end
	return out
end

local function unitCount(profile: any): number
	local list = profile and profile.units
	if type(list) ~= "table" then
		return 0
	end
	local n = 0
	for _, unit in ipairs(list) do
		if type(unit) == "table" then
			n += 1
		end
	end
	return n
end

local function cardCount(profile: any): number
	local cards = profile and profile.cards
	if type(cards) ~= "table" then
		return 0
	end
	local n = 0
	for _, value in pairs(cards) do
		if (type(value) == "number" and value > 0) or value == true then
			n += 1
		end
	end
	return n
end

local UpgradesTbl: any = GameConfig.Upgrades

local function helperTier(profile: any): number
	local raw = profile and profile.helpers and profile.helpers.tier
	return math.clamp(wholeNonNeg(raw), 0, #GameConfig.Helpers)
end

local function upgradeLevel(profile: any, name: string): number
	local raw = profile and profile.upgrades and profile.upgrades[name]
	local def = UpgradesTbl[name]
	local maxLevel = if def and type(def.MaxLevel) == "number" then def.MaxLevel else GameConfig.MaxUpgradeLevel
	maxLevel = math.min(maxLevel, GameConfig.MaxUpgradeLevel)
	return math.min(wholeNonNeg(raw), math.floor(maxLevel))
end

-- Seconds since the saved leave/join time. Invalid or missing lastSeen means no return card.
function ReturnLogic.awaySeconds(lastSeen: any, now: any): number
	local seen = finite(lastSeen)
	local t = finite(now)
	if seen == nil or t == nil or seen <= 0 then
		return 0
	end
	return math.max(0, t - seen)
end

-- True only after a full day away and only when the daily welcome-back gift card is not due.
function ReturnLogic.shouldShow(away: any, dailyGift: any): boolean
	local a = finite(away)
	if a == nil or a < ReturnLogic.MinAwaySeconds then
		return false
	end
	local gift = finite(dailyGift) or 0
	return gift <= 0
end

-- What the player already owns, from saved profile data only.
function ReturnLogic.ownedLine(profile: any): string
	local p = if type(profile) == "table" then profile else {}
	local units = unitCount(p)
	local cards = cardCount(p)
	local coins = math.floor(wholeNonNeg(p.coins))
	local pieces = {
		tostring(units) .. (if units == 1 then " unit" else " units"),
		tostring(cards) .. (if cards == 1 then " card" else " cards"),
	}
	local tier = helperTier(p)
	if tier > 0 then
		local def = GameConfig.Helpers[tier]
		table.insert(pieces, "1 helper (" .. tostring(def and def.Name or "Helper") .. ")")
	end
	return "You own " .. table.concat(pieces, ", ") .. " and $" .. commaNumber(coins) .. "."
end

-- The one next thing to do: first hatch, next Speed gate, next upgrade they are saving for,
-- then the next helper. Uses existing GameConfig numbers only.
function ReturnLogic.nextStep(profile: any): string
	local p = if type(profile) == "table" then profile else {}
	if unitCount(p) < 1 then
		return "Next: steal a card and place it on your plot to hatch your first unit."
	end
	local speed = math.max(0, finite(p.speed) or 0)
	local rebirths = wholeNonNeg(p.rebirths)
	local coins = math.floor(wholeNonNeg(p.coins))
	if rebirths < 1 and speed < GameConfig.RebirthSpeedRequired then
		local reqs = GameConfig.ZoneSpeedRequirements
		for zone = 2, #reqs do
			local need = reqs[zone] or 0
			if speed < need then
				return "Next: train on your treadmill to reach "
					.. commaNumber(need)
					.. " Speed to open Zone "
					.. tostring(zone)
					.. "."
			end
		end
		return "Next: reach " .. commaNumber(GameConfig.RebirthSpeedRequired) .. " Speed to rebirth."
	end
	for _, name in ipairs(GameConfig.UpgradeOrder) do
		local def = UpgradesTbl[name]
		if type(def) == "table" then
			local level = upgradeLevel(p, name)
			local maxLevel = math.min(tonumber(def.MaxLevel) or GameConfig.MaxUpgradeLevel, GameConfig.MaxUpgradeLevel)
			if level < maxLevel then
				local cost = math.floor(def.BaseCost * (def.CostGrowth ^ level))
				local nextLevel = level + 1
				if coins >= cost then
					return "Next: buy " .. name .. " Lv " .. tostring(nextLevel) .. " for $" .. commaNumber(cost) .. "."
				end
				return "Next: save $" .. commaNumber(cost) .. " for " .. name .. " Lv " .. tostring(nextLevel) .. "."
			end
		end
	end
	local tier = helperTier(p)
	if tier < #GameConfig.Helpers then
		local def = GameConfig.Helpers[tier + 1]
		local credit = if tier > 0 then GameConfig.Helpers[tier].Price else 0
		local cost = math.max(0, def.Price - credit)
		if coins >= cost then
			return "Next: buy the " .. def.Name .. " helper for $" .. commaNumber(cost) .. "."
		end
		return "Next: save $" .. commaNumber(cost) .. " for the " .. def.Name .. " helper."
	end
	return "Next: hold TRAIN on your plot treadmill to reach "
		.. commaNumber(GameConfig.RebirthSpeedRequired)
		.. " Speed to rebirth."
end

-- Build the card text, or nil when the card must not show. Never stacks with the daily gift card.
function ReturnLogic.build(profile: any, away: any, dailyGift: any): any
	if type(profile) ~= "table" then
		return nil
	end
	if not ReturnLogic.shouldShow(away, dailyGift) then
		return nil
	end
	local a = finite(away) or 0
	return {
		title = ReturnLogic.Title,
		ownedLine = ReturnLogic.ownedLine(profile),
		nextLine = ReturnLogic.nextStep(profile),
		dismiss = ReturnLogic.DismissLabel,
		awaySeconds = a,
	}
end

return ReturnLogic
