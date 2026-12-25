-- AnimCatalog: shared R15 character animation ids for Steal a Manhwa Pack.
-- Pure data + helpers, no Roblox APIs: require(ServerStorage.AnimCatalog) on the server,
-- and the Lune tests load it straight from ServerStorage/AnimCatalog.lua.
--
-- All fifteen clips share the standard R15 skeleton at 30 fps, so one clip works for every unit
-- (55 units, scale 1) and guardian (6 guardians, scale 1.4). Ids are Animation assets uploaded
-- to creator group 5809182; animation_ids.json holds the same ids plus moderation metadata.
--
-- Usage:
--   local AnimCatalog = require(ServerStorage.AnimCatalog)
--   local clip = AnimCatalog.get("walk_bouncy")     -- { id, assetId, length, loop, priority, use, ... }
--   local id = AnimCatalog.assetId("idle_breathe")  -- "rbxassetid://72266356711020"
--   local looping = AnimCatalog.isLoop("struggle_pull")
--   for _, name in ipairs(AnimCatalog.Groups.Idle) do ... end

local AnimCatalog = {}

AnimCatalog.RigType = "R15"
AnimCatalog.GroupId = 5809182
AnimCatalog.Fps = 30

-- Clip names in the task order: idles, locomotion, actions, then the guardian clips.
AnimCatalog.Order = {
	"idle_breathe",
	"idle_look",
	"walk_bouncy",
	"run_fast",
	"celebrate",
	"carry_card",
	"struggle_pull",
	"guardian_roar",
	"guardian_carry",
	"player_sprint",
	"player_slide",
	"player_dodge_roll",
	"player_wall_run",
	"player_double_jump",
	"player_land",
}

