--!strict
-- scalev80_tests.luau: Lune tests for the 0.82.0 model scale pass (SCALE_V80).
--
-- Run from devtools/:
--   lune run scalev80/scalev80_tests.luau
--
-- The tests copy Place1.rbxl to /tmp and run apply + check + rollback on the copies only.
-- Place1.rbxl is never written: the last test re-reads it and compares the bytes.
--
-- Failing first: the unpatched 0.81.0 place fails the scale checks (helpers too small, props too
-- small, no ScaleV80 module, no ZoneArtServer hook, old PropServer anchors). After --apply on a
-- copy every check passes, and a second --apply is a no-op (same bytes). --rollback restores the
-- exact original bytes. Tampered numbers are caught.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local ScaleV80 = require("./ScaleV80")
local ScaleCheckV80 = require("./ScaleCheckV80")

local passed, failed = 0, 0
local function check(name: string, cond: boolean, detail: string?)
	if cond then
		passed += 1
		print("PASS  " .. name .. (if detail then "  (" .. detail .. ")" else ""))
	else
		failed += 1
		print("FAIL  " .. name .. (if detail then "  (" .. detail .. ")" else ""))
	end
end

local PLACE = "../Place1.rbxl"
local TMP_BASELINE = "/tmp/scalev80_tests_baseline.rbxl"
local TMP = "/tmp/scalev80_tests_work.rbxl"
local TMP_ROLLBACK = "/tmp/scalev80_tests_rollback.json"
local TMP_AFTER2 = "/tmp/scalev80_tests_work2.rbxl"
local TMP_TAMPER = "/tmp/scalev80_tests_tamper.rbxl"
local LUNE = "lune"

local function exists(path: string): boolean
	local ok, meta = pcall(fs.metadata, path)
	return ok and type(meta) == "table" and meta.exists == true
end

local function run(args: { string })
	return process.exec(LUNE, args)
end

local function resultNames(result: any): { [string]: boolean }
	local set: { [string]: boolean } = {}
	for _, c in ipairs(result.checks) do
		if not c.ok then
			set[c.name] = true
		end
	end
	return set
end

-- The tests prove the unpatched 0.81.0 place fails first. Place1.rbxl is that baseline before the
-- publisher applies the pass; after the apply, rebuild the baseline on a /tmp copy with the
-- saved rollback file so the same 44 checks run on both states.
local placeRaw = fs.readFile(PLACE)
local basePlace = PLACE
local originalRaw = placeRaw
local function isPatched(raw: string): boolean
	local ok, place = pcall(roblox.deserializePlace, raw)
	if not ok then
		return false
	end
	local replicatedStorage = place:GetService("ReplicatedStorage")
	return replicatedStorage ~= nil and replicatedStorage:GetAttribute("ScaleV80") == ScaleV80.Version
end
if isPatched(placeRaw) then
	fs.writeFile(TMP_BASELINE, placeRaw)
	local un = run({ "run", "scalev80/apply_scale_v80.luau", "--place", TMP_BASELINE, "--rollback", "scalev80/rollback_v80.json", "--apply" })
	if not un.ok or un.code ~= 0 then
		error("could not rebuild the unpatched 0.81.0 baseline: " .. string.sub(un.stdout, -200))
	end
	originalRaw = fs.readFile(TMP_BASELINE)
	basePlace = TMP_BASELINE
end

-- ===== 1. Spec: R15 reference, targets, zone art scale rules =====
local R15 = ScaleV80.R15
check(
	"spec R15 reference numbers",
	math.abs(R15.Height - 5.4572) < 0.0001
		and R15.Head[1] == 1.159
		and R15.Head[2] == 1.182
		and R15.Head[3] == 1.1606
		and math.abs(R15.HeadRatio - 0.2166) < 0.0001
		and math.abs(R15.RootHeight - 3.1924) < 0.0001
		and math.abs(R15.HipHeight - 2.1924) < 0.0001,
	"height 5.4572, head 1.159 x 1.182 x 1.1606, head ratio 0.2166, hip 2.1924"
)
check("version and id are in 0.0.0 form", string.match(ScaleV80.Version, "^%d+%.%d+%.%d+$") ~= nil and ScaleV80.Version == "0.82.0" and ScaleV80.BaseVersion == "0.81.0" and ScaleV80.Id == "scale_v80", ScaleV80.Version)

for _, name in ipairs({ "helper_intern", "helper_editor", "helper_producer" }) do
	local row = ScaleV80.Helpers[name]
	check(
		"helper target " .. name,
		math.abs(row.from[2] * row.scale - R15.Height) < 0.002
			and math.abs(row.to[2] - R15.Height) < 0.002
			and math.abs(row.rootHeight - row.hipHeight - 0.18) < 0.006
			and row.to[1] <= R15.Width,
		string.format("x%.5f -> %.4f x %.4f x %.4f, rootHeight %.4f, HipHeight %.4f", row.scale, row.to[1], row.to[2], row.to[3], row.rootHeight, row.hipHeight)
	)
