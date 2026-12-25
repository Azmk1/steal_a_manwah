--!strict
-- QcTerrainV81: pure data, fault list, stage 1 edit model and validators for the
-- Ground and Terrain QC pass (V81, design and tooling only). No Roblox APIs, so the Lune
-- tests, the apply script, the check script and the render export all load this exact file.
--
-- Nothing here edits Place1.rbxl. GameConfig.Version is never changed (no release bump).
-- Stage 1 (built as part-property edits, 0 parts added, 0 parts removed):
--   seam gaps closed, curb-road gap closed, path to full lane length, border lines
--   re-centred on the seam, nest and plot hardware grounded, plot pads widened under the
--   fence posts, p5 octagon wall moved off the path, and whole-tile textures everywhere.
-- Stage 2 (look and read plan, pinned by numbers only): colour banding, curb glow width,
--   curb collision, plot path look.
-- Stage 3 (plan only): lane rebuild and extra plot paths, costed.
--
-- Pass marker: Workspace.MapAdditions attribute QcTerrainV81 = "V81-QC".

local QcTerrainV81: any = {}

QcTerrainV81.PassName = "Ground and terrain QC pass (V81)"
QcTerrainV81.MarkerParent = "MapAdditions"
QcTerrainV81.Marker = "QcTerrainV81"
QcTerrainV81.MarkerValue = "V81-QC"

QcTerrainV81.CX = -183.5
QcTerrainV81.GateZ = { 366, 166, -34, -234, -434, -634 }
QcTerrainV81.LaneHalf = 81 -- base width 162
QcTerrainV81.RoadHalf = 17 -- road width 34
QcTerrainV81.PathHalf = 3 -- path width 6
QcTerrainV81.BorderWidth = 2.4
QcTerrainV81.PaveGridX0 = -312
QcTerrainV81.PaveGridZ0 = 376
QcTerrainV81.PaveTile = 16
QcTerrainV81.CurbTileV = 190 / 24
QcTerrainV81.PlotPads = { -200, -152, -104, -56, -8 }

