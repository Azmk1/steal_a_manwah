--!strict
-- QcGuardV81: pure data tables, chase model and anchored source transform for the Guardian
-- QC pass (V81, design and models only). No Roblox APIs, so the Lune tests, the apply script,
-- the check script and the render export all load this exact file.
--
-- Nothing here edits Place1.rbxl. GameConfig.Version is never changed (no release bump).
-- Stage 1 (built as data + anchored source edits):
--   wake delay 1 -> 1.5 s, speed 14 -> 12 studs/s, catch radius 3.5 -> 2.5 studs,
--   new chase length 20 s, new give-up distance 40 studs, new safe spawn room 16 studs.
-- Stage 2 (plan + model files + upload list only, never uploaded here):
--   one glowing eye marker and a ground warning ring as Acc_* accessories on the R15 body,
--   inside the 3,000-triangle accessory budget.
-- Stage 3 (plan only): nests, spawn points and audio, costed.
--
-- Pass marker: ReplicatedStorage.QcGuardV81 = "V81-QC" (an attribute, not a game version).

local QcGuardV81: any = {}

QcGuardV81.PassName = "Guardian QC pass (V81)"
QcGuardV81.Marker = "QcGuardV81"
QcGuardV81.MarkerValue = "V81-QC"

QcGuardV81.Targets = {
	GameConfig = "ReplicatedStorage.GameConfig",
	GameServer = "ServerScriptService.GameServer",
}

-- ===== Map facts read from Place1.rbxl and GameConfig (0.89.0, Roblox v84) =====
-- Corridor X: GameConfig.CorridorXMin -262 .. CorridorXMax -105; CorridorY 16.2.
-- Zone n spans Z from (gateZ - 190) to gateZ; inZone() allows Z up to gateZ + 0.8 and down to
-- zMin - 2, X inside CorridorXMin - 2 .. CorridorXMax + 2.
-- Pedestal n sits at (-183.5, gateZ - 12); buried card n at (-175.5, gateZ - 21);
-- guardian nest n (GuardianNestDisc) at (-161.5, gateZ - 8) = pedestal + (22, 4).
-- SpawnLocation is at (-188, 16.6, 416) in the safe yard, past SafeZoneZ 380.
local CORRIDOR_X_MIN = -262
local CORRIDOR_X_MAX = -105
local CORRIDOR_Y = 16.2
local ZONE_LENGTH_Z = 200
local ZONE_TOP_Z = 376
local SAFE_ZONE_Z = 380
local SPAWN = { x = -188, y = 16.6, z = 416 }

