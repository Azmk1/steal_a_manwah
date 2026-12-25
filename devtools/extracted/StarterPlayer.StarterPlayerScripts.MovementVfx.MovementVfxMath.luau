--!strict
-- MovementVfxMath: pure number helpers for MovementVfx.
-- No Roblox globals live here, so the file runs in Lune for tests.

local MovementVfxMath = {}

-- Player base walk speed in studs per second (GameConfig.WalkSpeed).
MovementVfxMath.BaseSpeed = 16

-- Speed at which the wind reads as "full sprint" (sprint ramp tops out near here).
MovementVfxMath.FullWindSpeed = 28

-- Quality names. High = desktop, Medium = console / good phone, Low = low-end phone.
MovementVfxMath.High = "High"
MovementVfxMath.Medium = "Medium"
MovementVfxMath.Low = "Low"

export type QualityProfile = {
	name: string,
	particleMultiplier: number,
	lifetimeMultiplier: number,
	maxStreaks: number,
	afterimages: number,
	afterimageLifetime: number,
	screenFlash: boolean,
	ambientCount: number,
	sparksEnabled: boolean,
}

local PROFILES: { [string]: QualityProfile } = {
	High = {
		name = "High",
		particleMultiplier = 1.0,
		lifetimeMultiplier = 1.0,
		maxStreaks = 14,
		afterimages = 6,
		afterimageLifetime = 0.42,
		screenFlash = true,
		ambientCount = 28,
		sparksEnabled = true,
	},
	Medium = {
		name = "Medium",
		particleMultiplier = 0.6,
		lifetimeMultiplier = 0.85,
		maxStreaks = 8,
		afterimages = 4,
		afterimageLifetime = 0.34,
		screenFlash = true,
		ambientCount = 14,
		sparksEnabled = true,
	},
	Low = {
		name = "Low",
		particleMultiplier = 0.3,
		lifetimeMultiplier = 0.6,
		maxStreaks = 4,
		afterimages = 2,
		afterimageLifetime = 0.26,
		screenFlash = false,
		ambientCount = 6,
		sparksEnabled = false,
	},
}

function MovementVfxMath.clamp(value: number, lo: number, hi: number): number
	if value ~= value then
		return lo
	end
	if value < lo then
		return lo
	elseif value > hi then
		return hi
	end
	return value
end

function MovementVfxMath.lerp(a: number, b: number, t: number): number
	local k = MovementVfxMath.clamp(t, 0, 1)
	return a + (b - a) * k
end

function MovementVfxMath.smoothstep(edge0: number, edge1: number, x: number): number
	if edge1 == edge0 then
		return if x < edge0 then 0 else 1
	end
	local t = MovementVfxMath.clamp((x - edge0) / (edge1 - edge0), 0, 1)
	return t * t * (3 - 2 * t)
end

-- Pick a quality level from device facts. Touch-only phones get Medium, and
-- phones with little memory or few cores get Low.
function MovementVfxMath.qualityFor(isTouchOnly: boolean, isLowEndPhone: boolean): string
	if isLowEndPhone then
		return MovementVfxMath.Low
	elseif isTouchOnly then
		return MovementVfxMath.Medium
	end
	return MovementVfxMath.High
end

function MovementVfxMath.profile(quality: string): QualityProfile
	return PROFILES[quality] or PROFILES.High
end

-- 0.79.0: afterimage ghosts spread over the dash window (MovementMath.DodgeDuration = 0.5 s).
MovementVfxMath.DashAfterimageWindow = 0.5

-- Wind strength 0..1 from horizontal speed. 0 at base speed, 1 at full wind speed.
function MovementVfxMath.windIntensity(speed: number, baseSpeed: number?): number
	local base = baseSpeed or MovementVfxMath.BaseSpeed
	if base <= 0 then
		return 0
	end
	local top = base * (MovementVfxMath.FullWindSpeed / MovementVfxMath.BaseSpeed)
	local t = MovementVfxMath.clamp((speed - base) / (top - base), 0, 1)
	return t * t * (3 - 2 * t)
end

-- Particles per second for wind streaks. Zero at walking speed.
function MovementVfxMath.streakRate(speed: number, maxRate: number, baseSpeed: number?): number
	local intensity = MovementVfxMath.windIntensity(speed, baseSpeed)
	return maxRate * intensity * intensity
end

-- Particles per second for a light effect that is always on (ambient wind),
-- boosted by sprinting.
function MovementVfxMath.ambientRate(baseRate: number, speed: number, sprintBoost: number): number
	local intensity = MovementVfxMath.windIntensity(speed)
	return baseRate * (1 + sprintBoost * intensity)
end