-- ===== THE FAULT LIST (read from Place1.rbxl 0.89.0, 2,071 Workspace parts) =====
-- Every fault names the zone and the stud position. Count = parts or strips. Stage = QC stage
-- in docs/QC_TERRAIN_V81.md that fixes it (1 = stage 1 built here, 2 = stage 2 plan).
QcTerrainV81.Faults = {
	{
		id = "G1",
		title = "Lane seam gap: base, road and canyon walls stop 2 to 4 studs short at every zone seam",
		stage = 1,
		severity = "high",
		count = 5,
		where = "seams at z 176..178 (p1/p2), -24..-22 (p2/p3), -224..-222 (p3/p4), -424..-422 (p4/p5), -624..-622 (p5/p6), x -264.5..-102.5",
		detail = "p1 base spans z 178..376 and p2 base spans -22..176: a 162 x 2 stud hole across the whole lane at each of 5 seams (road 34 x 2). Canyon panels stop 4 studs short (gap 175..179 ...). The two border strips sit 5.2 studs apart, framing the hole.",
	},
	{
		id = "G2",
		title = "Curb inner face sits 0.05 studs outside the road edge on both sides of every zone",
		stage = 1,
		severity = "medium",
		count = 12,
		where = "x -200.55 and -166.45 (curbs at -201.10 and -165.90), z gate -184 .. gate +6, all 6 zones",
		detail = "0.05stud gap strip 190 studs long exposes the base 0.02 studs below the road top (16.20 vs 16.22). It is 0.5 px at 60 studs and 1.5 px at 20 studs, a shimmer line.",
	},
	{
		id = "G3",
		title = "Partial texture tiles at part ends (base, road, curb)",
		stage = 1,
		severity = "medium",
		count = 24,
		where = "6 bases (10.125 x 12.375 tiles of 16), 6 roads (2 x 11.647 tiles of 17), 12 curbs (1 x 23.75 tiles of 8), all 6 zones",
		detail = "The last tile is cut mid-pattern at the seams and ends: slab joints, road cracks and curb stone blocks stop halfway.",
	},
	{
		id = "G4",
		title = "Signature path stops 22 studs short of the far seam and 30 studs short of the gate end",
		stage = 1,
		severity = "medium",
		count = 6,
		where = "Ground_pN_Path 6 x 0.05 x 140, z gate -166 .. gate -26, x -186.5 .. -180.5 (p1 z 200..340 .. p6 -800..-660)",
		detail = "Blunt path ends in mid-road. After the lane seam fix the path must run seam to seam (6 x 200, z gate -190 .. gate +10).",
	},
	{
		id = "G5",
		title = "Guardian nest disc floats 0.02 and 8 ring segments float 0.05 above the lane base",
		stage = 1,
		severity = "medium",
		count = 54,
		where = "disc (-161.5, 16.25, gate - 8), rings y 16.28 radius 4.4 around it, all 6 zones (p1 z 358 .. p6 z -642)",
		detail = "Base top is 16.20; disc bottom is 16.22, ring bottom is 16.25. A shadow gap shows under the nest at 20 studs.",
	},
	{
		id = "G6",
		title = "Plot fence posts, caps, pedestal and gate arch float 0.05 above the pad and straddle the pad edge",
		stage = 1,
		severity = "medium",
		count = 160,
		where = "Plot1..5 (cx -200,-152,-104,-56,-8): FencePost_1..15, FenceCap_1..15, Pedestal, PlotGate_n_ArchBeam; pad top 16.60, part bottom 16.65",
		detail = "45 x 45 pad 40 x 40: posts at cx +- 20 and z 685 sit half outside the pad over the lawn (16.10) or doormat (16.16), 0.44 to 0.50 above it. Gate posts z 684.35..685.65.",
	},
	{
		id = "G7",
		title = "p5 octagon pavilion wall blocks the centre path",
		stage = 1,
		severity = "high",
		count = 4,
		where = "ZoneDeco_p5 RunWall_8, RunWallCap_8, RunWallGlow_8_1, RunWallGlow_8_-1 at (-183.5, 16.20..28.70, -608.0), wall x -191..-176, 11 studs tall",
		detail = "The 6-stud path (x -186.5..-180.5) runs straight into a 15-stud-wide 11-high wall at z -608; the route dead-ends inside the pavilion and must detour.",
	},
	{
		id = "G8",
		title = "Yard floor, safe band and avenue runner cut tiles",
		stage = 1,
		severity = "low",
		count = 3,
		where = "YardFloor 656 x 392 (20.5 x 12.25 tiles of 32), SafeBorder 656 x 10 (27.333 x 1 tiles of 24), AvenueRunner 4.2 x 208 (1 x 8.667 tiles of 24)",
		detail = "Lawn, safe band chevrons and avenue runner stop mid-tile at the east edge (x 148) and at the avenue end (z 645). PlotDoormat checked: 17 x 5.4 with u 17, v 5.4 = 1 x 1 stud square tiles, no stretch, no edit needed.",
	},
	{
		id = "G9",
		title = "Hub pavement: 16 Pave parts cut tiles at their edges and their 16-stud grids do not line up at the seams",
		stage = 2,
		severity = "medium",
		count = 16,
		where = "Yard.Paths.Pave* (spawn plaza, safe link, avenue, plot lane, market lane, service plaza, craft pad, sell pad, board pad, west end/path, grade links, garden south, craft east/south)",
		detail = "Residual tiles: e.g. PaveAvenue 35 x 210 = 2.188 x 13.125 tiles, PavePlotLane 290 x 25.5 = 18.125 x 1.594, PaveServicePlaza 88 x 80 = 5.5 x 5.0. World phase: PaveAvenue grid starts at x -201, out of phase with PaveSpawnPlaza; same at z 646 (avenue to plot lane) and x 16 (plot lane to service plaza). Deferred from stage 1: OffsetStudsU/V is a default-0 property, and setting it then restoring 0 leaves it serialised explicitly, which breaks the byte-identical rollback.",
	},
	{
		id = "G10",
		title = "Colour banding: road and base albedo contrast is 1.12 to 1.20 in every zone; p4 path is 1.09 against its road",
		stage = 2,
		severity = "medium",
		count = 12,
		where = "zone lanes p1..p6: Base vs Road (p1 1.17, p2 1.19, p3 1.19, p4 1.20, p5 1.19, p6 1.12), p4 Road vs Path 1.09; Base vs Curb 1.39 to 1.52",
		detail = "Albedo contrast (WCAG ratio). Under the p4 night (exposure 0.32) and p6 crimson night (exposure 0.38) lighting the road edge and centre path band merge into one flat strip at 60 studs.",
	},
	{
		id = "G11",
		title = "Phone readability at 60 studs on 390 x 844: curb glow is 2.2 px wide",
		stage = 2,
		severity = "low",
		count = 12,
		where = "Ground_pN_CurbGlowL/R 0.22 stud wide on both curbs of all 6 zones (at 20 studs 6.6 px, at 60 studs 2.2 px; 602.7 / distance px per stud)",
		detail = "Below 3 px the 0.22-stud Neon line aliases and flickers while running. Path 6 studs = 60 px and border 2.4 studs = 24 px at 60 studs read fine; drain 2.8 x 1.4 = 28 x 14 px, puddle 5.6 = 56 px.",
	},
	{
		id = "G12",
		title = "Curbs do not collide: a 0.42-stud stone block is walked through",
		stage = 2,
		severity = "low",
		count = 12,
		where = "Ground_pN_CurbL/R, top 16.42, CanCollide = false, all 6 zones",
		detail = "Feet and camera pass through the stone edge. 0.42 studs is far below the 2.4-stud step-up, so CanCollide = true is safe but needs a walk check in Studio.",
	},
	{
		id = "G13",
		title = "Plot paths and dividers are untextured bright beige and 0.01 studs out of plane",
		stage = 2,
		severity = "low",
		count = 9,
		where = "SectionsV78 PlotRow PlotPath_1..5 top 16.16 and DividerPath_1..4 top 16.17, colour #C8BEAA, between navy paves (#3D4E78) and cream pads",
		detail = "Only untextured ground left in the yard; dividers 2.4 studs wide read as thin bright stripes between pads. Divider top is 0.01 above the lane pave and 0.07 above the lawn.",
	},
}

