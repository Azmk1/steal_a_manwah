--!strict
-- FirstHelpLogic: pure first-session help rules (guide steps, goal card, plain empty-state text).
-- No instances and no Roblox API calls, so the Lune tests load this exact file.
--
-- Guide steps (owner decisions 0.108.0 and 0.115.0, docs/FIRST2MIN_V115.md): one short action
-- per step, in the order a new player plays the first minute:
--   1 take  -> take a free pack from a zone stand
--   2 hatch -> close the card panel, then wait 4 s for the free Common unit
--   3 speed -> tap the + on Speed to buy the first treadmill level (70 coins for +31 Speed)
-- Buried-card carry and place are taught by the goal card instead (GoalHatchDetail).
-- A step advances only when its own action happens. "skip" ends the guide at any active step.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))

export type GuideStep = {
	id: string,
	action: string,
	target: string,
	text: string,
}

export type GoalInfo = {
	visible: boolean,
	kind: string,
	title: string,
	detail: string,
	progress: number,
}

local FirstHelpLogic = {}

FirstHelpLogic.GuideCount = 3
FirstHelpLogic.PlotPadHalfSize = 20 -- plot Pad is 40 x 40 studs

-- Step 3 shows the real first Speed price and gain, computed from GameConfig.Treadmill with the
-- same first-level values as GameLogic.treadmillCost(0) = 70 coins and
-- GameLogic.treadmillSpeedGain(1) = +31 Speed (0.112.0 early pacing fix, docs/RETENTION_V111.md;
-- firsthelp_tests checks equality with GameLogic).
local treadmillConfig: any = (GameConfig :: any).Treadmill
local earlyCosts: any = treadmillConfig.EarlyCosts
local firstSpeedCost: number = treadmillConfig.CostBase + treadmillConfig.CostQuad
if type(earlyCosts) == "table" and tonumber(earlyCosts[1]) then
	firstSpeedCost = tonumber(earlyCosts[1]) or firstSpeedCost
end
local firstSpeedGain: number = treadmillConfig.GainBase + treadmillConfig.GainLinear + treadmillConfig.GainQuad
FirstHelpLogic.Steps = {
	{ id = "take", action = "take", target = "PackPedestal", text = "Take a free pack from a stand." },
	{ id = "hatch", action = "hatch", target = "PlotPad", text = "Close the pack to hatch your free unit." },
	{
		id = "speed",
		action = "speed",
		target = "SpeedPlus",
		text = string.format("Tap + on Speed: %d coins for +%d Speed.", firstSpeedCost, firstSpeedGain),
	},
}

-- Plain, short text with no jargon. Only words the player already sees in the game.
-- One destination phrase everywhere: "Safe Zone" (never "home" or "your plot").
FirstHelpLogic.Texts = {
	UnitsEmpty = "Take a free pack from a zone stand and open it in the Safe Zone.",
	ZeroSpeed = "Stand on your treadmill and hold Train to add Speed.",
	NoHelper = "Hire an Intern at your plot Helper Ring to earn coins for you.",
	-- 0.120.0 Helper Stand truth: the buy point is the plot ring, and each row shows payback.
	HelperBuyPoint = "Buy at your plot Helper Ring.",
	HelperPayback = "Pays back in %s",
	GuideTitle = "First steps",
	Skip = "Skip",
	ShowHelpAgain = "Show help again",
	GoalHatch = "Hatch your first unit",
	GoalHatchDetail = "Steal a buried card, then SPRINT to the Safe Zone.",
	-- 0.118.0 First 30 seconds stage 1 (docs/MIN2TO12_V118.md): the goal card never hides.
	-- Owner copy: "Next gate: 400 Speed · Zone 5" style for gates, "Rebirth ready!",
	-- "Next rebirth: ×1.50 income", and the next Speed ring cost under a rebirth goal.
	GoalGate = "Next gate: %s Speed · Zone %d",
	GoalGateDetail = "%s / %s Speed",
	GoalRebirth = "Next rebirth: ×%s income",
	GoalRebirthDetail = "Next Speed ring: %s coins",
	GoalRebirthMaxRing = "Max Speed ring",
	GoalRebirthReady = "Rebirth ready!",
	GoalRebirthReadyDetail = "Go to the Rebirth Altar.",
	-- 0.113.0 Steal stage 1 (docs/STEAL_V113.md): one toast when the guide ends.
	GuideDoneToast = "You can steal a buried card too! Hold PULL, then SPRINT to the Safe Zone.",
	-- 0.119.0 Min 2 to 12 stage 3 (docs/MIN2TO12_V118.md): low Grip warning on a buried-card pull.
	GripWarning = "Low Grip. SPRINT back or get caught.",
}

