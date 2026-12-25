--!strict
-- VfxV81Player: runtime for the VFX V81 stage 1 and stage 2 effects.
--
-- Rules built into this module:
--   * SLOW MODE: when the player has SlowMode = true, play() does nothing, and turning Slow Mode
--     on stops every live effect at once.
--   * One emitter (or one beam) per effect at a time. A second play() of a live effect is refused.
--   * At most one part per play: one invisible anchored host part, destroyed when the effect ends.
--   * No per-frame work: only one task.delay per play for cleanup.

local VfxV81Catalog = require(script.Parent.VfxV81Catalog)

type Effect = VfxV81Catalog.Effect
type ColorStep = VfxV81Catalog.ColorStep

export type Options = {
	cframe: CFrame?,
	rarity: string?,
	color: { number }?,
	parent: Instance?,
}

export type PlayRecord = {
	effectId: string,
	kind: string,
	particles: number,
	host: Part,
}

export type Controller = {
	parent: Instance,
	player: Player?,
	lastPlay: PlayRecord?,
	lastError: string?,
	play: (effectId: string, position: Vector3, opts: Options?) -> boolean,
	stopAll: () -> number,
	activeCount: () -> number,
	isSlow: () -> boolean,
	destroy: () -> (),
}

local SHAPE_ITEMS: { [string]: Enum.ParticleEmitterShape } = {
	Sphere = Enum.ParticleEmitterShape.Sphere,
	Box = Enum.ParticleEmitterShape.Box,
	Cylinder = Enum.ParticleEmitterShape.Cylinder,
	Disc = Enum.ParticleEmitterShape.Disc,
}
local SHAPE_STYLE_ITEMS: { [string]: Enum.ParticleEmitterShapeStyle } = {
	Volume = Enum.ParticleEmitterShapeStyle.Volume,
	Surface = Enum.ParticleEmitterShapeStyle.Surface,
}
local SHAPE_IN_OUT_ITEMS: { [string]: Enum.ParticleEmitterShapeInOut } = {
	Outward = Enum.ParticleEmitterShapeInOut.Outward,
	Inward = Enum.ParticleEmitterShapeInOut.Inward,
}
local NORMAL_ITEMS: { [string]: Enum.NormalId } = {
	Top = Enum.NormalId.Top,
	Bottom = Enum.NormalId.Bottom,
	Left = Enum.NormalId.Left,
	Right = Enum.NormalId.Right,
	Front = Enum.NormalId.Front,
	Back = Enum.NormalId.Back,
}
local ORIENTATION_ITEMS: { [string]: Enum.ParticleOrientation } = {
	FacingCamera = Enum.ParticleOrientation.FacingCamera,
	VelocityParallel = Enum.ParticleOrientation.VelocityParallel,
	VelocityPerpendicular = Enum.ParticleOrientation.VelocityPerpendicular,
}

local function pickShape(name: string): Enum.ParticleEmitterShape
	local value = SHAPE_ITEMS[name]
	if value == nil then
		error("unknown effect shape " .. tostring(name))
	end
	return value
end

local function pickShapeStyle(name: string): Enum.ParticleEmitterShapeStyle
	local value = SHAPE_STYLE_ITEMS[name]
	if value == nil then
		error("unknown effect shapeStyle " .. tostring(name))
	end
	return value
end

local function pickShapeInOut(name: string): Enum.ParticleEmitterShapeInOut
	local value = SHAPE_IN_OUT_ITEMS[name]
	if value == nil then
		error("unknown effect shapeInOut " .. tostring(name))
	end
	return value
end

local function pickNormalId(name: string): Enum.NormalId
	local value = NORMAL_ITEMS[name]
	if value == nil then
		error("unknown effect emissionDirection " .. tostring(name))
	end
	return value
end

local function pickOrientation(name: string): Enum.ParticleOrientation
	local value = ORIENTATION_ITEMS[name]
	if value == nil then
		error("unknown effect orientation " .. tostring(name))
	end
	return value
end