-- Stage 1 cost, counted against docs/PERF_HEADROOM_V81.md (cap 3,000 parts and 3,000 proxies).
QcTerrainV81.Budget = {
	baselineWorkspaceParts = 2071,
	baselinePartsTotal = 2964,
	baselineProxies = 2975, -- measured by PlaceV81.budget(place, 893); perf brief says 2,982, see docs/QC_TERRAIN_V81.md
	runtimeParts = 893,
	cap = 3000,
	freedByPerfV81 = 163,
	stage1PartsDelta = 0,
	stage1ProxiesDelta = 0,
	stage2PartsDelta = 0,
	stage2ProxiesDelta = 9,
}

-- Stage 2 plan: look and read (numbers only, applied by the publisher later).
QcTerrainV81.Stage2Plan = {
	{
		id = "G9",
		what = "Pave world grid: move the 16 Pave parts' textures onto one 16-stud world grid (PaveGridX0 -312, PaveGridZ0 376) with OffsetStudsU/V (32 edits, 0 parts). Needs padded textures or a rollback that allows explicit default offsets; alternatively split the 16 Paves into whole-tile parts (+10 parts, +10 proxies).",
		edits = 32,
		partsDelta = 0,
		proxiesDelta = 0,
	},
	{
		id = "G10",
		what = "Raise Base vs Road contrast to at least 1.35 and p4 Road vs Path to at least 1.35 by lightening the road texture tint (and p4 path tint) per zone, or by darkening the base tint by the same amount. Numbers: p1 Base #2E2B40 / Road #4A4560 (1.36); p2 #27304F / #4A6088 (1.42); p3 #20343D / #48606E (1.46); p4 #251F4E / #554B9A (1.38), p4 Path tint #B9A6FF; p5 #252E40 / #4C5D7A (1.41); p6 #1B172B / #4A4263 (1.47).",
		edits = 18,
		partsDelta = 0,
		proxiesDelta = 0,
	},
	{
		id = "G11",
		what = "Widen the curb glow strip from 0.22 to 0.30 studs (3.0 px at 60 studs, 9.0 px at 20 studs), keep centre x, top 16.45 and the accent colour.",
		edits = 12,
		partsDelta = 0,
		proxiesDelta = 0,
	},
	{
		id = "G12",
		what = "Set CanCollide = true on the 12 curbs (top 16.42 is a 0.42-stud step, under the 2.4-stud step-up); walk and wall-run test in Studio before release.",
		edits = 12,
		partsDelta = 0,
		proxiesDelta = 0,
	},
	{
		id = "G13",
		what = "Recolour PlotPath_1..5 and DividerPath_1..4 to plaza navy #3D4E78, share the hub_plaza Texture grid (Face Top, 16 x 16, world-aligned offset) on the 9 parts, and set DividerPath top to 16.16 to match PlotPath.",
		edits = 9,
		partsDelta = 0,
		proxiesDelta = 9,
	},
}

-- Stage 3 plan only (no code in this pass). Every row costed on the perfv81 baseline
-- (2,801 parts / 2,812 proxies after the 163-part perf pass).
QcTerrainV81.Stage3Plan = {
	{
		id = "S3-1",
		what = "Lane rebuild: merge each zone's 6 non-colliding detail parts (CurbGlowL/R, BorderEntry/Exit, Drain/Puddle texture hosts folded into one 512 x 1024 alpha atlas per zone) into 3 parts: lane base, road and one decal host. Saves 30 parts and 30 proxies across 6 zones.",
		partsDelta = -30,
		proxiesDelta = -30,
	},
	{
		id = "S3-2",
		what = "Widen the signature path from 6 to 8 studs (x -187.5..-179.5) and re-tile path_pN to 8 x 20. 8 studs = 80 px at 60 studs; dash 100 studs/s crosses it in 0.08 s instead of 0.06 s. 6 edits, 0 parts.",
		partsDelta = 0,
		proxiesDelta = 0,
	},
	{
		id = "S3-3",
		what = "Paved links from each plot's lane path to the speed ring (cx + 11.85, 680.35) and helper ring (cx + 16.9, 680.35): 2 parts per plot, 10 parts and 10 proxies, top 16.16 flush with PlotPath and the doormat.",
		partsDelta = 10,
		proxiesDelta = 10,
	},
	{
		id = "S3-4",
		what = "Replace the 0.44-stud step from doormat (16.16) to plot pad (16.60) with a 2-stud wedge ramp per plot at z 684.35..686.35 (1 part and 1 proxy per plot, 5 each), keeping the hatch pad r 8.2 at 705 clear.",
		partsDelta = 5,
		proxiesDelta = 5,
	},
	{
		id = "S3-5",
		what = "Phone LOD for curb glow: drop the 12 Neon glow strips when a client reports a low-end phone (SLOW MODE), 0 parts, 0 proxies; saves 12 draw calls on weak devices only.",
		partsDelta = 0,
		proxiesDelta = 0,
	},
}