-- 0.119.0 Min 2 to 12 stage 3 (docs/MIN2TO12_V118.md): smart buys + reset truth.
FirstHelpLogic.BuyPanel = {
	CrewIncomeLabel = "Crew income",
	ShelfHint = "+%d%% crew income. Pays for itself fast.",
}
FirstHelpLogic.RebirthPanel = {
	IncomeNow = "INCOME NOW",
	IncomeAfter = "AFTER REBIRTH",
	SpeedCost = "Speed cost: %s Speed",
}

-- 0.115.0 First 30 seconds stage 1: the guide-end steal toast waits until the treadmill purchase
-- toast (GuiTheme.Design.ToastSeconds = 3.5 s) has finished, so it never gets overwritten.
FirstHelpLogic.GuideDoneToastDelay = 3.6

-- 0.116.0 First 30 seconds stage 3: TRY A STEAL offer card, world marker and focused ring.
-- Short sentences in the same voice as the guide and the toasts; the player word is always
-- "buried card".
FirstHelpLogic.OfferDelayAfterToast = 3.6
FirstHelpLogic.Offer = {
	Title = "TRY A STEAL",
	Body = "A buried card is out in the zone. It pays the zone's whole card set. A guardian will chase you, so SPRINT back.",
	Go = "Go",
	Later = "Later",
	MarkerTitle = "BURIED CARD",
	MarkerHint = "Hold PULL",
}
local offerCfg: any = (GameConfig :: any).StealOffer
FirstHelpLogic.StealOffer = {
	MarkerMaxDistance = (type(offerCfg) == "table" and tonumber(offerCfg.MarkerMaxDistance)) or 26,
	MarkerHideDistance = (type(offerCfg) == "table" and tonumber(offerCfg.MarkerHideDistance)) or 10,
	FocusRingMinPixels = (type(offerCfg) == "table" and tonumber(offerCfg.FocusRingMinPixels)) or 110,
	FocusRingPadding = (type(offerCfg) == "table" and tonumber(offerCfg.FocusRingPadding)) or 18,
}

-- 0.115.0 First 30 seconds stage 1: step 3 highlights the Speed "+" button in the HUD instead of
-- pointing the world arrow at the floor ring.
FirstHelpLogic.StepTargets = {
	take = "PackPedestal",
	hatch = "PlotPad",
	speed = "SpeedPlus",
}

local function finiteNumber(value: any): number?
	if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
		return nil
	end
	return value
end

-- 0.116.0 First 30 seconds stage 3: offer visibility rules. Fresh saves only; never after a
-- stolen card; once per session; after the first unit lands and the steal toast has shown;
-- never while the guide card is up.
function FirstHelpLogic.stealOfferVisible(state: any?): boolean
	local st = if type(state) == "table" then state else {}
	if st.fresh ~= true or st.stolenBefore == true or st.shown == true then
		return false
	end
	if st.firstUnitLanded ~= true or st.toastShown ~= true then
		return false
	end
	return (finiteNumber(st.guideStep) or 0) == 0
end

-- World marker gap: visible from 26 studs away, hidden at 10 studs or closer where the real
-- buried card and its own Hold PULL prompt take over.
function FirstHelpLogic.markerVisible(distance: any?): boolean
	local d = finiteNumber(distance)
	if d == nil then
		return false
	end
	local cfg = FirstHelpLogic.StealOffer
	return d > cfg.MarkerHideDistance and d <= cfg.MarkerMaxDistance
end

function FirstHelpLogic.focusRingVisible(distance: any?): boolean
	local d = finiteNumber(distance)
	if d == nil or d <= 0 then
		return false
	end
	return d <= FirstHelpLogic.StealOffer.MarkerMaxDistance
end

-- Focused ring diameter in screen pixels. At least 110 px on a 320-wide phone, and always
-- larger than the projected card plus padding so the hollow ring never covers the card face.
function FirstHelpLogic.focusRingPixels(
	viewportWidth: any?,
	viewportHeight: any?,
	cardWidthPx: any?,
	cardHeightPx: any?
): number
	local vw = math.max(0, finiteNumber(viewportWidth) or 320)
	local cfg = FirstHelpLogic.StealOffer
	local scale = math.min(1, vw / 320)
	local floorPx = cfg.FocusRingMinPixels * scale
	local cardMax = math.max(finiteNumber(cardWidthPx) or 0, finiteNumber(cardHeightPx) or 0)
	return math.max(floorPx, cardMax * 1.8 + cfg.FocusRingPadding * scale)