-- id is the numeric Animation asset id, assetId is ready for Animation.AnimationId.
-- length is in seconds, loop is true for looping clips, priority is the Roblox AnimationPriority name.
-- rig "unit" is scale 1.0 (55 units), rig "guardian" is scale 1.4 (6 guardians).
-- naturalSpeed (studs/s) is the ground speed a gait loop matches with no foot slide; nil for non-gaits.
AnimCatalog.Clips = {
	idle_breathe = {
		name = "idle_breathe",
		id = 72266356711020,
		assetId = "rbxassetid://72266356711020",
		length = 2,
		frames = 60,
		loop = true,
		priority = "Idle",
		use = "Default standing idle for all R15 units: soft breathing sway with a small head turn.",
		rig = "unit",
		rigScale = 1,
		naturalSpeed = nil,
	},
	idle_look = {
		name = "idle_look",
		id = 122795205169684,
		assetId = "rbxassetid://122795205169684",
		length = 3,
		frames = 90,
		loop = true,
		priority = "Idle",
		use = "Second standing idle: the character glances left, right, then back to centre.",
		rig = "unit",
		rigScale = 1,
		naturalSpeed = nil,
	},
	walk_bouncy = {
		name = "walk_bouncy",
		id = 106273395686592,
		assetId = "rbxassetid://106273395686592",
		length = 1,
		frames = 30,
		loop = true,
		priority = "Movement",
		use = "Confident unit walk loop with a bouncy step and more shoulder movement than the stock walk; sync playback speed to ground speed.",
		rig = "unit",
		rigScale = 1,
		naturalSpeed = 3.2,
	},
	run_fast = {
		name = "run_fast",
		id = 101417677827103,
		assetId = "rbxassetid://101417677827103",
		length = 0.7,
		frames = 21,
		loop = true,
		priority = "Movement",
		use = "Forward-leaning unit sprint loop with a strong arm drive and a flight phase; sync playback speed to ground speed.",
		rig = "unit",
		rigScale = 1,
		naturalSpeed = 8,
	},
	celebrate = {
		name = "celebrate",
		id = 111455227816821,
		assetId = "rbxassetid://111455227816821",
		length = 2.2,
		frames = 66,
		loop = false,
		priority = "Action",
		use = "One-shot hatch celebration for a Rare or better card: arms up, small hop, settle back to neutral.",
		rig = "unit",
		rigScale = 1,
		naturalSpeed = nil,
	},
	carry_card = {
		name = "carry_card",
		id = 76728981649711,
		assetId = "rbxassetid://76728981649711",
		length = 1,
		frames = 30,
		loop = true,
		priority = "Movement",
		use = "Unit carry walk loop: both hands hold the card in front of the chest while moving; sync playback speed to ground speed.",
		rig = "unit",
		rigScale = 1,
		naturalSpeed = 3,
	},
	struggle_pull = {
		name = "struggle_pull",
		id = 87982381588996,
		assetId = "rbxassetid://87982381588996",
		length = 1.5,
		frames = 45,
		loop = true,
		priority = "Action",
		use = "Loop for pulling a buried card out of the ground: the character leans back and tugs with both feet planted.",
		rig = "unit",
		rigScale = 1,
		naturalSpeed = nil,
	},
	guardian_roar = {
		name = "guardian_roar",
		id = 90714723852628,
		assetId = "rbxassetid://90714723852628",
		length = 1.8,
		frames = 54,
		loop = false,
		priority = "Action",
		use = "One-shot guardian wake-up roar: crouch, then chest out, arms wide, head back, and settle.",
		rig = "guardian",
		rigScale = 1.4,
		naturalSpeed = nil,
	},
	guardian_carry = {
		name = "guardian_carry",
		id = 126810751240787,
		assetId = "rbxassetid://126810751240787",
		length = 1,
		frames = 30,
		loop = true,
		priority = "Movement",
		use = "Guardian heavy walk loop with the card held low; sync playback speed to ground speed.",
		rig = "guardian",
		rigScale = 1.4,
		naturalSpeed = 3.08,
	},
	player_sprint = {
		name = "player_sprint",
		id = 72846752508747,
		assetId = "rbxassetid://72846752508747",
		length = 0.5,
		frames = 15,
		loop = true,
		priority = "Action",
		use = "Player sprint loop: forward-leaning fast run with strong arm drive; sync playback speed to sprint speed.",
		rig = "player",
		rigScale = 1,
		naturalSpeed = 12,
	},
	player_slide = {
		name = "player_slide",
		id = 79684904457655,
		assetId = "rbxassetid://79684904457655",
		length = 0.6,
		frames = 18,
		loop = true,
		priority = "Action",
		use = "Player slide loop: low lean-back slide with one leg forward and arms trailing; holds for the slide length.",
		rig = "player",
		rigScale = 1,
		naturalSpeed = nil,
	},
	player_dodge_roll = {
		name = "player_dodge_roll",
		id = 135900050944513,
		assetId = "rbxassetid://135900050944513",
		length = 0.4,
		frames = 12,
		loop = false,
		priority = "Action",
		use = "Player dodge roll one-shot: quick crouch-and-tuck spin pose that returns to neutral.",
		rig = "player",
		rigScale = 1,
		naturalSpeed = nil,
	},
	player_wall_run = {
		name = "player_wall_run",
		id = 78039145244588,
		assetId = "rbxassetid://78039145244588",
		length = 0.5,
		frames = 15,
		loop = true,
		priority = "Action",
		use = "Player wall run loop: tilted run cycle with the left arm reaching toward the wall; sync playback speed to wall run speed.",
		rig = "player",
		rigScale = 1,
		naturalSpeed = 12,
	},
	player_double_jump = {
		name = "player_double_jump",
		id = 135099817989796,
		assetId = "rbxassetid://135099817989796",
		length = 0.4,
		frames = 12,
		loop = false,
		priority = "Action",
		use = "Player double jump one-shot: quick knee tuck and arm spread for the second jump, settling to neutral.",
		rig = "player",
		rigScale = 1,
		naturalSpeed = nil,
	},
	player_land = {
		name = "player_land",
		id = 88410707135044,
		assetId = "rbxassetid://88410707135044",
		length = 0.4,
		frames = 12,
		loop = false,
		priority = "Action",
		use = "Player land recovery one-shot: short crouch on touchdown with arms out for balance, back to neutral.",
		rig = "player",
		rigScale = 1,
		naturalSpeed = nil,
	},
	-- ANIM_V81 stage 1 heavy unit clips (uploaded to group 5809182; ids from devtools/animv81/asset_ids.json).
	idle_heavy_v81 = {
		name = "idle_heavy_v81",
		id = 95335671051802,
		assetId = "rbxassetid://95335671051802",
		length = 1,
		frames = 30,
		loop = true,
		priority = "Idle",
		use = "ANIM_V81 stage 1 heavy unit idle loop: lower resting stance, slow deep breath with an eased settle.",
		rig = "unit",
		rigScale = 1,
		naturalSpeed = nil,
	},
	walk_heavy_v81 = {
		name = "walk_heavy_v81",
		id = 94184246698900,
		assetId = "rbxassetid://94184246698900",
		length = 0.8,
		frames = 24,
		loop = true,
		priority = "Movement",
		use = "ANIM_V81 stage 1 heavy unit walk loop: contact, down, passing and up with a weighted dip and opposite arm swing.",
		rig = "unit",
		rigScale = 1,
		naturalSpeed = 2.6,
	},
	-- ANIM_V81 stage 2 hatch and carry clips (uploaded to group 5809182; ids from devtools/animv81/asset_ids.json).
	hatch_pop_v81 = {
		name = "hatch_pop_v81",
		id = 89410383494932,
		assetId = "rbxassetid://89410383494932",
		length = 1.2,
		frames = 36,
		loop = false,
		priority = "Action",
		use = "Stage 2 hatch burst one-shot for every R15 unit: crouch, burst upward, rise with arms up, fall toward landing. Chains into hatch_land_v81.",
		rig = "unit",
		rigScale = 1,
		naturalSpeed = nil,
	},
	hatch_land_v81 = {
		name = "hatch_land_v81",
		id = 131641605717217,
		assetId = "rbxassetid://131641605717217",
		length = 20 / 30,
		frames = 20,
		loop = false,
		priority = "Action",
		use = "Stage 2 hatch landing one-shot for every R15 unit: touch down, small squash, look up, settle to the idle_heavy_v81 start pose.",
		rig = "unit",
		rigScale = 1,
		naturalSpeed = nil,
	},
	celebrate_v81 = {
		name = "celebrate_v81",
		id = 130724089273505,
		assetId = "rbxassetid://130724089273505",
		length = 1.6,
		frames = 48,
		loop = false,
		priority = "Action",
		use = "Stage 2 rare+ hatch celebration one-shot for every R15 unit: dip, arms up, weight shift left and right, settle to neutral.",
		rig = "unit",
		rigScale = 1,
		naturalSpeed = nil,
	},
	carry_card_v81 = {
		name = "carry_card_v81",
		id = 121557659401402,
		assetId = "rbxassetid://121557659401402",
		length = 1,
		frames = 30,
		loop = true,
		priority = "Movement",
		use = "Stage 2 carry walk loop for every R15 unit: card held at chest height with both hands while walking heavy.",
		rig = "unit",
		rigScale = 1,
		naturalSpeed = 2.4,
	},
	-- ANIM_V81 stage 3 guardian clips (uploaded to group 5809182; ids from devtools/animv81/asset_ids.json).
	guardian_wake_v81 = {
		name = "guardian_wake_v81",
		id = 135967320626358,
		assetId = "rbxassetid://135967320626358",
		length = 1.2,
		frames = 36,
		loop = false,
		priority = "Action",
		use = "Stage 3 guardian wake one-shot for the six R15 guardians: sleeping crouch, shudder, rise into a wide stance. Chains into guardian_roar_v81.",
		rig = "guardian",
		rigScale = 1.4,
		naturalSpeed = nil,
	},
	guardian_roar_v81 = {
		name = "guardian_roar_v81",
		id = 128364427078931,
		assetId = "rbxassetid://128364427078931",
		length = 1,
		frames = 30,
		loop = false,
		priority = "Action",
		use = "Stage 3 guardian roar one-shot for the six R15 guardians: coil, chest out, head back, arms wide, hold, settle to the wide stance.",
		rig = "guardian",
		rigScale = 1.4,
		naturalSpeed = nil,
	},
	guardian_chase_v81 = {
		name = "guardian_chase_v81",
		id = 77657303194824,
		assetId = "rbxassetid://77657303194824",
		length = 24 / 30,
		frames = 24,
		loop = true,
		priority = "Movement",
		use = "Stage 3 guardian chase loop for the six R15 guardians: heavy run with forward lean, long stride and a drop on each step.",
		rig = "guardian",
		rigScale = 1.4,
		naturalSpeed = 9,
	},
	guardian_catch_v81 = {
		name = "guardian_catch_v81",
		id = 91424825045411,
		assetId = "rbxassetid://91424825045411",
		length = 0.6,
		frames = 18,
		loop = false,
		priority = "Action",
		use = "Stage 3 guardian catch one-shot for the six R15 guardians: pull back, lunge and reach out, grab, pull back to the wide stance.",
		rig = "guardian",
		rigScale = 1.4,
		naturalSpeed = nil,
	},
	-- ANIM_V81 stage 4 heavy player movement clips (uploaded to group 5809182; ids from devtools/animv81/asset_ids.json).
	player_sprint_heavy_v81 = {
		name = "player_sprint_heavy_v81",
		id = 89521406459027,
		assetId = "rbxassetid://89521406459027",
		length = 20 / 30,
		frames = 20,
		loop = true,
		priority = "Action",
		use = "Heavy player sprint loop: long stride, deep forward lean, heavy step drop; sync playback speed to sprint speed.",
		rig = "player",
		rigScale = 1,
		naturalSpeed = 16,
	},
	player_slide_heavy_v81 = {
		name = "player_slide_heavy_v81",
		id = 108473292188389,
		assetId = "rbxassetid://108473292188389",
		length = 22 / 30,
		frames = 22,
		loop = false,
		priority = "Action",
		use = "Heavy player slide one-shot: drops low, slides on the left leg with the right leg tucked under, then rises to stance.",
		rig = "player",
		rigScale = 1,
		naturalSpeed = nil,
	},
	player_dodge_heavy_v81 = {
		name = "player_dodge_heavy_v81",
		id = 108727425215184,
		assetId = "rbxassetid://108727425215184",
		length = 0.8,
		frames = 24,
		loop = false,
		priority = "Action",
		use = "Heavy player dodge one-shot: dips, plants the right shoulder, rolls through low and rises to stance.",
		rig = "player",
		rigScale = 1,
		naturalSpeed = nil,
	},
	player_wall_run_v81 = {
		name = "player_wall_run_v81",
		id = 127015713597623,
		assetId = "rbxassetid://127015713597623",
		length = 20 / 30,
		frames = 20,
		loop = true,
		priority = "Action",
		use = "Heavy player wall-run loop: tilted run cycle with the left arm on the wall and the right arm driving; sync playback speed to wall run speed.",
		rig = "player",
		rigScale = 1,
		naturalSpeed = 12,
	},
	player_land_heavy_v81 = {
		name = "player_land_heavy_v81",
		id = 85412154954566,
		assetId = "rbxassetid://85412154954566",
		length = 26 / 30,
		frames = 26,
		loop = false,
		priority = "Action",
		use = "Heavy player landing one-shot: hard impact, deep knee dip, heavy hold, then a slow rise into the idle stance.",
		rig = "player",
		rigScale = 1,
		naturalSpeed = nil,
	},
	player_double_jump_v81 = {
		name = "player_double_jump_v81",
		id = 79935207032511,
		assetId = "rbxassetid://79935207032511",
		length = 20 / 30,
		frames = 20,
		loop = false,
		priority = "Action",
		use = "Heavy player double-jump one-shot: small dip, knees tucked high, then legs and arms extend, settling to the idle stance.",
		rig = "player",
		rigScale = 1,
		naturalSpeed = nil,
	},
}

