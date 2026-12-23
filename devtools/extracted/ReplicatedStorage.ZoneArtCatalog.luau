--!strict
-- ZoneArtCatalog: pure placement data for the six zone landmarks and the 27 zone props.
-- No Roblox APIs, so the Lune tests load it straight from ServerStorage/ReplicatedStorage.
-- Ids come from landmarks/asset_ids.json and zoneprops/asset_ids.json (creator group 5809182).
-- Origin convention for every model: ground centre (y = 0 is the floor), front faces -Z.
-- World facts from the map revamp: lane centre X = -183.5, lane floor top Y = 16.2,
-- gate Z per zone = GameConfig.GateZ, base yard floor top Y = 16.1, safe strip top Y = 16.45.

export type Placement = {
	key: string,
	kind: string,
	zone: number,
	assetId: string,
	x: number,
	y: number,
	z: number,
	yaw: number,
	width: number,
	depth: number,
	glowParts: { string },
	text: string?,
	panel: boolean,
	portal: boolean,
}

local ZoneArtCatalog = {}

ZoneArtCatalog.GroupId = 5809182
ZoneArtCatalog.CenterX = -183.5
ZoneArtCatalog.LaneY = 16.2
ZoneArtCatalog.BaseFloorY = 16.1
ZoneArtCatalog.BaseTopY = 16.45
ZoneArtCatalog.RoadHalfWidth = 17.0
ZoneArtCatalog.LandmarkZOffset = -146
ZoneArtCatalog.LandmarkClearance = 8.0
ZoneArtCatalog.BaseEntranceZ = 380
ZoneArtCatalog.GateZ = { 366, 166, -34, -234, -434, -634 }

-- Plain-text zone titles, same list as GameConfig.ZoneTitles (tested together).
ZoneArtCatalog.ZoneTitles = {
	"The Sound of Your Heart",
	"Lookism",
	"Wind Breaker",
	"Noblesse",
	"Tower of God",
	"Solo Leveling",
}

local propIds: { [string]: string } = {
	zone_sign_p1 = "87996521810701",
	zone_sign_p2 = "135599413250339",
	zone_sign_p3 = "124101530627905",
	zone_sign_p4 = "84273237784199",
	zone_sign_p5 = "124042749764882",
	zone_sign_p6 = "102989673587494",
	bench_p1 = "102934681286728",
	bench_p2 = "71517287055477",
	bench_p3 = "126192386862533",
	bench_p4 = "118519214743867",
	bench_p5 = "82099462964594",
	bench_p6 = "94400793788109",
	bin_p1 = "72796864796803",
	bin_p2 = "101710184656591",
	bin_p3 = "114866339013203",
	bin_p4 = "86130906752091",
	bin_p5 = "89740922710747",
	bin_p6 = "87677655036601",
	planter_p1 = "138140676824101",
	planter_p2 = "113453946179129",
	planter_p3 = "78280016231078",
	planter_p4 = "70455477503109",
	planter_p5 = "95840142474944",
	planter_p6 = "118413230411404",
	market_crate_stack = "105657806820820",
	market_sandwich_board = "73947036756658",
	safe_zone_emblem = "123828245676991",
}

local zoneGlow: { [string]: { string } } = {
	sign = { "AccentStripTop", "AccentStrip_L", "AccentStrip_R" },
	bench = { "BenchAccent_Seat", "BenchAccent_Back" },
	bin = { "BinAccent" },
	planter = { "PlanterAccent" },
	crate = {},
	board = { "AccentStripTop", "AccentStripBase" },
	emblem = { "EmblemGlow" },
}

ZoneArtCatalog.PropIds = propIds
ZoneArtCatalog.ZoneGlow = zoneGlow

