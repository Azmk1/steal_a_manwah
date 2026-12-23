-- AnimCatalog: shared R15 character animation ids for Steal a Manhwa Pack.
-- Pure data + helpers, no Roblox APIs: require(ServerStorage.AnimCatalog) on the server,
-- and the Lune tests load it straight from ServerStorage/AnimCatalog.lua.
--
-- All nine clips share the standard R15 skeleton at 30 fps, so one clip works for every unit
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

return AnimCatalog
