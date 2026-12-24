--!strict
-- SummonsLogic: pure definitions, buy/call rules, cooldown timers, guardian pick/release rules
-- and save sanitize for 0.53.0. No Roblox APIs, so the Lune tests load it directly.
-- 0.68.0 fair play: owned ids and future cooldown ends are cleaned, and savedState /
-- runtimeFromSaved keep the 60 s cooldown across a rejoin or server hop (active window never saved).
-- Owner brief 0.53.0: three summons reusing uploaded unit models, prices 5,000 / 60,000 /
-- 260,000 coins (0.70.0), one active summon per player, one distracted guardian per summon, 20 s active,
-- 60 s cooldown per summon, old saves load with nothing owned, Slow Mode still shows the rig but
-- caps effects.

export type SummonDef = {
	id: string,
	name: string,
	cardId: string,
	modelAssetId: string,
	tier: string,
	colorHex: string,
	price: number,
	blurb: string,
	role: string,
}

export type OwnedState = {
	owned: { string },
}

export type SavedState = {
	owned: { string },
	cooldowns: { [string]: number },
}

export type Runtime = {
	activeId: string,
	activeUntil: number,
	cooldowns: { [string]: number },
}

export type StateView = OwnedState & Runtime

export type ActionResult = {
	ok: boolean,
	reason: string?,
	summons: OwnedState,
	cost: number?,
	balance: number?,
}

export type CallCheck = {
	ok: boolean,
	reason: string?,
	code: string?,
	remaining: number?,
}

export type RowView = {
	owned: boolean,
	affordable: boolean,
	price: number,
	active: boolean,
	otherActive: boolean,
	activeRemaining: number,
	cooldownRemaining: number,
	callable: boolean,
	statusText: string,
}

export type GuardianEntry = {
	zone: any,
	x: number,
	z: number,
	state: string?,
	ownerId: any?,
	distracted: boolean?,
}

local SummonsLogic = {}

-- Owner brief 0.53.0 timings and movement numbers.
SummonsLogic.DurationSeconds = 20
SummonsLogic.CooldownSeconds = 60
SummonsLogic.RunSpeed = 22
SummonsLogic.HoldDistance = 8
SummonsLogic.TauntRange = 10
SummonsLogic.SpawnOffset = 4
SummonsLogic.VanishSeconds = 0.5
-- Existing VFX Glow texture id already used by 0.52.0 trails. No new uploads.
SummonsLogic.EffectTexture = "rbxassetid://74585671190847"
SummonsLogic.EffectRate = 24

-- Locked tier colours already used for cards and units.
SummonsLogic.TierColors = {
	Common = "#8E98A6",
	Rare = "#4A8BE0",
	Epic = "#9B5CF0",
	Legendary = "#F2B93B",
	Mythic = "#E0362F",
}

-- 0.70.0 pacing pass: prices 5,000 / 60,000 / 260,000 (docs/PACING_V70.md).
-- Order is tier order: Rare, Epic, Legendary. Each cardId and modelAssetId already exists in
-- ServerStorage.UnitManifest and ReplicatedStorage.CardData; this stage uploads no new asset.
local SUMMONS: { SummonDef } = {
	{
		id = "merc",
		name = "Teenage Mercenary",
		cardId = "p3-04",
		modelAssetId = "74105525328466",
		tier = "Rare",
		colorHex = "#4A8BE0",
		price = 5000,
		blurb = "Heavy shield guard",
		role = "Runs to the nearest guardian and pulls its attention for 20s.",
	},
	{
		id = "gosu",
		name = "GOSU",
		cardId = "p3-06",
		modelAssetId = "104494913050560",
		tier = "Epic",
		colorHex = "#9B5CF0",
		price = 60000,
		blurb = "Hooded staff caster",
		role = "Runs to the nearest guardian and pulls its attention for 20s.",
	},
	{
		id = "breaker",
		name = "The Breaker",
		cardId = "p3-08",
		modelAssetId = "105724132360086",
		tier = "Legendary",
		colorHex = "#F2B93B",
		price = 260000,
		blurb = "Heavy helm blade master",
		role = "Runs to the nearest guardian and pulls its attention for 20s.",
	},
}