-- Six zone landmarks at the far end of each lane, front toward the gate (+Z, yaw 180).
ZoneArtCatalog.Landmarks = {
	{
		key = "landmark_p1",
		zone = 1,
		name = "Newsstand Kiosk Tower",
		assetId = "74579586848269",
		width = 15.0,
		depth = 8.48,
		glowParts = { "SignGlow", "TowerGlow" },
	},
	{
		key = "landmark_p2",
		zone = 2,
		name = "Lookism High School Gate",
		assetId = "91945434811527",
		width = 16.4,
		depth = 8.0,
		glowParts = { "SignGlow", "PillarGlow" },
	},
	{
		key = "landmark_p3",
		zone = 3,
		name = "Wind Breaker Courier Sign",
		assetId = "79787987170370",
		width = 13.0,
		depth = 5.31,
		glowParts = { "SignGlow", "PadGlow", "PostGlow", "VaneGlow" },
	},
	{
		key = "landmark_p4",
		zone = 4,
		name = "Noblesse Dark Fountain",
		assetId = "133109504664026",
		width = 16.0,
		depth = 9.4,
		glowParts = { "FinialGem", "CrestGem", "BrazierFlame_L", "BrazierFlame_R", "BasinGlow" },
	},
	{
		key = "landmark_p5",
		zone = 5,
		name = "Tower of God Tower Base",
		assetId = "84610363518297",
		width = 16.0,
		depth = 8.4,
		glowParts = { "TopCrystal", "ArchRunes", "TowerRunes", "CrownGlow" },
	},
	{
		key = "landmark_p6",
		zone = 6,
		name = "Solo Leveling Shadow Gate",
		assetId = "92331348206135",
		width = 16.18,
		depth = 7.6,
		glowParts = { "PortalGlow", "PillarGlow_L", "PillarGlow_R", "ArchGlow", "BaseGlow" },
	},
}

-- World-space clearance helper between two axis-aligned footprints (yaw 0 or 90/180 only).
local function footprint(px: number, pz: number, width: number, depth: number, yaw: number)
	local turned = math.abs(math.floor(yaw / 90 + 0.5)) % 2 == 1
	local w = if turned then depth else width
	local d = if turned then width else depth
	return { x1 = px - w / 2, x2 = px + w / 2, z1 = pz - d / 2, z2 = pz + d / 2, w = w, d = d }
end

local function gapBetween(
	a: { x1: number, x2: number, z1: number, z2: number },
	b: { x1: number, x2: number, z1: number, z2: number }
): number
	local dx = math.max(a.x1 - b.x2, b.x1 - a.x2, 0)
	local dz = math.max(a.z1 - b.z2, b.z1 - a.z2, 0)
	return math.max(dx, dz)
end

ZoneArtCatalog.footprint = footprint
ZoneArtCatalog.gapBetween = gapBetween

-- Every world placement: six landmarks, six zone signs, six bins, six benches, six planters,
-- the market crate stack and sandwich board, and the safe zone emblem (33 models in all).
function ZoneArtCatalog.placements(): { Placement }
	local list: { Placement } = {}
	for zone = 1, 6 do
		local gz = ZoneArtCatalog.GateZ[zone]
		local landmark = ZoneArtCatalog.Landmarks[zone]
		table.insert(list, {
			key = landmark.key,
			kind = "landmark",
			zone = zone,
			assetId = landmark.assetId,
			x = ZoneArtCatalog.CenterX,
			y = ZoneArtCatalog.LaneY + 0.02,
			z = gz + ZoneArtCatalog.LandmarkZOffset,
			yaw = 180,
			width = landmark.width,
			depth = landmark.depth,
			glowParts = landmark.glowParts :: { string },
			text = nil,
			panel = false,
			portal = zone == 6,
		})
		table.insert(list, {
			key = "zone_sign_p" .. zone,
			kind = "zone_sign",
			zone = zone,
			assetId = ZoneArtCatalog.PropIds["zone_sign_p" .. zone],
			-- Lane edge on the left of the road, just inside the lane entry, title face toward the gate (+Z).
			x = ZoneArtCatalog.CenterX - 21.5,
			y = ZoneArtCatalog.LaneY,
			z = gz - 8,
			yaw = 180,
			width = 4.4,
			depth = 1.36,
			glowParts = zoneGlow.sign :: { string },
			text = ZoneArtCatalog.ZoneTitles[zone],
			panel = true,
			portal = false,
		})
		table.insert(list, {
			key = "bin_p" .. zone,
			kind = "bin",
			zone = zone,
			assetId = ZoneArtCatalog.PropIds["bin_p" .. zone],
			x = ZoneArtCatalog.CenterX - 40.5,
			y = ZoneArtCatalog.LaneY,
			z = gz - 42,
			yaw = 0,
			width = 1.42,
			depth = 1.42,
			glowParts = zoneGlow.bin :: { string },
			text = nil,
			panel = false,
			portal = false,
		})
		table.insert(list, {
			key = "bench_p" .. zone,
			kind = "bench",
			zone = zone,
			assetId = ZoneArtCatalog.PropIds["bench_p" .. zone],
			-- Right lane edge, seat front faces the road (-X).
			x = ZoneArtCatalog.CenterX + 43.5,
			y = ZoneArtCatalog.LaneY,
			z = gz - 52,
			yaw = 90,
			width = 3.6,
			depth = 1.33,
			glowParts = zoneGlow.bench :: { string },
			text = nil,
			panel = false,
			portal = false,
		})
		table.insert(list, {
			key = "planter_p" .. zone,
			kind = "planter",
			zone = zone,
			assetId = ZoneArtCatalog.PropIds["planter_p" .. zone],
			x = ZoneArtCatalog.CenterX + 43.5,
			y = ZoneArtCatalog.LaneY,
			z = gz - 150,
			yaw = 0,
			width = 2.44,
			depth = 2.44,
			glowParts = zoneGlow.planter :: { string },
			text = nil,
			panel = false,
			portal = false,
		})
	end
	table.insert(list, {
		key = "market_crate_stack",
		kind = "crate",
		zone = 0,
		assetId = propIds.market_crate_stack,
		x = -113,
		y = ZoneArtCatalog.BaseFloorY,
		z = 468,
		yaw = 0,
		width = 2.46,
		depth = 2.43,
		glowParts = zoneGlow.crate :: { string },
		text = nil,
		panel = false,
		portal = false,
	})
	table.insert(list, {
		key = "market_sandwich_board",
		kind = "board",
		zone = 0,
		assetId = propIds.market_sandwich_board,
		x = -128,
		y = ZoneArtCatalog.BaseFloorY,
		z = 468,
		-- Panel faces the market lane walkway (+Z).
		yaw = 180,
		width = 3.14,
		depth = 2.47,
		glowParts = zoneGlow.board :: { string },
		text = "MARKET\nMANHWA STALLS\nFREE PACKS",
		panel = true,
		portal = false,
	})
	table.insert(list, {
		key = "safe_zone_emblem",
		kind = "emblem",
		zone = 0,
		assetId = propIds.safe_zone_emblem,
		-- Base entrance at SafeZoneZ = 380, shield top edge (-Z) toward gate 1.
		x = ZoneArtCatalog.CenterX,
		y = ZoneArtCatalog.BaseTopY,
		z = ZoneArtCatalog.BaseEntranceZ + 5.37,
		yaw = 0,
		width = 10.0,
		depth = 10.743,
		glowParts = zoneGlow.emblem :: { string },
		text = nil,
		panel = false,
		portal = false,
	})
	return list