-- Projected totals after each stage on the two baselines (today, and after the 163-part perf pass).
QcTerrainV81.Projections = {
	stage1Today = { parts = 2964, proxies = 2975 },
	stage1PerfPass = { parts = 2801, proxies = 2812 },
	stage2Today = { parts = 2964, proxies = 2984 },
	stage2PerfPass = { parts = 2801, proxies = 2821 },
	stage3Today = { parts = 2949, proxies = 2969 },
	stage3PerfPass = { parts = 2786, proxies = 2806 },
}

-- ===== Pave table (name, pos x, pos z, size x, size z) read from Place1.rbxl =====
QcTerrainV81.Paves = {
	{ name = "PaveWestEnd", x = -312, z = 566, sx = 16, sz = 20 },
	{ name = "PaveWestPath", x = -252.5, z = 566, sx = 103, sz = 12 },
	{ name = "PaveCraftPad", x = 125, z = 600, sx = 26, sz = 32 },
	{ name = "PaveCraftEast", x = 94, z = 594, sx = 36, sz = 12 },
	{ name = "PaveCraftSouth", x = 70, z = 580.5, sx = 12, sz = 39 },
	{ name = "PaveGradeLinkE", x = 68.25, z = 555, sx = 15.5, sz = 12 },
	{ name = "PaveGradeLinkW", x = 44.75, z = 555, sx = 9.5, sz = 12 },
	{ name = "PaveGardenSouth", x = 34, z = 522.5, sx = 12, sz = 81 },
	{ name = "PaveSellPad", x = 8, z = 494, sx = 20, sz = 24 },
	{ name = "PaveMarketLane", x = -63, z = 476, sx = 206, sz = 12 },
	{ name = "PaveBoardPad", x = -283, z = 659, sx = 18, sz = 34 },
	{ name = "PaveServicePlaza", x = 60, z = 688, sx = 88, sz = 80 },
	{ name = "PavePlotLane", x = -129, z = 658.75, sx = 290, sz = 25.5 },
	{ name = "PaveAvenue", x = -183.5, z = 541, sx = 35, sz = 210 },
	{ name = "PaveSafeLink", x = -183.5, z = 382.1, sx = 106, sz = 11.8 },
	{ name = "PaveSpawnPlaza", x = -183.5, z = 412, sx = 106, sz = 48 },
}

local function mod16(v: number): number
	local m = v % 16
	if m < 0 then
		m += 16
	end
	if math.abs(m - 16) < 1e-6 then
		m = 0
	end
	return m
end

-- World-aligned tile offset so every Pave shares one 16-stud grid. Offset = studs the texture
-- is shifted so a tile edge lands on world x = PaveGridX0 + 16k (z = PaveGridZ0 + 16k).
function QcTerrainV81.paveOffset(px: number, pz: number, sx: number, sz: number): (number, number)
	local minX = px - sx / 2
	local minZ = pz - sz / 2
	return mod16(QcTerrainV81.PaveGridX0 - minX), mod16(QcTerrainV81.PaveGridZ0 - minZ)
end