local function buildZones(): { any }
	local defs = {
		{
			pack = "p1",
			zone = 1,
			gid = "g1",
			name = "Newsstand Golem",
			manhwa = "The Sound of Your Heart",
			zoneName = "Newsstand Alley",
			accent = "#FF8A2B",
			accentName = "tangerine orange",
			shape = "broadsheet",
			shapeLabel = "twin giant newspaper pages",
			heightStuds = 11.4601,
			scale = 2.1,
			modelAssetId = "117765987939311",
			accessoryTriangles = 2982,
			bodyTriangles = 192,
			nestRingColour = "#00D4FF",
			dusk = { mood = "Golden Hour Market", clockTime = "17:25", ambient = "#55617E", fog = "#1E1A33", sky = "#FFB66B", accent2 = "#FFD24A" },
			light = { ground = "#FF8A2B", edge = "#FFD24A" },
		},
		{
			pack = "p2",
			zone = 2,
			gid = "g2",
			name = "Hallway Tyrant",
			manhwa = "Lookism",
			zoneName = "Bookstore Row",
			accent = "#00D4FF",
			accentName = "cyan",
			shape = "locker",
			shapeLabel = "one giant steel school locker slab on the back",
			heightStuds = 10.9144,
			scale = 2.0,
			modelAssetId = "102799194777393",
			accessoryTriangles = 2990,
			bodyTriangles = 192,
			nestRingColour = "#FFC43C",
			dusk = { mood = "Blue Hour Study Hall", clockTime = "18:15", ambient = "#566E96", fog = "#0A2142", sky = "#7FD4FF", accent2 = "#F2F7FF" },
			light = { ground = "#00D4FF", edge = "#1E90FF" },
		},
		{
			pack = "p3",
			zone = 3,
			gid = "g3",
			name = "Courier Cyclone",
			manhwa = "Wind Breaker",
			zoneName = "Print House",
			accent = "#C8F53A",
			accentName = "lime",
			shape = "wheel",
			shapeLabel = "giant monowheel courier ring behind the back",
			heightStuds = 10.3687,
			scale = 1.9,
			modelAssetId = "132874713197033",
			accessoryTriangles = 2996,
			bodyTriangles = 192,
			nestRingColour = "#5CFFC8",
			dusk = { mood = "Ink Press Dusk", clockTime = "18:35", ambient = "#58627C", fog = "#131F38", sky = "#C6DC9A", accent2 = "#FF6A3D" },
			light = { ground = "#C8F53A", edge = "#FF6A3D" },
		},
		{
			pack = "p4",
			zone = 4,
			gid = "g4",
			name = "Midnight Regent",
			manhwa = "Noblesse",
			zoneName = "Webtoon Studio",
			accent = "#5B33D6",
			accentName = "indigo violet",
			shape = "crescent",
			shapeLabel = "giant violet crescent moon halo over the shoulders",
			heightStuds = 10.9144,
			scale = 2.0,
			modelAssetId = "75975589685832",
			accessoryTriangles = 2976,
			bodyTriangles = 192,
			nestRingColour = "#FF5C60",
			dusk = { mood = "Violet Gallery Night", clockTime = "18:55", ambient = "#4F5680", fog = "#140F33", sky = "#9C86FF", accent2 = "#E8C15A" },
			light = { ground = "#5B33D6", edge = "#E8C15A" },
		},
		{
			pack = "p5",
			zone = 5,
			gid = "g5",
			name = "Tower Warden",
			manhwa = "Tower of God",
			zoneName = "Archive Tower",
			accent = "#14C7B0",
			accentName = "jade teal",
			shape = "spire",
			shapeLabel = "wide stacked stone tower with a teal beacon",
			heightStuds = 10.3687,
			scale = 1.9,
			modelAssetId = "96801249064799",
			accessoryTriangles = 2992,
			bodyTriangles = 192,
			nestRingColour = "#FF8CBA",
			dusk = { mood = "Tower Dusk", clockTime = "18:45", ambient = "#4E6A84", fog = "#0A2733", sky = "#7FE0D6", accent2 = "#FFC94A" },
			light = { ground = "#14C7B0", edge = "#FFC94A" },
		},
		{
			pack = "p6",
			zone = 6,
			gid = "g6",
			name = "Shadow Gatekeeper",
			manhwa = "Solo Leveling",
			zoneName = "Finale Spire",
			accent = "#F0384B",
			accentName = "crimson red",
			shape = "wings",
			shapeLabel = "two huge jagged shadow wings",
			heightStuds = 11.4601,
			scale = 2.1,
			modelAssetId = "80318034597438",
			accessoryTriangles = 2964,
			bodyTriangles = 192,
			nestRingColour = "#FFBA2C",
			dusk = { mood = "Crimson Rift Night", clockTime = "19:20", ambient = "#524E74", fog = "#1B0F24", sky = "#FF7A8A", accent2 = "#8B4DFF" },
			light = { ground = "#F0384B", edge = "#FFC94A" },
		},
	}
	local out: { any } = {}
	for _, d in ipairs(defs) do
		local gateZ = 366 - 200 * (d.zone - 1)
		local zMin = ZONE_TOP_Z - d.zone * ZONE_LENGTH_Z
		local zNow = gateZ - 8
		out[d.zone] = {
			pack = d.pack,
			zone = d.zone,
			gid = d.gid,
			name = d.name,
			manhwa = d.manhwa,
			zoneName = d.zoneName,
			accent = d.accent,
			accentName = d.accentName,
			shape = d.shape,
			shapeLabel = d.shapeLabel,
			heightStuds = d.heightStuds,
			scale = d.scale,
			modelAssetId = d.modelAssetId,
			accessoryTriangles = d.accessoryTriangles,
			bodyTriangles = d.bodyTriangles,
			accessoryBudget = 3000,
			nestRingColour = d.nestRingColour,
			dusk = d.dusk,
			light = d.light,
			gateZ = gateZ,
			zMin = zMin,
			nest = { x = -161.5, y = CORRIDOR_Y, z = zNow },
			pedestal = { x = -183.5, y = CORRIDOR_Y, z = gateZ - 12 },
			buried = { x = -175.5, y = CORRIDOR_Y, z = gateZ - 21 },
			spawn = { x = SPAWN.x, y = SPAWN.y, z = SPAWN.z },
		}
	end
	return out
end

QcGuardV81.Zones = buildZones()
QcGuardV81.CorridorXMin = CORRIDOR_X_MIN
QcGuardV81.CorridorXMax = CORRIDOR_X_MAX
QcGuardV81.CorridorY = CORRIDOR_Y
QcGuardV81.SafeZoneZ = SAFE_ZONE_Z
QcGuardV81.Spawn = SPAWN
QcGuardV81.ArgueCorridor = { xMin = CORRIDOR_X_MIN, xMax = CORRIDOR_X_MAX }

local function zoneFor(key: any): any
	if type(key) == "number" then
		return QcGuardV81.Zones[key]
	end
	for _, z in ipairs(QcGuardV81.Zones) do
		if z.gid == key or z.pack == key then
			return z
		end
	end
	return nil
end
QcGuardV81.zoneFor = zoneFor

-- ===== Shared live numbers (read from the 0.89.0 extracted scripts) =====
QcGuardV81.Live = {
	WalkSpeed = 16,
	CarrySlowPercent = 20,
	CarrySpeed = 16 * (1 - 20 / 100), -- 12.8 studs/s while carrying
	GetawaySeconds = 12,
	OverdriveSpeedBonus = 0.15,
	WakeChainSeconds = (36 + 30) / 30, -- guardian_wake_v81 (36 f) + guardian_roar_v81 (30 f) at 30 fps = 2.2 s
	DashDistance = 50,
	DashDuration = 0.5,
	DashCooldown = 1.2,
	DashIFrames = 0.3,
	DashLaunchTime = 0.1,
	DashLaunchSpeed = 140,
	DashCruiseTime = 0.25,
	DashCruiseSpeed = 108,
	DashSlideOutTime = 0.15,
	DashSlideOutEndSpeed = 12,
}

