--!strict
-- VfxV81Catalog: pure data loader for the VFX V81 stage 1, stage 2 and stage 3 effects.
-- No Roblox APIs. Each effect is one ModuleScript in the sibling `effects` folder.
-- Version label stays 0.0.0: this is design and tooling, not a release.

export type Range = { min: number, max: number }
export type NumStep = { t: number, v: number }
export type ColorStep = { t: number, rgb: { number } }
export type Vec = { x: number, y: number, z: number }

export type EmitterDef = {
	shape: string,
	shapeStyle: string,
	shapeInOut: string,
	speed: Range,
	spreadAngle: { x: number, y: number },
	emissionDirection: string?,
	acceleration: Vec,
	drag: number,
	size: { NumStep },
	transparency: { NumStep },
	lightEmission: number,
	lightInfluence: number,
	orientation: string,
	rotation: Range,
	rotSpeed: Range,
	zOffset: number,
}

export type BeamDef = {
	attachment0: Vec,
	attachment1: Vec,
	width0: number,
	width1: number,
	faceCamera: boolean,
	textureSpeed: number,
	textureLength: number,
	segments: number,
	transparency: { NumStep },
}

export type Effect = {
	id: string,
	stage: number,
	trigger: string,
	kind: string,
	texture: string,
	assetId: string,
	particleCount: number,
	lifetime: Range,
	duration: number,
	slowMode: boolean,
	color: { ColorStep },
	rarityColors: { [string]: { ColorStep } }?,
	emitter: EmitterDef?,
	beam: BeamDef?,
}

local VfxV81Catalog = {}

VfxV81Catalog.VersionLabel = "0.0.0"
VfxV81Catalog.MaxParticlesPerEffect = 60
VfxV81Catalog.MaxPartsPerEffect = 1
VfxV81Catalog.SlowModeDisablesAll = true
VfxV81Catalog.CleanupPad = 0

VfxV81Catalog.BuiltStages = { 1, 2, 3 }

VfxV81Catalog.StageNames = {
	[1] = "hatch and rare-card effects",
	[2] = "guardian and chase effects",
	[3] = "station and economy effects",
}

-- Effect ids in stage order. Stages 1, 2 and 3 are all built (4 effects each).
VfxV81Catalog.Order = {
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

VfxV81Catalog.Effects = {} :: { [string]: Effect }

local effectsFolder = script.Parent.effects
for _, id in ipairs(VfxV81Catalog.Order) do
	local module = effectsFolder:FindFirstChild(id) or effectsFolder:WaitForChild(id)
	VfxV81Catalog.Effects[id] = require(module) :: Effect
end

function VfxV81Catalog.get(effectId: string): Effect?
	return VfxV81Catalog.Effects[effectId]
end

function VfxV81Catalog.list(): { Effect }
	local out = {}
	for _, id in ipairs(VfxV81Catalog.Order) do
		table.insert(out, VfxV81Catalog.Effects[id])
	end
	return out
end

function VfxV81Catalog.listStage(stage: number): { Effect }
	local out = {}
	for _, id in ipairs(VfxV81Catalog.Order) do
		local effect = VfxV81Catalog.Effects[id]
		if effect.stage == stage then
			table.insert(out, effect)
		end
	end
	return out
end

function VfxV81Catalog.particleCount(effectId: string): number
	local effect = VfxV81Catalog.Effects[effectId]
	if not effect then
		return 0
	end
	return effect.particleCount
end

-- Colour steps for one play: explicit colour, else the rarity colour, else the default colour.
function VfxV81Catalog.colorSteps(effect: Effect, rarity: string?): { ColorStep }
	if rarity ~= nil and effect.rarityColors ~= nil then
		local steps = effect.rarityColors[rarity]
		if steps then
			return steps
		end
	end
	return effect.color
end

return VfxV81Catalog
