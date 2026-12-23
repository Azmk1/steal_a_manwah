-- movement_vfx_tests.luau: table-driven tests for MovementVfxMath.
-- Loads the exported MovementVfxMath module from extracted/ in a sandbox, like
-- run_tests.luau, so the tests check the script that is inside Place1.rbxl.
-- Run from devtools/:  lune run tests/movement_vfx_tests.luau

local fs = require("@lune/fs")
local process = require("@lune/process")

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

-- Find the module: exported place script first, then the movement source.
local mathPath = "extracted/StarterPlayer.StarterPlayerScripts.MovementVfx.MovementVfxMath.luau"
if not fs.isFile(mathPath) then
	mathPath = "movement/MovementVfxMath.luau"
end

local M = loadModule(mathPath, sandbox({}))

local passed, failed = 0, 0
local failures = {}

local function approx(a, b)
	if type(a) ~= "number" or type(b) ~= "number" then
		return false
	end
	local scale = math.max(1, math.abs(b))
	return math.abs(a - b) <= 1e-9 * scale
end

local function check(cond, msg)
	if not cond then
		error(msg or "check failed", 2)
	end
end

local function eq(actual, expected, label)
	label = label or "value"
	if type(expected) == "number" then
		check(
			approx(actual, expected),
			string.format("%s: expected %s, got %s", label, tostring(expected), tostring(actual))
		)
	else
		check(actual == expected, string.format("%s: expected %s, got %s", label, tostring(expected), tostring(actual)))
	end
end

local function test(name, fn)
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		failed += 1
		table.insert(failures, name .. " -> " .. tostring(err))
		print("FAIL  " .. name .. " -> " .. tostring(err))
	end
end

-- ===== 1. Basic helpers =====
test("clamp keeps values in range and turns NaN into lo", function()
	eq(M.clamp(5, 0, 10), 5, "inside")
	eq(M.clamp(-3, 0, 10), 0, "below")
	eq(M.clamp(42, 0, 10), 10, "above")
	eq(M.clamp(0 / 0, 2, 10), 2, "NaN")
end)

test("lerp blends and clamps t", function()
	eq(M.lerp(10, 20, 0), 10, "t=0")
	eq(M.lerp(10, 20, 1), 20, "t=1")
	eq(M.lerp(10, 20, 0.5), 15, "t=0.5")
	eq(M.lerp(10, 20, 3), 20, "t>1 clamps")
	eq(M.lerp(10, 20, -1), 10, "t<0 clamps")
end)

test("smoothstep hits the edges and the middle", function()
	eq(M.smoothstep(0, 1, 0), 0, "x=0")
	eq(M.smoothstep(0, 1, 1), 1, "x=1")
	eq(M.smoothstep(0, 1, 0.5), 0.5, "x=0.5")
	eq(M.smoothstep(0, 1, 2), 1, "x>1")
	eq(M.smoothstep(0, 1, -2), 0, "x<0")
	eq(M.smoothstep(2, 2, 1.9), 0, "zero-width below")
	eq(M.smoothstep(2, 2, 2.1), 1, "zero-width above")
end)

-- ===== 2. Wind intensity vs speed =====
test("windIntensity = 0 at base walk speed 16", function()
	eq(M.BaseSpeed, 16, "BaseSpeed")
	eq(M.windIntensity(16), 0, "speed 16")
	eq(M.windIntensity(0), 0, "speed 0")
	eq(M.windIntensity(-10), 0, "negative speed")
	eq(M.windIntensity(12), 0, "slow mode speed 8..16")
end)

test("windIntensity = 1 at full wind speed 28 and above", function()
	eq(M.FullWindSpeed, 28, "FullWindSpeed")
	eq(M.windIntensity(28), 1, "speed 28")
	eq(M.windIntensity(60), 1, "speed 60")
end)

test("windIntensity rises with speed and matches smoothstep at 22", function()
	local mid = M.windIntensity(22)
	eq(mid, M.smoothstep(0, 1, 0.5), "speed 22 = halfway smoothstep")
	local last = 0
	for speed = 16, 28 do
		local v = M.windIntensity(speed)
		check(v >= last, "not monotonic at " .. speed)
		check(v >= 0 and v <= 1, "out of range at " .. speed)
		last = v
	end
end)

test("windIntensity accepts a custom base speed", function()
	eq(M.windIntensity(12, 12), 0, "12 at base 12")
	eq(M.windIntensity(21, 12), 1, "21 at base 12 = full")
	check(M.windIntensity(17, 12) > 0 and M.windIntensity(17, 12) < 1, "between")
	eq(M.windIntensity(20, 0), 0, "bad base speed")
end)

-- ===== 3. Particle rates =====
test("streakRate is zero at walk speed and maxRate at sprint top", function()
	eq(M.streakRate(16, 24), 0, "base speed")
	eq(M.streakRate(28, 24), 24, "full wind")
	check(M.streakRate(24, 24) > 0 and M.streakRate(24, 24) < 24, "mid sprint")
	check(M.streakRate(24, 24) < M.streakRate(26, 24), "stronger with speed")
end)