end
check(
	"prop targets follow the R15 console rule",
	math.abs(2.55 * ScaleV80.Props.treadmill.scale - 4.08) < 0.001
		and math.abs(ScaleV80.Props.rebirth_altar.to[2] - 8.592) < 0.001
		and math.abs(ScaleV80.Props.manhwa_stall.to[2] - 7.416) < 0.001,
	"treadmill console top 4.08 (3..4.5), altar 8.592, stall 7.416"
)
check(
	"bench target is 2.5 studs tall",
	math.abs(ScaleV80.ZoneArt.bench.from[2] * ScaleV80.ZoneArt.bench.scale - 2.5) < 0.001
		and math.abs(ScaleV80.ZoneArt.bench.scale - 1.26904) < 0.00001,
	string.format("1.97 x %.5f = %.4f", ScaleV80.ZoneArt.bench.scale, ScaleV80.ZoneArt.bench.from[2] * ScaleV80.ZoneArt.bench.scale)
)
local zs = ScaleV80.zoneArtScale
check(
	"zoneArtScale: bench parts x1.26904, everything else x1",
	math.abs(zs({ model = "bench" }) - 1.26904) < 0.00001
		and math.abs(zs({ model = "bench_p1" }) - 1.26904) < 0.00001
		and math.abs(zs({ model = "bench_p6" }) - 1.26904) < 0.00001
		and zs({ model = "lamp_post" }) == 1
		and zs({ model = "bin_p1" }) == 1
		and zs({ key = "lamp_post" }) == 1
		and zs({ key = "landmark_p1" }) == 1
		and zs({ model = "unknown_thing" }) == 1
		and zs({}) == 1
		and zs("bench") == 1,
	"model or key lookup, unknown keys stay 1"
)

-- ===== 2. Failing first: the unpatched 0.81.0 place =====
fs.writeFile(TMP, originalRaw)
if exists(TMP_ROLLBACK) then
	fs.removeFile(TMP_ROLLBACK)
end
if exists(TMP_AFTER2) then
	fs.removeFile(TMP_AFTER2)
end
local before = ScaleCheckV80.run(TMP, nil)
local beforeFail = resultNames(before)
check("unpatched place fails the checker", before.failed == 29 and before.passed == 19 and before.total == 48, string.format("%d passed, %d failed, %d total", before.passed, before.failed, before.total))
for _, name in ipairs({
	"helper helper_intern size",
	"helper helper_editor size",
	"helper helper_producer size",
	"prop treadmill size",
	"prop rebirth_altar size",
	"prop manhwa_stall size",
	"ScaleV80 module in place",
	"ZoneArtServer scale hook",
	"zone art scales active",
	"PropServer plate anchor",
	"PropServer altar sign anchor",
	"PropServer guide spots",
	"static benches size",
	"static bins size",
}) do
	check("unpatched fails: " .. name, beforeFail[name] == true)
end
check(
	"unpatched place passes units, guardians, kept props, part cap",
	beforeFail["units 55 R15 + accessories"] == nil
		and beforeFail["guardians 6 R15 + accessories"] == nil
		and beforeFail["kept upgrade_board"] == nil
		and beforeFail["kept lamp_post"] == nil
		and beforeFail["part cap"] == nil
		and beforeFail["GameConfig version untouched"] == nil
)

-- ===== 3. Dry run: plan only, file bytes untouched =====
local dry = run({ "run", "scalev80/apply_scale_v80.luau", "--place", TMP })
check("dry run exits 0", dry.ok and dry.code == 0, "exit " .. tostring(dry.code))
check("dry run reports 32 planned changes", string.find(dry.stdout, "dry run: 32 change(s)", 1, true) ~= nil and string.find(dry.stdout, "DRY RUN", 1, true) ~= nil, string.sub(dry.stdout, 1, 80))
check("dry run writes no bytes", fs.readFile(TMP) == originalRaw)
check("dry run writes no rollback file", exists(TMP_ROLLBACK) == false)

