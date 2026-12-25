-- PlayerAnimLogic: pure state-to-clip map for the player movement animation pass.
-- No Roblox APIs: MovementClient requires this on the client and the Lune tests load it
-- straight from ReplicatedStorage/PlayerAnimLogic.luau.
--
-- One movement state maps to exactly one clip (ANIM_PLAYER_V81 heavy clips; old clips stay in Clips
-- as the fallback):
--   sprint -> player_sprint_heavy_v81      slide -> player_slide_heavy_v81
--   dodge  -> player_dodge_heavy_v81       wallrun -> player_wall_run_v81
--   doublejump -> player_double_jump_v81   land -> player_land_heavy_v81
-- Each state returns either its uploaded Animation id or a stock R15 fallback id.
-- SLOW MODE is a graphics toggle here: it keeps only the run clip and drops the rest.

local PlayerAnimLogic = {}

-- Official Roblox R15 stock animation ids (used only when a custom clip id is missing).
PlayerAnimLogic.StockIds = {
	Idle = "rbxassetid://507766666",
	Walk = "rbxassetid://507777826",
	Run = "rbxassetid://507767714",
	Jump = "rbxassetid://507765000",
	Fall = "rbxassetid://507767968",
}

PlayerAnimLogic.SlowModeState = "sprint"

-- Uploaded clip names in task order.
PlayerAnimLogic.ClipNames = {
	"player_sprint_heavy_v81",
	"player_slide_heavy_v81",
	"player_dodge_heavy_v81",
	"player_wall_run_v81",
	"player_double_jump_v81",
	"player_land_heavy_v81",
}

PlayerAnimLogic.StateOrder = { "sprint", "slide", "dodge", "wallrun", "doublejump", "land" }

-- One state = one clip. Unknown states and "normal" have no custom clip.
PlayerAnimLogic.States = {
	sprint = "player_sprint_heavy_v81",
	slide = "player_slide_heavy_v81",
	dodge = "player_dodge_heavy_v81",
	wallrun = "player_wall_run_v81",
	doublejump = "player_double_jump_v81",
	land = "player_land_heavy_v81",
}

-- id is the numeric Animation asset id, stockId is the stock R15 fallback.
-- slowMode marks the clips kept while SLOW MODE is on (only the run clip).
PlayerAnimLogic.Clips = {
	player_sprint = {
		id = 72846752508747,
		length = 0.5,
		loop = true,
		priority = "Action",
		naturalSpeed = 12,
		stockId = PlayerAnimLogic.StockIds.Run,
		slowMode = true,
	},
	player_slide = {
		id = 79684904457655,
		length = 0.6,
		loop = true,
		priority = "Action",
		naturalSpeed = nil,
		stockId = PlayerAnimLogic.StockIds.Run,
		slowMode = false,
	},
	player_dodge_roll = {
		id = 135900050944513,
		length = 0.4,
		loop = false,
		priority = "Action",
		naturalSpeed = nil,
		stockId = PlayerAnimLogic.StockIds.Jump,
		slowMode = false,
	},
	player_wall_run = {
		id = 78039145244588,
		length = 0.5,
		loop = true,
		priority = "Action",
		naturalSpeed = 12,
		stockId = PlayerAnimLogic.StockIds.Run,
		slowMode = false,
	},
	player_double_jump = {
		id = 135099817989796,
		length = 0.4,
		loop = false,
		priority = "Action",
		naturalSpeed = nil,
		stockId = PlayerAnimLogic.StockIds.Jump,
		slowMode = false,
	},
	player_land = {
		id = 88410707135044,
		length = 0.4,
		loop = false,
		priority = "Action",
		naturalSpeed = nil,
		stockId = PlayerAnimLogic.StockIds.Jump,
		slowMode = false,
	},
	player_sprint_heavy_v81 = {
		id = 89521406459027,
		length = 0.667,
		loop = true,
		priority = "Action",
		naturalSpeed = 16,
		stockId = PlayerAnimLogic.StockIds.Run,
		slowMode = true,
	},
	player_slide_heavy_v81 = {
		id = 108473292188389,
		length = 0.733,
		loop = false,
		priority = "Action",
		naturalSpeed = nil,
		stockId = PlayerAnimLogic.StockIds.Run,
		slowMode = false,
	},
	player_dodge_heavy_v81 = {
		id = 108727425215184,
		length = 0.8,
		loop = false,
		priority = "Action",
		naturalSpeed = nil,
		stockId = PlayerAnimLogic.StockIds.Jump,
		slowMode = false,
	},
	player_wall_run_v81 = {
		id = 127015713597623,
		length = 0.667,
		loop = true,
		priority = "Action",
		naturalSpeed = 12,
		stockId = PlayerAnimLogic.StockIds.Run,
		slowMode = false,
	},
	player_double_jump_v81 = {
		id = 79935207032511,
		length = 0.667,
		loop = false,
		priority = "Action",
		naturalSpeed = nil,
		stockId = PlayerAnimLogic.StockIds.Jump,
		slowMode = false,
	},
	player_land_heavy_v81 = {
		id = 85412154954566,
		length = 0.867,
		loop = false,
		priority = "Action",
		naturalSpeed = nil,
		stockId = PlayerAnimLogic.StockIds.Jump,
		slowMode = false,
	},
}

local function isAssetId(value: any): boolean
	return type(value) == "string" and string.match(value, "^rbxassetid://%d+$") ~= nil
end

-- Returns a fresh clip info table: { name, assetId, stock, loop, naturalSpeed, priority, length }.
-- nil means no custom clip for this state (normal movement or a state dropped by SLOW MODE).
function PlayerAnimLogic.clipFor(state: string, slowMode: boolean?)
	local clipName = if type(state) == "string" then PlayerAnimLogic.States[state] else nil
	local clip = clipName and PlayerAnimLogic.Clips[clipName] or nil
	if not clip then
		return nil
	end
	if slowMode == true and clip.slowMode ~= true then
		return nil
	end
	local customId = "rbxassetid://" .. tostring(clip.id)
	if type(clip.id) == "number" and clip.id > 0 then
		return {
			name = clipName,
			assetId = customId,
			stock = false,
			loop = clip.loop == true,
			naturalSpeed = clip.naturalSpeed,
			priority = clip.priority,
			length = clip.length,
		}
	end
	if not isAssetId(clip.stockId) then
		return nil
	end
	return {
		name = clipName,
		assetId = clip.stockId,
		stock = true,
		loop = clip.loop == true,
		naturalSpeed = nil,
		priority = clip.priority,
		length = clip.length,
	}
end

-- True only when the next clip differs from the one already playing (never request twice in a row).
function PlayerAnimLogic.shouldPlay(currentClip: string?, clip: any): boolean
	if type(clip) ~= "table" or type(clip.name) ~= "string" then
		return false
	end
	return clip.name ~= currentClip
end

-- Clip names the client may load for the current SLOW MODE setting, in task order.
function PlayerAnimLogic.allowedClipNames(slowMode: boolean?): { string }
	local out = {}
	for _, name in ipairs(PlayerAnimLogic.ClipNames) do
		local clip = PlayerAnimLogic.Clips[name]
		if clip and (slowMode ~= true or clip.slowMode == true) then
			table.insert(out, name)
		end
	end
	return out
end

-- Duration in seconds for a movement state's clip (nil for unknown states).
function PlayerAnimLogic.clipLength(state: string): number?
	local clipName = if type(state) == "string" then PlayerAnimLogic.States[state] else nil
	local clip = clipName and PlayerAnimLogic.Clips[clipName] or nil
	return if clip then clip.length else nil
end

return PlayerAnimLogic
