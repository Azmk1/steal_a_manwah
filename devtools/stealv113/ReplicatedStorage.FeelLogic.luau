--!strict
-- FeelLogic: pure numbers and helpers for the 0.42.0 feel pass (docs/FEEL.md).
-- No Roblox APIs, so the Lune tests load this exact file.
-- Palette values match docs/HUD_LOOK.md / GuiTheme; sound and VFX ids are the uploaded ids.

export type ShakeState = {
	windowStart: number,
	used: number,
}

export type ShakePlan = {
	degrees: number,
	seconds: number,
}

export type Edge = {
	color: string,
	seconds: number,
	alpha: number,
}

export type Tint = {
	color: string,
	seconds: number,
	alpha: number,
}

export type Shake = {
	degrees: number,
	seconds: number,
}

export type Vfx = {
	name: string,
	assetId: string,
	kind: string,
	seconds: number,
	emit: number,
}

export type Moment = {
	id: string,
	banner: string,
	color: string,
	duration: number,
	edgeSeconds: number,
	edgeAlpha: number,
	tint: Tint?,
	shake: Shake?,
	vfx: Vfx?,
	sheen: boolean,
	rarityAware: boolean,
	sounds: { string },
	sticky: boolean?,
}

local FeelLogic = {}

FeelLogic.Version = "0.42.0"
FeelLogic.NearCatchDistance = 8
FeelLogic.NearCatchGap = 0.8

-- Guardian Chase 0.110.0 stage 3: stomp cadence. 0.5 s at 20+ studs, faster as the guardian closes,
-- floor 0.25 s at 8 studs (above the 0.2 s land sound cooldown so every stomp is heard).
FeelLogic.StompBaseSeconds = 0.5
FeelLogic.StompMinSeconds = 0.25
FeelLogic.StompFarDistance = 20
FeelLogic.StompNearDistance = 8

-- Locked palette (docs/HUD_LOOK.md) plus the card rarity colours (GuiTheme.Rarity).
FeelLogic.Colors = {
	cyan = "#00d4ff",
	blue = "#1e90ff",
	purple = "#a855f7",
	red = "#ff465a",
	navyDeep = "#051428",
	navyMid = "#0a1932",
	white = "#f0f8ff",
	text = "#e2f0ff",
	gold = "#ffb627",
}

FeelLogic.RarityColors = {
	Common = "#8fa3bf",
	Rare = "#1e90ff",
	Epic = "#a855f7",
	Legendary = "#ffb627",
	Mythic = "#ff465a",
}

-- Camera shake caps: per event and per rolling 1 s window (docs/FEEL.md section 3).
FeelLogic.ShakeMaxDegrees = 4.0
FeelLogic.ShakeMaxSeconds = 0.35
FeelLogic.ShakeMaxDegreesPerSecond = 8.0
FeelLogic.ShakeWindowSeconds = 1.0

-- SLOW MODE: no shake, no particle emitters or beams, at most one flash per event (the edge pulse).
FeelLogic.FullMode = {
	maxFlashes = 3,
	shake = true,
	tint = true,
	sheen = true,
	vfx = true,
	banner = true,
	edge = true,
}
FeelLogic.SlowMode = {
	maxFlashes = 1,
	shake = false,
	tint = false,
	sheen = false,
	vfx = false,
	banner = true,
	edge = true,
}

-- VFX textures (vfxkit/asset_ids.json, all Approved). Budget: one live instance per effect type.
FeelLogic.VfxAssets = {
	shadow_smoke = { assetId = "rbxassetid://113742582237702", kind = "ParticleEmitter" },
	hatch_burst_2 = { assetId = "rbxassetid://88951453941824", kind = "ParticleEmitter" },
	gate_flash = { assetId = "rbxassetid://136694700660606", kind = "Beam" },
	ripple_ring = { assetId = "rbxassetid://120891337225639", kind = "Beam" },
	card_shine = { assetId = "rbxassetid://120557679845539", kind = "Image" },
}

