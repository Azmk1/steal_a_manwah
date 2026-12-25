-- export_previews.luau: deterministic 2D preview frames for the VFX V81 stage 1, 2 and 3 effects.
-- Run from devtools/:  lune run vfxv81/export_previews.luau
-- Reads the real effect modules and writes vfxv81/out/vfx_v81_frames.json for render_previews.py.

local fs = require("@lune/fs")
local serde = require("@lune/serde")

local BASE = getfenv(0)
local function sandbox(extra)
	return setmetatable(extra or {}, { __index = BASE })
end

local function loadModule(path, env)
	local chunk = loadstring(fs.readFile(path), "@" .. path)
	if not chunk then
		error("Could not compile " .. path)
	end
	setfenv(chunk, env)
	return chunk()
end

local EFFECT_IDS = {
	"hatch_burst_v81",
	"hatch_land_ring_v81",
	"rare_flare_v81",
	"rare_sheen_v81",
	"guardian_wake_smoke_v81",
	"guardian_wake_ring_v81",
	"guardian_catch_snatch_v81",
	"dash_whip_v81",
	"sale_coin_spray_v81",
	"rebirth_pillar_v81",
	"rebirth_ring_v81",
	"station_train_spark_v81",
}

local EffectsById = {}
for _, id in ipairs(EFFECT_IDS) do
	EffectsById[id] = loadModule("vfxv81/effects/" .. id .. ".luau", sandbox({}))
end

local Catalog = loadModule("vfxv81/VfxV81Catalog.luau", sandbox({
	script = {
		Parent = {
			effects = {
				FindFirstChild = function(_, name)
					return name
				end,
				WaitForChild = function(_, name)
					return name
				end,
			},
		},
	},
	require = function(name)
		return EffectsById[name]
	end,
}))

-- ===== Deterministic RNG (Lehmer LCG, exact in doubles) =====

local LCG_MOD = 2147483647

local function mod(a, m)
	return a - math.floor(a / m) * m
end

local function lcg(seed)
	local state = mod(seed, LCG_MOD)
	if state <= 0 then
		state += LCG_MOD - 1
	end
	return function()
		state = mod(state * 16807, LCG_MOD)
		return state / LCG_MOD
	end
end

local function lerp(a, b, t)
	return a + (b - a) * t
end

