// launch_check.mjs: walk the 15 launch-day checks from docs/LAUNCH_PLAN.md section 5
// against the exported game scripts and pure logic checks. Logic-only checks run in
// tests/launchv47_tests.luau (Lune); phone timing and touch feel stay for Azm's phone.
// Run from devtools/:  node launch_check.mjs
// Exits 0 only when every one of the 15 checks passes; any mismatch exits 1.

import { spawnSync } from "node:child_process";
import { existsSync, readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const DEVTOOLS = dirname(fileURLToPath(import.meta.url));
const EXTRACTED = join(DEVTOOLS, "extracted");

function readExtracted(name) {
	return readFileSync(join(EXTRACTED, name), "utf8");
}
function has(haystack, needle) {
	return haystack.includes(needle);
}
function loadLune() {
	const res = spawnSync("lune", ["run", "tests/launchv47_tests.luau"], {
		cwd: DEVTOOLS,
		encoding: "utf8",
		maxBuffer: 16 * 1024 * 1024,
	});
	const out = `${res.stdout || ""}\n${res.stderr || ""}`.replace(/\r/g, "");
	const passLines = new Set();
	const failLines = [];
	for (const line of out.split("\n")) {
		if (line.startsWith("PASS  ")) passLines.add(line.slice(6).split(" -> ")[0].trim());
		if (line.startsWith("FAIL  ")) failLines.push(line.trim());
	}
	const summary = out.match(/LUNE TESTS:\s*(\d+) passed,\s*(\d+) failed,\s*(\d+) total/);
	const ran = !res.error && res.status !== null;
	const countsOk = Boolean(summary && Number(summary[2]) === 0 && Number(summary[1]) > 0 && Number(summary[1]) === Number(summary[3]));
	return { ran, status: res.status, out, passLines, failLines, summary, countsOk };
}

const lune = loadLune();
if (!lune.ran) {
	console.error(`LAUNCH CHECK: FAIL (lune did not start: ${lune.error ? lune.error.message : "unknown"})`);
	process.exit(1);
}
for (const line of lune.failLines) console.log(line);

const gs = readExtracted("ServerScriptService.GameServer.luau");
const hs = readExtracted("ServerScriptService.HatchServer.luau");
const ts = readExtracted("ServerScriptService.TreadmillServer.luau");
const hud = readExtracted("StarterGui.Hud.HudClient.luau");
const logic = readExtracted("ReplicatedStorage.GameLogic.luau");
const daily = readExtracted("ReplicatedStorage.DailyLogic.luau");

// Each of the 15 checks from LAUNCH_PLAN.md section 5. A check passes only when every
// named Lune logic test passed and every extra source invariant below holds.
const checks = [
	{
		n: 1,
		name: "Join from page, HUD ready, no join-stopping error",
		tests: ["launch: release is 0.112.0 and SETTINGS reads GameConfig.Version", "launch: WIKI, LAUNCH_PLAN, CONTROLS and CHANGELOG tell 0.112.0 and live numbers", "fix: rejoin keeps progress and a failed or corrupt save never stops the join"],
		static: () => has(gs, "session.loadFailed = true") && has(gs, "if not player.Parent or not loadedSession or loadedSession.released then") && has(gs, "assignPlayerPlot(player)") && has(hud, "GetState:InvokeServer"),
		note: "logic/static only; time to first frame needs the phone",
	},
	{
		n: 2,
		name: "Top bar buttons visible and tappable",
		tests: ["launch: locked design rules survive the release"],
		static: () => has(hud, '"PackButton",\n\t"UnitsButton",\n\t"DailyButton",\n\t"LeaderboardButton",\n\t"InvButton",\n\t"ShopButton",\n\t"IndexButton",\n\t"RebirthButton",'),
		note: "source list only; 44 px and overlap need the phone",
	},
	{
		n: 3,
		name: "Plot board, pad and treadmill presence",
		tests: ["launch 10: treadmill cost, gain, total and training formulas"],
		static: () => has(ts, "deckStanding(player, treadmill)") && has(ts, "Stand on the treadmill in the Safe Zone to train.") && has(gs, "updatePlotBoards()") && has(hud, "Hold Train on your treadmill to train."),
		note: "logic/static only",
	},
	{
		n: 4,
		name: "Hold TRAIN one full bar pays 2.4 Speed in 3 s",
		tests: ["launch 10: treadmill cost, gain, total and training formulas"],
		static: () => has(logic, "GameConfig.Treadmill.TrainSeconds") && has(ts, "session.progress += dt / GameConfig.Treadmill.TrainSeconds") && has(ts, "GameLogic.treadmillTrainGain(data)"),
		note: "logic check",
	},
	{
		n: 5,
		name: "Zone 1 gate opens, Zone 2 stops under 100 Speed",
		tests: ["launch 9: zone gates open at the exact Speed values and block below them"],
		static: () => has(gs, "local zone = GameLogic.blockedGate(pos.Z, GameLogic.zoneSpeed(data))") && has(logic, "if (speed or 0) < GameLogic.speedRequiredForZone(zone) then"),
		note: "logic check",
	},
	{
		n: 6,
		name: "Hold PULL 2.5 s fills, release drains in 2 s",
		tests: ["launch 3: pull timing, range and ring drain"],
		static: () => has(hs, "state.progress = HatchMath.advancePull(state.progress, dt, true)") && has(hs, "state.progress = HatchMath.advancePull(state.progress, dt, false)") && has(hs, "if HatchMath.isPullComplete(state.progress) then"),
		note: "logic check",
	},
	{
		n: 7,
		name: "Carry slow 20%, guardian catch, dodge slips past",
		tests: ["launch 4: carry slow is 20% and Grip removes it by 5% per level", "launch 5: guardian wake, chase, catch radius, overdrive and dodge i-frames", "fix: guardian catch clears saved carriedCard and saves"],
		static: () => has(gs, "MovementMath.isDodgeInvulnerable") && has(gs, "MovementMath.canGuardianCatch(catchDistance, GameConfig.GuardianCatchRadius, invulnerable)"),
		note: "logic check",
	},
	{
		n: 8,
		name: "Stand pack secured, opened at own plot",
		tests: ["launch 13: sell values and last-copy guard"],
		static: () => has(gs, "local function securePack(player, packId)") && has(gs, "table.insert(data.carried, packId)") && has(gs, "function openPackAtPlot(player, plotIndex)"),
		note: "logic/static only",
	},
	{
		n: 9,
		name: "30 s hatch runs to 0, warns at 5 s, bursts into one unit",
		tests: ["launch 7: hatch pays only at the 30 s mark and rip/warn timings match", "launch 6: leave cancels a running hatch and grants no unit"],
		static: () => has(hs, "local hatchSeconds = tonumber(duration) or HatchMath.IncubateSeconds") && has(hs, "workspace:GetServerTimeNow() < startTime + hatchSeconds") && has(hs, "HatchMath.isWarning") === false && has(hs, "spawnUnit(player, pdata, hatch)"),
		note: "logic/static only",
	},
	{
		n: 10,
		name: "Unit earns every second, UNITS panel shows model, rarity, stars, income",
		tests: ["launch 8: 12 visible unit models, 200 saved units and every saved unit pays", "fix: coin payouts stay finite, non-negative and at or below the save ceiling"],
		static: () => has(gs, "GameLogic.incomePerSecond(data)") && has(hud, "GameLogic.unitSummary"),
		note: "logic/static only",
	},
	{
		n: 11,
		name: "Buy Treadmill level 1: -170 coins, +31 Speed",
		tests: ["launch 10: treadmill cost, gain, total and training formulas", "launch 11: upgrade costs and max levels match the board", "launch 12: helper prices, incomes and upgrade costs"],
		static: () => has(ts, "local gain = GameLogic.treadmillSpeedGain(level + 1)") && has(ts, "data.coins = data.coins - cost") && has(ts, "data.speed = (data.speed or 0) + gain"),
		note: "logic check",
	},
	{
		n: 12,
		name: "SLOW MODE label, walk speed unchanged, saved on rejoin",
		tests: ["launch 4: carry slow is 20% and Grip removes it by 5% per level", "fix: rejoin keeps progress and a failed or corrupt save never stops the join"],
		static: () => has(hud, "Slow mode · Less graphics, same speed.") && has(gs, 'saveData(player, { critical = false, reason = "slowmode" })'),
		note: "logic/static only; check the label on the phone",
	},
	{
		n: 13,
		name: "Leave 10 s and rejoin: all saved values come back",
		tests: ["fix: rejoin keeps progress and a failed or corrupt save never stops the join"],
		static: () => has(gs, "waitForLeaveSave(player.UserId, 10)") && has(gs, "local leaveSaves = {}") && has(gs, "if session.loadFailed then"),
		note: "logic/static only",
	},
	{
		n: 14,
		name: "Rebirth altar under 1,000 Speed says no and asks for confirm",
		tests: ["launch 14: rebirth threshold, resets, keeps, and additive +25% multiplier"],
		static: () => has(gs, "if (data.speed or 0) < need then") && has(gs, 'return false, "Rebirth needs " .. need .. " Speed."'),
		note: "logic check",
	},
	{
		n: 15,
		name: "Gates, 12 units, rebirth resets/keeps, daily and streak/comeback",
		tests: [
			"launch 8: 12 visible unit models, 200 saved units and every saved unit pays",
			"launch 9: zone gates open at the exact Speed values and block below them",
			"launch 14: rebirth threshold, resets, keeps, and additive +25% multiplier",
			"launch 15: daily sets rotate by dayIndex % 6 on the UTC day boundary",
			"launch 15: streak bonuses pay once at day 3 and day 7, missed day resets",
			"launch 15: comeback gift pays 300 once after 2+ days away",
			"launch: daily, rebirth, helper and sell cannot double-claim",
			"launch 11: upgrade costs and max levels match the board",
			"launch 12: helper prices, incomes and upgrade costs",
			"launch 13: sell values and last-copy guard",
		],
		static: () => has(daily, "Six goal sets rotate by dayIndex % 6") && has(hs, "grantHatchUnit") && !has(hs, "grantHatchUnit(pdata, hatch, dx, dz)"),
		note: "logic/static check",
	},
];

let failedChecks = 0;
for (const c of checks) {
	const missingTests = c.tests.filter((name) => !lune.passLines.has(name));
	let staticOk = false;
	try {
		staticOk = Boolean(c.static());
	} catch (err) {
		staticOk = false;
		console.log(`FAIL check ${c.n}: static check error: ${err && err.message ? err.message : String(err)}`);
	}
	const ok = lune.ran && lune.countsOk && missingTests.length === 0 && staticOk;
	if (!ok) failedChecks += 1;
	const why = [];
	if (missingTests.length) why.push(`missing passed tests: ${missingTests.join("; ")}`);
	if (!staticOk) why.push("source invariant failed");
	if (!lune.countsOk) why.push("Lune test count not clean");
	const status = ok ? "PASS" : "FAIL";
	console.log(`${status} ${String(c.n).padStart(2)}/15  ${c.name}${why.length ? `  [${why.join("; ")}]` : ""} (${c.note})`);
}

const totalPassed = checks.length - failedChecks;
const summary = lune.summary ? `${lune.summary[1]} passed, ${lune.summary[2]} failed, ${lune.summary[3]} total` : "no Lune summary";
if (failedChecks > 0 || !lune.countsOk || !existsSync(join(EXTRACTED, "ReplicatedStorage.GameLogic.luau"))) {
	console.log(`LAUNCH CHECK: FAIL (${totalPassed}/15 checks, Lune: ${summary})`);
	process.exit(1);
}
console.log(`LAUNCH CHECK: PASS (${totalPassed}/15 checks, Lune: ${summary})`);