test("ambientRate is baseRate while walking and boosted at sprint", function()
	eq(M.ambientRate(4, 16, 2), 4, "walking")
	eq(M.ambientRate(4, 28, 2), 12, "sprint top: 4 * (1 + 2)")
	check(M.ambientRate(4, 22, 2) > 4, "mid sprint boost")
end)

-- ===== 4. Trail curve =====
test("trailTransparency has 3 ordered keyframes that reach 1", function()
	local keys = M.trailTransparency(0)
	eq(#keys, 3, "key count")
	eq(keys[1].time, 0, "first time")
	eq(keys[3].time, 1, "last time")
	eq(keys[3].value, 1, "tail is invisible")
	for i = 1, 3 do
		check(keys[i].value >= 0 and keys[i].value <= 1, "value in range at " .. i)
		if i > 1 then
			check(keys[i].time > keys[i - 1].time, "time increases at " .. i)
		end
	end
end)

test("trail is more visible at higher intensity", function()
	local slow = M.trailTransparency(0)
	local fast = M.trailTransparency(1)
	eq(fast[1].value, 0.2, "full sprint head transparency")
	eq(fast[2].value, 0.48, "full sprint middle transparency")
	eq(slow[1].value, 0.72, "idle head transparency")
	check(fast[1].value < slow[1].value, "head more solid when fast")
	check(fast[2].value < slow[2].value, "middle more solid when fast")
	eq(M.trailTransparency(5)[1].value, 0.2, "intensity above 1 clamps")
	eq(M.trailTransparency(-5)[1].value, 0.72, "intensity below 0 clamps")
end)

test("trailWidth grows with intensity and stays in range", function()
	eq(M.trailWidth(0, 2), 0.9, "slow width = 45% of max")
	eq(M.trailWidth(1, 2), 2, "fast width = max")
	eq(M.trailWidth(4, 2), 2, "clamped high")
	check(M.trailWidth(0.5, 2) > 0.9 and M.trailWidth(0.5, 2) < 2, "middle")
end)

test("trailActive turns on above a small threshold", function()
	eq(M.trailActive(0), false, "idle")
	eq(M.trailActive(0.05), false, "just below threshold")
	eq(M.trailActive(0.08), true, "at threshold")
	eq(M.trailActive(M.windIntensity(20)), true, "jogging")
end)

-- ===== 5. Quality scaling =====
test("qualityFor picks High, Medium and Low by device", function()
	eq(M.qualityFor(false, false), "High", "desktop")
	eq(M.qualityFor(true, false), "Medium", "touch phone")
	eq(M.qualityFor(true, true), "Low", "low-end phone")
	eq(M.qualityFor(false, true), "Low", "low-end even with keyboard")
end)

test("profiles scale down from High to Medium to Low", function()
	local high = M.profile("High")
	local medium = M.profile("Medium")
	local low = M.profile("Low")
	eq(high.name, "High", "high name")
	eq(medium.name, "Medium", "medium name")
	eq(low.name, "Low", "low name")
	check(high.particleMultiplier > medium.particleMultiplier, "particles high > medium")
	check(medium.particleMultiplier > low.particleMultiplier, "particles medium > low")
	check(high.lifetimeMultiplier > medium.lifetimeMultiplier, "lifetime high > medium")
	check(medium.lifetimeMultiplier > low.lifetimeMultiplier, "lifetime medium > low")
	check(high.maxStreaks > medium.maxStreaks and medium.maxStreaks > low.maxStreaks, "streak cap")
	check(high.ambientCount > medium.ambientCount and medium.ambientCount > low.ambientCount, "ambient count")
	eq(high.screenFlash, true, "high flash")
	eq(medium.screenFlash, true, "medium flash")
	eq(low.screenFlash, false, "low flash off")
	eq(low.sparksEnabled, false, "low sparks off")
	eq(M.profile("unknown"), high, "unknown falls back to High")
end)

-- ===== 6. Dash afterimages =====
test("dashAfterimageCount is 6 / 4 / 2", function()
	eq(M.dashAfterimageCount("High"), 6, "High")
	eq(M.dashAfterimageCount("Medium"), 4, "Medium")
	eq(M.dashAfterimageCount("Low"), 2, "Low")
end)

test("dashAfterimageLifetime shrinks on lower quality", function()
	eq(M.dashAfterimageLifetime("High"), 0.42, "High")
	eq(M.dashAfterimageLifetime("Medium"), 0.34, "Medium")
	eq(M.dashAfterimageLifetime("Low"), 0.26, "Low")
	check(M.dashAfterimageLifetime("Low") < M.dashAfterimageLifetime("High"), "low is shorter")
end)

test("dashAfterimageDelay spreads ghosts across the dash window", function()
	eq(M.dashAfterimageDelay(1, 6, 0.1), 0, "first ghost now")
	eq(M.dashAfterimageDelay(6, 6, 0.1), 0.1, "last ghost at window end")
	eq(M.dashAfterimageDelay(3, 6, 0.1), 0.04, "third ghost")
	eq(M.dashAfterimageDelay(1, 1, 0.1), 0, "single ghost")
	eq(M.dashAfterimageDelay(99, 6, 0.1), 0.1, "index clamps high")
	eq(M.dashAfterimageDelay(-2, 6, 0.1), 0, "index clamps low")
end)

test("dashAfterimageTransparency fades from 0.12 to 1", function()
	eq(M.dashAfterimageTransparency(0, 0.4), 0.12, "start")
	eq(M.dashAfterimageTransparency(0.4, 0.4), 1, "end")
	eq(M.dashAfterimageTransparency(1, 0.4), 1, "after end")
	local last = 0
	for i = 0, 20 do
		local v = M.dashAfterimageTransparency(i / 20 * 0.4, 0.4)
		check(v >= last, "monotonic at " .. i)
		check(v >= 0.12 and v <= 1, "in range at " .. i)
		last = v
	end
	eq(M.dashAfterimageTransparency(0, 0), 1, "zero lifetime is invisible")
end)

test("dashAfterimageScale swells from 1 to 1.12 and clamps", function()
	eq(M.dashAfterimageScale(0, 0.4), 1, "start")
	check(approx(M.dashAfterimageScale(0.4, 0.4), 1.12), "end")
	check(approx(M.dashAfterimageScale(2, 0.4), 1.12), "after end clamps")
	eq(M.dashAfterimageScale(0, 0), 1, "zero lifetime")
end)

-- ===== 7. Dash flash and speed ring =====
test("dashFlashAlpha starts at 0.32 and fades to 0", function()
	eq(M.dashFlashAlpha(0, 0.18), 0.32, "start")
	eq(M.dashFlashAlpha(0.18, 0.18), 0, "end")
	eq(M.dashFlashAlpha(1, 0.18), 0, "after end")
	eq(M.dashFlashAlpha(-1, 0.18), 0.32, "negative age clamps to start")
	eq(M.dashFlashAlpha(0, 0), 0, "zero duration")
	check(M.dashFlashAlpha(0.05, 0.18) > M.dashFlashAlpha(0.1, 0.18), "fades over time")
end)

test("ringSize eases from start to end and clamps", function()
	eq(M.ringSize(0, 0.3, 1, 6), 1, "start")
	eq(M.ringSize(0.3, 0.3, 1, 6), 6, "end")
	eq(M.ringSize(9, 0.3, 1, 6), 6, "after end")
	check(M.ringSize(0.15, 0.3, 1, 6) > 3.5, "ease-out is past halfway")
	eq(M.ringSize(0, 0, 1, 6), 6, "zero duration returns end size")
end)

test("ringTransparency fades from 0.1 to 1", function()
	eq(M.ringTransparency(0, 0.3), 0.1, "start")
	eq(M.ringTransparency(0.3, 0.3), 1, "end")
	eq(M.ringTransparency(5, 0.3), 1, "after end")
	eq(M.ringTransparency(0, 0), 1, "zero duration")
	check(M.ringTransparency(0.2, 0.3) > M.ringTransparency(0.1, 0.3), "fades out")
end)

-- ===== 8. Bursts and lifetimes =====
test("burstCount scales by quality and never drops below 1", function()
	eq(M.burstCount(10, "High"), 10, "High")
	eq(M.burstCount(10, "Medium"), 6, "Medium")
	eq(M.burstCount(10, "Low"), 3, "Low")
	eq(M.burstCount(1, "Low"), 1, "minimum 1")
	eq(M.burstCount(0, "Low"), 1, "zero base still 1")
end)

test("particleLifetime scales by quality", function()
	eq(M.particleLifetime(0.6, "High"), 0.6, "High")
	eq(M.particleLifetime(0.6, "Medium"), 0.51, "Medium")
	eq(M.particleLifetime(0.6, "Low"), 0.36, "Low")
end)

-- ===== 9. Wall run camera roll =====
test("cameraRollDegrees uses wall side and intensity", function()
	eq(M.cameraRollDegrees(-1, 1, 8), -8, "left wall")
	eq(M.cameraRollDegrees(1, 1, 8), 8, "right wall")
	eq(M.cameraRollDegrees(1, 0.5, 8), 4, "half intensity")
	eq(M.cameraRollDegrees(1, 3, 8), 8, "intensity clamps high")
	eq(M.cameraRollDegrees(-1, -1, 8), 0, "intensity clamps low")
	eq(M.cameraRollDegrees(0, 1, 8), 0, "no wall side = no roll")
end)

test("approach eases toward the target", function()
	eq(M.approach(0, 10, 8, 0), 0, "dt=0 stays")
	local step = M.approach(0, 10, 8, 1 / 60)
	check(step > 0 and step < 10, "moves part of the way")
	local far = M.approach(0, 10, 8, 100)
	check(math.abs(far - 10) < 1e-6, "converges")
	eq(M.approach(5, 5, 8, 1 / 60), 5, "already there")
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