-- ===== STAGE 1 EDITS =====
-- Each edit is { path (under Workspace, dot separated), prop, old, new }. Prop is one of
-- SizeX, SizeY, SizeZ, PosX, PosY, PosZ, TexU, TexV, OffU, OffV. Old values are the live
-- 0.89.0 values and are checked before any write. 0 parts added, 0 removed, 0 new children.
function QcTerrainV81.buildEdits(): { any }
	local edits: { any } = {}
	local function add(path: string, prop: string, old: number, new: number)
		if math.abs(old - new) < 1e-9 then
			return
		end
		table.insert(edits, { path = path, prop = prop, old = old, new = new })
	end
	local CX = QcTerrainV81.CX
	for i = 1, 6 do
		local id = "p" .. tostring(i)
		local gz = QcTerrainV81.GateZ[i]
		local ext = i <= 5
		local terrainRoot = "MapAdditions.Terrain.Zone_" .. id .. ".Ground_" .. id .. "_"
		local deco = "MapAdditions.Zones.ZoneDeco_" .. id .. "."

		-- base, road, path
		if ext then
			add(terrainRoot .. "Base", "SizeZ", 198, 200)
			add(terrainRoot .. "Base", "PosZ", gz - 89, gz - 90)
			add(terrainRoot .. "Road", "SizeZ", 198, 200)
			add(terrainRoot .. "Road", "PosZ", gz - 89, gz - 90)
		end
		if ext then
			add(terrainRoot .. "Path", "SizeZ", 140, 200)
			add(terrainRoot .. "Path", "PosZ", gz - 96, gz - 90)
			add(terrainRoot .. "BorderExit", "PosZ", gz - 186.4, gz - 188.4)
		else
			add(terrainRoot .. "Path", "SizeZ", 140, 198)
			add(terrainRoot .. "Path", "PosZ", gz - 96, gz - 89)
			-- path texture is 1 x 10 tiles of 20 studs: 198 studs needs 9.9 tiles
			add(terrainRoot .. "Path", "TexV", 20, 19.8)
		end
		-- canyon walls follow the same seam line
		if ext then
			for _, side in ipairs({ "L", "R" }) do
				add(deco .. "CanyonPanel" .. side, "SizeZ", 196, 200)
				add(deco .. "CanyonPanel" .. side, "PosZ", gz - 89, gz - 90)
				add(deco .. "CanyonPanelCap" .. side, "SizeZ", 196.4, 200.4)
				add(deco .. "CanyonPanelCap" .. side, "PosZ", gz - 89, gz - 90)
				add(deco .. "CanyonPanelGlow" .. side, "SizeZ", 190, 200)
				add(deco .. "CanyonPanelGlow" .. side, "PosZ", gz - 89, gz - 90)
			end
		else
			for _, side in ipairs({ "L", "R" }) do
				add(deco .. "CanyonPanel" .. side, "SizeZ", 196, 198)
				add(deco .. "CanyonPanelCap" .. side, "SizeZ", 196.4, 198.4)
				add(deco .. "CanyonPanelGlow" .. side, "SizeZ", 190, 198)
			end
		end

		-- curbs touch the road edge; whole-tile curb texture (24 blocks over 190 studs)
		add(terrainRoot .. "CurbL", "PosX", CX - 17.6, CX - 17.55)
		add(terrainRoot .. "CurbR", "PosX", CX + 17.6, CX + 17.55)
		add(terrainRoot .. "CurbL", "TexV", 8, QcTerrainV81.CurbTileV)
		add(terrainRoot .. "CurbR", "TexV", 8, QcTerrainV81.CurbTileV)

		-- whole-tile base and road textures
		local baseV = (if ext then 200 else 198) / 12
		add(terrainRoot .. "Base", "TexU", 16, 16.2)
		add(terrainRoot .. "Base", "TexV", 16, baseV)
		add(terrainRoot .. "Road", "TexV", 17, baseV)

		-- guardian nest grounded: disc and rings share one 0.06 layer, bottom 16.20, top 16.26
		add(deco .. "GuardianNestDisc", "PosY", 16.25, 16.23)
		for _, ring in ipairs({ 1, 3, 5, 7, 9, 11, 13, 15 }) do
			add(deco .. "GuardianNestRing_" .. tostring(ring), "PosY", 16.28, 16.23)
		end
	end

	-- p5 octagon: move the blocking wall family 12 studs left so the 6-stud path is clear
	add("MapAdditions.Zones.ZoneDeco_p5.RunWall_8", "PosX", CX, CX - 12)
	add("MapAdditions.Zones.ZoneDeco_p5.RunWallCap_8", "PosX", CX, CX - 12)
	-- glow strips sit 0.0704 studs off the wall centre on the two wall faces
	add("MapAdditions.Zones.ZoneDeco_p5.RunWallGlow_8_1", "PosX", CX + 0.0704, CX + 0.0704 - 12)
	add("MapAdditions.Zones.ZoneDeco_p5.RunWallGlow_8_-1", "PosX", CX - 0.0704, CX - 0.0704 - 12)

	-- plots 1..5: wider pad under the fence posts, hardware lowered 0.05 to the pad top
	for k, cx in ipairs(QcTerrainV81.PlotPads) do
		local plot = "MapAdditions.PlotYard.Plot" .. tostring(k) .. "."
		add(plot .. "Pad", "SizeX", 40, 40.9)
		add(plot .. "Pad", "SizeZ", 40, 41.3)
		add(plot .. "Pedestal", "PosY", 17.15, 17.10)
		for n = 1, 15 do
			local postOld = if n == 2 or n == 3 then 20.85 else 18.2
			local capOld = if n == 2 or n == 3 then 25.30 else 19.9
			add(plot .. "FencePost_" .. tostring(n), "PosY", postOld, postOld - 0.05)
			add(plot .. "FenceCap_" .. tostring(n), "PosY", capOld, capOld - 0.05)
		end
		add("MapAdditions.SectionsV78.PlotRow.PlotGates.PlotGate_" .. tostring(k) .. "_ArchBeam", "PosY", 26.15, 26.10)
	end

	-- hub textures
	local floor = "MapAdditions.Yard.Floor."
	add(floor .. "YardFloor", "TexU", 32, 656 / 20)
	add(floor .. "YardFloor", "TexV", 32, 392 / 12)
	add(floor .. "SafeBorder", "TexU", 24, 656 / 27)
	add("MapAdditions.Yard.Paths.AvenueRunner", "TexV", 24, 208 / 9)

	-- Paves: texture tiling is already 16 x 16 (one tile = 16 studs) on every Pave. World-grid
	-- phase alignment needs OffsetStudsU/V, which is a default-0 property: once set, a rollback
	-- cannot un-serialise it, so it breaks the byte-identical rollback. Deferred to stage 2.
	return edits