-- Trail keyframes for a Trail.Transparency NumberSequence.
-- Returns { { time, value }, ... } with 3 points; higher intensity = more visible.
function MovementVfxMath.trailTransparency(intensity: number): { { time: number, value: number } }
	local i = MovementVfxMath.clamp(intensity, 0, 1)
	return {
		{ time = 0, value = MovementVfxMath.lerp(0.72, 0.2, i) },
		{ time = 0.45, value = MovementVfxMath.lerp(0.86, 0.48, i) },
		{ time = 1, value = 1 },
	}
end

-- Trail width in studs by wind intensity.
function MovementVfxMath.trailWidth(intensity: number, maxWidth: number): number
	return MovementVfxMath.lerp(maxWidth * 0.45, maxWidth, MovementVfxMath.clamp(intensity, 0, 1))
end

-- Should the trail emit at this intensity? A small threshold stops flicker.
function MovementVfxMath.trailActive(intensity: number): boolean
	return intensity >= 0.08
end

-- How many afterimage ghosts a dodge dash leaves, from the quality profile.
function MovementVfxMath.dashAfterimageCount(quality: string): number
	return MovementVfxMath.profile(quality).afterimages
end

-- Seconds each afterimage stays before it is fully faded.
function MovementVfxMath.dashAfterimageLifetime(quality: string): number
	return MovementVfxMath.profile(quality).afterimageLifetime
end

-- Spawn delay for ghost `index` (1..count) across the dash window.
function MovementVfxMath.dashAfterimageDelay(index: number, count: number, window: number): number
	if count <= 1 then
		return 0
	end
	local i = MovementVfxMath.clamp(index, 1, count)
	return window * (i - 1) / (count - 1)
end

-- Afterimage transparency: starts visible, reaches 1 (invisible) at lifetime.
function MovementVfxMath.dashAfterimageTransparency(age: number, lifetime: number): number
	if lifetime <= 0 then
		return 1
	end
	local t = MovementVfxMath.clamp(age / lifetime, 0, 1)
	return MovementVfxMath.lerp(0.12, 1, t * t)
end

-- Afterimage scale: ghosts swell a little as they fade.
function MovementVfxMath.dashAfterimageScale(age: number, lifetime: number): number
	if lifetime <= 0 then
		return 1
	end
	local t = MovementVfxMath.clamp(age / lifetime, 0, 1)
	return 1 + 0.12 * t
end

-- Screen flash strength 0..1 after a dash. Short and front-loaded.
function MovementVfxMath.dashFlashAlpha(age: number, duration: number): number
	if duration <= 0 then
		return 0
	end
	local t = MovementVfxMath.clamp(age / duration, 0, 1)
	return 0.32 * (1 - t) * (1 - t)
end

-- Dash ring/speed-ring size grows fast then settles.
function MovementVfxMath.ringSize(age: number, duration: number, startSize: number, endSize: number): number
	if duration <= 0 then
		return endSize
	end
	local t = MovementVfxMath.clamp(age / duration, 0, 1)
	local eased = 1 - (1 - t) * (1 - t)
	return MovementVfxMath.lerp(startSize, endSize, eased)
end

-- Ring transparency 0..1: fades out to invisible at the end.
function MovementVfxMath.ringTransparency(age: number, duration: number): number
	if duration <= 0 then
		return 1
	end
	local t = MovementVfxMath.clamp(age / duration, 0, 1)
	return 0.1 + 0.9 * (t * t)
end

-- Particle rate for one burst (dust, sparks, wall streaks), scaled by quality.
function MovementVfxMath.burstCount(baseCount: number, quality: string): number
	local scaled = math.floor(baseCount * MovementVfxMath.profile(quality).particleMultiplier + 0.5)
	return math.max(1, scaled)
end

-- Particle lifetime scaled by quality (low-end phones get shorter lives).
function MovementVfxMath.particleLifetime(baseLifetime: number, quality: string): number
	return baseLifetime * MovementVfxMath.profile(quality).lifetimeMultiplier
end

-- Camera roll in degrees for a wall run. side = -1 for a wall on the left,
-- 1 for a wall on the right. Intensity 0..1 comes from speed.
function MovementVfxMath.cameraRollDegrees(side: number, intensity: number, maxDegrees: number): number
	local dir = if side < 0 then -1 elseif side > 0 then 1 else 0
	return dir * maxDegrees * MovementVfxMath.clamp(intensity, 0, 1)
end

-- Smooth a camera roll value toward a target, frame-rate independent enough
-- for a small frame step. `speed` is the response rate per second.
function MovementVfxMath.approach(current: number, target: number, speed: number, dt: number): number
	local alpha = 1 - math.exp(-speed * math.max(dt, 0))
	return current + (target - current) * alpha
end

return MovementVfxMath