-- Sound slots per moment (all from audio/asset_ids.json, audio/asset_ids_v2.json or hatch/asset_ids.json).
-- 0.110.0 Guardian Chase: alarm on wake, growl on chase start, whoosh on near catch, coin on safe.
FeelLogic.MomentSounds = {
	guardian_spots = { "guardian_alarm" },
	chase_start = { "guardian_growl" },
	near_catch = { "whoosh" },
	caught_card = { "card_lost" },
	caught_pack = { "card_lost" },
	chase_safe = { "coin" },
	hatch_start = { "pack_land" },
	hatch_lands = { "Hatch.Burst", "Hatch.Appear" },
	hatch_rare_lands = { "hatch_rare", "hatch_epic", "hatch_legendary", "mythic_victory", "Hatch.Burst" },
	gate_open = { "zone_gate_open" },
	rebirth = { "rebirth", "RebirthSound" },
	pack_open = { "pack_open_loop", "ui_open" },
}

local RED = FeelLogic.Colors.red
local CYAN = FeelLogic.Colors.cyan
local PURPLE = FeelLogic.Colors.purple

FeelLogic.Moments = {
	guardian_spots = {
		id = "guardian_spots",
		banner = "Watch out — guardian!",
		color = RED,
		duration = 1.4,
		edgeSeconds = 0.9,
		edgeAlpha = 0.55,
		tint = { color = RED, seconds = 0.25, alpha = 0.16 },
		shake = { degrees = 2.2, seconds = 0.22 },
		vfx = {
			name = "guardian_wake_smoke_v81",
			kind = "VfxV81",
		},
		sheen = false,
		rarityAware = false,
		sounds = { "guardian_alarm" },
	},
	chase_start = {
		id = "chase_start",
		banner = "RUN TO THE SAFE ZONE!",
		color = RED,
		duration = 1.1,
		edgeSeconds = 0.7,
		edgeAlpha = 0.55,
		tint = { color = RED, seconds = 0.18, alpha = 0.1 },
		shake = { degrees = 1.2, seconds = 0.18 },
		vfx = nil,
		sheen = false,
		rarityAware = false,
		sounds = { "guardian_growl" },
		sticky = true,
	},
	near_catch = {
		id = "near_catch",
		banner = "Too close!",
		color = RED,
		duration = 0.8,
		edgeSeconds = 0.45,
		edgeAlpha = 0.55,
		tint = nil,
		shake = { degrees = 3.0, seconds = 0.2 },
		vfx = nil,
		sheen = false,
		rarityAware = false,
		sounds = { "whoosh" },
	},
	caught_card = {
		id = "caught_card",
		banner = "Caught — card lost.",
		color = RED,
		duration = 1.6,
		edgeSeconds = 1.1,
		edgeAlpha = 0.55,
		tint = { color = RED, seconds = 0.35, alpha = 0.22 },
		shake = { degrees = 4.0, seconds = 0.32 },
		vfx = {
			name = "guardian_catch_snatch_v81",
			kind = "VfxV81",
		},
		sheen = false,
		rarityAware = false,
		sounds = { "card_lost" },
	},
	caught_pack = {
		id = "caught_pack",
		banner = "Caught — pack back on its stand.",
		color = RED,
		duration = 1.2,
		edgeSeconds = 0.9,
		edgeAlpha = 0.55,
		tint = { color = RED, seconds = 0.3, alpha = 0.16 },
		shake = { degrees = 2.6, seconds = 0.2 },
		vfx = {
			name = "guardian_catch_snatch_v81",
			kind = "VfxV81",
		},
		sheen = false,
		rarityAware = false,
		sounds = { "card_lost" },
	},
	chase_safe = {
		id = "chase_safe",
		banner = "Safe! The guardian stopped.",
		color = CYAN,
		duration = 1.4,
		edgeSeconds = 0.9,
		edgeAlpha = 0.55,
		tint = { color = CYAN, seconds = 0.25, alpha = 0.12 },
		shake = nil,
		vfx = nil,
		sheen = false,
		rarityAware = false,
		sounds = { "coin" },
	},
	hatch_start = {
		id = "hatch_start",
		banner = "Hatching",
		color = CYAN,
		duration = 1.0,
		edgeSeconds = 0.6,
		edgeAlpha = 0.55,
		tint = nil,
		shake = nil,
		vfx = nil,
		sheen = false,
		rarityAware = false,
		sounds = { "pack_land" },
	},
	hatch_lands = {
		id = "hatch_lands",
		banner = "Hatched!",
		color = CYAN,
		duration = 1.2,
		edgeSeconds = 0.7,
		edgeAlpha = 0.55,
		tint = { color = CYAN, seconds = 0.2, alpha = 0.1 },
		shake = { degrees = 1.2, seconds = 0.15 },
		vfx = nil,
		sheen = false,
		rarityAware = false,
		sounds = { "Hatch.Burst", "Hatch.Appear" },
	},
	hatch_rare_lands = {
		id = "hatch_rare_lands",
		banner = "Rare hatch!",
		color = PURPLE,
		duration = 1.6,
		edgeSeconds = 0.9,
		edgeAlpha = 0.6,
		tint = { color = PURPLE, seconds = 0.45, alpha = 0.28 },
		shake = { degrees = 2.4, seconds = 0.2 },
		vfx = {
			name = "rare_flare_v81",
			kind = "VfxV81",
			rarityAware = true,
		},
		sheen = false,
		rarityAware = true,
		sounds = { "hatch_rare", "hatch_epic", "hatch_legendary", "mythic_victory", "Hatch.Burst" },
	},
	gate_open = {
		id = "gate_open",
		banner = "Zone open",
		color = CYAN,
		duration = 1.2,
		edgeSeconds = 0.9,
		edgeAlpha = 0.55,
		tint = { color = CYAN, seconds = 0.22, alpha = 0.12 },
		shake = { degrees = 1.0, seconds = 0.15 },
		vfx = { name = "gate_flash", assetId = "rbxassetid://136694700660606", kind = "Beam", seconds = 0.5, emit = 0 },
		sheen = false,
		rarityAware = false,
		sounds = { "zone_gate_open" },
	},
	rebirth = {
		id = "rebirth",
		banner = "Rebirth",
		color = PURPLE,
		duration = 1.8,
		edgeSeconds = 1.2,
		edgeAlpha = 0.6,
		tint = { color = CYAN, seconds = 0.5, alpha = 0.2 },
		shake = { degrees = 2.0, seconds = 0.25 },
		vfx = { name = "ripple_ring", assetId = "rbxassetid://120891337225639", kind = "Beam", seconds = 0.8, emit = 0 },
		sheen = false,
		rarityAware = false,
		sounds = { "rebirth", "RebirthSound" },
	},
	pack_open = {
		id = "pack_open",
		banner = "Pack opened",
		color = CYAN,
		duration = 1.2,
		edgeSeconds = 0.7,
		edgeAlpha = 0.55,
		tint = { color = CYAN, seconds = 0.2, alpha = 0.1 },
		shake = nil,
		vfx = nil,
		sheen = true,
		rarityAware = true,
		sounds = { "pack_open_loop", "ui_open" },
	},
}