local function stepAt(steps, u)
	if u <= steps[1].t then
		return steps[1].v
	end
	for i = 2, #steps do
		if u <= steps[i].t then
			local a = steps[i - 1]
			local b = steps[i]
			local k = (u - a.t) / (b.t - a.t)
			return lerp(a.v, b.v, k)
		end
	end
	return steps[#steps].v
end

local function colorAt(steps, u)
	if u <= steps[1].t then
		return steps[1].rgb
	end
	for i = 2, #steps do
		if u <= steps[i].t then
			local a = steps[i - 1]
			local b = steps[i]
			local k = (u - a.t) / (b.t - a.t)
			return {
				math.floor(lerp(a.rgb[1], b.rgb[1], k) + 0.5),
				math.floor(lerp(a.rgb[2], b.rgb[2], k) + 0.5),
				math.floor(lerp(a.rgb[3], b.rgb[3], k) + 0.5),
			}
		end
	end
	return steps[#steps].rgb
end

-- ===== Particle simulation (2D projection: x right, y up, studs) =====

local function buildParticles(effect, seed)
	local def = effect.emitter
	local rng = lcg(seed)
	local particles = {}
	if def == nil then
		return particles
	end
	local baseAngle = 0
	if def.emissionDirection == "Back" then
		baseAngle = math.pi
	elseif def.emissionDirection == "Top" then
		baseAngle = math.pi / 2
	elseif def.emissionDirection == "Bottom" then
		baseAngle = -math.pi / 2
	end
	local wide = def.spreadAngle.x >= 90
	for i = 1, effect.particleCount do
		local angle
		if wide then
			angle = rng() * math.pi * 2
		else
			local half = math.rad(def.spreadAngle.x)
			angle = baseAngle + (rng() * 2 - 1) * half
		end
		local speed = lerp(def.speed.min, def.speed.max, rng())
		table.insert(particles, {
			spawn = rng() * 0.03 * effect.duration,
			life = lerp(effect.lifetime.min, effect.lifetime.max, rng()),
			vx = math.cos(angle) * speed,
			vy = math.sin(angle) * speed,
			ay = def.acceleration.y,
			drag = def.drag,
			rot = lerp(def.rotation.min, def.rotation.max, rng()),
			rotSpeed = lerp(def.rotSpeed.min, def.rotSpeed.max, rng()),
		})
	end
	return particles
end

local function sampleParticles(effect, particles, time)
	local def = effect.emitter
	local out = {}
	for _, p in ipairs(particles) do
		local age = time - p.spawn
		if age >= 0 and age <= p.life then
			local u = age / p.life
			local ease = if p.drag > 0 then (1 - math.exp(-p.drag * age)) / p.drag else age
			local x = p.vx * ease
			local y = p.vy * ease + 0.5 * p.ay * age * age * 0.6
			local size = stepAt(def.size, u)
			local transparency = stepAt(def.transparency, u)
			local rgb = colorAt(effect.color, u)
			if size > 0.02 and transparency < 0.99 then
				table.insert(out, {
					x = x,
					y = y + 2.0,
					size = size,
					alpha = 1 - transparency,
					r = rgb[1],
					g = rgb[2],
					b = rgb[3],
					rot = p.rot + p.rotSpeed * age,
				})
			end
		end
	end
	return out
end

local function beamFrame(effect, time)
	local def = effect.beam
	local u = math.clamp(time / effect.duration, 0, 1)
	local rgb = colorAt(effect.color, u)
	local alpha = 1 - stepAt(def.transparency, u)
	if effect.texture == "ripple_ring" then
		return {
			kind = "ring",
			scale = 0.55 + 0.55 * u,
			alpha = alpha,
			offsetX = 0,
			width = def.width0,
			-- Wide altar rings get fitted inside the frame (previews only).
			fit = def.width0 > 15,
			r = rgb[1],
			g = rgb[2],
			b = rgb[3],
		}
	end
	if effect.texture == "gate_flash" then
		return {
			kind = "pillar",
			scale = 1,
			alpha = alpha,
			offsetX = 0,
			width = math.min(def.width0, def.width1),
			widthEnd = math.max(def.width0, def.width1),
			height = math.abs(def.attachment1.y - def.attachment0.y),
			r = rgb[1],
			g = rgb[2],
			b = rgb[3],
		}
	end
	return {
		kind = "card",
		scale = 1,
		alpha = math.clamp(alpha + 0.1, 0, 1),
		offsetX = -2.4 + 4.8 * u,
		width = def.width0,
		height = math.abs(def.attachment1.y - def.attachment0.y),
		r = rgb[1],
		g = rgb[2],
		b = rgb[3],
	}
end

local CONTACT_FRACTIONS = { 0.10, 0.32, 0.55, 0.80 }

local out = {
	version = Catalog.VersionLabel,
	effects = {},
}

for index, id in ipairs(EFFECT_IDS) do
	local effect = Catalog.get(id)
	local entry = {
		id = effect.id,
		stage = effect.stage,
		trigger = effect.trigger,
		kind = effect.kind,
		texture = effect.texture,
		particleCount = effect.particleCount,
		lifetimeMin = effect.lifetime.min,
		lifetimeMax = effect.lifetime.max,
		duration = effect.duration,
		frames = {},
		peak = nil,
	}
	if effect.kind == "ParticleEmitter" then
		local particles = buildParticles(effect, 8100 + index * 97)
		local times = {}
		for _, f in ipairs(CONTACT_FRACTIONS) do
			table.insert(times, effect.duration * f)
		end
		local peakTime = math.min(effect.duration * 0.30, effect.lifetime.max * 0.45)
		for _, t in ipairs(times) do
			table.insert(entry.frames, {
				t = t,
				particles = sampleParticles(effect, particles, t),
			})
		end
		entry.peak = { t = peakTime, particles = sampleParticles(effect, particles, peakTime) }
	else
		for _, f in ipairs(CONTACT_FRACTIONS) do
			local t = effect.duration * f
			table.insert(entry.frames, {
				t = t,
				particles = {},
				beam = beamFrame(effect, t),
			})
		end
		local peakTime = effect.duration * 0.40
		entry.peak = { t = peakTime, particles = {}, beam = beamFrame(effect, peakTime) }
	end
	table.insert(out.effects, entry)
end

fs.writeDir("vfxv81/out")
fs.writeFile("vfxv81/out/vfx_v81_frames.json", serde.encode("json", out, true) .. "\n")
print("wrote vfxv81/out/vfx_v81_frames.json (" .. #out.effects .. " effects)")
