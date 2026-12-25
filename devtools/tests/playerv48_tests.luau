-- playerv48_tests.luau: tests for the 0.48.0 player movement animation pass.
-- Checks the pure state-to-clip map (ReplicatedStorage/PlayerAnimLogic), the uploaded clip ids,
-- the catalog agreement, the six local clip files, and MovementClient wiring.
-- Run from devtools/:  lune run tests/playerv48_tests.luau

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")

local BASE = getfenv(0)

local function sandbox(extra)
	return setmetatable(extra or {}, { __index = BASE })
end

local function loadModule(path, env)
	local src = fs.readFile(path)
	local chunk, err = loadstring(src, "@" .. path)
	if not chunk then
		error("Could not compile " .. path .. ": " .. tostring(err))
	end
	setfenv(chunk, env)
	return chunk()
end

local passed, failed = 0, 0
local failures = {}

local function test(name, fn)
	local ok, err = pcall(fn)
	if ok then
		passed += 1
	else
		failed += 1
		table.insert(failures, name .. ": " .. tostring(err))
		print("FAIL " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual, expected, label)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", label, tostring(expected), tostring(actual)), 2)
	end
end

local function check(cond, label)
	if not cond then
		error(label, 2)
	end
end

local function contains(text, needle, label)
	if string.find(text, needle, 1, true) == nil then
		error(label .. ": missing " .. needle, 2)
	end
end

local function copy(v)
	if type(v) ~= "table" then
		return v
	end
	local out = {}
	for k, x in pairs(v) do
		out[k] = copy(x)
	end
	return out
end

local Logic = loadModule("extracted/ReplicatedStorage.PlayerAnimLogic.luau", sandbox({}))
local AnimCatalog = loadModule("extracted/ServerStorage.AnimCatalog.luau", sandbox({}))
local idsJson = serde.decode("json", fs.readFile("../animation_ids.json"))
local v81IdsJson = serde.decode("json", fs.readFile("animv81/asset_ids.json"))
local playerClips = serde.decode("json", fs.readFile("../anim/clips/player_animations.clips.json"))
local client = fs.readFile("extracted/StarterPlayer.StarterPlayerScripts.MovementClient.luau")

local EXPECTED_CLIPS = {
	sprint = "player_sprint_heavy_v81",
	slide = "player_slide_heavy_v81",
	dodge = "player_dodge_heavy_v81",
	wallrun = "player_wall_run_v81",
	doublejump = "player_double_jump_v81",
	land = "player_land_heavy_v81",
}

local OLD_NAMES = {
	sprint = "player_sprint",
	slide = "player_slide",
	dodge = "player_dodge_roll",
	wallrun = "player_wall_run",
	doublejump = "player_double_jump",
	land = "player_land",
}

local EXPECTED_IDS = {
	player_sprint_heavy_v81 = 89521406459027,
	player_slide_heavy_v81 = 108473292188389,
	player_dodge_heavy_v81 = 108727425215184,
	player_wall_run_v81 = 127015713597623,
	player_double_jump_v81 = 79935207032511,
	player_land_heavy_v81 = 85412154954566,
}

local EXPECTED_STOCK = {
	player_sprint_heavy_v81 = "rbxassetid://507767714",
	player_slide_heavy_v81 = "rbxassetid://507767714",
	player_dodge_heavy_v81 = "rbxassetid://507765000",
	player_wall_run_v81 = "rbxassetid://507767714",
	player_double_jump_v81 = "rbxassetid://507765000",
	player_land_heavy_v81 = "rbxassetid://507765000",
}

local OLD_IDS = {
	player_sprint = 72846752508747,
	player_slide = 79684904457655,
	player_dodge_roll = 135900050944513,
	player_wall_run = 78039145244588,
	player_double_jump = 135099817989796,
	player_land = 88410707135044,
}

local function idsEntry(name)
	for _, entry in ipairs(idsJson.clips) do
		if entry.name == name then
			return entry
		end
	end
	for _, entry in ipairs(v81IdsJson.clips) do
		if entry.name == name then
			return entry
		end
	end
	return nil
end

local function clipByName(name)
	for _, clip in ipairs(playerClips.clips) do
		if clip.name == name then
			return clip
		end
	end
	return nil
end

-- ===== State-to-clip map =====