-- Moment ids in docs/FEEL.md order for tests and renders.
FeelLogic.Order = {
	"guardian_spots",
	"chase_start",
	"near_catch",
	"caught_card",
	"caught_pack",
	"chase_safe",
	"hatch_start",
	"hatch_lands",
	"hatch_rare_lands",
	"gate_open",
	"rebirth",
	"pack_open",
}

-- 0.110.0 stage 3: guardian stomp interval in seconds for a chase distance in studs.
-- 0.5 s at 20+ studs, 0.25 s at 8 studs or closer, linear between; bad input uses the base cadence.
function FeelLogic.stompInterval(distance: any): number
	local d = tonumber(distance)
	if type(d) ~= "number" or d ~= d then
		return FeelLogic.StompBaseSeconds
	end
	if d >= FeelLogic.StompFarDistance then
		return FeelLogic.StompBaseSeconds
	end
	if d <= FeelLogic.StompNearDistance then
		return FeelLogic.StompMinSeconds
	end
	local span = FeelLogic.StompFarDistance - FeelLogic.StompNearDistance
	local k = (d - FeelLogic.StompNearDistance) / span
	return FeelLogic.StompMinSeconds + (FeelLogic.StompBaseSeconds - FeelLogic.StompMinSeconds) * k
end

function FeelLogic.isRare(rarity: any): boolean
	return rarity == "Rare" or rarity == "Epic" or rarity == "Legendary" or rarity == "Mythic"