end

local function commaNumber(value: number): string
	local res = tostring(math.floor(value))
	while true do
		local nextRes, count = string.gsub(res, "^(%d+)(%d%d%d)", "%1,%2")
		if count == 0 then
			break
		end
		res = nextRes
	end
	return res
end

-- 0 = guide hidden or done; 1..3 = active step. New players start at step 1, guided saves stay hidden.
function FirstHelpLogic.initialStep(guided: boolean?): number
	if guided == true then
		return 0
	end
	return 1
end

function FirstHelpLogic.stepInfo(step: number?): GuideStep?
	local n = finiteNumber(step)
	if n == nil or n ~= math.floor(n) or n < 1 or n > #FirstHelpLogic.Steps then
		return nil
	end
	return FirstHelpLogic.Steps[n]
end

function FirstHelpLogic.actionForStep(step: number?): string?
	local info = FirstHelpLogic.stepInfo(step)
	return if info then info.action else nil
end

function FirstHelpLogic.targetForStep(step: number?): string?
	local info = FirstHelpLogic.stepInfo(step)
	return if info then info.target else nil
end

-- Advance only on the step's own action. Returns newStep, completed, skipped.
function FirstHelpLogic.advance(step: number?, action: string?): (number, boolean, boolean)
	local info = FirstHelpLogic.stepInfo(step)
	if info == nil then
		return tonumber(step) or 0, false, false
	end
	if action == "skip" then
		return 0, false, true
	end
	if action ~= info.action then
		return tonumber(step) or 1, false, false
	end
	if (tonumber(step) or 0) >= #FirstHelpLogic.Steps then
		return 0, true, false
	end
	return (tonumber(step) or 0) + 1, false, false
end

-- True when the player stands in a zone lane (past the safe zone, inside the corridor).
function FirstHelpLogic.inZoneLane(x: number?, z: number?): boolean
	local px = finiteNumber(x)
	local pz = finiteNumber(z)
	if px == nil or pz == nil then
		return false
	end
	return px >= GameConfig.CorridorXMin and px <= GameConfig.CorridorXMax and pz <= GameConfig.SafeZoneZ
end

-- True when the player stands on their own plot pad around (padX, padZ).
function FirstHelpLogic.inOwnPlot(x: number?, z: number?, padX: number?, padZ: number?, half: number?): boolean
	local px = finiteNumber(x)
	local pz = finiteNumber(z)
	local cx = finiteNumber(padX)
	local cz = finiteNumber(padZ)
	if px == nil or pz == nil or cx == nil or cz == nil then
		return false
	end
	local h = finiteNumber(half) or FirstHelpLogic.PlotPadHalfSize
	return math.abs(px - cx) <= h and math.abs(pz - cz) <= h
end

-- Coins to go from the current Speed ring to the next one; nil at max level. Mirrors
-- GameLogic.treadmillCost so the pure help module does not need GameLogic.
function FirstHelpLogic.nextRingCost(level: any?): number?
	local lvl = finiteNumber(level) or 0
	lvl = math.max(0, math.floor(lvl))
	local cfg: any = (GameConfig :: any).Treadmill
	if lvl >= (tonumber(cfg.MaxLevel) or 0) then
		return nil
	end
	local early = cfg.EarlyCosts
	if type(early) == "table" and tonumber(early[lvl + 1]) then
		return tonumber(early[lvl + 1])
	end
	return (tonumber(cfg.CostBase) or 0) + (tonumber(cfg.CostQuad) or 0) * (lvl + 1) * (lvl + 1)
end

-- Next gate this Speed has not passed yet: Zone 2 at 100 Speed .. Zone 6 at 500 Speed.
function FirstHelpLogic.nextGateZone(speed: any?): number?
	local spd = math.max(0, finiteNumber(speed) or 0)
	local reqs: any = (GameConfig :: any).ZoneSpeedRequirements
	for zone = 2, #reqs do
		local req = tonumber(reqs[zone]) or 0
		if spd < req then
			return zone
		end
	end
	return nil
end

-- Owner copy for a gate toast and the goal card title: "Next gate: 400 Speed · Zone 5".
function FirstHelpLogic.gateGoalTitle(zone: any?): string
	local z = math.max(2, math.floor(finiteNumber(zone) or 2))
	local reqs: any = (GameConfig :: any).ZoneSpeedRequirements
	local req = tonumber(reqs[z]) or 0
	return string.format(FirstHelpLogic.Texts.GoalGate, commaNumber(req), z)
end

