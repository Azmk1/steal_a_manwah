-- vfx_wiring_v97_tests.luau: checks that the 12 VFX V81 effects are wired into the
-- 0.97.0 place scripts and that the guardian gantry sign shows the live 0.96 numbers.
-- Run from devtools/:  lune run vfxv81/vfx_wiring_v97_tests.luau

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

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

local function read(name)
	return fs.readFile("extracted/" .. name)
end

local function contains(src, needle, label)
	if string.find(src, needle, 1, true) == nil then
		error(label .. ": missing " .. needle, 2)
	end
end

local function lacks(src, needle, label)
	if string.find(src, needle, 1, true) ~= nil then
		error(label .. ": must not contain " .. needle, 2)
	end
end

local function count(src, needle)
	local n = 0
	local at = 1
	while true do
		local found = string.find(src, needle, at, true)
		if not found then
			break
		end
		n += 1
		at = found + #needle
	end
	return n
end

test("HatchClient: VFX V81 burst and ground ring replace the four old emitters", function()
	local src = read("StarterPlayer.StarterPlayerScripts.HatchClient.luau")
	contains(src, 'require(VfxV81:WaitForChild("VfxV81Player"))', "HatchClient VfxV81Player require")
	contains(src, 'vfx.play("hatch_burst_v81"', "HatchClient hatch burst")
	contains(src, 'vfx.play("hatch_land_ring_v81"', "HatchClient hatch ring")
	lacks(src, "streakBurst:Emit", "HatchClient old burst")
	lacks(src, "shardBurstCyan:Emit", "HatchClient old cyan shards")
	lacks(src, "shardBurstBlue:Emit", "HatchClient old blue shards")
	lacks(src, "shardBurstViolet:Emit", "HatchClient old violet shards")
	lacks(src, "makeBurstEmitter", "HatchClient old emitter setup")
end)

test("FeelLogic: rare hatch, guardian wake and guardian catch use VfxV81 definitions", function()
	local src = read("ReplicatedStorage.FeelLogic.luau")
	contains(src, 'name = "rare_flare_v81"', "rare flare")
	contains(src, 'name = "guardian_wake_smoke_v81"', "guardian wake smoke")
	contains(src, 'name = "guardian_catch_snatch_v81"', "guardian catch snatch")
	local snatchCount = count(src, 'name = "guardian_catch_snatch_v81"')
	if snatchCount ~= 2 then
		error("guardian catch snatch must cover caught_card and caught_pack, got " .. snatchCount, 2)
	end
	lacks(src, 'name = "shadow_smoke"', "old shadow smoke")
	lacks(src, 'name = "hatch_burst_2"', "old rare hatch burst")
end)

test("FeelController: plays VfxV81 rare, guardian wake and catch effects behind Slow Mode", function()
	local src = read("ReplicatedStorage.FeelController.luau")
	contains(src, 'require(VfxV81:WaitForChild("VfxV81Player"))', "FeelController VfxV81Player require")
	contains(src, 'if effects.vfx.kind == "VfxV81" then', "VfxV81 branch")
	contains(src, 'vfx81.play("rare_flare_v81"', "rare flare")
	contains(src, 'vfx81.play("rare_sheen_v81"', "rare sheen")
	contains(src, 'vfx81.play("guardian_wake_smoke_v81"', "wake smoke")
	contains(src, 'vfx81.play("guardian_wake_ring_v81"', "wake ring")
	contains(src, 'vfx81.play("guardian_catch_snatch_v81"', "catch snatch")
	contains(src, "if effects.vfx and not slow then", "Slow Mode gate")
end)

test("MovementVfx: dash whip uses VfxV81 with the dash CFrame", function()
	local src = read("StarterPlayer.StarterPlayerScripts.MovementVfx.MovementVfx.luau")
	contains(src, 'require(VfxV81:WaitForChild("VfxV81Player"))', "MovementVfx VfxV81Player require")
	contains(src, 'vfx81.play("dash_whip_v81", root.Position, { cframe = root.CFrame })', "dash whip call")
	contains(src, "VfxV81Player.new(fxFolder, localPlayer)", "MovementVfx controller in local folder")
end)