local BY_ID: { [string]: SummonDef } = {}
for _, def in ipairs(SUMMONS) do
	BY_ID[def.id] = def
end

SummonsLogic.Summons = SUMMONS
SummonsLogic.Count = #SUMMONS
SummonsLogic.ById = BY_ID

local function finiteNumber(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function clampSeconds(value: any): number
	if not finiteNumber(value) then
		return 0
	end
	if value < 0 then
		return 0
	end
	return value
end

-- Full number with commas for toast and button text: 260000 -> "260,000".
function SummonsLogic.commaNumber(value: any): string
	local n = if finiteNumber(value) then math.floor(value) else 0
	if n < 0 then
		return "-" .. SummonsLogic.commaNumber(-n)
	end
	local res = tostring(n)
	while true do
		local nextRes, count = string.gsub(res, "^(%d+)(%d%d%d)", "%1,%2")
		if count == 0 then
			break
		end
		res = nextRes
	end
	return res
end

-- Hex colour string "#RRGGBB" to 0..255 channels. Bad input gives white.
function SummonsLogic.rgb(hex: any): { r: number, g: number, b: number }
	if type(hex) ~= "string" then
		return { r = 255, g = 255, b = 255 }
	end
	local body = if string.sub(hex, 1, 1) == "#" then string.sub(hex, 2) else hex
	if #body ~= 6 or string.find(body, "[^0-9a-fA-F]") ~= nil then
		return { r = 255, g = 255, b = 255 }
	end
	local r = tonumber(string.sub(body, 1, 2), 16) or 255
	local g = tonumber(string.sub(body, 3, 4), 16) or 255
	local b = tonumber(string.sub(body, 5, 6), 16) or 255
	return { r = r, g = g, b = b }
end

-- Fresh empty owned state. Old saves without summons load as this: nothing owned.
function SummonsLogic.defaultState(): OwnedState
	return { owned = {} }
end

function SummonsLogic.getSummon(id: any): SummonDef?
	if type(id) ~= "string" then
		return nil
	end
	return BY_ID[id]
end

function SummonsLogic.isSummonId(value: any): boolean
	return type(value) == "string" and BY_ID[value] ~= nil
end

-- Any saved value to a clean owned state: real ids only, no duplicates, tier order kept.
-- 0.68.0 fair play: future summon cooldown ends are kept too, so a leave, rejoin or server
-- hop cannot skip the 60 s cooldown. Only real summon ids with a finite positive end are kept.
function SummonsLogic.sanitizeState(raw: any): SavedState
	local out: SavedState = { owned = {}, cooldowns = {} }
	if type(raw) ~= "table" then
		return out
	end
	local ownedSet: { [string]: boolean } = {}
	if type(raw.owned) == "table" then
		for _, id in ipairs(raw.owned) do
			if type(id) == "string" and BY_ID[id] ~= nil then
				ownedSet[id] = true
			end
		end
	end
	for _, def in ipairs(SUMMONS) do
		if ownedSet[def.id] then
			table.insert(out.owned, def.id)
		end
	end
	if type(raw.cooldowns) == "table" then
		for _, def in ipairs(SUMMONS) do
			local untilAt = raw.cooldowns[def.id]
			if finiteNumber(untilAt) then
				local untilNumber = tonumber(untilAt)
				if untilNumber and untilNumber > 0 then
					out.cooldowns[def.id] = untilNumber
				end
			end
		end
	end
	return out
end

function SummonsLogic.isOwned(state: any, id: any): boolean
	if type(id) ~= "string" then
		return false
	end
	local clean = SummonsLogic.sanitizeState(state)
	return table.find(clean.owned, id) ~= nil
end

-- Fresh runtime: no active summon, no cooldown.
function SummonsLogic.newRuntime(): Runtime
	return { activeId = "", activeUntil = 0, cooldowns = {} }
end

-- Any runtime table to a clean runtime: real ids only, finite times, no negatives.
function SummonsLogic.sanitizeRuntime(raw: any): Runtime
	local out = SummonsLogic.newRuntime()
	if type(raw) ~= "table" then
		return out
	end
	if
		type(raw.activeId) == "string"
		and BY_ID[raw.activeId] ~= nil
		and finiteNumber(raw.activeUntil)
		and raw.activeUntil > 0
	then
		out.activeId = raw.activeId
		out.activeUntil = raw.activeUntil
	end
	if type(raw.cooldowns) == "table" then
		for id, untilAt in pairs(raw.cooldowns) do
			if type(id) == "string" and BY_ID[id] ~= nil and finiteNumber(untilAt) then
				local untilNumber = tonumber(untilAt)
				if untilNumber and untilNumber > 0 then
					out.cooldowns[id] = untilNumber
				end
			end
		end
	end
	return out
end

-- One table for the HUD: saved owned ids plus the live runtime timers.
function SummonsLogic.stateFor(ownedState: any, runtime: any): StateView
	local owned = SummonsLogic.sanitizeState(ownedState)
	local rt = SummonsLogic.sanitizeRuntime(runtime)
	return {
		owned = owned.owned,
		activeId = rt.activeId,
		activeUntil = rt.activeUntil,
		cooldowns = rt.cooldowns,
	}
end

-- Leaving the game drops the active summon. 0.68.0: the server writes the future cooldown
-- ends into the save snapshot, so clearOnLeave keeps cooldowns and only clears the active window.
function SummonsLogic.clearOnLeave(runtime: any): Runtime
	return SummonsLogic.finishCall(runtime, nil)
end

-- 0.68.0 fair play: save view of the summon field. The server keeps the owned ids plus the
-- cooldown ends still in the future (clamped to at most CooldownSeconds from now), so a leave,
-- rejoin or server hop cannot skip the cooldown. The 20 s active window is never saved.
function SummonsLogic.savedState(ownedState: any, runtime: any, now: any): SavedState
	local clean = SummonsLogic.sanitizeState(ownedState)
	local out: SavedState = { owned = clean.owned, cooldowns = {} }
	local rt = SummonsLogic.sanitizeRuntime(runtime)
	if not finiteNumber(now) then
		return out
	end
	for _, def in ipairs(SUMMONS) do
		local untilAt = rt.cooldowns[def.id]
		if untilAt ~= nil and untilAt > now then
			out.cooldowns[def.id] = math.min(untilAt, now + SummonsLogic.CooldownSeconds)
		end
	end
	return out
end

-- 0.68.0 fair play: runtime for a loaded save. No active summon is restored; each saved
-- cooldown end that is still in the future stays, clamped to at most CooldownSeconds from now.
function SummonsLogic.runtimeFromSaved(saved: any, now: any): Runtime
	local rt = SummonsLogic.newRuntime()
	if not finiteNumber(now) then
		return rt
	end
	local clean = SummonsLogic.sanitizeState(saved)
	for _, def in ipairs(SUMMONS) do
		local untilAt = clean.cooldowns[def.id]
		if untilAt ~= nil and untilAt > now then
			rt.cooldowns[def.id] = math.min(untilAt, now + SummonsLogic.CooldownSeconds)
		end
	end
	return rt
end

-- Buy one summon with coins. Server calls this with live data; it never mutates its inputs.
-- A summon can be bought once only, so a fast double tap is rejected without charging again.
function SummonsLogic.buy(state: any, id: any, coins: any): ActionResult
	local clean = SummonsLogic.sanitizeState(state)
	local balance = if finiteNumber(coins) then coins else 0
	local def = SummonsLogic.getSummon(id)
	if not def then
		return { ok = false, reason = "Unknown summon.", summons = clean, balance = balance }
	end
	if table.find(clean.owned, def.id) ~= nil then
		return { ok = false, reason = "You already own " .. def.name .. ".", summons = clean, balance = balance }
	end
	if balance < def.price then
		return {
			ok = false,
			reason = "Needs $" .. SummonsLogic.commaNumber(def.price) .. " coins.",
			summons = clean,
			balance = balance,
		}
	end
	local owned = table.clone(clean.owned)
	table.insert(owned, def.id)
	table.sort(owned, function(a, b)
		local ia = table.find(SUMMONS, BY_ID[a])
		local ib = table.find(SUMMONS, BY_ID[b])
		return (ia or 0) < (ib or 0)
	end)
	return { ok = true, summons = { owned = owned }, cost = def.price, balance = balance - def.price }
end

function SummonsLogic.activeRemaining(runtime: any, now: any): number
	local rt = SummonsLogic.sanitizeRuntime(runtime)
	if rt.activeId == "" or not finiteNumber(now) then
		return 0
	end
	return math.max(0, rt.activeUntil - now)
end

function SummonsLogic.cooldownRemaining(runtime: any, id: any, now: any): number
	local rt = SummonsLogic.sanitizeRuntime(runtime)
	if type(id) ~= "string" or not finiteNumber(now) then
		return 0
	end
	local untilAt = rt.cooldowns[id]
	if not untilAt then
		return 0
	end
	return math.max(0, untilAt - now)
end

function SummonsLogic.isActive(runtime: any, now: any): boolean
	return SummonsLogic.activeRemaining(runtime, now) > 0
end

-- Server check before a call: owned, no other summon active, this summon off cooldown.
function SummonsLogic.canCall(runtime: any, id: any, ownedState: any, now: any): CallCheck
	local rt = SummonsLogic.sanitizeRuntime(runtime)
	local clean = SummonsLogic.sanitizeState(ownedState)
	local def = SummonsLogic.getSummon(id)
	if not def then
		return { ok = false, reason = "Unknown summon.", code = "unknown" }
	end
	if not finiteNumber(now) then
		return { ok = false, reason = "Summon failed.", code = "time" }
	end
	if table.find(clean.owned, def.id) == nil then
		return { ok = false, reason = "Buy this summon first.", code = "not_owned" }
	end
	local activeLeft = SummonsLogic.activeRemaining(rt, now)
	if activeLeft > 0 then
		return {
			ok = false,
			reason = "A summon is already active.",
			code = "active",
			remaining = activeLeft,
		}
	end
	local cooldownLeft = SummonsLogic.cooldownRemaining(rt, def.id, now)
	if cooldownLeft > 0 then
		return {
			ok = false,
			reason = def.name .. " is ready in " .. tostring(math.ceil(cooldownLeft)) .. "s.",
			code = "cooldown",
			remaining = cooldownLeft,
		}
	end
	return { ok = true }
end

-- Reserve the call synchronously before any spawn yield. Sets the 20 s active window and the
-- 60 s cooldown from the call time. Never mutates its inputs.
function SummonsLogic.beginCall(runtime: any, id: any, now: any): Runtime
	local rt = SummonsLogic.sanitizeRuntime(runtime)
	local clean = { activeId = rt.activeId, activeUntil = rt.activeUntil, cooldowns = table.clone(rt.cooldowns) }
	if SummonsLogic.isSummonId(id) and finiteNumber(now) then
		clean.activeId = id
		clean.activeUntil = now + SummonsLogic.DurationSeconds
		clean.cooldowns[id] = now + SummonsLogic.CooldownSeconds
	end
	return clean
end

-- Clear the active window when the summon ends or the player leaves. Cooldowns stay.
function SummonsLogic.finishCall(runtime: any, id: any): Runtime
	local rt = SummonsLogic.sanitizeRuntime(runtime)
	local clean = { activeId = rt.activeId, activeUntil = rt.activeUntil, cooldowns = table.clone(rt.cooldowns) }
	if id == nil or clean.activeId == id then
		clean.activeId = ""
		clean.activeUntil = 0
	end
	return clean
end

-- Nearest guardian, skipping any guardian already distracted by another summon. A guardian that
-- is awake and chasing this player wins over a closer idle one; otherwise the nearest one wins.
function SummonsLogic.pickGuardian(entries: any, px: any, pz: any, playerId: any): GuardianEntry?
	if type(entries) ~= "table" or not finiteNumber(px) or not finiteNumber(pz) then
		return nil
	end
	local bestMine: GuardianEntry? = nil
	local bestMineDist: number? = nil
	local bestAny: GuardianEntry? = nil
	local bestAnyDist: number? = nil
	for _, raw in ipairs(entries) do
		local entry: any = raw
		if type(entry) == "table" and entry.distracted ~= true and finiteNumber(entry.x) and finiteNumber(entry.z) then
			local dx: number = entry.x - px
			local dz: number = entry.z - pz
			local dist: number = dx * dx + dz * dz
			if bestAnyDist == nil or dist < bestAnyDist then
				bestAny = entry :: GuardianEntry
				bestAnyDist = dist
			end
			local state = entry.state
			local mine = playerId ~= nil
				and entry.ownerId == playerId
				and (state == "waking" or state == "chasing" or state == "overdrive")
			if mine and (bestMineDist == nil or dist < bestMineDist) then
				bestMine = entry :: GuardianEntry
				bestMineDist = dist
			end
		end
	end
	return bestMine or bestAny
end

-- What a distracted guardian does when the summon ends: return home unless the player is still
-- carrying the item inside the zone; then resume the normal chase (overdrive only if it was in
-- overdrive before the taunt).
function SummonsLogic.resumeState(priorState: any, carrying: any, inZone: any): string
	if carrying ~= true or inZone ~= true then
		return "return"
	end
	if priorState == "overdrive" then
		return "overdrive"
	end
	return "chasing"
end

-- Slow Mode keeps the summon rig and its movement, but caps the extra particle effects.
function SummonsLogic.effectsAllowed(slowMode: any): boolean
	return slowMode ~= true
end

function SummonsLogic.effectRate(baseRate: any, slowMode: any): number
	if slowMode == true then
		return 0
	end
	if not finiteNumber(baseRate) or baseRate < 0 then
		return 0
	end
	return baseRate
end

-- What one SUMMON row shows at a moment in time: owned, affordable, active/cooldown timers,
-- whether CALL is allowed, and the status line on the card.
function SummonsLogic.rowView(state: any, id: any, coins: any, now: any): RowView
	local def = SummonsLogic.getSummon(id)
	local clean = SummonsLogic.sanitizeState(state)
	local rt = SummonsLogic.sanitizeRuntime(state)
	if not def then
		return {
			owned = false,
			affordable = false,
			price = 0,
			active = false,
			otherActive = false,
			activeRemaining = 0,
			cooldownRemaining = 0,
			callable = false,
			statusText = "",
		}
	end
	local owned = table.find(clean.owned, def.id) ~= nil
	local activeLeft = SummonsLogic.activeRemaining(rt, now)
	local selfActive = owned and rt.activeId == def.id and activeLeft > 0
	local otherActive = rt.activeId ~= "" and rt.activeId ~= def.id and activeLeft > 0
	local cooldownLeft = SummonsLogic.cooldownRemaining(rt, def.id, now)
	local statusText = "READY"
	if not owned then
		statusText = "LOCKED"
	elseif selfActive then
		statusText = "ACTIVE " .. tostring(math.ceil(activeLeft)) .. "s"
	elseif otherActive then
		statusText = "SUMMON ACTIVE"
	elseif cooldownLeft > 0 then
		statusText = "READY IN " .. tostring(math.ceil(cooldownLeft)) .. "s"
	end
	return {
		owned = owned,
		affordable = finiteNumber(coins) and coins >= def.price,
		price = def.price,
		active = selfActive,
		otherActive = otherActive == true,
		activeRemaining = activeLeft,
		cooldownRemaining = cooldownLeft,
		callable = owned and not selfActive and not otherActive and cooldownLeft <= 0,
		statusText = statusText,
	}
end

return SummonsLogic