-- The pending movement plan (docs/QC_MOVEMENT_V81.md stage 1) changes the dash to 60 studs
-- over 0.60 s with 1.35 s cooldown. Fairness is proven for both the live and the planned dash.
QcGuardV81.DashPlan = {
	DashDistance = 60,
	DashDuration = 0.6,
	DashCooldown = 1.35,
	DashIFrames = 0.3,
	DashLaunchTime = 0.1,
	DashLaunchSpeed = 132,
	DashCruiseTime = 0.3,
	DashCruiseSpeed = 116,
	DashSlideOutTime = 0.2,
	DashSlideOutEndSpeed = 4,
}

-- ===== Stage 1 numbers (data table, exact before -> after) =====
QcGuardV81.Stage1 = {
	{
		key = "wakeDelay",
		target = "GameConfig",
		field = "GuardianWakeSeconds",
		before = 1,
		after = 1.5,
		unit = "s",
		why = "Head start before the chase can start on the config path (and for the part-built stand-in). The R15 wake chain is 2.2 s, so the R15 guardian still wakes at max(1.5, 2.2) = 2.2 s.",
	},
	{
		key = "speed",
		target = "GameConfig",
		field = "GuardianSpeed",
		before = 14,
		after = 12,
		unit = "studs/s",
		why = "Below the 12.8 studs/s carry speed, so a carrying player who runs a clean line gains 0.8 studs/s instead of losing 1.2 studs/s. Overdrive is 12 x 1.15 = 13.8 studs/s after 12 s.",
	},
	{
		key = "catchRadius",
		target = "GameConfig",
		field = "GuardianCatchRadius",
		before = 3.5,
		after = 2.5,
		unit = "studs",
		why = "The scale-2 R15 body is about 4 studs wide; 3.5 studs caught players who looked clear on a phone. 2.5 studs still catches a real touch and keeps the 0.3 s dash i-frames meaningful.",
	},
	{
		key = "chaseLength",
		target = "GameConfig",
		field = "GuardianChaseSeconds",
		before = nil,
		after = 20,
		unit = "s",
		why = "No hard chase cap today (the guardian chases until the zone edge). 20 s caps one chase; overdrive still starts at 12 s.",
	},
	{
		key = "giveUpDistance",
		target = "GameConfig",
		field = "GuardianGiveUpDistance",
		before = nil,
		after = 40,
		unit = "studs",
		why = "No give-up gap today. At 40 studs the guardian gives up and walks home, so one clean dash away ends the chase.",
	},
	{
		key = "safeSpawnRoom",
		target = "GameConfig",
		field = "GuardianSafeSpawnRoom",
		before = nil,
		after = 16,
		unit = "studs",
		why = "Codifies the spawn room around SpawnLocation (-188, 16.6, 416): the guardian cannot catch inside this radius. The room already sits 50 studs past gate 1 and past SafeZoneZ 380.",
	},
}

-- Expected values in the applied GameConfig.
QcGuardV81.ExpectedAfter = {
	GuardianWakeSeconds = 1.5,
	GuardianSpeed = 12,
	GuardianCatchRadius = 2.5,
	GuardianChaseSeconds = 20,
	GuardianGiveUpDistance = 40,
	GuardianSafeSpawnRoom = 16,
	GetawaySeconds = 12,
	OverdriveSpeedBonus = 0.15,
	OverdriveSpeed = 13.8,
	CarrySpeed = 12.8,
}

-- ===== Anchored source edits (GameConfig + GameServer) =====
local GAME_CONFIG_NEW_CONSTANTS = table.concat({
	"-- QC_GUARDIANS_V81 stage 1 (fair chase): chase length, give-up distance, safe spawn room.",
	"GameConfig.GuardianChaseSeconds = 20",
	"GameConfig.GuardianGiveUpDistance = 40",
	"GameConfig.GuardianSafeSpawnRoom = 16",
}, "\n")

local SAFE_ROOM_HELPER = table.concat({
	"-- QC_GUARDIANS_V81 stage 1: safe spawn room. The guardian can never catch a player inside",
	"-- GameConfig.GuardianSafeSpawnRoom studs of the map spawn (backstop for the safe yard).",
	"local function guardianInSafeSpawnRoom(pos)",
	"\tlocal spawnPart = mapAdditions and mapAdditions:FindFirstChild(\"SpawnLocation\")",
	"\tif not spawnPart or not spawnPart:IsA(\"BasePart\") then",
	"\t\treturn pos.Z >= GameConfig.SafeZoneZ",
	"\tend",
	"\tlocal sdx = pos.X - spawnPart.Position.X",
	"\tlocal sdz = pos.Z - spawnPart.Position.Z",
	"\treturn (sdx * sdx + sdz * sdz) <= (GameConfig.GuardianSafeSpawnRoom * GameConfig.GuardianSafeSpawnRoom)",
	"end",
	"",
	"local function guardianCatch(g, player)",
}, "\n")

local CHASE_OLD = table.concat({
	"\t\t\t\t\tlocal invulnerable = MovementMath.isDodgeInvulnerable(p:GetAttribute(\"DodgeIFrameStart\"), now)",
	"\t\t\t\t\tif MovementMath.canGuardianCatch(catchDistance, GameConfig.GuardianCatchRadius, invulnerable) then",
	"\t\t\t\t\t\tguardianCatch(g, p)",
	"\t\t\t\t\tend",
}, "\n")

