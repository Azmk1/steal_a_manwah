--!strict
-- FirstHelpLogic: pure first-session help rules (guide steps, goal card, plain empty-state text).
-- No instances and no Roblox API calls, so the Lune tests load this exact file.
--
-- Guide steps (owner decisions 0.108.0 and 0.115.0, docs/FIRST2MIN_V115.md): one short action
-- per step, in the order a new player plays the first minute:
--   1 take  -> take a free pack from a zone stand
--   2 hatch -> carry the cards to your plot pad and tap the ground there
--   3 speed -> open the Speed panel from +, then train on the treadmill at your plot
-- Buried-card carry and place are taught by the goal card instead (GoalHatchDetail).
-- A step advances only when its own action happens. "skip" ends the guide at any active step.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local CardData = require(ReplicatedStorage:WaitForChild("CardData"))

-- 0.122.0 Collector Rank (docs/AFTERREBIRTH_V122.md): the whole card set is every CardData card
-- (55 cards, 6 packs, zones 1..6).
local totalCards = 0
for _, card in ipairs(CardData.cards) do
	local id = (card :: any).id
	if type(id) == "string" then
		totalCards += 1
	end
end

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

FirstHelpLogic.TotalCards = totalCards

FirstHelpLogic.GuideCount = 3
FirstHelpLogic.PlotPadHalfSize = 20 -- plot Pad is 40 x 40 studs

-- 0.124.0 Fresh session stages 1 and 2 (docs/FIRSTSESSION_V124.md): the card road points at
-- the player's plot pad, not the Safe Zone. Step 2 sends the player to the plot pad to tap the
-- ground there. Step 3 says the Speed panel opens from + and training happens on the treadmill
-- at the player's plot.
FirstHelpLogic.Steps = {
	{ id = "take", action = "take", target = "PackPedestal", text = "Take a free pack from a stand." },
	{
		id = "hatch",
		action = "hatch",
		target = "PlotPad",
		text = "Take the cards to your plot pad and tap the ground there.",
	},
	{
		id = "speed",
		action = "speed",
		target = "SpeedPlus",
		text = "Tap + to open the Speed panel. Train on your plot treadmill.",
	},
}

