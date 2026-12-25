--!strict
-- PackCarryV81: shared carried-pack state, carried-pack model spec, pickup cue data and the plot
-- hatch pad state machine for the QC Pickup V81 pass (docs/QC_PICKUP_V81.md).
-- Applied to ReplicatedStorage as a ModuleScript so the server (GameServer) and the client
-- (PackCarryClient, HatchPadClient) read the same carrying state and the same numbers.
-- Pure data + helpers only: no Roblox APIs at require time, so the Lune tests load it directly.
-- Version label stays 0.0.0: design and tooling only, not a release.

local PackCarryV81 = {}

PackCarryV81.VersionLabel = "0.0.0"
-- Replicated player attribute that holds the pack id the player is carrying (nil = empty hands).
PackCarryV81.Attribute = "CarryingPackId"
PackCarryV81.MaxCarried = 1

-- ===== Carrying state (one pack at a time) =====

-- Read the carried pack id through the shared attribute. nil when the player carries nothing.
function PackCarryV81.getCarriedPack(player: any): string?
	if player == nil then
		return nil
	end
	local id = player:GetAttribute(PackCarryV81.Attribute)
	if type(id) ~= "string" or id == "" then
		return nil
	end
	return id
end

function PackCarryV81.hasPack(player: any): boolean
	return PackCarryV81.getCarriedPack(player) ~= nil
end

-- Set (packId) or clear (nil) the carried pack. A player can carry one pack at a time: taking a
-- second pack while one is held is refused and the first pack stays.
function PackCarryV81.setCarriedPack(player: any, packId: string?): boolean
	if player == nil then
		return false
	end
	if packId ~= nil then
		if type(packId) ~= "string" or packId == "" then
			return false
		end
		if PackCarryV81.getCarriedPack(player) ~= nil then
			return false
		end
	end
	player:SetAttribute(PackCarryV81.Attribute, packId)
	return true
end

-- ===== Standard R15 reference + carried pack model (stock parts only) =====
-- Standard Roblox R15 rig at scale 1: total height 5.4572 studs, body 192 tris, UpperTorso 2 x 2 x 1
-- studs (back face at local z = +0.5). The pack hangs on the torso back so it never blocks the
-- camera or the hands and reads at 8 studs on a phone.
PackCarryV81.R15 = {
	heightStuds = 5.4572,
	bodyTris = 192,
	upperTorsoSize = { 2, 2, 1 },
	torsoBackZ = 0.5,
}

-- Three stock Block parts welded to UpperTorso. Colours are the podium pack colours from
-- GameServer: PackVisual body 215,215,222; pedestal body navy2 10,25,50; glow cyan 0,212,255.
PackCarryV81.Model = {
	name = "CarriedPackV81",
	host = "UpperTorso",
	fallbackHost = "HumanoidRootPart",
	widthStuds = 2.2,
	heightStuds = 2.8,
	depthStuds = 0.7,
	parts = {
		{
			name = "PackBody",
			size = { 2.2, 2.8, 0.7 },
			offset = { 0, 0.0, 0.9 },
			rgb = { 215, 215, 222 },
			material = "SmoothPlastic",
			colourRole = "podium pack box body",
		},
		{
			name = "PackBand",
			size = { 2.26, 0.42, 0.76 },
			offset = { 0, 0.6, 0.9 },
			rgb = { 10, 25, 50 },
			material = "SmoothPlastic",
			colourRole = "podium body navy2",
		},
		{
			name = "PackGlow",
			size = { 1.4, 0.14, 0.08 },
			offset = { 0, 0.9, 1.29 },
			rgb = { 0, 212, 255 },
			material = "Neon",
			colourRole = "podium glow cyan",
		},
	},
}

-- ===== Pickup feel (reuses existing ids only) =====
-- Sound: AudioLogic.SoundIds.whoosh (WorldSounds.whoosh, positional via AudioController.playCue).
-- Effect: VfxV81 effects.hatch_land_ring_v81 (Beam, 1 host part, 0 particles, cyan -> blue ring).
-- The asset ids live in AudioLogic / VfxV81Catalog, not here, so this module adds no asset id.
PackCarryV81.Pickup = {
	soundCue = "whoosh",
	soundSource = "AudioLogic.SoundIds.whoosh",
	effect = "hatch_land_ring_v81",
	effectSource = "VfxV81Catalog.effects.hatch_land_ring_v81",
	offset = { 0, 1.02, 0 },
	partCost = 1,
	particleCost = 0,
	newIds = 0,
	uploads = 0,
}

-- ===== Plot hatch pad state and look =====
-- Plot palette only (GuiTheme navy / cyan / blue). Zone accent colours are never used on the pad.
PackCarryV81.Pad = {
	attribute = "HatchPadState",
	coreDiameter = 9.6,
	standRadius = 4.5,
	states = { "idle", "ready", "hatching" },
	palette = {
		navy1 = { 5, 20, 40 },
		navy2 = { 10, 25, 50 },
		navy3 = { 20, 44, 86 },
		cyan = { 0, 212, 255 },
		blue = { 30, 144, 255 },
	},
	look = {
		idle = { coreRgb = { 5, 20, 40 }, ringRgb = { 20, 44, 86 }, coreTransparency = 0.25, ringTransparency = 0.35 },
		ready = {
			coreRgb = { 0, 212, 255 },
			ringRgb = { 0, 212, 255 },
			coreTransparency = 0.05,
			ringTransparency = 0.0,
		},
		hatching = {
			coreRgb = { 30, 144, 255 },
			ringRgb = { 30, 144, 255 },
			coreTransparency = 0.0,
			ringTransparency = 0.0,
		},
	},
}

-- State machine: hatching wins, then ready (standing on the pad with a pack), else idle.
function PackCarryV81.padState(onPad: boolean, carrying: boolean, hatching: boolean): string
	if hatching then
		return "hatching"
	end
	if onPad and carrying then
		return "ready"
	end
	return "idle"
end

function PackCarryV81.padLook(state: string): any
	local look = PackCarryV81.Pad.look[state]
	if look == nil then
		return PackCarryV81.Pad.look.idle
	end
	return look
end

function PackCarryV81.isOnPad(coreX: number, coreZ: number, x: number, z: number, radius: number?): boolean
	local r = radius or PackCarryV81.Pad.standRadius
	local dx = x - coreX
	local dz = z - coreZ
	return (dx * dx + dz * dz) <= (r * r)
end

return PackCarryV81