local CHASE_NEW = table.concat({
	"\t\t\t\t\tif (now - g.chaseStart) >= GameConfig.GuardianChaseSeconds then",
	"\t\t\t\t\t\tguardianReturn(g)",
	"\t\t\t\t\telseif catchDistance >= GameConfig.GuardianGiveUpDistance then",
	"\t\t\t\t\t\tguardianReturn(g)",
	"\t\t\t\t\telse",
	"\t\t\t\t\t\tlocal invulnerable = MovementMath.isDodgeInvulnerable(p:GetAttribute(\"DodgeIFrameStart\"), now)",
	"\t\t\t\t\t\tif",
	"\t\t\t\t\t\t\tMovementMath.canGuardianCatch(catchDistance, GameConfig.GuardianCatchRadius, invulnerable)",
	"\t\t\t\t\t\t\tand not guardianInSafeSpawnRoom(targetPos)",
	"\t\t\t\t\t\tthen",
	"\t\t\t\t\t\t\tguardianCatch(g, p)",
	"\t\t\t\t\t\tend",
	"\t\t\t\t\tend",
}, "\n")

QcGuardV81.Edits = {
	{
		key = "GuardianWakeSeconds",
		target = "GameConfig",
		stage = 1,
		anchor = "GameConfig.GuardianWakeSeconds = 1",
		replacement = "GameConfig.GuardianWakeSeconds = 1.5",
	},
	{
		key = "GuardianSpeed",
		target = "GameConfig",
		stage = 1,
		anchor = "GameConfig.GuardianSpeed = 14",
		replacement = "GameConfig.GuardianSpeed = 12",
	},
	{
		key = "GuardianCatchRadius",
		target = "GameConfig",
		stage = 1,
		anchor = "GameConfig.GuardianCatchRadius = 3.5",
		replacement = "GameConfig.GuardianCatchRadius = 2.5\n" .. GAME_CONFIG_NEW_CONSTANTS,
	},
	{
		key = "safeSpawnHelper",
		target = "GameServer",
		stage = 1,
		anchor = "local function guardianCatch(g, player)",
		replacement = SAFE_ROOM_HELPER,
	},
	{
		key = "chaseGiveUp",
		target = "GameServer",
		stage = 1,
		anchor = CHASE_OLD,
		replacement = CHASE_NEW,
	},
}

function QcGuardV81.countOf(haystack: string, needle: string): number
	local count, start = 0, 1
	while true do
		local hit = string.find(haystack, needle, start, true)
		if hit == nil then
			return count
		end
		count += 1
		start = hit + #needle
	end
end

-- Whole-line, boundary-aware match: returns the hit count and the first position. An anchor
-- only matches when it starts at the start of a line and ends at the end of a line, so
-- "... = 1" never matches inside "... = 1.5".
function QcGuardV81.boundaryCount(haystack: string, needle: string): (number, number?)
	local count, first, start = 0, nil, 1
	while true do
		local hit = string.find(haystack, needle, start, true)
		if hit == nil then
			return count, first
		end
		local before = hit == 1 or string.sub(haystack, hit - 1, hit - 1) == "\n"
		local afterPos = hit + #needle
		local after = afterPos > #haystack or string.sub(haystack, afterPos, afterPos) == "\n"
		if before and after then
			count += 1
			if first == nil then
				first = hit
			end
		end
		start = hit + 1
	end
end

local function editsFor(target: string): { any }
	local out = {}
	for _, e in ipairs(QcGuardV81.Edits) do
		if e.target == target then
			table.insert(out, e)
		end
	end
	return out
end