-- Plain, short text with no jargon. Only words the player already sees in the game.
-- 0.124.0: the pack and card road says "your plot pad" (never "home" or "Safe Zone"). The
-- zones, the chase and the run back still say "Safe Zone".
FirstHelpLogic.Texts = {
	UnitsEmpty = "Take a free pack from a zone stand and open it on your plot pad. The Rebirth Altar on your plot needs 1,000 Speed.",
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
	-- 0.122.0 Collector Rank (docs/AFTERREBIRTH_V122.md): rank name and count, then the next rank
	-- with the best zone to find the missing units. Top rank has no next rank.
	RankTitle = "%s · %d / %d units",
	RankNext = "Next: %s · best zone: Zone %d",
	RankTopDetail = "Top rank reached",
	-- 0.122.0 Carrying countdown: the run back to the Safe Zone with the live distance in studs.
	CarryTitle = "Run back to the Safe Zone",
	CarryDetail = "%s studs to the Safe Zone",
	-- 0.124.0 Fresh session stage 2: once the countdown reaches 0 (or the player is in the base)
	-- the card says where to place the card: the plot pad.
	CarryPlotTitle = "Take the card to your plot",
	CarryPlotDetail = "Tap the ground on your plot pad.",
	-- 0.123.0 After Rebirth stage 5: the helper row says helper coins stay flat after rebirths.
	HelperNoRebirth = "Helper coins do not grow with rebirths.",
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
	-- 0.123.0 After Rebirth stage 4 (docs/AFTERREBIRTH_V123.md): the rebirth panel tells the
	-- truth about the coin reset. Full wording fits one line at 320 wide at 13 design px, so the
	-- shorter "Resets: $%s" wording is not used.
	CoinsReset = "Coins reset: $%s",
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

-- 0.125.0 Fresh session stage 3: the TRY A STEAL popup is up only when the server offer attribute
-- is true and the guide card is not running. One rule drives the offer card and the touch
-- PULL/TRAIN button hiding.
function FirstHelpLogic.stealOfferShowing(stealOffer: any?, guideStep: any?): boolean
	return stealOffer == true and (finiteNumber(guideStep) or 0) == 0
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

-- Compact HUD goal card (0.118.0 stage 1, docs/MIN2TO12_V118.md; 0.122.0 AFTERREBIRTH_V122.md):
-- always visible while a goal exists. Goal 1: hatch your first unit. Before the first rebirth: the
-- next gate, then the first rebirth. At 1,000 Speed: "Rebirth ready!". After the first rebirth:
-- always the NEXT rebirth, with the next Speed ring cost. 0.122.0: while the player carries a
-- stolen card the card shows the run back to the Safe Zone with the live distance in studs; once
-- all 55 cards are owned it shows the Collector Rank goal instead of a gate or rebirth goal.
function FirstHelpLogic.goalInfo(state: any?, playerZ: any?, carryingCard: any?, inBase: any?): GoalInfo
	local st = if type(state) == "table" then state else {}
	local carried = if carryingCard ~= nil then carryingCard else st.carryingCard
	if type(carried) == "string" and carried ~= "" then
		local carry = FirstHelpLogic.carryGoalInfo(playerZ, inBase)
		if carry then
			return carry
		end
	end
	local unitCount = FirstHelpLogic.distinctUnitCount(st.units)
	if unitCount < 1 then
		return {
			visible = true,
			kind = "hatch",
			title = FirstHelpLogic.Texts.GoalHatch,
			detail = FirstHelpLogic.Texts.GoalHatchDetail,
			progress = 0,
		}
	end
	if FirstHelpLogic.ownedCardCount(st.cards) >= FirstHelpLogic.TotalCards then
		return FirstHelpLogic.rankGoalInfo(st)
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

-- ===== 0.122.0 Collector Rank, collection complete banner and carrying countdown =====
-- Owner decision 0.122.0 (docs/AFTERREBIRTH_V122.md): 9 tiers on DISTINCT units owned (the saved
-- data.units list, one live unit per distinct card id). The tier thresholds are 0 / 3 / 6 / 10 /
-- 15 / 21 / 28 / 36 / 45 distinct units. The first and last names are owner-given; the seven
-- middle names were chosen for this build and stay fixed.
FirstHelpLogic.RankTiers = {
	{ name = "Rookie", units = 0 },
	{ name = "Reader", units = 3 },
	{ name = "Scout", units = 6 },
	{ name = "Collector", units = 10 },
	{ name = "Curator", units = 15 },
	{ name = "Archivist", units = 21 },
	{ name = "Chronicler", units = 28 },
	{ name = "Legend", units = 36 },
	{ name = "Manhwa Master", units = 45 },
}

-- Rank-up reuses the existing chapter banner card and the existing chime cue (session only,
-- never saved). The collection-complete banner runs once per save, with the same chime, and the
-- server then hands off to the Collector Rank banner.
FirstHelpLogic.RankBanner = {
	Banner = "COLLECTOR RANK",
	Line = "New rank. %d / %d units.",
	Seconds = 4.5,
	Chime = "level_up",
}
FirstHelpLogic.CollectionBanner = {
	Banner = "COLLECTION COMPLETE",
	Title = "All 55 cards owned!",
	Line = "Every card found. Collector Rank is next.",
	Seconds = 4.5,
	Chime = "level_up",
}

-- Distinct card ids in the saved units list.
function FirstHelpLogic.distinctUnitCount(units: any?): number
	local list = if type(units) == "table" then units else {}
	local seen: { [string]: boolean } = {}
	local count = 0
	for _, unit in ipairs(list) do
		if type(unit) == "table" then
			local id = (unit :: any).cardId
			if type(id) == "string" and id ~= "" and not seen[id] then
				seen[id] = true
				count += 1
			end
		end
	end
	return count
end

-- Cards owned in the saved collection (data.cards map: card id -> copies >= 1).
function FirstHelpLogic.ownedCardCount(cards: any?): number
	local map = if type(cards) == "table" then cards else {}
	local count = 0
	for id, copies in pairs(map) do
		if type(id) == "string" and type(copies) == "number" and copies >= 1 then
			count += 1
		end
	end
	return count
end

-- Rank index 1..9 for a distinct unit count (never nil: 0 units is Rookie).
function FirstHelpLogic.rankIndexFor(unitCount: any?): number
	local count = math.max(0, math.floor(finiteNumber(unitCount) or 0))
	local index = 1
	for i, tier in ipairs(FirstHelpLogic.RankTiers) do
		if count >= tier.units then
			index = i
		end
	end
	return index
end

function FirstHelpLogic.rankNameForIndex(index: any?): string?
	local tier = FirstHelpLogic.RankTiers[math.floor(finiteNumber(index) or 0)]
	return if tier then tier.name else nil
end

-- Best zone to find the missing units: count the cards not yet in the units list per pack zone
-- (card id prefix p1..p6 = Zone 1..6). The zone with the most missing units wins; a tie goes to
-- the higher zone (better cards). nil when no unit is missing.
function FirstHelpLogic.bestZoneForMissingUnits(units: any?): number?
	local list = if type(units) == "table" then units else {}
	local owned: { [string]: boolean } = {}
	for _, unit in ipairs(list) do
		if type(unit) == "table" then
			local id = (unit :: any).cardId
			if type(id) == "string" then
				owned[id] = true
			end
		end
	end
	local counts: { [number]: number } = {}
	for _, card in ipairs(CardData.cards) do
		local id = (card :: any).id
		if type(id) == "string" and not owned[id] then
			local zone = tonumber(string.match(id, "^p(%d+)"))
			if zone then
				counts[zone] = (counts[zone] or 0) + 1
			end
		end
	end
	local bestZone: number? = nil
	local bestCount = 0
	for zone, count in pairs(counts) do
		if count > bestCount or (count == bestCount and (bestZone == nil or zone > bestZone)) then
			bestZone = zone
			bestCount = count
		end
	end
	return bestZone
end

-- 0.122.0 Collector Rank goal card: title = "<rank> · <units> / 55 units"; detail = next rank
-- with the best zone to find the missing units, or "Top rank reached". The bar fills toward the
-- next rank threshold (full at the top rank).
function FirstHelpLogic.rankGoalInfo(state: any?): GoalInfo
	local st = if type(state) == "table" then state else {}
	local units = FirstHelpLogic.distinctUnitCount(st.units)
	local total = FirstHelpLogic.TotalCards
	local index = FirstHelpLogic.rankIndexFor(units)
	local tier = FirstHelpLogic.RankTiers[index]
	local title = string.format(FirstHelpLogic.Texts.RankTitle, tier.name, units, total)
	local nextTier = FirstHelpLogic.RankTiers[index + 1]
	if nextTier == nil then
		return {
			visible = true,
			kind = "rank",
			title = title,
			detail = FirstHelpLogic.Texts.RankTopDetail,
			progress = 1,
		}
	end
	local zone = FirstHelpLogic.bestZoneForMissingUnits(st.units) or 1
	local span = math.max(1, nextTier.units - tier.units)
	local progress = math.clamp((units - tier.units) / span, 0, 1)
	return {
		visible = true,
		kind = "rank",
		title = title,
		detail = string.format(FirstHelpLogic.Texts.RankNext, nextTier.name, zone),
		progress = progress,
	}
end

-- Rank-up banner: banner line = "COLLECTOR RANK", title = the rank name, line = "New rank.
-- <units> / 55 units." unitCount is the live distinct unit count (never below the tier floor).
function FirstHelpLogic.rankBannerInfo(rankIndex: any?, unitCount: any?): any?
	local index = math.floor(finiteNumber(rankIndex) or 0)
	local tier = FirstHelpLogic.RankTiers[index]
	if not tier then
		return nil
	end
	local total = FirstHelpLogic.TotalCards
	local units = math.max(tier.units, math.floor(finiteNumber(unitCount) or tier.units))
	return {
		banner = FirstHelpLogic.RankBanner.Banner,
		title = tier.name,
		line = string.format(FirstHelpLogic.RankBanner.Line, units, total),
		units = units,
	}
end

-- Collection-complete banner: one time only per save, when all 55 cards are owned. The saved
-- boolean collectionCompleteShown records that it has fired.
function FirstHelpLogic.collectionBannerInfo(): any
	return {
		banner = FirstHelpLogic.CollectionBanner.Banner,
		title = FirstHelpLogic.CollectionBanner.Title,
		line = FirstHelpLogic.CollectionBanner.Line,
	}
end

function FirstHelpLogic.collectionCompletePending(cards: any?, shownBefore: any?): boolean
	if shownBefore == true then
		return false
	end
	return FirstHelpLogic.ownedCardCount(cards) >= FirstHelpLogic.TotalCards
end

-- 0.122.0 Carrying countdown: studs left to the Safe Zone line (Z SafeZoneZ = 380) along the
-- lane, rounded to a whole stud and never below 0. nil when the player Z is unknown.
function FirstHelpLogic.carryDistance(playerZ: any?): number?
	local z = finiteNumber(playerZ)
	if z == nil then
		return nil
	end
	local safe = tonumber((GameConfig :: any).SafeZoneZ) or 380
	local raw = safe - z
	if raw <= 0 then
		return 0
	end
	return math.floor(raw + 0.5)
end

-- 0.124.0 Fresh session stage 2: true when the player is inside the base (no longer in a zone
-- lane). The Safe Zone line Z SafeZoneZ is the base entrance, 325 studs before the plot pad.
function FirstHelpLogic.playerInBase(x: any?, z: any?): boolean
	local px = finiteNumber(x)
	local pz = finiteNumber(z)
	if px == nil or pz == nil then
		return false
	end
	return not FirstHelpLogic.inZoneLane(px, pz)
end

-- Goal card while carrying a stolen card. Far out: "Run back to the Safe Zone" / "<N> studs to
-- the Safe Zone"; the bar fills as the player gets closer (1 - distance / SafeZoneZ, clamped
-- 0..1). Once the countdown reaches 0 or the player is in the base, the card switches to the
-- plot pad: "Take the card to your plot" / "Tap the ground on your plot pad." with a full bar.
function FirstHelpLogic.carryGoalInfo(playerZ: any?, inBase: any?): GoalInfo?
	local distance = FirstHelpLogic.carryDistance(playerZ)
	if distance == nil then
		return nil
	end
	if distance <= 0 or inBase == true then
		return {
			visible = true,
			kind = "carry",
			title = FirstHelpLogic.Texts.CarryPlotTitle,
			detail = FirstHelpLogic.Texts.CarryPlotDetail,
			progress = 1,
			studs = 0,
		}
	end
	local safe = tonumber((GameConfig :: any).SafeZoneZ) or 380
	return {
		visible = true,
		kind = "carry",
		title = FirstHelpLogic.Texts.CarryTitle,
		detail = string.format(FirstHelpLogic.Texts.CarryDetail, commaNumber(distance)),
		progress = math.clamp(1 - distance / math.max(1, safe), 0, 1),
		studs = distance,
	}
end

-- ===== 0.123.0 After Rebirth stages 4 and 5 =====
-- Stage 4: the coin reset line on the rebirth panel. Clamp to a whole non-negative coin count;
-- zero, negative, NaN and infinite values read 0, so the line never shows a negative or NaN.
function FirstHelpLogic.coinsResetValue(coins: any?): number
	local n = finiteNumber(coins) or 0
	if n <= 0 then
		return 0
	end
	return math.floor(n)
end

-- Stage 4: exact line text "Coins reset: $<coins>" with the same comma grouping the game uses
-- for coins elsewhere (FirstHelpLogic.commaNumber mirrors GuiTheme.commaNumber).
function FirstHelpLogic.coinsResetText(coins: any?): string
	return string.format(FirstHelpLogic.RebirthPanel.CoinsReset, commaNumber(FirstHelpLogic.coinsResetValue(coins)))
end

return FirstHelpLogic