test("map: six movement states each map to exactly one clip", function()
	eq(#Logic.StateOrder, 6, "state count")
	eq(#Logic.ClipNames, 6, "clip count")
	eq(#AnimCatalog.PlayerMovementClips, 12, "catalog movement clip count (6 old fallback plus 6 heavy)")
	for _, state in ipairs(Logic.StateOrder) do
		local oldName = OLD_NAMES[state]
		check(oldName ~= nil, "old fallback state " .. state)
		check(table.find(AnimCatalog.PlayerMovementClips, oldName) ~= nil, "old catalog fallback " .. oldName)
		check(Logic.Clips[oldName] ~= nil, "old logic fallback " .. oldName)
		eq(Logic.Clips[oldName].id, OLD_IDS[oldName], oldName .. " old logic id kept")
	end
	for i, state in ipairs(Logic.StateOrder) do
		local expectedName = EXPECTED_CLIPS[state]
		eq(expectedName ~= nil, true, "expected state " .. state)
		eq(Logic.States[state], expectedName, state .. " clip name")
		eq(Logic.ClipNames[i], expectedName, "clip order " .. i)
		check(table.find(AnimCatalog.PlayerMovementClips, expectedName) ~= nil, "catalog order " .. expectedName)
		local info = Logic.clipFor(state, false)
		check(info ~= nil, state .. " must resolve a clip")
		eq(info.name, expectedName, state .. " resolved name")
		eq(info.stock, false, state .. " uses the uploaded clip")
		eq(info.assetId, "rbxassetid://" .. tostring(EXPECTED_IDS[expectedName]), state .. " assetId")
		eq(info.priority, "Action", state .. " priority")
		check(info.length >= 0.4 and info.length <= 1.0, state .. " clip length 0.4-1.0s")
	end
	-- Every clip name appears once; no state maps to another state's clip.
	local seen = {}
	for _, state in ipairs(Logic.StateOrder) do
		local name = Logic.States[state]
		check(not seen[name], "duplicate clip mapping " .. tostring(name))
		seen[name] = true
	end
end)

test("map: normal and unknown states have no clip and leaving a state stops it", function()
	eq(Logic.clipFor("normal", false), nil, "normal state has no clip")
	eq(Logic.clipFor("idle", false), nil, "idle state has no clip")
	eq(Logic.clipFor("nope", false), nil, "unknown state has no clip")
	eq(Logic.shouldPlay("player_sprint", Logic.clipFor("normal", false)), false, "nil clip is not played")
	-- Source: the client stops its own track when a state resolves to nil.
	contains(client, "local desired = PlayerAnimLogic.clipFor(animState, slowMode)", "client clipFor call")
	contains(client, "if not desired then", "client nil-state branch")
	contains(client, "stopPlayerAnim(0.1)", "client stops the clip on state exit")
	contains(client, "playerAnim.currentClip = nil", "client clears the current clip")
	-- The default animation set is never stopped; only our own track is stopped.
	contains(client, "Only our own Action tracks are stopped", "default set stays untouched")
	check(string.find(client, "stopAll", 1, true) == nil, "MovementClient must not stop the default set")
end)

test("map: missing id falls back to a stock R15 clip", function()
	for _, state in ipairs(Logic.StateOrder) do
		local raw = loadModule("extracted/ReplicatedStorage.PlayerAnimLogic.luau", sandbox({}))
		local name = raw.States[state]
		eq(name, EXPECTED_CLIPS[state], state .. " clip name")
		raw.Clips[name].id = nil
		local info = raw.clipFor(state, false)
		check(info ~= nil, state .. " fallback must resolve")
		eq(info.stock, true, state .. " fallback stock flag")
		eq(info.assetId, EXPECTED_STOCK[name], state .. " fallback stock id")
		eq(info.name, name, state .. " fallback keeps the clip name")
		eq(raw.shouldPlay(nil, info), true, state .. " fallback is playable")
	end
	-- Also a zero id and a bad stock id fall back safely.
	local raw = loadModule("extracted/ReplicatedStorage.PlayerAnimLogic.luau", sandbox({}))
	raw.Clips.player_land_heavy_v81.id = 0
	eq(raw.clipFor("land", false).assetId, "rbxassetid://507765000", "zero id uses stock jump")
	raw.Clips.player_land_heavy_v81.stockId = nil
	eq(raw.clipFor("land", false), nil, "no stock id means no clip")
end)

test("map: SLOW MODE keeps only the run clip and drops the rest", function()
	local allowed = Logic.allowedClipNames(true)
	eq(#allowed, 1, "slow mode keeps one clip")
	eq(allowed[1], "player_sprint_heavy_v81", "slow mode keeps the sprint/run clip")
	local sprint = Logic.clipFor("sprint", true)
	check(sprint ~= nil, "slow mode still plays the run clip")
	eq(sprint.name, "player_sprint_heavy_v81", "slow mode run clip")
	for _, state in ipairs({ "slide", "dodge", "wallrun", "doublejump", "land" }) do
		eq(Logic.clipFor(state, true), nil, "slow mode drops " .. state)
	end
	local all = Logic.allowedClipNames(false)
	eq(#all, 6, "normal mode allows six clips")
	-- Source: SLOW MODE is read from the attribute, passed to clipFor, and drops non-run tracks.
	contains(client, 'player:GetAttribute("SlowMode") == true', "SlowMode attribute read")
	contains(client, "syncPlayerAnim(hum, animState, slowMode)", "slow mode passed to animation sync")
	contains(client, "dropNonRunTracks()", "slow mode drops non-run tracks")
	contains(client, "clip.slowMode ~= true", "slow mode filter")
	-- Movement itself still uses the existing slow-mode speed call, so the toggle stays graphics-only.
	contains(client, "MovementMath.slowModeSpeed(baseSpeed, slowMode)", "movement speed path unchanged")
	-- Loading only the run clip in slow mode leaves at most one movement track in the cache.
	local fresh = loadModule("extracted/ReplicatedStorage.PlayerAnimLogic.luau", sandbox({}))
	for _, name in ipairs(fresh.allowedClipNames(true)) do
		eq(fresh.Clips[name].slowMode, true, name .. " allowed in slow mode")
	end
end)

test("map: no clip is requested twice in a row", function()
	local current = nil
	local requests = {}
	local function step(state)
		local clip = Logic.clipFor(state, false)
		if not clip then
			current = nil
			return
		end
		if Logic.shouldPlay(current, clip) then
			table.insert(requests, clip.name)
			current = clip.name
		end
	end
	for _ = 1, 5 do
		step("sprint")
	end
	for _ = 1, 4 do
		step("slide")
	end
	step("normal")
	for _ = 1, 3 do
		step("sprint")
	end
	step("dodge")
	step("dodge")
	step("normal")
	step("land")
	step("land")
	eq(#requests, 5, "request count")
	eq(requests[1], "player_sprint_heavy_v81", "first request")
	eq(requests[2], "player_slide_heavy_v81", "second request")
	eq(requests[3], "player_sprint_heavy_v81", "third request after leaving state")
	eq(requests[4], "player_dodge_heavy_v81", "fourth request")
	eq(requests[5], "player_land_heavy_v81", "fifth request after leaving dodge")
	local last = nil
	for _, name in ipairs(requests) do
		check(name ~= last, "back-to-back duplicate request " .. tostring(name))
		last = name
	end
	eq(Logic.shouldPlay("player_sprint_heavy_v81", Logic.clipFor("sprint", false)), false, "same clip blocks a second request")
	eq(Logic.shouldPlay(nil, Logic.clipFor("sprint", false)), true, "first clip is requested")
end)

-- ===== Recorded ids and catalog agreement =====

test("ids: each movement clip is uploaded, Approved, and recorded next to the existing list", function()
	for _, name in ipairs(Logic.ClipNames) do
		local entry = idsEntry(name)
		check(entry ~= nil, "ids entry missing for " .. name)
		eq(tostring(entry.id), tostring(EXPECTED_IDS[name]), name .. " numeric id")
		eq(entry.assetId, "rbxassetid://" .. tostring(EXPECTED_IDS[name]), name .. " assetId")
		eq(entry.moderationState, "Approved", name .. " must be Approved before publish")
		check(entry.fallback ~= true, name .. " must not need the stock fallback")
		eq(entry.rig, "player", name .. " rig")
		-- catalog next to the existing clip list
		local clip = AnimCatalog.get(name)
		check(clip ~= nil, "catalog missing " .. name)
		eq(tostring(clip.id), tostring(EXPECTED_IDS[name]), name .. " catalog id")
		eq(clip.assetId, entry.assetId, name .. " catalog assetId")
		eq(AnimCatalog.rigForClip(name), "player", name .. " catalog rig")
		eq(AnimCatalog.isLoop(name), Logic.Clips[name].loop, name .. " catalog loop")
		eq(Logic.Clips[name].id, EXPECTED_IDS[name], name .. " logic id")
		eq(Logic.Clips[name].stockId, EXPECTED_STOCK[name], name .. " stock fallback")
		eq(Logic.Clips[name].priority, "Action", name .. " logic priority")
		eq(AnimCatalog.Clips[name].priority, "Action", name .. " catalog priority")
		local clipEntry = idsEntry(name)
		check(math.abs(clipEntry.length - Logic.Clips[name].length) < 1e-3, name .. " length matches logic")
		eq(clipEntry.displayName, name, name .. " exact display name")
	end
	eq(AnimCatalog.get("player_sprint_heavy_v81").naturalSpeed, 16, "heavy sprint natural speed")
	eq(AnimCatalog.get("player_wall_run_v81").naturalSpeed, 12, "heavy wall run natural speed")
	eq(AnimCatalog.isLoop("player_sprint_heavy_v81"), true, "heavy sprint loops")
	eq(AnimCatalog.isLoop("player_slide_heavy_v81"), false, "heavy slide is one-shot")
	eq(AnimCatalog.isLoop("player_wall_run_v81"), true, "heavy wall run loops")
	eq(AnimCatalog.isLoop("player_dodge_heavy_v81"), false, "heavy dodge is one-shot")
	eq(AnimCatalog.isLoop("player_double_jump_v81"), false, "heavy double jump is one-shot")
	eq(AnimCatalog.isLoop("player_land_heavy_v81"), false, "heavy land is one-shot")
	-- Old clips and catalog entries stay as fallback.
	eq(AnimCatalog.get("player_sprint").naturalSpeed, 12, "old sprint natural speed kept")
	eq(AnimCatalog.get("player_wall_run").naturalSpeed, 12, "old wall run natural speed kept")
	eq(AnimCatalog.isLoop("player_sprint"), true, "old sprint loops")
	eq(AnimCatalog.isLoop("player_slide"), true, "old slide loops")
	eq(AnimCatalog.isLoop("player_wall_run"), true, "old wall run loops")
	eq(AnimCatalog.isLoop("player_land"), false, "old land is one-shot")
end)

-- ===== Local clip files =====

test("clips: six old local player clips stay 0.4-1.0s and loop cleanly; heavy clips have ids and matching lengths", function()
	eq(#playerClips.clips, 6, "player clip count")
	for _, name in ipairs(Logic.ClipNames) do
		local entry = idsEntry(name)
		check(entry ~= nil, "heavy asset id entry missing " .. name)
		eq(entry.rig, "player", name .. " heavy rig")
		check(entry.length >= 0.4 and entry.length <= 1.0, name .. " heavy length 0.4-1.0s")
		eq(entry.loop, Logic.Clips[name].loop, name .. " heavy loop flag")
	end
	for _, state in ipairs(Logic.StateOrder) do
		local name = OLD_NAMES[state]
		local clip = clipByName(name)
		check(clip ~= nil, "missing local clip " .. name)
		eq(clip.rig, "player", name .. " rig")
		eq(clip.rigType, "R15", name .. " rigType")
		check(clip.duration >= 0.4 and clip.duration <= 1.0, name .. " duration in 0.4-1.0s")
		eq(clip.frames, math.floor(clip.duration * 30 + 0.5), name .. " 30 fps frames")
		eq(clip.loop, Logic.Clips[name].loop, name .. " loop flag")
		check(clip.priority == "Action", name .. " priority")
		check(#clip.keyframes > 0, name .. " keyframes")
		local firstRoot, lastRoot = nil, nil
		local byBoneTime = {}
		for _, k in ipairs(clip.keyframes) do
			check(k.bone ~= "Camera", name .. " must not animate a camera")
			byBoneTime[k.bone .. "@" .. tostring(k.time)] = k
			if k.bone == "HumanoidRootPart" then
				firstRoot = firstRoot or k.position
				lastRoot = k.position
				for axis = 1, 3 do
					check(math.abs(k.position[axis] - 0.0) < 1e-6 or math.abs(k.position[axis] - firstRoot[axis]) < 1e-6,
						name .. " root motion on axis " .. axis)
				end
			end
		end
		check(firstRoot ~= nil and lastRoot ~= nil, name .. " root keyframes")
		for axis = 1, 3 do
			check(math.abs(firstRoot[axis] - lastRoot[axis]) < 1e-6, name .. " root moves over the clip")
		end
		if clip.loop then
			local tEnd = clip.frames / 30
			for _, k in ipairs(clip.keyframes) do
				if math.abs(k.time - 0) < 1e-6 then
					local k2 = byBoneTime[k.bone .. "@" .. tostring(tEnd)]
					check(k2 ~= nil, name .. " missing end key for " .. k.bone)
					for axis = 1, 3 do
						check(math.abs(k.position[axis] - k2.position[axis]) < 1e-6, name .. " loop position " .. k.bone)
					end
					for i = 1, 4 do
						check(math.abs(k.rotation[i] - k2.rotation[i]) < 1e-5, name .. " loop rotation " .. k.bone)
					end
				end
			end
		end
	end
end)

-- ===== Client wiring =====

test("wiring: sprint, slide, dodge, wall run, double jump and land each play their clip", function()
	contains(client, 'require(ReplicatedStorage:WaitForChild("PlayerAnimLogic"))', "client requires PlayerAnimLogic")
	contains(client, "PlayerAnimLogic.clipFor(animState, slowMode)", "client uses the pure state map")
	contains(client, "PlayerAnimLogic.shouldPlay(playerAnim.currentClip, desired)", "client de-dupes requests")
	contains(client, 'transientAnim = "double_jump"', "double jump triggers its clip")
	contains(client, 'transientAnim = "land"', "landing triggers its clip")
	contains(client, "now - airborneStart > 0.12", "landing uses the existing airborne threshold")
	contains(client, "airJumpsLeft(airJumpsUsed, MovementMath.MaxAirJumps) > 0", "double jump uses the existing air jump check")
	contains(client, 'state = "dodge"', "dodge state unchanged")
	contains(client, 'state = "slide"', "slide state unchanged")
	contains(client, 'state = "wallrun"', "wall run state unchanged")
	contains(client, 'state = "sprint"', "sprint state unchanged")
	contains(client, "local animState = state", "animation state stays separate from movement state")
	contains(client, "local moveSpeed = MovementMath.slowModeSpeed(baseSpeed, slowMode)", "movement speed untouched")
	contains(client, "local targetSpeed = if sprintActive then MovementMath.sprintSpeed(moveSpeed) else moveSpeed", "sprint speed untouched")
	contains(client, "hum.WalkSpeed = currentSpeed", "walk speed ramps through the shared acceleration step")
	contains(client, "MovementMath.fovTarget(state)", "camera FOV still driven by the movement state")
	check(string.find(client, "CameraOffset = Vector3.new", 1, true) ~= nil, "existing camera dip kept")
end)

test("wiring: loader uses Animator:LoadAnimation with Action priority, loop and speed sync", function()
	contains(client, 'Instance.new("Animator")', "creates animator if missing")
	contains(client, "animator:LoadAnimation(anim)", "uses Animator:LoadAnimation")
	contains(client, "anim.AnimationId = clipInfo.assetId", "animation id from the state map")
	contains(client, "track.Looped = clipInfo.loop == true", "loop flag from the clip")
	contains(client, "track.Priority = Enum.AnimationPriority.Action", "Action priority")
	contains(client, "track:Play(fade, 1, speed)", "plays with fade and speed")
	contains(client, "groundSpeed / desired.naturalSpeed", "gait speed sync")
	contains(client, "if desired.loop then 0.12 else 0.06", "loop and one-shot fade")
	contains(client, "clearPlayerAnim()", "clears tracks on respawn and death")
	contains(client, 'anim.Name = "PlayerAnim_" .. clipInfo.name', "own animation names leave pull/carry clips alone")
end)

-- ===== Summary =====
local total = passed + failed
print()
print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, total))
if failed > 0 then
	for _, line in ipairs(failures) do
		print("  FAILED: " .. line)
	end
	process.exit(1)
end