-- Direct clip name -> numeric asset id map, derived from Clips.
AnimCatalog.Ids = {}
-- Clip names grouped by priority name (Idle, Movement, Action), in order.
AnimCatalog.Groups = { Idle = {}, Movement = {}, Action = {} }
for _, name in ipairs(AnimCatalog.Order) do
	local clip = AnimCatalog.Clips[name]
	AnimCatalog.Ids[name] = clip.id
	local group = AnimCatalog.Groups[clip.priority]
	if group then
		table.insert(group, name)
	end
end

-- ANIM_V81 stage 1 heavy clips: loaded by R15AnimClips through AnimCatalog.get. They are not in
-- AnimCatalog.Order, so the original fifteen-clip order and animation_ids.json stay unchanged.
AnimCatalog.Stage1Order = { "idle_heavy_v81", "walk_heavy_v81" }
AnimCatalog.Stage2Order = { "hatch_pop_v81", "hatch_land_v81", "celebrate_v81", "carry_card_v81" }
AnimCatalog.HatchChain = { "hatch_pop_v81", "hatch_land_v81" }
AnimCatalog.Stage3Order = { "guardian_wake_v81", "guardian_roar_v81", "guardian_chase_v81", "guardian_catch_v81" }
AnimCatalog.GuardianWakeChain = { "guardian_wake_v81", "guardian_roar_v81" }
AnimCatalog.Stage4Order = {
	"player_sprint_heavy_v81",
	"player_slide_heavy_v81",
	"player_dodge_heavy_v81",
	"player_wall_run_v81",
	"player_land_heavy_v81",
	"player_double_jump_v81",
}
for _, name in ipairs(AnimCatalog.Stage1Order) do
	AnimCatalog.Ids[name] = AnimCatalog.Clips[name].id
