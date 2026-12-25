--!strict
-- ScaleV80: 0.82.0 model scale pass (file set scalev80 / docs/SCALE_V80.md). Source of truth for
-- every target size. Inserted into the place as ReplicatedStorage.ScaleV80 by
-- devtools/scalev80/apply_scale_v80.luau and read by ServerScriptService.ZoneArtServer.
--
-- Sizes are { X, Y, Z } in studs. "from" is the 0.81.0 runtime size, "to" is the target size.
-- Every factor is a uniform scale about the ground centre (x/z centred, y from the feet up).

local ScaleV80: any = {}

ScaleV80.Id = "scale_v80"
ScaleV80.Version = "0.82.0" -- pass label set on ReplicatedStorage (0.80.0 = World Merge, 0.81.0 = UI Text)
ScaleV80.BaseVersion = "0.81.0" -- GameConfig.Version in the place before and after the apply
ScaleV80.Tolerance = 0.005

-- Standard Roblox R15 rig (source: blender/r15_spec.py). The player reference.
ScaleV80.R15 = {
	Height = 5.4572,
	Width = 3.9453, -- across both arms
	TorsoWidth = 1.9432, -- shoulder line, about 2 studs
	Depth = 1.1606,
	Head = { 1.159, 1.182, 1.1606 },
	HeadRatio = 0.2166, -- head height / standing height
	ShoulderSpan = 3.9453,
	HandCenterY = 2.3265,
	HandBottomY = 2.1686,
	HandTopY = 2.4844,
	HandHeight = 0.3158,
	RootHeight = 3.1924,
	HipHeight = 2.1924,
}

-- 3 helpers (ServerStorage.Unit_<id>): even scale to the R15 height 5.4572, feet at y = 0.
-- FLAGGED: the helper bodies are a hand-built chibi kit (head 1.38x..1.49x the R15 head ratio,
-- shoulders 0.68x..0.78x the R15 width). A uniform scale cannot fix that; see "Still wrong".
ScaleV80.Helpers = {
	helper_intern = {
		assetId = "131820464673726",
		scale = 1.18622,
		from = { 2.249, 4.6005, 1.2835 },
		to = { 2.6679, 5.4572, 1.5224 },
		rootHeight = 2.2497,
		hipHeight = 2.0717,
		headRatio = 0.3226,
		flag = "chibi head: 1.49x R15 head height, 1.29x R15 head width; shoulders 0.68x R15",
	},
	helper_editor = {
		assetId = "72667551717722",
		scale = 1.09155,
		from = { 2.827, 4.9995, 1.484 },
		to = { 3.0858, 5.4572, 1.6198 },
		rootHeight = 2.3326,
		hipHeight = 2.1481,
		headRatio = 0.2978,
		flag = "chibi head: 1.38x R15 head height, 1.38x R15 head width; shoulders 0.78x R15",
	},
	helper_producer = {
		assetId = "126150266012387",
		scale = 1.05986,
		from = { 2.903, 5.149, 1.489 },
		to = { 3.0767, 5.4572, 1.5782 },
		rootHeight = 2.2745,
		hipHeight = 2.0943,
		headRatio = 0.3154,
		flag = "chibi head: 1.46x R15 head height, 1.30x R15 head width; shoulders 0.78x R15",
	},
}

-- 3 prop-kit models (ServerStorage.Pack_<id>): uniform scale about the ground centre, feet y = 0.
ScaleV80.Props = {
	treadmill = {
		assetId = "85881484877404",
		scale = 1.6,
		from = { 2.54, 2.45, 3.98 },
		to = { 4.064, 3.92, 6.368 },
		minY = 0.1,
		parts = 37,
		reason = "console top 2.55 -> 4.08 studs (station console target 3..4.5); belt 2.78 wide fits the 3.95 R15 arm span",
	},
	rebirth_altar = {
		assetId = "113303151954593",
		scale = 1.6,
		from = { 6.0, 5.37, 6.0 },
		to = { 9.6, 8.592, 9.6 },
		minY = 0.0,
		parts = 24,
		reason = "was shorter than the player; bowl rim 2.28 -> 3.65 (chest 0.67x R15 height), core gem 5.76 (eye level), halo 8.59",
	},
	manhwa_stall = {
		assetId = "136120127217502",
		scale = 1.6,
		from = { 4.86, 4.635, 3.134 },
		to = { 7.776, 7.416, 5.0144 },
		minY = 0.0,
		parts = 37,
		reason = "roof was below the player head; ridge 7.30 (1.84 above the R15 head 5.457), counter top 2.06, depth 5.01",
	},
}

-- Kept prop-kit models: already inside the owner target range, not touched.
ScaleV80.KeptProps = {
	upgrade_board = {
		assetId = "81008801146116",
		size = { 4.06, 4.14, 0.95 },
		parts = 17,
		reason = "sign board 4.14 tall: inside 3..5",
	},
	lamp_post = {
		assetId = "125774386499533",
		size = { 3.32, 6.04, 1.15 },
		parts = 16,
		reason = "lamp 6.04 tall: inside 6..8",
	},
}