local function toNumberSequence(steps: { VfxV81Catalog.NumStep }): NumberSequence
	local items = {}
	for _, step in ipairs(steps) do
		table.insert(items, NumberSequenceKeypoint.new(step.t, step.v))
	end
	return NumberSequence.new(items)
end

local function toColorSequence(steps: { ColorStep }): ColorSequence
	local items = {}
	for _, step in ipairs(steps) do
		local rgb = step.rgb
		table.insert(items, ColorSequenceKeypoint.new(step.t, Color3.fromRGB(rgb[1], rgb[2], rgb[3])))
	end
	return ColorSequence.new(items)
end

local function toVector3(v: VfxV81Catalog.Vec): Vector3
	return Vector3.new(v.x, v.y, v.z)
end

local function resolveColorSteps(effect: Effect, opts: Options?): { ColorStep }
	if opts ~= nil and opts.color ~= nil then
		return { { t = 0, rgb = opts.color }, { t = 1, rgb = opts.color } }
	end
	local rarity = if opts ~= nil then opts.rarity else nil
	return VfxV81Catalog.colorSteps(effect, rarity)
end

local function buildEmitter(effect: Effect, colorSteps: { ColorStep }): ParticleEmitter
	local def = effect.emitter
	if def == nil then
		error("effect " .. effect.id .. " has no emitter definition")
	end
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = effect.id
	emitter.Texture = effect.assetId
	emitter.Enabled = false
	emitter.Rate = 0
	emitter.Color = toColorSequence(colorSteps)
	emitter.Lifetime = NumberRange.new(effect.lifetime.min, effect.lifetime.max)
	emitter.Speed = NumberRange.new(def.speed.min, def.speed.max)
	emitter.SpreadAngle = Vector2.new(def.spreadAngle.x, def.spreadAngle.y)
	emitter.Shape = pickShape(def.shape)
	emitter.ShapeStyle = pickShapeStyle(def.shapeStyle)
	emitter.ShapeInOut = pickShapeInOut(def.shapeInOut)
	if def.emissionDirection ~= nil then
		emitter.EmissionDirection = pickNormalId(def.emissionDirection)
	end
	emitter.Acceleration = toVector3(def.acceleration)
	emitter.Drag = def.drag
	emitter.Size = toNumberSequence(def.size)
	emitter.Transparency = toNumberSequence(def.transparency)
	emitter.LightEmission = def.lightEmission
	emitter.LightInfluence = def.lightInfluence
	emitter.Orientation = pickOrientation(def.orientation)
	emitter.Rotation = NumberRange.new(def.rotation.min, def.rotation.max)
	emitter.RotSpeed = NumberRange.new(def.rotSpeed.min, def.rotSpeed.max)
	emitter.ZOffset = def.zOffset
	return emitter
end

local function buildBeam(effect: Effect, colorSteps: { ColorStep }, host: Part): Beam
	local def = effect.beam
	if def == nil then
		error("effect " .. effect.id .. " has no beam definition")
	end
	local a0 = Instance.new("Attachment")
	a0.Name = "VfxV81A0"
	a0.Position = toVector3(def.attachment0)
	a0.Parent = host
	local a1 = Instance.new("Attachment")
	a1.Name = "VfxV81A1"
	a1.Position = toVector3(def.attachment1)
	a1.Parent = host
	local beam = Instance.new("Beam")
	beam.Name = effect.id
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.Texture = effect.assetId
	beam.Color = toColorSequence(colorSteps)
	beam.Transparency = toNumberSequence(def.transparency)
	beam.Width0 = def.width0
	beam.Width1 = def.width1
	beam.FaceCamera = def.faceCamera
	beam.TextureSpeed = def.textureSpeed
	beam.TextureLength = def.textureLength
	beam.Segments = def.segments
	beam.LightEmission = 0.7
	beam.LightInfluence = 0
	beam.Enabled = true
	return beam
end