end
for _, name in ipairs(AnimCatalog.Stage2Order) do
	AnimCatalog.Ids[name] = AnimCatalog.Clips[name].id
end
for _, name in ipairs(AnimCatalog.Stage3Order) do
	AnimCatalog.Ids[name] = AnimCatalog.Clips[name].id
end
for _, name in ipairs(AnimCatalog.Stage4Order) do
	AnimCatalog.Ids[name] = AnimCatalog.Clips[name].id
end

function AnimCatalog.get(name: string)
	return AnimCatalog.Clips[name]
end

function AnimCatalog.assetId(name: string): string?
	local clip = AnimCatalog.Clips[name]
	return clip and clip.assetId or nil
end

function AnimCatalog.numericId(name: string): number?
	local clip = AnimCatalog.Clips[name]
	return clip and clip.id or nil
end

function AnimCatalog.isLoop(name: string): boolean
	local clip = AnimCatalog.Clips[name]
	return clip ~= nil and clip.loop == true
end

function AnimCatalog.length(name: string): number?
	local clip = AnimCatalog.Clips[name]
	return clip and clip.length or nil
end

-- Returns a copy of the ordered clip names so callers cannot mutate AnimCatalog.Order.
function AnimCatalog.names(): { string }
	return table.clone(AnimCatalog.Order)
