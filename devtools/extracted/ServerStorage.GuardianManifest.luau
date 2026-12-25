--!strict
-- GuardianManifest: uploaded asset ids for the six zone guardians and the six buried card packs.
-- Guardian accessories pack 0.78.0 (Roblox v70): generated from guardians/guardian_map.json by
-- guardians/sync_repo.py. Do not edit by hand.
-- Server-only ModuleScript (ServerStorage). GuardianCatalog maps a zone or pack id to these modules:
--
--   ServerStorage.Guardian_<guardian.modelAssetId>            standard Roblox R15 guardian accessories model
--                                                             (per-guardian scale 1.9x..2.1x, plain 192-tri body + Acc_* accessories)
--   ServerStorage.Guardian_<guardian.legacy.modelAssetId>     0.77.0 R15 guardian, used when the new R15 model fails
--   ServerStorage.Guardian_<guardian.fallback.modelAssetId>   old custom guardian rig, last fallback
--   ServerStorage.Pack_<pack.modelAssetId>                    static buried card pack model
--
-- Entries are keyed by pack id (p1..p6). zone is the number 1..6.
-- roar / chase / carry pick the existing clip and playback speed for wake, chase and card-carry return.

local GuardianManifest = {
	p1 = {
		zone = 1,
		packId = "p1",
		name = "Newsstand Golem",
		manhwa = "The Sound of Your Heart",
		zoneName = "Newsstand Alley (newsstand, bright cartoon)",
		guardian = {
			modelAssetId = "117765987939311",
			rigType = "R15",
			scale = 2.1,
			heightStuds = 11.4601,
			roar = { clip = "guardian_roar", speed = 0.82 },
			chase = { clip = "run_fast", speed = 0.92 },
			carry = { clip = "guardian_carry", speed = 0.95 },
			animations = {
				idle = "507766666",
				walk = "507777826",
				run = "507767714",
			},
			fallback = {
				modelAssetId = "122187296430779",
				animations = {
					idle = "138526104686701",
					walk = "132137172453328",
					run = "129833980348903",
				},
			},
			legacy = {
				modelAssetId = "74431416843830",
				rigType = "R15",
				scale = 2.1,
				animations = { idle = "507766666", walk = "507777826", run = "507767714" },
			},
		},
		pack = {
			modelAssetId = "134857414908818",
			name = "Newsstand Pack",
			emblem = "star",
			rank = 1,
		},
	},
	p2 = {
		zone = 2,
		packId = "p2",
		name = "Hallway Tyrant",
		manhwa = "Lookism",
		zoneName = "Bookstore Row (high school street)",
		guardian = {
			modelAssetId = "102799194777393",
			rigType = "R15",
			scale = 2,
			heightStuds = 10.9144,
			roar = { clip = "guardian_roar", speed = 1.12 },
			chase = { clip = "run_fast", speed = 1.08 },
			carry = { clip = "guardian_carry", speed = 1.05 },
			animations = {
				idle = "507766666",
				walk = "507777826",
				run = "507767714",
			},
			fallback = {
				modelAssetId = "74007754984684",
				animations = {
					idle = "73799445016805",
					walk = "122454808272476",
					run = "112545490664681",
				},
			},
			legacy = {
				modelAssetId = "89647586735038",
				rigType = "R15",
				scale = 2,
				animations = { idle = "507766666", walk = "507777826", run = "507767714" },
			},
		},
		pack = {
			modelAssetId = "103558548029048",
			name = "Bookstore Pack",
			emblem = "chevron",
			rank = 2,
		},
	},
	p3 = {
		zone = 3,
		packId = "p3",
		name = "Courier Cyclone",
		manhwa = "Wind Breaker",
		zoneName = "Print House (bike courier city)",
		guardian = {
			modelAssetId = "132874713197033",
			rigType = "R15",
			scale = 1.9,
			heightStuds = 10.3687,
			roar = { clip = "guardian_carry", speed = 1.35 },
			chase = { clip = "run_fast", speed = 1.16 },
			carry = { clip = "guardian_carry", speed = 1.2 },
			animations = {
				idle = "507766666",
				walk = "507777826",
				run = "507767714",
			},
			fallback = {
				modelAssetId = "107694496552993",
				animations = {
					idle = "93328398844648",
					walk = "83291876866118",
					run = "109854493655637",
				},
			},
			legacy = {
				modelAssetId = "83962755699195",
				rigType = "R15",
				scale = 1.9,
				animations = { idle = "507766666", walk = "507777826", run = "507767714" },
			},
		},
		pack = {
			modelAssetId = "108445265188979",
			name = "Print House Pack",
			emblem = "bolt",
			rank = 3,
		},
	},
	p4 = {
		zone = 4,
		packId = "p4",
		name = "Midnight Regent",
		manhwa = "Noblesse",
		zoneName = "Webtoon Studio (dark noble mansion)",
		guardian = {
			modelAssetId = "140557440864630",
			rigType = "R15",
			scale = 2,
			heightStuds = 10.9144,
			roar = { clip = "guardian_roar", speed = 0.78 },
			chase = { clip = "guardian_carry", speed = 1.0 },
			carry = { clip = "guardian_carry", speed = 0.9 },
			animations = {
				idle = "507766666",
				walk = "507777826",
				run = "507767714",
			},
			fallback = {
				modelAssetId = "124135993644760",
				animations = {
					idle = "139453874764486",
					walk = "76078319425534",
					run = "95724683790645",
				},
			},
			legacy = {
				modelAssetId = "75975589685832",
				rigType = "R15",
				scale = 2,
				animations = { idle = "507766666", walk = "507777826", run = "507767714" },
			},
		},
		pack = {
			modelAssetId = "104558751563171",
			name = "Webtoon Studio Pack",
			emblem = "crown",
			rank = 4,
		},
	},
	p5 = {
		zone = 5,
		packId = "p5",
		name = "Tower Warden",
		manhwa = "Tower of God",
		zoneName = "Archive Tower (tower)",
		guardian = {
			modelAssetId = "96801249064799",
			rigType = "R15",
			scale = 1.9,
			heightStuds = 10.3687,
			roar = { clip = "guardian_carry", speed = 0.85 },
			chase = { clip = "guardian_carry", speed = 0.9 },
			carry = { clip = "guardian_carry", speed = 0.88 },
			animations = {
				idle = "507766666",
				walk = "507777826",
				run = "507767714",
			},
			fallback = {
				modelAssetId = "115831810605135",
				animations = {
					idle = "118977643919933",
					walk = "134941115164819",
					run = "101635669479864",
				},
			},
			legacy = {
				modelAssetId = "93711675827844",
				rigType = "R15",
				scale = 1.9,
				animations = { idle = "507766666", walk = "507777826", run = "507767714" },
			},
		},
		pack = {
			modelAssetId = "109005604457790",
			name = "Archive Tower Pack",
			emblem = "tower",
			rank = 5,
		},
	},
	p6 = {
		zone = 6,
		packId = "p6",
		name = "Shadow Gatekeeper",
		manhwa = "Solo Leveling",
		zoneName = "Finale Spire (shadow gate)",
		guardian = {
			modelAssetId = "140318883327035",
			rigType = "R15",
			scale = 2.1,
			heightStuds = 11.4601,
			roar = { clip = "guardian_roar", speed = 1.05 },
			chase = { clip = "run_fast", speed = 1.12 },
			carry = { clip = "guardian_carry", speed = 1.0 },
			animations = {
				idle = "507766666",
				walk = "507777826",
				run = "507767714",
			},
			fallback = {
				modelAssetId = "92732402737135",
				animations = {
					idle = "118317233021545",
					walk = "101787318827812",
					run = "80688142296491",
				},
			},
			legacy = {
				modelAssetId = "80318034597438",
				rigType = "R15",
				scale = 2.1,
				animations = { idle = "507766666", walk = "507777826", run = "507767714" },
			},
		},
		pack = {
			modelAssetId = "120590273623924",
			name = "Finale Spire Pack",
			emblem = "gate",
			rank = 6,
		},
	},
}

return GuardianManifest