-- Multiplier the NEXT rebirth will give: 1 + bonus x (rebirths + 1). After the first rebirth
-- that reads "Next rebirth: ×1.50 income".
function FirstHelpLogic.nextRebirthMultiplier(rebirths: any?): number
	local count = math.max(0, math.floor(finiteNumber(rebirths) or 0))
	return 1 + (tonumber((GameConfig :: any).RebirthIncomeBonus) or 0) * (count + 1)
end

-- Compact HUD goal card (0.118.0 stage 1, docs/MIN2TO12_V118.md): always visible while a goal
-- exists. Goal 1: hatch your first unit. Before the first rebirth: the next gate, then the
-- first rebirth. At 1,000 Speed: "Rebirth ready!". After the first rebirth: always the NEXT
-- rebirth, with the next Speed ring cost. It never hides again.
function FirstHelpLogic.goalInfo(state: any?): GoalInfo
	local st = if type(state) == "table" then state else {}
	local units = if type(st.units) == "table" then st.units else {}
	local unitCount = 0
	for _, unit in ipairs(units) do
		if type(unit) == "table" then
			unitCount += 1
		end
	end
	if unitCount < 1 then
		return {
			visible = true,
			kind = "hatch",
			title = FirstHelpLogic.Texts.GoalHatch,
			detail = FirstHelpLogic.Texts.GoalHatchDetail,
			progress = 0,
		}
	end
	local need = tonumber((GameConfig :: any).RebirthSpeedRequired) or 1000
	local speed = math.max(0, finiteNumber(st.speed) or 0)
	local rebirths = math.max(0, finiteNumber(st.rebirths) or 0)
	if speed >= need then
		return {
			visible = true,
			kind = "rebirth_ready",
			title = FirstHelpLogic.Texts.GoalRebirthReady,
			detail = FirstHelpLogic.Texts.GoalRebirthReadyDetail,
			progress = 1,
		}
	end
	if rebirths < 1 then
		local zone = FirstHelpLogic.nextGateZone(speed)
		if zone then
			local reqs: any = (GameConfig :: any).ZoneSpeedRequirements
			local req = tonumber(reqs[zone]) or 0
			return {
				visible = true,
				kind = "gate",
				title = FirstHelpLogic.gateGoalTitle(zone),
				detail = string.format(FirstHelpLogic.Texts.GoalGateDetail, commaNumber(speed), commaNumber(req)),
				progress = math.clamp(speed / req, 0, 1),
			}
		end
	end
	local cost = FirstHelpLogic.nextRingCost(st.treadmillLevel)
	local detail = if cost
		then string.format(FirstHelpLogic.Texts.GoalRebirthDetail, commaNumber(cost))
		else FirstHelpLogic.Texts.GoalRebirthMaxRing
	local mult = string.format("%.2f", FirstHelpLogic.nextRebirthMultiplier(rebirths))
	return {
		visible = true,
		kind = "rebirth",
		title = string.format(FirstHelpLogic.Texts.GoalRebirth, mult),
		detail = detail,
		progress = math.clamp(speed / need, 0, 1),
	}
end

-- 0.118.0 First 30 seconds stage 2 (docs/MIN2TO12_V118.md): zone chapters. One short banner
-- and card per gate opening (100, 200, 300, 400, 500 Speed), once per session, never saved.
FirstHelpLogic.ZoneChapter = { Seconds = 4.5, Chime = "level_up" }
FirstHelpLogic.ZoneChapters = {
	{
		zone = 2,
		speed = 100,
		banner = "CHAPTER 2",
		title = GameConfig.ZoneNames[2],
		line = "New zone open. Better packs ahead.",
	},
	{
		zone = 3,
		speed = 200,
		banner = "CHAPTER 3",
		title = GameConfig.ZoneNames[3],
		line = "New zone open. Better cards wait.",
	},
	{
		zone = 4,
		speed = 300,
		banner = "CHAPTER 4",
		title = GameConfig.ZoneNames[4],
		line = "New zone open. The lane gets longer.",
	},
	{
		zone = 5,
		speed = 400,
		banner = "CHAPTER 5",
		title = GameConfig.ZoneNames[5],
		line = "New zone open. Almost at the Spire.",
	},
	{
		zone = 6,
		speed = 500,
		banner = "CHAPTER 6",
		title = GameConfig.ZoneNames[6],
		line = "Finale Spire is open. Next stop: rebirth.",
	},
}

function FirstHelpLogic.zoneChapterFor(zone: any?): any?
	local z = finiteNumber(zone)
	if z == nil then
		return nil
	end
	for _, chapter in ipairs(FirstHelpLogic.ZoneChapters) do
		if chapter.zone == z then
			return chapter
		end
	end
	return nil