end

function FeelLogic.rarityColor(rarity: any): string?
	if type(rarity) ~= "string" then
		return nil
	end
	return FeelLogic.RarityColors[rarity]
end

-- Claim a moment: true only when it is not already active for its own duration.
function FeelLogic.claim(lastTimes: { [string]: number }, momentId: any, now: any): boolean
	if type(momentId) ~= "string" or type(now) ~= "number" or now ~= now then
		return false
	end
	local def = FeelLogic.Moments[momentId]
	if not def then
		return false
	end
	local last = lastTimes[momentId]
	if type(last) == "number" and now - last < def.duration - 1e-9 and now >= last then
		return false
	end
	lastTimes[momentId] = now
	return true
end

-- Effective colour for a moment: rarity colour for rarity-aware moments when the card is Rare+.
function FeelLogic.colorFor(momentId: any, rarity: any): string
	local def = FeelLogic.Moments[momentId]
	if not def then
		return FeelLogic.Colors.white
	end
	if def.rarityAware and FeelLogic.isRare(rarity) then
		return FeelLogic.rarityColor(rarity) or def.color
	end
	return def.color
end

-- Banner text with optional data: card name, rarity, zone name, rebirth multiplier.
function FeelLogic.bannerText(momentId: any, data: any): string
	local def = FeelLogic.Moments[momentId]
	if not def then
		return ""
	end
	local d = type(data) == "table" and data or {}
	local name = if type(d.name) == "string" then d.name else nil
	local rarity = if type(d.rarity) == "string" then d.rarity else nil
	if momentId == "hatch_start" then
		-- 0.113.0 Steal stage 2: the banner shows the hatch's real seconds, not a fixed number.
		local seconds = tonumber(d.seconds)
		if seconds and seconds == seconds and seconds > 0 then
			return "Hatching · " .. tostring(math.floor(seconds + 0.5)) .. "s"
		end
		return def.banner
	elseif momentId == "hatch_lands" then
		return if name and name ~= "" then "Hatched · " .. name else def.banner
	elseif momentId == "hatch_rare_lands" then
		local tag = if rarity and rarity ~= "" then string.upper(rarity) else "RARE"
		return if name and name ~= "" then tag .. " HATCH! · " .. name else tag .. " HATCH!"
	elseif momentId == "gate_open" then
		local zone = if type(d.zone) == "string" and d.zone ~= "" then d.zone else nil
		return if zone then "Zone open · " .. zone else def.banner
	elseif momentId == "rebirth" then
		local mult = d.multiplier
		if type(mult) == "number" and mult == mult then
			local text = string.format("%.2f", mult)
			text = string.gsub(text, "0$", "")
			if string.sub(text, -1) == "." then
				text = text .. "0"
			end
			return "Rebirth · ×" .. text
		end
		return def.banner
	elseif momentId == "pack_open" then
		if FeelLogic.isRare(rarity) then
			return string.upper(rarity :: string) .. " PACK!"
		end
		return def.banner
	end
	return def.banner
end