test("FeelRunner: routes vfx81 cues for primary and second effects", function()
	local src = read("StarterPlayer.StarterPlayerScripts.FeelRunner.luau")
	contains(src, 'require(VfxV81:WaitForChild("VfxV81Player"))', "FeelRunner VfxV81Player require")
	contains(src, 'elseif name == "vfx81" and type(payload) == "table" then', "vfx81 branch")
	contains(src, 'vfx.play(payload.effect, payload.position)', "primary play")
	contains(src, 'vfx.play(payload.second, payload.secondPosition)', "second play")
end)

test("HatchServer: sell duplicate emits sale coin spray at the sold unit", function()
	local src = read("ServerScriptService.HatchServer.luau")
	contains(src, 'local function vfxCue(player, payload)', "vfxCue helper")
	contains(src, 'audioCueRemote:FireClient(player, "vfx81", payload)', "vfx81 FireClient")
	contains(src, "local sprayPos = (actor and actor.root) and actor.root.Position or nil", "sold unit position")
	contains(src, 'effect = "sale_coin_spray_v81", position = sprayPos + Vector3.new(0, 1.5, 0)', "sale coin spray call")
end)

test("GameServer: rebirth emits pillar and flat ring through AudioCue vfx81", function()
	local src = read("ServerScriptService.GameServer.luau")
	contains(src, 'AudioCue:FireClient(player, "vfx81"', "GameServer vfx81 FireClient")
	contains(src, 'effect = "rebirth_pillar_v81"', "rebirth pillar")
	contains(src, 'second = "rebirth_ring_v81"', "rebirth ring")
	contains(src, "position = orb.Position + Vector3.new(0, 4, 0)", "pillar position")
	contains(src, "secondPosition = Vector3.new(orb.Position.X, orb.Position.Y - orb.Size.Y * 0.5 + 0.25, orb.Position.Z)", "ring position")
end)

test("TreadmillServer: fireAudioCue carries payload and sparks on upgrade and train bar", function()
	local src = read("ServerScriptService.TreadmillServer.luau")
	contains(src, "local function fireAudioCue(player, name, payload)", "fireAudioCue payload")
	contains(src, "audioCueRemote:FireClient(player, name, payload)", "payload forwarded")
	local sparkCount = count(src, 'effect = "station_train_spark_v81"')
	if sparkCount ~= 2 then
		error("station train spark must be wired on upgrade and train bar, got " .. sparkCount, 2)
	end
	contains(src, 'position = deck.Position + Vector3.new(0, 0.4, 0)', "spark deck position")
end)

test("guardian gantry sign shows 1.5 s and 2.5 studs, and no sign keeps the old numbers", function()
	local game = roblox.deserializePlace(fs.readFile("../Place1.rbxl"))
	local oldWake = "GUARDIANS WAKE IN 1s"
	local oldCatch = "CATCH AT 3.5 STUDS"
	local wantWake = "GUARDIANS WAKE IN 1.5s"
	local wantCatch = "CATCH AT 2.5 STUDS"
	local foundWarn = false
	for _, d in ipairs(game:GetDescendants()) do
		if d:IsA("TextLabel") or d:IsA("TextButton") or d:IsA("TextBox") then
			local text = d.Text
			if string.find(text, oldWake, 1, true) or string.find(text, oldCatch, 1, true) then
				error("old guardian numbers still on " .. d:GetFullName() .. ": " .. text, 2)
			end
			if string.find(text, wantWake, 1, true) and string.find(text, wantCatch, 1, true) then
				foundWarn = true
			end
		end
	end
	if not foundWarn then
		error("guardian gantry sign with 1.5 s / 2.5 studs not found", 2)
	end
end)

print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, passed + failed))
if failed > 0 then
	for _, f in ipairs(failures) do
		print("  - " .. f)
	end
	process.exit(1)
end