end

-- Zones whose gate threshold is crossed between prevSpeed (exclusive) and newSpeed
-- (inclusive) and that have not shown a chapter this session. Returns zones in order.
function FirstHelpLogic.crossedChapters(prevSpeed: any?, newSpeed: any?, shown: any?): { number }
	local prev = math.max(0, finiteNumber(prevSpeed) or 0)
	local now = math.max(0, finiteNumber(newSpeed) or 0)
	local seen = if type(shown) == "table" then shown else {}
	local out: { number } = {}
	for _, chapter in ipairs(FirstHelpLogic.ZoneChapters) do
		local req = chapter.speed
		if now >= req and prev < req and seen[chapter.zone] ~= true then
			table.insert(out, chapter.zone)
		end
	end
	return out
end

-- 0.118.0 stage 1: the altar arrow shows only when rebirth is possible.
function FirstHelpLogic.altarArrowVisible(state: any?): boolean
	local st = if type(state) == "table" then state else {}
	local speed = math.max(0, finiteNumber(st.speed) or 0)
	local need = tonumber((GameConfig :: any).RebirthSpeedRequired) or 1000
	return speed >= need
end

-- 0.117.0 First 30 seconds stage 4: pack result panel display sort and plain summary.
-- The player word is always the real card rarity; the panel sorts for display only and never
-- changes a card drop rate or reward.
FirstHelpLogic.HatchPanel = {
	BestTag = "BEST",
	HatchUnit = "HATCH UNIT",
	SummarySingle = "You got 1 card. Best: %s.",
	SummaryMany = "You got %d cards. Best: %s.",
}
FirstHelpLogic.RarityRank = { Common = 1, Rare = 2, Epic = 3, Legendary = 4, Mythic = 5 }

function FirstHelpLogic.bestRarity(cards: any): string
	local list = if type(cards) == "table" then cards else {}
	local best = "Common"
	local bestScore = 1
	for _, card in ipairs(list) do
		if type(card) == "table" then
			local rarity = (card :: any).rarity
			local score = if type(rarity) == "string" then FirstHelpLogic.RarityRank[rarity] else nil
			if score and score > bestScore then
				best = rarity
				bestScore = score
			end
		end
	end
	return best
end

-- Display sort only: rarest first (Mythic, Legendary, Epic, Rare, Common). Equal rarities keep
-- their original rolled order. The input list is not changed.
function FirstHelpLogic.sortHatchCards(cards: any): { any }
	local list = if type(cards) == "table" then cards else {}
	local indexed: { any } = {}
	for i, card in ipairs(list) do
		if type(card) == "table" then
			table.insert(indexed, { card = card, index = i })
		end
	end
	table.sort(indexed, function(a: any, b: any): boolean
		local ra = FirstHelpLogic.RarityRank[a.card.rarity] or 0
		local rb = FirstHelpLogic.RarityRank[b.card.rarity] or 0
		if ra ~= rb then
			return ra > rb
		end
		return a.index < b.index
	end)
	local sorted = {}
	for _, entry in ipairs(indexed) do
		table.insert(sorted, entry.card)
	end
	return sorted
end

function FirstHelpLogic.hatchSummary(cards: any): string
	local list = if type(cards) == "table" then cards else {}
	local count = #list
	local best = FirstHelpLogic.bestRarity(list)
	if count == 1 then
		return string.format(FirstHelpLogic.HatchPanel.SummarySingle, best)
	end
	return string.format(FirstHelpLogic.HatchPanel.SummaryMany, count, best)
end

-- 0.119.0 shelf hint: live percentage from GameConfig, one short line.
function FirstHelpLogic.shelfHint(): string
	local bonus = tonumber((GameConfig.Upgrades.Shelf :: any).IncomeBonusPerLevel) or 0
	local pct = math.floor(bonus * 100 + 0.5)
	return string.format(FirstHelpLogic.BuyPanel.ShelfHint, pct)
end

-- 0.119.0 Grip warning: only below Grip 5 and never while the card chase is on.
-- 0.120.0: also nil after the warning has shown once this session (alreadyShown).
function FirstHelpLogic.gripWarning(gripLevel: any, chasing: any?, alreadyShown: any?): string?
	local level = math.floor(tonumber(gripLevel) or 0)
	if chasing == true or alreadyShown == true or level >= 5 then
		return nil
	end
	return FirstHelpLogic.Texts.GripWarning
end

return FirstHelpLogic