-- Transform one script source with the anchored edits. Each anchor must be found exactly once
-- as a whole line block when the edit is pending (0 hits = already applied; 2+ hits = error).
function QcGuardV81.transformTarget(source: string, target: string): (string, number, number, { any })
	local out = source
	local applied, skipped = 0, 0
	local perEdit: { any } = {}
	for _, e in ipairs(editsFor(target)) do
		local anchorHits, anchorAt = QcGuardV81.boundaryCount(out, e.anchor)
		local replHits = QcGuardV81.boundaryCount(out, e.replacement)
		if anchorHits == 1 and replHits == 0 and anchorAt ~= nil then
			out = string.sub(out, 1, anchorAt - 1) .. e.replacement .. string.sub(out, anchorAt + #e.anchor)
			applied += 1
			table.insert(perEdit, { key = e.key, stage = e.stage, status = "APPLY" })
		elseif replHits == 1 and anchorHits <= 1 then
			skipped += 1
			table.insert(perEdit, { key = e.key, stage = e.stage, status = "already" })
		else
			error(
				string.format(
					"anchor failure on %s (%s): anchor hits %d, replacement hits %d (each must be 0 or 1)",
					target,
					e.key,
					anchorHits,
					replHits
				)
			)
		end
	end
	return out, applied, skipped, perEdit
end

-- "pending" (no edit applied), "applied" (all edits present), or "partial" (mixed = error).
function QcGuardV81.stateOf(configSrc: string, serverSrc: string): string
	local applied, pending = 0, 0
	for _, e in ipairs(QcGuardV81.Edits) do
		local src = if e.target == "GameConfig" then configSrc else serverSrc
		local a = QcGuardV81.boundaryCount(src, e.anchor)
		local r = QcGuardV81.boundaryCount(src, e.replacement)
		if r == 1 and a <= 1 then
			applied += 1
		elseif a == 1 and r == 0 then
			pending += 1
		else
			return "partial"
		end
	end
	if applied == #QcGuardV81.Edits then
		return "applied"
	end
	if pending == #QcGuardV81.Edits then
		return "pending"
	end
	return "partial"
end

-- ===== Chase model (60 Hz, flat XZ) =====
-- Conservative rule used by every fairness test:
--   * wake = min(GuardianWakeSeconds, WakeChainSeconds): the earliest wake a player can meet
--     (the config path / part-built stand-in). The R15 wake chain is 2.2 s.
--   * carry speed is 12.8 studs/s (WalkSpeed 16 x (1 - 0.20)); no sprint, no slide.
--   * guardian moves straight at its flat speed, same clamp as clampToZone.
--   * overdrive starts GetawaySeconds after chaseStart.
--   * stage 1 give-up: gap >= GiveUpDistance -> guardian returns; chase >= ChaseSeconds -> returns.
--   * catch only when gap <= CatchRadius and not inside dash i-frames (0.3 s from dash start).
--   * player escapes when out of inZone(zone): Z >= gateZ + 0.8, Z <= zMin - 2, or X outside
--     CorridorXMin - 2 .. CorridorXMax + 2.

QcGuardV81.Profiles = {
	before = {
		name = "before",
		wakeDelay = 1,
		speed = 14,
		overdriveBonus = 0.15,
		getawaySeconds = 12,
		catchRadius = 3.5,
		chaseSeconds = nil,
		giveUpDistance = nil,
		safeSpawnRoom = nil,
		dash = QcGuardV81.Live,
	},
	after = {
		name = "after",
		wakeDelay = 1.5,
		speed = 12,
		overdriveBonus = 0.15,
		getawaySeconds = 12,
		catchRadius = 2.5,
		chaseSeconds = 20,
		giveUpDistance = 40,
		safeSpawnRoom = 16,
		dash = QcGuardV81.Live,
	},
}

local function dashSpeedAt(dash: any, t: number): number
	local launchEnd = dash.DashLaunchTime
	local cruiseEnd = launchEnd + dash.DashCruiseTime
	local total = dash.DashDuration
	if t <= 0 or t >= total then
		return 0
	end
	if t < launchEnd then
		return dash.DashLaunchSpeed
	end
	if t < cruiseEnd then
		return dash.DashCruiseSpeed
	end
	local u = (t - cruiseEnd) / dash.DashSlideOutTime
	return dash.DashCruiseSpeed + (dash.DashSlideOutEndSpeed - dash.DashCruiseSpeed) * u
end

-- Distance covered by a dash in [t, t + dt] (numeric integration of the staged profile).
function QcGuardV81.dashStep(dash: any, t: number, dt: number): number
	local steps = 8
	local h = dt / steps
	local sum = 0
	for i = 0, steps - 1 do
		sum += dashSpeedAt(dash, t + (i + 0.5) * h) * h
	end
	return sum
end

-- Total distance of a dash profile (numeric, 10,000 steps).
function QcGuardV81.dashDistance(dash: any): number
	local steps = 10000
	local h = dash.DashDuration / steps
	local sum = 0
	for i = 0, steps - 1 do
		sum += dashSpeedAt(dash, (i + 0.5) * h) * h
	end
	return sum
end

local function inZone(zone: any, x: number, z: number): boolean
	return z <= zone.gateZ + 0.8
		and z >= zone.zMin - 2
		and x >= CORRIDOR_X_MIN - 2
		and x <= CORRIDOR_X_MAX + 2
end
QcGuardV81.inZone = inZone

local function xzDist(ax: number, az: number, bx: number, bz: number): number
	local dx, dz = ax - bx, az - bz
	return math.sqrt(dx * dx + dz * dz)
end
QcGuardV81.xzDist = xzDist

-- Optional overrides: profile (default "before"/"after"), dash (dash profile), wake (wake delay),
-- mode ("nodash" | "dash"), dashAt (seconds after pickup), pickup ("pedestal" | "buried"),
-- route ("top" | "forward"), dt (default 1/60), maxTime (default 120).
function QcGuardV81.simulate(zoneKey: any, route: string, mode: string, opts: any?): any
	local zone = zoneFor(zoneKey)
	if zone == nil then
		error("unknown zone: " .. tostring(zoneKey))
	end
	local o = opts or {}
	local profile = o.profile or QcGuardV81.Profiles.after
	if profile == "before" or profile == "after" then
		profile = QcGuardV81.Profiles[profile]
	end
	local dash = o.dash or profile.dash or QcGuardV81.Live
	local pickup = o.pickup or "pedestal"
	local start = if pickup == "buried" then zone.buried else zone.pedestal
	local wake = if o.wake ~= nil then o.wake else math.min(profile.wakeDelay, QcGuardV81.Live.WakeChainSeconds)
	local dt = o.dt or (1 / 60)
	local maxTime = o.maxTime or 120
	local dashAt = if mode == "dash" then (o.dashAt or 0) else nil
	local reactDelay = o.reactDelay or 0

	local px, pz = start.x, start.z
	local gx, gz = zone.nest.x, zone.nest.z
	local heading = if route == "top" then 1 else -1
	local chaseStart: number? = nil
	local exitCause: string? = nil
	local caughtAt: number? = nil
	local minGap = xzDist(px, pz, gx, gz)
	local gapAtWho: number? = minGap
	local t = 0
	local gapAtEnd = minGap
	local steps = math.floor(maxTime / dt)
	local collect = o.collect
	if collect ~= nil then
		table.insert(collect, { t = 0, px = px, pz = pz, gx = gx, gz = gz, gap = minGap })
	end
	local sampleEvery = 4
	local stepIndex = 0

	for _ = 1, steps do
		stepIndex += 1
		-- 1. Player moves (stands still for reactDelay, then runs; optional dash).
		local speed = 0
		if t >= reactDelay then
			if dashAt ~= nil and t >= dashAt and t < dashAt + dash.DashDuration then
				speed = dashSpeedAt(dash, t - dashAt)
			else
				speed = QcGuardV81.Live.CarrySpeed
			end
		end
		pz += heading * speed * dt
		t += dt
		if not inZone(zone, px, pz) then
			exitCause = "zone"
			gapAtEnd = xzDist(px, pz, gx, gz)
			break
		end
		-- 2. Guardian: sleeps until wake; then chases.
		if t >= wake then
			if chaseStart == nil then
				chaseStart = t
			end
			local elapsed = t - chaseStart
			local gSpeed = profile.speed
			if elapsed >= profile.getawaySeconds then
				gSpeed = profile.speed * (1 + profile.overdriveBonus)
			end
			local dx, dz = px - gx, pz - gz
			local gap = math.sqrt(dx * dx + dz * dz)
			local step = gSpeed * dt
			if gap <= step then
				gx, gz = px, pz
			else
				gx += dx / gap * step
				gz += dz / gap * step
			end
			-- Same clamp as clampToZone.
			gx = math.clamp(gx, CORRIDOR_X_MIN + 2, CORRIDOR_X_MAX)
			gz = math.clamp(gz, zone.zMin + 2, zone.gateZ + 2)
			local gapAfter = xzDist(px, pz, gx, gz)
			if gapAfter < minGap then
				minGap = gapAfter
				gapAtWho = if t >= wake then gapAfter else minGap
			end
			-- Give-up rules (stage 1 after profile only).
			if profile.chaseSeconds ~= nil and elapsed >= profile.chaseSeconds then
				exitCause = "chase"
				gapAtEnd = gapAfter
				break
			end
			if profile.giveUpDistance ~= nil and gapAfter >= profile.giveUpDistance then
				exitCause = "giveup"
				gapAtEnd = gapAfter
				break
			end
			-- Catch rule.
			local dashing = dashAt ~= nil and t >= dashAt and t < dashAt + dash.DashIFrames
			if gapAfter <= profile.catchRadius and not dashing then
				caughtAt = t
				gapAtEnd = gapAfter
				if collect ~= nil then
					table.insert(collect, { t = t, px = px, pz = pz, gx = gx, gz = gz, gap = gapAfter, caught = true })
				end
				break
			end
		end
		if collect ~= nil and stepIndex % sampleEvery == 0 then
			table.insert(collect, { t = t, px = px, pz = pz, gx = gx, gz = gz, gap = xzDist(px, pz, gx, gz) })
		end
	end

	local escaped = caughtAt == nil
	return {
		zone = zone.zone,
		gid = zone.gid,
		route = route,
		pickup = pickup,
		mode = mode,
		dashAt = dashAt,
		escaped = escaped,
		caught = caughtAt ~= nil,
		catchTime = caughtAt,
		exitTime = if escaped then t else nil,
		exitCause = exitCause,
		minGap = minGap,
		gapAtExit = gapAtEnd,
		wakeTime = wake,
		dashDistance = QcGuardV81.dashDistance(dash),
	}
end

-- Best (latest) time a player can still start a dash away and escape, all zones, both pickups,
-- both routes. Used by the "a player who dashes away always escapes" test.
function QcGuardV81.dashEscapeSweep(profile: any, dash: any): { any }
	local rows: { any } = {}
	for _, zone in ipairs(QcGuardV81.Zones) do
		for _, pickup in ipairs({ "pedestal", "buried" }) do
			for _, route in ipairs({ "top", "forward" }) do
				for _, at in ipairs({ 0, 0.5, 1.0, 1.5, 2.2, 3.0, 5.0, 8.0 }) do
					local r = QcGuardV81.simulate(zone.zone, route, "dash", {
						profile = profile,
						dash = dash,
						pickup = pickup,
						dashAt = at,
					})
					table.insert(rows, r)
				end
			end
		end
	end
	return rows
end

-- Full fairness table: every zone, both pickups, both routes, no dash and dash at 0 s.
function QcGuardV81.fairnessTable(profile: any, dash: any?): { any }
	local rows: { any } = {}
	for _, zone in ipairs(QcGuardV81.Zones) do
		for _, pickup in ipairs({ "pedestal", "buried" }) do
			for _, route in ipairs({ "top", "forward" }) do
				local noDash = QcGuardV81.simulate(zone.zone, route, "nodash", { profile = profile, pickup = pickup })
				local withDash = QcGuardV81.simulate(zone.zone, route, "dash", {
					profile = profile,
					dash = dash,
					pickup = pickup,
					dashAt = 0,
				})
				table.insert(rows, { noDash = noDash, withDash = withDash })
			end
		end
	end
	return rows
end

-- A no-dash line of escape counts as fair when the player is never caught and clears the zone
-- with at least FairGap studs (or the guardian has given up).
QcGuardV81.FairGapStuds = 8
QcGuardV81.FairMarginSeconds = 2

-- Latest reaction delay (seconds) a no-dash player can lose at the pickup and still escape
-- on this route, scanned in 0.05 s steps up to 5 s. -1 when even 0 s is caught.
function QcGuardV81.latestSafeReaction(zoneKey: any, pickup: string, route: string, profile: any, dash: any?): number
	local best = -1
	local d = 0
	while d <= 5.0001 do
		local r = QcGuardV81.simulate(zoneKey, route, "nodash", {
			profile = profile,
			dash = dash,
			pickup = pickup,
			reactDelay = d,
			maxTime = 30,
		})
		local fair = r.escaped and (r.exitCause == "giveup" or r.gapAtExit >= QcGuardV81.FairGapStuds)
		if fair then
			best = d
		else
			break
		end
		d += 0.05
	end
	return best
end

-- ===== Reading at 20 and 60 studs =====
-- Vertical FOV 70 (Roblox default), 390 x 844 phone viewport, 390 px wide.
local FOV_DEG = 70
local VIEW_H = 844
local VIEW_W = 390

-- On-screen height in pixels of an object `heightStuds` tall at `distance` studs.
function QcGuardV81.pixelHeight(heightStuds: number, distance: number, fovDeg: number?, viewH: number?): number
	local fov = math.rad(fovDeg or FOV_DEG)
	local h = viewH or VIEW_H
	local angle = 2 * math.atan(heightStuds / (2 * distance))
	return h * (angle / fov)
end

-- Screen width in pixels that one world stud spans at `distance` studs.
function QcGuardV81.pixelPerStud(distance: number, fovDeg: number?, viewH: number?): number
	return QcGuardV81.pixelHeight(1, distance, fovDeg, viewH)
end

function QcGuardV81.hexToRgb(hex: string): (number, number, number)
	local h = string.upper(hex)
	if string.sub(h, 1, 1) == "#" then
		h = string.sub(h, 2)
	end
	local r = tonumber(string.sub(h, 1, 2), 16) or 0
	local g = tonumber(string.sub(h, 3, 4), 16) or 0
	local b = tonumber(string.sub(h, 5, 6), 16) or 0
	return r / 255, g / 255, b / 255
end

local function channelLum(c: number): number
	if c <= 0.03928 then
		return c / 12.92
	end
	return ((c + 0.055) / 1.055) ^ 2.4
end

function QcGuardV81.luminance(hex: string): number
	local r, g, b = QcGuardV81.hexToRgb(hex)
	return 0.2126 * channelLum(r) + 0.7152 * channelLum(g) + 0.0722 * channelLum(b)
end

-- WCAG 2.1 contrast ratio between two hex colours (1 = none, 21 = black on white).
function QcGuardV81.contrast(hexA: string, hexB: string): number
	local la, lb = QcGuardV81.luminance(hexA), QcGuardV81.luminance(hexB)
	local hi, lo = math.max(la, lb), math.min(la, lb)
	return (hi + 0.05) / (lo + 0.05)
end

-- ===== Stage 2 look and read (plan + model files + upload list only) =====
QcGuardV81.Stage2 = {
	Eye = { name = "Acc_Head_Eye", host = "Head", tris = 16, sizeStuds = { 0.9, 1.3, 0.55 }, offset = { 0, 10.5, -1.78 }, material = "Neon", colour = "#FFF4D6" },
	Ring = { name = "Acc_Ground_Ring", host = "LowerTorso", tris = 64, sizeStuds = { 11.0, 0.08, 11.0 }, offset = { 0, 0.12, 0 }, material = "Neon", colour = "#FFF4D6" },
	BodyTris = 192,
	BodyParts = 16,
	AccessoryBudget = 3000,
	--
	-- Per guardian: the two new accessories (+80 tris) and the accessory mesh that gives the
	-- triangles back (polycut re-budget, same look, no body change). After total must be <= 3000.
	Reclaim = {
		g1 = { mesh = "Acc_UpperTorso_Look", before = 550, after = 470 },
		g2 = { mesh = "Acc_UpperTorso_Look", before = 766, after = 676 },
		g3 = { mesh = "Acc_Head_Look", before = 476, after = 390 },
		g4 = { mesh = "Acc_UpperTorso_Extras", before = 554, after = 480 },
		g5 = { mesh = "Acc_UpperTorso_Look", before = 514, after = 432 },
		g6 = { mesh = "Acc_UpperTorso_Look", before = 644, after = 560 },
	},
	--
	-- Colour role per guardian: the locked zone accent stays on the body; the new eye core and
	-- ring inner edge use a pale warm white so low-contrast accents (p4 violet, p1 on warm sky)
	-- still read at 60 studs. The ring outer band uses the zone accent.
	Read = {
		g1 = { eye = "#FFF4D6", ringBand = "#FF8A2B", ringEdge = "#FFF4D6" },
		g2 = { eye = "#EAFBFF", ringBand = "#00D4FF", ringEdge = "#FFF4D6" },
		g3 = { eye = "#F6FFDB", ringBand = "#C8F53A", ringEdge = "#FFF4D6" },
		g4 = { eye = "#F3ECFF", ringBand = "#8B66FF", ringEdge = "#FFF4D6" },
		g5 = { eye = "#E8FFFA", ringBand = "#14C7B0", ringEdge = "#FFF4D6" },
		g6 = { eye = "#FFE8EA", ringBand = "#F0384B", ringEdge = "#FFF4D6" },
	},
}

-- After-triangle totals for one guardian after stage 2.
function QcGuardV81.stage2Totals(gid: string): any
	local zone = zoneFor(gid)
	local rec = QcGuardV81.Stage2.Reclaim[gid]
	if zone == nil or rec == nil then
		error("unknown guardian: " .. tostring(gid))
	end
	local added = QcGuardV81.Stage2.Eye.tris + QcGuardV81.Stage2.Ring.tris
	local beforeTotal = zone.accessoryTriangles
	local reclaimed = rec.before - rec.after
	local afterTotal = beforeTotal - reclaimed + added
	return {
		gid = gid,
		beforeTotal = beforeTotal,
		reclaimed = reclaimed,
		added = added,
		afterTotal = afterTotal,
		headroom = QcGuardV81.Stage2.AccessoryBudget - afterTotal,
		bodyTriangles = zone.bodyTriangles,
	}
end

-- ===== Stage 3 plan (plan only, costed) =====
-- Cost unit: Robux (always 0), new part instances, new audio ids, new asset uploads, estimated
-- minutes of publisher work. Memory is the AudioLogic decoded estimate at 21 kB per 1 s mono.
QcGuardV81.Stage3Plan = {
	-- A. Nest placement: move each nest to the far side of the corridor from the pedestal,
	-- 6 studs deeper than the pedestal, with the ring painted in the zone accent.
	Nests = {
		{ zone = 1, before = { x = -161.5, z = 358 }, after = { x = -161.5, z = 350 }, parts = 0, paddles = 0, note = "8 studs from the gate today; move 8 studs deeper so the nest is not in the exit lane." },
		{ zone = 2, before = { x = -161.5, z = 158 }, after = { x = -161.5, z = 150 }, parts = 0, paddles = 0, note = "same -8 studs offset." },
		{ zone = 3, before = { x = -161.5, z = -42 }, after = { x = -161.5, z = -50 }, parts = 0, paddles = 0, note = "same -8 studs offset." },
		{ zone = 4, before = { x = -161.5, z = -242 }, after = { x = -161.5, z = -250 }, parts = 0, paddles = 0, note = "same -8 studs offset." },
		{ zone = 5, before = { x = -161.5, z = -442 }, after = { x = -161.5, z = -450 }, parts = 0, paddles = 0, note = "same -8 studs offset." },
		{ zone = 6, before = { x = -161.5, z = -642 }, after = { x = -161.5, z = -650 }, parts = 0, paddles = 0, note = "same -8 studs offset." },
	},
	-- B. Spawn points: one respawn pad per zone gate landing (same X as the gate, 12 studs
	-- inside the zone on the safe side) is NOT recommended (it would spawn players next to the
	-- nest); the recommended option is 6 safe-side pads in the yard at Z 386..404, 16 studs of
	-- spawn room each, so a caught player respawns near the gate they came from.
	Spawns = {
		optionA = { name = "Keep one spawn", pads = 0, parts = 0, cost = "0 Robux, 0 parts" },
		optionB = {
			name = "Six safe-side respawn pads",
			pads = 6,
			parts = 12,
			positions = {
				{ x = -213.5, z = 388 },
				{ x = -153.5, z = 388 },
				{ x = -213.5, z = 396 },
				{ x = -153.5, z = 396 },
				{ x = -213.5, z = 404 },
				{ x = -153.5, z = 404 },
			},
			cost = "0 Robux, 12 parts, 0 uploads",
		},
	},
	-- C. Audio: reuse existing Approved ids; the only new work is a second alarm variant so the
	-- give-up and the overdrive do not share one sound.
	Audio = {
		reuse = {
			{ cue = "guardian_alarm", id = "rbxassetid://135109421614413", when = "wake", cost = 0 },
			{ cue = "guardian_growl", id = "rbxassetid://115947976559526", when = "wake + overdrive", cost = 0 },
			{ cue = "whoosh", id = "rbxassetid://114293279859922", when = "chase start", cost = 0 },
			{ cue = "card_lost", id = "rbxassetid://82976269865078", when = "catch", cost = 0 },
		},
		newCues = {
			{ cue = "guardian_giveup", when = "give-up distance or chase length", uploads = 1, seconds = 0.8, bytes = 17000, robux = 0 },
			{ cue = "guardian_overdrive", when = "overdrive start at 12 s", uploads = 1, seconds = 0.9, bytes = 19000, robux = 0 },
		},
	},
}

-- Stage 3 cost roll-up for the three owner choices.
function QcGuardV81.stage3Cost(option: string): any
	local plan = QcGuardV81.Stage3Plan
	local parts, uploads, robux = 0, 0, 0
	local nestParts = 0
	for _, n in ipairs(plan.Nests) do
		nestParts += n.parts
	end
	parts += nestParts
	if option == "B" then
		parts += plan.Spawns.optionB.parts
	end
	uploads += #plan.Audio.newCues
	for _, c in ipairs(plan.Audio.newCues) do
		robux += c.robux
	end
	return { option = option, parts = parts, uploads = uploads, robux = robux, nestParts = nestParts }
end

return QcGuardV81