end

function ZoneArtCatalog.placementsOfKind(kind: string): { Placement }
	local out: { Placement } = {}
	for _, entry in ipairs(ZoneArtCatalog.placements()) do
		if entry.kind == kind then
			table.insert(out, entry)
		end
	end
	return out
end

function ZoneArtCatalog.find(key: string): Placement?
	for _, entry in ipairs(ZoneArtCatalog.placements()) do
		if entry.key == key then
			return entry
		end
	end
	return nil
end

-- Lane road band (the walking path) for a zone: x in center +/- RoadHalfWidth, z in gateZ-188..gateZ+10.
function ZoneArtCatalog.roadFootprint(zone: number)
	local gz = ZoneArtCatalog.GateZ[zone] or 0
	return {
		x1 = ZoneArtCatalog.CenterX - ZoneArtCatalog.RoadHalfWidth,
		x2 = ZoneArtCatalog.CenterX + ZoneArtCatalog.RoadHalfWidth,
		z1 = gz - 188,
		z2 = gz + 10,
	}
end

-- Guardian nest spot and buried pack spot for a zone (match HatchServer / GameServer anchors).
function ZoneArtCatalog.nestPoint(zone: number)
	local gz = ZoneArtCatalog.GateZ[zone] or 0
	return { x = ZoneArtCatalog.CenterX + 22, z = gz - 8 }
end

function ZoneArtCatalog.packPoint(zone: number)
	local gz = ZoneArtCatalog.GateZ[zone] or 0
	return { x = -175.5, z = gz - 21 }
end

-- Face direction of a yaw as a unit vector on X/Z (front is -Z at yaw 0).
function ZoneArtCatalog.frontVector(yaw: number)
	local r = math.rad(yaw)
	return { x = -math.sin(r), z = -math.cos(r) }
end

-- Collection key for each placement kind (zone art folder grouping).
function ZoneArtCatalog.folderName(entry: Placement): string
	if entry.kind == "landmark" then
		return "Landmarks"
	elseif entry.kind == "zone_sign" or entry.kind == "bin" or entry.kind == "bench" or entry.kind == "planter" then
		return "ZoneProps"
	end
	return "BaseProps"
end

return ZoneArtCatalog