end

QcTerrainV81.Edits = QcTerrainV81.buildEdits()

-- Prop accessors on a snapshot record { x, y, z, sx, sy, sz, tex = { u, v, ou, ov } }.
function QcTerrainV81.getValue(rec: any, prop: string): number?
	if prop == "PosX" then
		return rec.x
	elseif prop == "PosY" then
		return rec.y
	elseif prop == "PosZ" then
		return rec.z
	elseif prop == "SizeX" then
		return rec.sx
	elseif prop == "SizeY" then
		return rec.sy
	elseif prop == "SizeZ" then
		return rec.sz
	end
	if rec.tex == nil then
		return nil
	end
	if prop == "TexU" then
		return rec.tex.u
	elseif prop == "TexV" then
		return rec.tex.v
	elseif prop == "OffU" then
		return rec.tex.ou
	elseif prop == "OffV" then
		return rec.tex.ov
	end
	return nil
end

-- In-memory transform of a snapshot map path -> record. direction = "apply" (old -> new)
-- or "revert" (new -> old). Returns (changedCount, skippedCount, errors). An edit whose
-- current value is already the target is skipped; an edit that matches neither is an error.
function QcTerrainV81.transformSnapshot(snap: { [string]: any }, direction: string): (number, number, { string })
	local changed, skipped = 0, 0
	local errors: { string } = {}
	for _, e in ipairs(QcTerrainV81.Edits) do
		local rec = snap[e.path]
		if rec == nil then
			table.insert(errors, "anchor missing: " .. e.path)
		else
			local from = if direction == "apply" then e.old else e.new
			local to = if direction == "apply" then e.new else e.old
			local cur = QcTerrainV81.getValue(rec, e.prop)
			if cur == nil then
				table.insert(errors, "property missing: " .. e.path .. "." .. e.prop)
			elseif math.abs(cur - to) <= 0.001 then
				skipped += 1
			elseif math.abs(cur - from) > 0.002 then
				table.insert(errors, string.format("%s.%s expected %.4f, got %.4f", e.path, e.prop, from, cur))
			else
				QcTerrainV81.setValue(rec, e.prop, to)
				changed += 1
			end
		end
	end
	return changed, skipped, errors
end

function QcTerrainV81.setValue(rec: any, prop: string, v: number): ()
	if prop == "PosX" then
		rec.x = v
	elseif prop == "PosY" then
		rec.y = v
	elseif prop == "PosZ" then
		rec.z = v
	elseif prop == "SizeX" then
		rec.sx = v
	elseif prop == "SizeY" then
		rec.sy = v
	elseif prop == "SizeZ" then
		rec.sz = v
	elseif prop == "TexU" then
		rec.tex.u = v
	elseif prop == "TexV" then
		rec.tex.v = v
	elseif prop == "OffU" then
		rec.tex.ou = v
	elseif prop == "OffV" then
		rec.tex.ov = v
	else
		error("unknown property: " .. prop)
	end
end

-- ===== PURE VALIDATORS (run on the AFTER snapshot) =====
local function near(a: number, b: number, tol: number?): boolean
	return math.abs(a - b) <= (tol or 0.002)
end