local function newHost(effect: Effect, position: Vector3, opts: Options?, parent: Instance): Part
	local host = Instance.new("Part")
	host.Name = "VfxV81_" .. effect.id
	host.Anchored = true
	host.CanCollide = false
	host.CanTouch = false
	host.CanQuery = false
	host.CastShadow = false
	host.Massless = true
	host.Transparency = 1
	host.Size = Vector3.new(0.2, 0.2, 0.2)
	host.TopSurface = Enum.SurfaceType.Smooth
	host.BottomSurface = Enum.SurfaceType.Smooth
	host.CFrame = if opts ~= nil and opts.cframe ~= nil then opts.cframe else CFrame.new(position)
	host.Parent = if opts ~= nil and opts.parent ~= nil then opts.parent else parent
	return host
end

local function new(parent: Instance, player: Player?): Controller
	local alive: { [string]: Part } = {}
	local connections: { RBXScriptConnection } = {}

	local controller: Controller = {
		parent = parent,
		player = player,
		lastPlay = nil,
		lastError = nil,
		play = function(_effectId: string, _position: Vector3, _opts: Options?): boolean
			return false
		end,
		stopAll = function(): number
			return 0
		end,
		activeCount = function(): number
			return 0
		end,
		isSlow = function(): boolean
			return false
		end,
		destroy = function() end,
	}

	local function isSlow(): boolean
		local source = controller.player
		return source ~= nil and source:GetAttribute("SlowMode") == true
	end

	local function stopAll(): number
		local count = 0
		for id, host in pairs(alive) do
			alive[id] = nil
			if host.Parent ~= nil then
				host:Destroy()
				count += 1
			end
		end
		return count
	end

	local function activeCount(): number
		local count = 0
		for _ in pairs(alive) do
			count += 1
		end
		return count
	end

	local function play(effectId: string, position: Vector3, opts: Options?): boolean
		if isSlow() then
			return false
		end
		if typeof(position) ~= "Vector3" then
			return false
		end
		local effect = VfxV81Catalog.get(effectId)
		if effect == nil then
			return false
		end
		if alive[effectId] ~= nil then
			return false
		end
		local ok, err = pcall(function()
			local host = newHost(effect, position, opts, controller.parent)
			local steps = resolveColorSteps(effect, opts)
			if effect.kind == "ParticleEmitter" then
				local emitter = buildEmitter(effect, steps)
				emitter.Parent = host
				-- Emit is a Roblox engine method; pcall keeps the headless Lune tests data-only.
				pcall(function()
					emitter:Emit(effect.particleCount)
				end)
			elseif effect.kind == "Beam" then
				local beam = buildBeam(effect, steps, host)
				beam.Parent = host
			else
				error("effect " .. effect.id .. " has unknown kind " .. tostring(effect.kind))
			end
			controller.lastPlay = {
				effectId = effect.id,
				kind = effect.kind,
				particles = effect.particleCount,
				host = host,
			}
			alive[effectId] = host
			task.delay(effect.duration, function()
				if alive[effectId] == host then
					alive[effectId] = nil
				end
				if host.Parent ~= nil then
					host:Destroy()
				end
			end)
		end)
		if not ok then
			controller.lastError = tostring(err)
			local stale = alive[effectId]
			if stale ~= nil then
				alive[effectId] = nil
				if stale.Parent ~= nil then
					stale:Destroy()
				end
			end
			return false
		end
		return true
	end

	local function destroy()
		for _, conn in ipairs(connections) do
			conn:Disconnect()
		end
		table.clear(connections)
		stopAll()
	end

	controller.play = play
	controller.stopAll = stopAll
	controller.activeCount = activeCount
	controller.isSlow = isSlow
	controller.destroy = destroy

	if player ~= nil then
		local ok = pcall(function()
			local conn = player:GetAttributeChangedSignal("SlowMode"):Connect(function()
				if isSlow() then
					stopAll()
				end
			end)
			table.insert(connections, conn)
		end)
		if not ok then
			-- A test double without signals: play() still checks isSlow() on every call.
		end
	end

	return controller
end

local VfxV81Player = {}

function VfxV81Player.new(parent: Instance, player: Player?): Controller
	return new(parent, player)
end

return VfxV81Player
