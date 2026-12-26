-- HatchMath: pure numbers and helpers for the steal-and-hatch loop.
-- No Roblox APIs here, so the Lune tests load it straight from extracted/.
-- Used by HatchServer (pull, hatch timer, rarity roll, wander bounds) and HatchClient (ring, timeline, UI).

local HatchMath = {}

-- ===== Steal (pull) =====
HatchMath.PullKey = "E"
-- 0.113.0 Steal stage 2 (docs/STEAL_V113.md): pull 2.5 s -> 2.0 s.
HatchMath.PullSeconds = 2.0
-- Letting go drains the ring: 0.5 per second = 2 s from full to empty.
HatchMath.DrainPerSecond = 0.5
-- 2D distance (studs) from the player to a buried card to start pulling.
HatchMath.PullRange = 7
-- Seconds until a stolen buried card reappears in its zone.
HatchMath.BuriedRestockSeconds = 15

-- ===== Incubate =====
-- 0.113.0 Steal stage 2 (docs/STEAL_V113.md): stolen-card hatch 30 s -> 4 s.
HatchMath.IncubateSeconds = 4
-- First Minute pass (0.108.0): the first free stand pack hatches in 4 s (docs/FIRST_MINUTE_V108.md).
HatchMath.FirstPackHatchSeconds = 4
-- Rip starts 1.6 s before the burst: 2.4 s on the 4 s hatch.
HatchMath.RipStartSeconds = 2.4
-- Last 2 s of the 4 s hatch show the warning.
HatchMath.WarnSeconds = 2
HatchMath.RipPixels = 118
HatchMath.CardWidth = 512
HatchMath.CardHeight = 720
-- Seconds the server keeps the hatch anchor after the burst for the client burst animation.
HatchMath.BurstKeepSeconds = 2.6

-- ===== Plot bounds and wandering units =====
-- Half size (studs) of the walkable area around the plot Pad center. The Pad is 40 x 40, so this is a 4 stud inset.
HatchMath.PlotHalfExtent = 16
-- Maximum unit models per player plot. Extra saved units still pay income.
HatchMath.UnitModelCap = 12
HatchMath.UnitWalkSpeed = 5
HatchMath.UnitRunSpeed = 8
HatchMath.UnitIdleMin = 1.8
HatchMath.UnitIdleMax = 4.5
HatchMath.UnitArrive = 1.0
HatchMath.UnitRunDistance = 9
HatchMath.UnitEmoteSeconds = 0.6
-- HumanoidRootPart center height above the feet for the standard R15 unit rigs (scale 1).
HatchMath.UnitRootHeight = 3.1924
-- HumanoidRootPart center height above the feet for the old custom unit rigs (legacy fallback).
HatchMath.UnitLegacyRootHeight = 3

HatchMath.RarityOrder = { "Common", "Rare", "Epic", "Legendary", "Mythic" }

-- Rank card backs and glow tints from hatch/asset_ids.json (creator group 5809182).
HatchMath.CardBack = {
	Common = "rbxassetid://70879242605548",
	Rare = "rbxassetid://116947423440498",
	Epic = "rbxassetid://97341459973752",
	Legendary = "rbxassetid://103113815367403",
	Mythic = "rbxassetid://109396267923671",
}

HatchMath.RarityTint = {
	Common = { 0.624, 0.714, 0.788 },
	Rare = { 0.118, 0.565, 1.0 },
	Epic = { 0.616, 0.306, 0.867 },
	Legendary = { 1.0, 0.714, 0.153 },
	Mythic = { 1.0, 0.2, 0.373 },
}

local function clamp01(v)
	if v < 0 then
		return 0
	elseif v > 1 then
		return 1
	end
	return v
end

-- ===== Steal =====

-- Advance (holding = true) or drain (holding = false) a pull ring by dt seconds.
function HatchMath.advancePull(progress, dt, holding)
	local p = clamp01(tonumber(progress) or 0)
	local step = math.max(0, tonumber(dt) or 0)
	if holding then
		return clamp01(p + step / HatchMath.PullSeconds)
	end
	return clamp01(p - step * HatchMath.DrainPerSecond)
end

function HatchMath.isPullComplete(progress)
	return (tonumber(progress) or 0) >= 1
end

function HatchMath.isStealKey(keyName)
	return keyName == HatchMath.PullKey
end

function HatchMath.distance2D(x1, z1, x2, z2)
	local dx = (x1 or 0) - (x2 or 0)
	local dz = (z1 or 0) - (z2 or 0)
	return math.sqrt(dx * dx + dz * dz)
end

function HatchMath.isNearBuriedCard(px, pz, cardX, cardZ)
	return HatchMath.distance2D(px, pz, cardX, cardZ) <= HatchMath.PullRange
end

-- ===== Incubate =====
-- Every timer below takes an optional duration in seconds. It defaults to IncubateSeconds (4 s),
-- so the normal card hatch stays the same; the first free pack hatch passes 4 s.
local function timerDuration(duration)
	local d = tonumber(duration)
	if d == nil or d ~= d or d <= 0 then
		return HatchMath.IncubateSeconds
	end
	return d
end

-- Seconds before the card starts to rip: 1.6 s before the end (2.4 s on the 4 s hatch).
local function ripStartFor(duration)
	local d = timerDuration(duration)
	local lead = HatchMath.IncubateSeconds - HatchMath.RipStartSeconds
	return math.max(0, d - lead)
end