function QcTerrainV81.validate(snap: { [string]: any }): { any }
	local out: { any } = {}
	local function check(ok: boolean, msg: string)
		table.insert(out, { ok = ok, msg = msg })
	end
	local CX = QcTerrainV81.CX
	local function p(path: string): any
		return snap["MapAdditions." .. path]
	end
	local function bounds(rec: any): (number, number, number, number)
		return rec.x - rec.sx / 2, rec.x + rec.sx / 2, rec.z - rec.sz / 2, rec.z + rec.sz / 2
	end

	-- 1. seams touch exactly (no gap, no overlap) for base, road, canyon panel
	for i = 1, 5 do
		local a = "p" .. tostring(i)
		local b = "p" .. tostring(i + 1)
		for _, role in ipairs({ "Base", "Road" }) do
			local _, _, z0a, za = bounds(p(string.format("Terrain.Zone_%s.Ground_%s_%s", a, a, role)))
			local _, _, z0b, zb = bounds(p(string.format("Terrain.Zone_%s.Ground_%s_%s", b, b, role)))
			check(near(z0a, zb), string.format("%s/%s %s seam touches: %s minZ %.3f, %s maxZ %.3f", a, b, role, a, z0a, b, zb))
		end
		for _, side in ipairs({ "L", "R" }) do
			local _, _, z0a, za = bounds(p(string.format("Zones.ZoneDeco_%s.CanyonPanel%s", a, side)))
			local _, _, z0b, zb = bounds(p(string.format("Zones.ZoneDeco_%s.CanyonPanel%s", b, side)))
			check(near(z0a, zb), string.format("%s/%s canyon panel %s seam touches", a, b, side))
		end
	end

	-- 2. path, border, curb, textures, nest for every zone
	for i = 1, 6 do
		local id = "p" .. tostring(i)
		local gz = QcTerrainV81.GateZ[i]
		local base = p("Terrain.Zone_" .. id .. ".Ground_" .. id .. "_Base")
		local road = p("Terrain.Zone_" .. id .. ".Ground_" .. id .. "_Road")
		local path = p("Terrain.Zone_" .. id .. ".Ground_" .. id .. "_Path")
		local curbL = p("Terrain.Zone_" .. id .. ".Ground_" .. id .. "_CurbL")
		local curbR = p("Terrain.Zone_" .. id .. ".Ground_" .. id .. "_CurbR")
		local exit = p("Terrain.Zone_" .. id .. ".Ground_" .. id .. "_BorderExit")
		local bx0, bx1, bz0, bz1 = bounds(base)
		local px0, px1, pz0, pz1 = bounds(path)
		check(near(path.x, base.x) and near(pz0, bz0) and near(pz1, bz1), id .. " path spans the lane seam to seam")
		check(near(exit.z - 1.2, bz0 + 0.4), id .. " exit border sits 0.4 inside the lane end")
		check(near(curbL.x + curbL.sx / 2, road.x - road.sx / 2), id .. " CurbL inner face touches the road edge")
		check(near(curbR.x - curbR.sx / 2, road.x + road.sx / 2), id .. " CurbR inner face touches the road edge")
		for _, part in ipairs({ base, road, path, curbL, curbR }) do
			if part.tex ~= nil then
				local ru = part.sx / part.tex.u
				local rv = part.sz / part.tex.v
				check(near(ru, math.floor(ru + 0.5), 0.003) and near(rv, math.floor(rv + 0.5), 0.003), string.format("%s %s texture is whole tiles (%.3f x %.3f)", id, part.name or "part", ru, rv))
				if part.name == "Base" or part.name == "Road" then
					check(part.tex.u / part.tex.v >= 0.96 and part.tex.u / part.tex.v <= 1.04, string.format("%s %s square texture aspect kept (%.3f:%.3f)", id, part.name, part.tex.u, part.tex.v))
				end
			end
		end
		local disc = p("Zones.ZoneDeco_" .. id .. ".GuardianNestDisc")
		-- the disc lies flat: its world thickness is the smallest of its three size axes
		local discT = math.min(disc.sx, math.min(disc.sy, disc.sz))
		check(near(disc.y - discT / 2, 16.20), id .. " nest disc grounded on the base (bottom 16.20)")
		local ringOk = true
		for _, ring in ipairs({ 1, 3, 5, 7, 9, 11, 13, 15 }) do
			local r = p("Zones.ZoneDeco_" .. id .. ".GuardianNestRing_" .. tostring(ring))
			if not near(r.y - r.sy / 2, 16.20) or not near(r.y + r.sy / 2, disc.y + discT / 2) then
				ringOk = false
			end
		end
		check(ringOk, id .. " 8 nest rings flush with the disc (bottom 16.20, top 16.26)")
	end

	-- 3. p5 wall clear of the path
	local wall = p("Zones.ZoneDeco_p5.RunWall_8")
	local wx0, wx1 = wall.x - wall.sz / 2, wall.x + wall.sz / 2
	check(wx1 <= CX - QcTerrainV81.PathHalf or wx0 >= CX + QcTerrainV81.PathHalf, string.format("p5 RunWall_8 clear of the path (wall x %.2f..%.2f, path %.2f..%.2f)", wx0, wx1, CX - 3, CX + 3))

	-- 4. plots: pad covers every post and every post, cap, pedestal and arch sits on its support
	for k in ipairs(QcTerrainV81.PlotPads) do
		local plot = "PlotYard.Plot" .. tostring(k) .. "."
		local pad = p(plot .. "Pad")
		local padTop = pad.y + pad.sy / 2
		check(near(padTop, 16.60), "Plot" .. tostring(k) .. " pad top 16.60")
		local coverOk = true
		local seatOk = true
		for n = 1, 15 do
			local post = p(plot .. "FencePost_" .. tostring(n))
			local cap = p(plot .. "FenceCap_" .. tostring(n))
			if post.x - post.sx / 2 < pad.x - pad.sx / 2 - 0.001 or post.x + post.sx / 2 > pad.x + pad.sx / 2 + 0.001 or post.z - post.sz / 2 < pad.z - pad.sz / 2 - 0.001 or post.z + post.sz / 2 > pad.z + pad.sz / 2 + 0.001 then
				coverOk = false
			end
			if not near(post.y - post.sy / 2, padTop, 0.001) then
				seatOk = false
			end
			if cap.y - cap.sy / 2 > post.y + post.sy / 2 + 0.001 or cap.y - cap.sy / 2 < post.y + post.sy / 2 - 0.05 then
				seatOk = false
			end
		end
		local ped = p(plot .. "Pedestal")
		local beam = p("SectionsV78.PlotRow.PlotGates.PlotGate_" .. tostring(k) .. "_ArchBeam")
		local gateCap = p(plot .. "FenceCap_2")
		check(coverOk, "Plot" .. tostring(k) .. " pad covers all 15 fence post footprints")
		check(seatOk and near(ped.y - ped.sy / 2, padTop, 0.001), "Plot" .. tostring(k) .. " posts, caps and pedestal sit on the pad (bottom 16.60)")
		check(near(beam.y - beam.sy / 2, gateCap.y + gateCap.sy / 2), "Plot" .. tostring(k) .. " arch beam rests on the gate caps (bottom 25.50)")
		local mat = p(plot .. "PlotDoormat")
		local tu, tv = mat.tex.u / mat.tex.v, mat.sx / mat.sz
		check(near(tu, tv, 0.002) and near(mat.sx / mat.tex.u, 1, 0.003) and near(mat.sz / mat.tex.v, 1, 0.003), string.format("Plot%d doormat texture square, 1-stud tiles (u %.3f v %.3f)", k, mat.tex.u, mat.tex.v))
	end

	-- 5. hub textures
	local yf = p("Yard.Floor.YardFloor")
	check(near(yf.sx / yf.tex.u, 20, 0.003) and near(yf.sz / yf.tex.v, 12, 0.003), "YardFloor 20 x 12 whole tiles")
	local sb = p("Yard.Floor.SafeBorder")
	check(near(sb.sx / sb.tex.u, 27, 0.003) and near(sb.sz / sb.tex.v, 1, 0.003), "SafeBorder 27 x 1 whole tiles")
	local ar = p("Yard.Paths.AvenueRunner")
	check(near(ar.sz / ar.tex.v, 9, 0.003) and near(ar.sx / ar.tex.u, 1, 0.003), "AvenueRunner 1 x 9 whole tiles")
	local offOk = true
	for _, pv in ipairs(QcTerrainV81.Paves) do
		local rec = p("Yard.Paths." .. pv.name)
		if rec.tex == nil or not (near(rec.tex.u, 16, 0.001) and near(rec.tex.v, 16, 0.001)) then
			offOk = false
		end
	end
	check(offOk, "16 Pave parts keep the 16-stud tile (world-grid phase deferred to stage 2)")
	return out
end

-- Count helpers for reports.
function QcTerrainV81.editCounts(edits: { any }): any
	local byProp: { [string]: number } = {}
	local parts: { [string]: boolean } = {}
	local changedParts = 0
	for _, e in ipairs(edits) do
		byProp[e.prop] = (byProp[e.prop] or 0) + 1
		if not parts[e.path] then
			parts[e.path] = true
			changedParts += 1
		end
	end
	return { total = #edits, parts = changedParts, byProp = byProp }
end

function QcTerrainV81.faultCounts(): any
	local byStage = { [1] = 0, [2] = 0 }
	local bySeverity: { [string]: number } = {}
	local totalCount = 0
	for _, f in ipairs(QcTerrainV81.Faults) do
		byStage[f.stage] += 1
		bySeverity[f.severity] = (bySeverity[f.severity] or 0) + 1
		totalCount += f.count
	end
	return { faults = #QcTerrainV81.Faults, byStage = byStage, bySeverity = bySeverity, affected = totalCount }
end

return QcTerrainV81