end

-- ===== Clip choice per state (pure, tested by the Lune tests) =====
-- Roblox stock R15 clips stay as the fallback whenever a custom track is not loaded on a rig.
AnimCatalog.StockFallback = { idle = "idle", walk = "walk", run = "run" }

-- Clips loaded once on every R15 rig: 13 on a unit (the ANIM_V81 stage 1-2 clips plus the original
-- seven kept for old references), 7 on a guardian (old 3 plus stage 3), 2 on a player avatar for pull/carry.
AnimCatalog.UnitClips = {
	"idle_breathe",
	"idle_look",
	"walk_bouncy",
	"run_fast",
	"celebrate",
	"carry_card",
	"struggle_pull",
	"idle_heavy_v81",
	"walk_heavy_v81",
	"hatch_pop_v81",
	"hatch_land_v81",
	"celebrate_v81",
	"carry_card_v81",
}
AnimCatalog.GuardianClips = {
	"run_fast",
	"guardian_roar",
	"guardian_carry",
	"guardian_wake_v81",
	"guardian_roar_v81",
	"guardian_chase_v81",
	"guardian_catch_v81",
}
AnimCatalog.PlayerClips = { "struggle_pull", "carry_card" }
-- Six player movement clips, loaded by the client PlayerAnimLogic state map (not by HatchServer).
AnimCatalog.PlayerMovementClips = {
	"player_sprint",
	"player_slide",
	"player_dodge_roll",
	"player_wall_run",
	"player_double_jump",
	"player_land",
	"player_sprint_heavy_v81",
	"player_slide_heavy_v81",
	"player_dodge_heavy_v81",
	"player_wall_run_v81",
	"player_land_heavy_v81",
	"player_double_jump_v81",
}