function HatchMath.incubationProgress(startTime, now, duration)
	if now <= startTime then
		return 0
	end
	return clamp01((now - startTime) / timerDuration(duration))
end

function HatchMath.secondsLeft(startTime, now, duration)
	local d = timerDuration(duration)
	local left = d - (now - startTime)
	return math.max(0, math.min(d, left))
end

-- Whole seconds shown on the countdown: 4, 3, 2, 1, 0.
function HatchMath.countdownSeconds(startTime, now, duration)
	return math.ceil(HatchMath.secondsLeft(startTime, now, duration))
end

-- "30" .. "05" .. "00".
function HatchMath.formatCountdown(seconds)
	local n = math.clamp(math.floor((tonumber(seconds) or 0) + 0.5), 0, 99)
	return string.format("%02d", n)
end

function HatchMath.isWarning(secondsLeftNow)
	return (tonumber(secondsLeftNow) or 0) <= HatchMath.WarnSeconds
end

function HatchMath.isRipping(startTime, now, duration)
	return (now - startTime) >= ripStartFor(duration) - 1e-9
end

function HatchMath.ripProgress(startTime, now, duration)
	local d = timerDuration(duration)
	local ripStart = ripStartFor(d)
	local elapsed = now - startTime
	if elapsed <= ripStart + 1e-9 then
		return 0
	end
	return clamp01((elapsed - ripStart) / math.max(1e-6, d - ripStart))
end

function HatchMath.cropPixels(rip)
	return math.clamp(math.floor((tonumber(rip) or 0) * HatchMath.RipPixels), 0, HatchMath.RipPixels)
end

function HatchMath.isHatchDone(startTime, now, duration)
	return (now - startTime) >= timerDuration(duration)
end

function HatchMath.timeUntilDone(startTime, now, duration)
	return math.max(0, timerDuration(duration) - (now - startTime))
end

function HatchMath.smoothstep(a, b, x)
	if b == a then
		if x >= b then
			return 1
		end
		return 0
	end
	local t = clamp01((x - a) / (b - a))
	return t * t * (3 - 2 * t)
end

-- Halo glow / ring spin / shakes ramp with progress.
function HatchMath.glowIntensity(progress)
	return HatchMath.smoothstep(0.08, 1.0, clamp01(progress or 0))
end

-- Crack overlay fades in over the last third of the timer.
function HatchMath.crackAlpha(progress)
	return HatchMath.smoothstep(0.52, 0.92, clamp01(progress or 0))
end

-- ===== Rarity roll (pack odds) =====

-- roll is a number in [0, 1). Returns the rarity whose odds slice holds the roll, or nil when odds are empty.
function HatchMath.rollRarity(odds, roll)
	if type(odds) ~= "table" then
		return nil
	end
	local total = 0
	for _, rarity in ipairs(HatchMath.RarityOrder) do
		total = total + (tonumber(odds[rarity]) or 0)
	end
	if total <= 0 then
		return nil
	end
	local r = clamp01(tonumber(roll) or 0)
	local target = r * total
	local acc = 0
	local last = nil
	for _, rarity in ipairs(HatchMath.RarityOrder) do
		local weight = tonumber(odds[rarity]) or 0
		if weight > 0 then
			last = rarity
			acc = acc + weight
			if target < acc then
				return rarity
			end
		end
	end
	return last
end

function HatchMath.cardBackFor(rarity)
	return HatchMath.CardBack[rarity] or HatchMath.CardBack.Common
end

function HatchMath.tintFor(rarity)
	return HatchMath.RarityTint[rarity] or HatchMath.RarityTint.Common
end

-- ===== Plot bounds and wandering =====

function HatchMath.clampToPlot(centerX, centerZ, x, z, half)
	local h = half or HatchMath.PlotHalfExtent
	return math.clamp(x, centerX - h, centerX + h), math.clamp(z, centerZ - h, centerZ + h)
end

function HatchMath.clampOffsetToPlot(dx, dz, half)
	local h = half or HatchMath.PlotHalfExtent
	return math.clamp(dx, -h, h), math.clamp(dz, -h, h)
end

function HatchMath.isInPlot(centerX, centerZ, x, z, half)
	local h = half or HatchMath.PlotHalfExtent
	return math.abs(x - centerX) <= h and math.abs(z - centerZ) <= h
end

-- Random wander target in the plot from two numbers in [0, 1).
function HatchMath.wanderTarget(centerX, centerZ, r1, r2, half)
	local h = half or HatchMath.PlotHalfExtent
	local x = centerX + (clamp01(r1 or 0) * 2 - 1) * h
	local z = centerZ + (clamp01(r2 or 0) * 2 - 1) * h
	return HatchMath.clampToPlot(centerX, centerZ, x, z, h)
end

-- Move (x, z) toward (targetX, targetZ) by at most maxStep studs. Returns newX, newZ, arrived, previousDistance.
function HatchMath.stepToward(x, z, targetX, targetZ, maxStep)
	local dx = targetX - x
	local dz = targetZ - z
	local dist = math.sqrt(dx * dx + dz * dz)
	local step = math.max(0, tonumber(maxStep) or 0)
	if dist <= step or dist < 1e-6 then
		return targetX, targetZ, true, dist
	end
	local k = step / dist
	return x + dx * k, z + dz * k, false, dist
end

function HatchMath.walkSpeedForDistance(distance)
	if (tonumber(distance) or 0) >= HatchMath.UnitRunDistance then
		return HatchMath.UnitRunSpeed
	end
	return HatchMath.UnitWalkSpeed
end

return HatchMath