-- ===== 4. Apply on the /tmp copy =====
local applied = run({ "run", "scalev80/apply_scale_v80.luau", "--place", TMP, "--apply", "--rollback-out", TMP_ROLLBACK })
check("apply exits 0 and saves 32 changes", applied.ok and applied.code == 0 and string.find(applied.stdout, "saved " .. TMP .. " (32 change(s))", 1, true) ~= nil, string.sub(applied.stdout, -90))
local afterRaw = fs.readFile(TMP)
check("apply changes the file", afterRaw ~= originalRaw and #afterRaw > 0, string.format("%d bytes -> %d bytes", #originalRaw, #afterRaw))
check("rollback file written", exists(TMP_ROLLBACK) and #fs.readFile(TMP_ROLLBACK) > 10000, string.format("%d bytes", if exists(TMP_ROLLBACK) then #fs.readFile(TMP_ROLLBACK) else 0))

local after = ScaleCheckV80.run(TMP, basePlace)
local afterFail = resultNames(after)
local failList = {}
for name in pairs(afterFail) do
	table.insert(failList, name)
end
table.sort(failList)
check("patched copy passes every check", after.failed == 0 and after.passed == 51 and after.total == 51, string.format("%d passed, %d failed, %d total; [%s]", after.passed, after.failed, after.total, table.concat(failList, ", ")))
check("part cap after apply", after.partsTotal <= 3000, string.format("Workspace %d + runtime 893 = %d / 3000", after.wsParts, after.partsTotal))

-- CLI check run on the patched copy
local cli = run({ "run", "scalev80/check_scale_v80.luau", "--place", TMP, "--baseline", basePlace })
check("check CLI passes with exit 0", cli.ok and cli.code == 0 and string.find(cli.stdout, "SCALE V80 CHECK: PASS (51 passed, 0 failed, 51 total)", 1, true) ~= nil, (string.match(cli.stdout, "SCALE V80 CHECK: [^\n]+") or "no summary"))
local cliBefore = run({ "run", "scalev80/check_scale_v80.luau", "--place", basePlace, "--quiet" })
check("check CLI fails on the unpatched baseline with exit 1", cliBefore.ok == false and cliBefore.code == 1 and string.find(cliBefore.stdout, "SCALE V80 CHECK: FAIL (19 passed, 29 failed, 48 total)", 1, true) ~= nil, (string.match(cliBefore.stdout, "SCALE V80 CHECK: [^\n]+") or "no summary"))

-- ===== 5. Idempotence: second apply is a no-op =====
local second = run({ "run", "scalev80/apply_scale_v80.luau", "--place", TMP, "--apply", "--rollback-out", TMP_AFTER2 })
check("second apply exits 0 and reports no changes", second.ok and second.code == 0 and string.find(second.stdout, "no changes", 1, true) ~= nil, string.sub(second.stdout, -80))
check("second apply leaves bytes identical", fs.readFile(TMP) == afterRaw)
check("second apply leaves the rollback file untouched", exists(TMP_AFTER2) == false)

-- ===== 6. Negative: a wrong number is caught =====
local function replaceOnce(src: string, from: string, to: string): string
	local a, b = string.find(src, from, 1, true)
	if not a then
		error("tamper target not found: " .. from)
	end
	return string.sub(src, 1, a - 1) .. to .. string.sub(src, b + 1)
end
local tamper = roblox.deserializePlace(afterRaw)
local helperModule = tamper:GetService("ServerStorage"):FindFirstChild("Unit_131820464673726")
helperModule.Source = replaceOnce(helperModule.Source, "Unit.rootHeight = 2.2497", "Unit.rootHeight = 1.5")
local propModule = tamper:GetService("ServerScriptService"):FindFirstChild("PropServer")
propModule.Source = replaceOnce(propModule.Source, "signAnchor.CFrame = cf * CFrame.new(0, 12.16, 0)", "signAnchor.CFrame = cf * CFrame.new(0, 7.6, 0)")
fs.writeFile(TMP_TAMPER, roblox.serializePlace(tamper))
local tampered = ScaleCheckV80.run(TMP_TAMPER, basePlace)
local tamperFail = resultNames(tampered)
check(
	"tampered rootHeight + altar anchor are caught",
	tampered.failed == 2 and tamperFail["helper helper_intern rootHeight"] == true and tamperFail["PropServer altar sign anchor"] == true,
	string.format("%d failed: %s", tampered.failed, table.concat((function()
		local t = {}
		for n in pairs(tamperFail) do
			table.insert(t, n)
		end
		table.sort(t)
		return t
	end)(), ", "))
)
fs.removeFile(TMP_TAMPER)

-- ===== 7. Rollback restores the exact original bytes =====
local rolled = run({ "run", "scalev80/apply_scale_v80.luau", "--place", TMP, "--rollback", TMP_ROLLBACK, "--apply" })
check("rollback exits 0", rolled.ok and rolled.code == 0, string.sub(rolled.stdout, -90))
check("rollback restores the byte-identical original place", fs.readFile(TMP) == originalRaw, string.format("%d bytes vs %d bytes", #fs.readFile(TMP), #originalRaw))
local rolledCheck = ScaleCheckV80.run(TMP, nil)
check("rolled back copy fails the scale checks again", rolledCheck.failed == 29 and rolledCheck.passed == 19, string.format("%d passed, %d failed", rolledCheck.passed, rolledCheck.failed))
local rolledAgain = run({ "run", "scalev80/apply_scale_v80.luau", "--place", TMP, "--rollback", TMP_ROLLBACK, "--apply" })
check("second rollback is a no-op", rolledAgain.ok and string.find(rolledAgain.stdout, "no changes", 1, true) ~= nil and fs.readFile(TMP) == originalRaw, string.sub(rolledAgain.stdout, -70))

-- ===== 8. Place1.rbxl was never touched =====
check("Place1.rbxl bytes are unchanged by the tests", fs.readFile(PLACE) == placeRaw)

for _, path in ipairs({ TMP_BASELINE, TMP, TMP_ROLLBACK, TMP_AFTER2, TMP_TAMPER }) do
	if exists(path) then
		fs.removeFile(path)
	end
end

local total = passed + failed
print(string.format("LUNE TESTS: %d passed, %d failed, %d total", passed, failed, total))
if failed > 0 then
	process.exit(1)
end