-- Fade times in seconds: soft for loops, short for one-shot actions.
AnimCatalog.FadeLoop = 0.2
AnimCatalog.FadeAction = 0.1

-- Unit R15 clip for a state: "idle" uses idle_heavy_v81, "walk" uses walk_heavy_v81 (ANIM_V81 stage 1),
-- "run" uses run_fast, "celebrate" / "carry" / "pull" use their action clips. The stock R15 clips stay
-- as the fallback whenever a custom track is not loaded. Returns clipName, isCustom.
function AnimCatalog.unitClipFor(state: string, run: boolean?, idleToggle: boolean?)
	if state == "idle" then
		return "idle_heavy_v81", true
	elseif state == "walk" then
		return "walk_heavy_v81", true
	elseif state == "run" then
		return "run_fast", true
	elseif state == "hatch" then
		return "hatch_pop_v81", true
	elseif state == "celebrate" then
		return "celebrate_v81", true
	elseif state == "carry" then
		return "carry_card_v81", true
	elseif state == "pull" then
		return "struggle_pull", true
	end
	return AnimCatalog.StockFallback[state] or "idle", false
end

-- Guardian R15 clip for a state: waking roars once (guardian_roar), chasing / overdrive sprint (run_fast),
-- returning with a card in hand walks heavy (guardian_carry). Sleeping and empty-handed returning use stock.
function AnimCatalog.guardianClipFor(state: string, cardCarried: boolean?)
	if state == "waking" then
		return "guardian_wake_v81", true
	elseif state == "chasing" or state == "overdrive" then
		return "guardian_chase_v81", true
	elseif state == "catch" then
		return "guardian_catch_v81", true
	elseif state == "returning" and cardCarried == true then
		return "guardian_carry", true
	end
	if state == "chasing" or state == "overdrive" then
		return "run", false
	elseif state == "returning" then
		return "walk", false
	end
	return "idle", false
end

-- Player avatar clip for a state: "pull" (pulling a buried card) and "carry" (carrying a card). nil = stock.
function AnimCatalog.playerClipFor(state: string)
	if state == "pull" then
		return "struggle_pull", true
	elseif state == "carry" then
		return "carry_card", true
	end
	return nil, false
end

function AnimCatalog.rigForClip(name: string): string?
	local clip = AnimCatalog.Clips[name]
	return clip and clip.rig or nil
end

-- Playback speed scale for a gait clip so its feet match the ground speed (nil for non-gait clips).
function AnimCatalog.animationSpeed(name: string, groundSpeed: number, rigScale: number?): number?
	local clip = AnimCatalog.Clips[name]
	if not clip or not clip.naturalSpeed or clip.naturalSpeed <= 0 then
		return nil
	end
	if type(groundSpeed) ~= "number" or groundSpeed <= 0 then
		return 1
	end
	local scale = tonumber(rigScale) or 1
	if scale <= 0 then
		scale = 1
	end
	return math.clamp(groundSpeed / (clip.naturalSpeed * scale), 0.4, 3.5)
end

return AnimCatalog