-- Effects for one moment after the SLOW MODE switch. SLOW MODE keeps the banner and one edge pulse
-- (the one allowed flash) and turns off the screen tint, sheen, camera shake and all VFX.
function FeelLogic.effectsFor(momentId: any, slowMode: any, rarity: any?): any
	local def = FeelLogic.Moments[momentId]
	if not def then
		return nil
	end
	local slow = slowMode == true
	local mode = if slow then FeelLogic.SlowMode else FeelLogic.FullMode
	local color = FeelLogic.colorFor(momentId, rarity)
	local tint = nil
	if mode.tint and def.tint ~= nil then
		local tc = if def.rarityAware and FeelLogic.isRare(rarity) then color else def.tint.color
		tint = { color = tc, seconds = def.tint.seconds, alpha = def.tint.alpha }
	end
	local shake = nil
	if mode.shake and def.shake ~= nil then
		shake = {
			degrees = math.min(def.shake.degrees, FeelLogic.ShakeMaxDegrees),
			seconds = math.min(def.shake.seconds, FeelLogic.ShakeMaxSeconds),
		}
	end
	local vfx = nil
	if mode.vfx and def.vfx ~= nil then
		vfx = {
			name = def.vfx.name,
			assetId = def.vfx.assetId,
			kind = def.vfx.kind,
			seconds = def.vfx.seconds,
			emit = def.vfx.emit,
		}
	end
	local sheen = mode.sheen and def.sheen and (not def.rarityAware or FeelLogic.isRare(rarity))
	local edge = nil
	if mode.edge then
		edge = { color = color, seconds = def.edgeSeconds, alpha = def.edgeAlpha }
	end
	local flashes = (if edge then 1 else 0) + (if tint then 1 else 0) + (if sheen then 1 else 0)
	if flashes > mode.maxFlashes then
		-- Enforce the documented cap even if a moment table is edited later.
		if tint and flashes > mode.maxFlashes then
			tint = nil
			flashes -= 1
		end
		if sheen and flashes > mode.maxFlashes then
			sheen = false
			flashes -= 1
		end
	end
	return {
		id = momentId,
		banner = FeelLogic.bannerText(momentId, { rarity = rarity }),
		color = color,
		duration = def.duration,
		edge = edge,
		tint = tint,
		shake = shake,
		vfx = vfx,
		sheen = sheen,
		flashes = flashes,
		slow = slow,
	}
end

-- Camera shake plan with the per-event and per-second caps. Mutates state (rolling window).
function FeelLogic.planShake(state: ShakeState, momentId: any, now: any, slowMode: any): ShakePlan?
	if slowMode == true then
		return nil
	end
	local def = FeelLogic.Moments[momentId]
	if not def or def.shake == nil then
		return nil
	end
	if type(now) ~= "number" or now ~= now then
		return nil
	end
	local deg = math.min(def.shake.degrees, FeelLogic.ShakeMaxDegrees)
	local sec = math.min(def.shake.seconds, FeelLogic.ShakeMaxSeconds)
	if deg <= 0 or sec <= 0 then
		return nil
	end
	if now < state.windowStart or (now - state.windowStart) >= FeelLogic.ShakeWindowSeconds then
		state.windowStart = now
		state.used = 0
	end
	local remaining = FeelLogic.ShakeMaxDegreesPerSecond - state.used
	if remaining <= 1e-6 then
		return nil
	end
	deg = math.min(deg, remaining)
	if deg <= 1e-6 then
		return nil
	end
	state.used += deg
	return { degrees = deg, seconds = sec }
end

-- Rotational shake offset (degrees) at elapsed time t for a shake with the given peak and length.
-- Returns x and y offsets, both bounded by |offset| <= peak * envelope <= peak.
function FeelLogic.shakeAngles(peak: number, seconds: number, elapsed: number): (number, number)
	local d = math.min(math.max(peak, 0), FeelLogic.ShakeMaxDegrees)
	local len = math.min(math.max(seconds, 0), FeelLogic.ShakeMaxSeconds)
	if len <= 0 or d <= 0 then
		return 0, 0
	end
	if elapsed < 0 or elapsed >= len then
		return 0, 0
	end
	local env = 1 - (elapsed / len)
	return math.sin(elapsed * 61) * d * env, math.cos(elapsed * 47) * d * 0.6 * env
end

-- Edge pulse alpha at time t (0..1) for a pulse with the given peak and length.
function FeelLogic.pulseAlpha(peak: number, seconds: number, elapsed: number): number
	local len = math.max(seconds, 0)
	if len <= 0 or elapsed < 0 or elapsed >= len then
		return 0
	end
	local k = 1 - (elapsed / len)
	return math.max(0, math.min(1, peak)) * k
end

-- Pack best rarity from a result card list (for pack_open).
function FeelLogic.bestRarity(cards: any): string
	local order = { Common = 1, Rare = 2, Epic = 3, Legendary = 4, Mythic = 5 }
	local best = "Common"
	local bestScore = 1
	if type(cards) ~= "table" then
		return best
	end
	for _, card in ipairs(cards) do
		local r: string? = nil
		if type(card) == "table" then
			r = (card :: { rarity: string? }).rarity
		end
		local score = if r ~= nil then order[r] else nil
		if r ~= nil and score and score > bestScore then
			best = r
			bestScore = score
		end
	end
	return best
end

return FeelLogic