-- Static safe-zone props (Workspace.MapAdditions.SectionsV78.SafeZone.*), plain saved BaseParts from
-- the 0.80.0 world merge, not runtime modules. Scaled in place: Size x scale, centre moved away
-- from the group's ground anchor (back-bottom edge for benches, bottom centre for bins).
-- floors: feet stay at y = 16.16 (safe-zone floor line).
ScaleV80.StaticProps = {
	benches = {
		folder = "Workspace.MapAdditions.SectionsV78.SafeZone.Benches",
		kind = "bench",
		scale = 1.66667, -- 1.50 -> 2.50: bench target 2.5
		groups = {
			{
				prefix = "Bench1_",
				anchor = "minX",
				parts = 3,
				feetY = 16.16,
				from = { 1.15, 1.50, 3.40 },
				to = { 1.9167, 2.50, 5.6667 },
			},
			{
				prefix = "Bench2_",
				anchor = "maxZ",
				parts = 3,
				feetY = 16.16,
				from = { 3.40, 1.50, 1.15 },
				to = { 5.6667, 2.50, 1.9167 },
			},
		},
	},
	bins = {
		folder = "Workspace.MapAdditions.SectionsV78.SafeZone.Bins",
		kind = "bin",
		scale = 1.6, -- 1.525 -> 2.44: crate target 2..3
		groups = {
			{
				prefix = "Bin1_",
				anchor = "center",
				parts = 2,
				feetY = 16.16,
				from = { 1.35, 1.525, 1.35 },
				to = { 2.16, 2.44, 2.16 },
			},
			{
				prefix = "Bin2_",
				anchor = "center",
				parts = 2,
				feetY = 16.16,
				from = { 1.35, 1.525, 1.35 },
				to = { 2.16, 2.44, 2.16 },
			},
		},
	},
}

-- PropServer offsets that are hard-coded from a prop foot CFrame or stall centre (scaled with the model).
ScaleV80.AnchorPatches = {
	PlateAnchorOffset = { 0, 8.32, -0.32 }, -- was (0, 5.2, -0.2), treadmill x1.6
	AltarSignHeight = 12.16, -- was 7.6, altar x1.6
	GuideSpotX = 3.3, -- was 2.9: wider helpers need 0.22+ gap between neighbours
	GuideSpotsZ = { intern = -4.16, editor = -4.48, producer = -4.16 }, -- was -2.6 / -2.8 / -2.6, stall x1.6
}

-- Runtime zone art (ZoneArtCatalog + ZoneDetailCatalog, loaded by ZoneArtServer.placeEntry).
-- zoneArtScale strips the _pN suffix from entry.model or entry.key. Only bench is scaled.
ScaleV80.ZoneArt = {
	bench = {
		scale = 1.26904,
		from = { 3.6, 1.97, 1.3 },
		to = { 4.5685, 2.5, 1.6497 },
		reason = "bench target 2.5 tall (was 1.97)",
	},
	zone_sign = {
		scale = 1.0,
		from = { 4.4, 5.73, 1.36 },
		to = { 4.4, 5.73, 1.36 },
		reason = "5.73 tall: above the 3..5 board range, kept",
	},
	bin = {
		scale = 1.0,
		from = { 1.42, 2.42, 1.42 },
		to = { 1.42, 2.42, 1.42 },
		reason = "2.42 tall: inside crates 2..3",
	},
	planter = {
		scale = 1.0,
		from = { 2.44, 2.57, 2.44 },
		to = { 2.44, 2.57, 2.44 },
		reason = "2.57 tall: inside crates 2..3",
	},
	market_crate_stack = {
		scale = 1.0,
		from = { 2.46, 2.78, 2.43 },
		to = { 2.46, 2.78, 2.43 },
		reason = "2.78 tall: inside crates 2..3",
	},
	market_sandwich_board = {
		scale = 1.0,
		from = { 3.14, 3.66, 2.47 },
		to = { 3.14, 3.66, 2.47 },
		reason = "3.66 tall: inside sign boards 3..5",
	},
	lamp_post = {
		scale = 1.0,
		from = { 3.32, 6.04, 0.82 },
		to = { 3.32, 6.04, 0.82 },
		reason = "6.04 tall: inside lamps 6..8",
	},
	safe_zone_emblem = {
		scale = 1.0,
		from = { 10.0, 0.62, 10.74 },
		to = { 10.0, 0.62, 10.74 },
		reason = "flat floor emblem (0.62 thick): ground art, kept",
	},
	landmark = {
		scale = 1.0,
		from = { 16.4, 25.94, 9.4 },
		to = { 16.4, 25.94, 9.4 },
		reason = "13.0..25.9 tall: 2.4x..4.8x the player, kept",
	},
}

-- Six zone landmarks (spec sizeStuds), kept at 1.0.
ScaleV80.Landmarks = {
	landmark_p1 = { 15.0, 23.8, 8.48 },
	landmark_p2 = { 16.4, 25.94, 8.0 },
	landmark_p3 = { 13.0, 19.58, 5.31 },
	landmark_p4 = { 16.0, 13.05, 9.4 },
	landmark_p5 = { 16.0, 25.1, 8.4 },
	landmark_p6 = { 16.18, 20.1, 7.6 },
}

-- Scale for one ZoneArtCatalog / ZoneDetailCatalog entry (1 = unchanged).
function ScaleV80.zoneArtScale(entry: any): number
	if typeof(entry) ~= "table" then
		return 1
	end
	local raw = tostring(entry.model or entry.key or "")
	local base = string.gsub(raw, "_p[1-6]$", "")
	if base == "landmark" then
		return 1
	end
	local row = ScaleV80.ZoneArt[base]
	if row then
		return row.scale
	end
	return 1
end

return ScaleV80
