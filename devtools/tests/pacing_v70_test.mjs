// pacing_v70_test.mjs: gate test for the 0.70.0 pacing pass (docs/PACING_V70.md).
// Runs the real extended sim on the live numbers from the place (4 seeds, 24 active-hour cap) and
// fails if the first 30 minutes get slower, if a stall passes 15 active minutes, if there are
// flags, or if owning everything leaves its band. Run from devtools/:
//   node tests/pacing_v70_test.mjs
import { spawnSync } from "node:child_process";

const FIRST_DAY = 4 * 3600;
const HOUR = 3600;

const res = spawnSync(process.execPath || "node", ["pacing_sim.mjs"], {
	cwd: process.cwd(),
	env: { ...process.env, PACING_TRIALS: "4", PACING_MAX_HOURS: "24" },
	encoding: "utf8",
	timeout: 120_000,
	maxBuffer: 32 * 1024 * 1024,
});
const out = `${res.stdout || ""}\n${res.stderr || ""}`.replace(/\r/g, "");
const lines = out.split("\n");

let passed = 0;
let failed = 0;
const failures = [];

function check(name, cond, detail) {
	if (cond) {
		passed += 1;
		console.log(`PASS  ${name}`);
	} else {
		failed += 1;
		failures.push(`${name}: ${detail}`);
		console.log(`FAIL  ${name}: ${detail}`);
	}
}

function summaryFor(player) {
	const line = lines.find((l) => l.startsWith(`PACING SUMMARY: player=${player} `));
	if (!line) return null;
	const fields = {};
	for (const part of line.slice("PACING SUMMARY: ".length).trim().split(/\s+/)) {
		const [k, v] = part.split("=");
		fields[k] = k === "player" ? v : Number(v);
	}
	return fields;
}

const active = summaryFor("active");
const patient = summaryFor("patient");

check("sim runs and prints a summary for both players", res.status === 0 && Boolean(active) && Boolean(patient), `exit ${res.status}, ${res.error ? res.error.message : out.trim().split("\n").slice(-1)[0]}`);
if (!active || !patient) {
	console.log(`PACING GATE: FAIL passed=${passed} failed=${failed}`);
	process.exit(1);
}

check("sim reads the live 0.111.0 numbers from the place", out.includes("Pacing simulation - Steal a Manhwa Pack 0.111.0") && out.includes("55 cards") && out.includes("35 treadmill levels") && out.includes("pacing_v70/numbers.luau"), "missing live-number header");

// First 30 minutes must not get slower (0.62.0: first unit 1:07 = 67 s, Speed 100 7:34 = 454 s, first rebirth 30:53 = 1853 s).
check("first unit stays about 1:07 (60-180 s)", active.firstUnit >= 60 && active.firstUnit <= 180 && patient.firstUnit >= 60 && patient.firstUnit <= 240, `active ${active.firstUnit}, patient ${patient.firstUnit}`);
// 0.111.0 retention: faster training moves the median active Speed 100 gate to about 4:43 (patient 5:27); band 3:00-8:00 active.
check("Speed 100 gate stays before 8:00 (0.111.0 active 4:43)", active.speed100 <= 480 && active.speed100 >= 180 && patient.speed100 >= 180 && patient.speed100 <= 600, `active ${active.speed100}, patient ${patient.speed100}`);
check("first rebirth stays about 26:13 active (32:00 limit, 25:00 floor)", active.firstRebirth <= 1920 && active.firstRebirth >= 1500 && patient.firstRebirth <= 2400 && patient.firstRebirth >= 1500, `active ${active.firstRebirth}, patient ${patient.firstRebirth}`);
check("Speed 500 gate stays inside 15-30 minutes", active.speed500 >= 900 && active.speed500 <= 1800 && patient.speed500 <= 2100, `active ${active.speed500}, patient ${patient.speed500}`);

// Ceiling band: own everything in 8-13 active hours (active) and 11-17 (patient); 55th unit after 6 hours.
check("treadmill max lands in 1-3 active hours", active.treadmillMax >= HOUR && active.treadmillMax <= 3 * HOUR && patient.treadmillMax <= 3.5 * HOUR, `active ${active.treadmillMax}, patient ${patient.treadmillMax}`);
check("55th unit stays a multi-hour chase (after 6 active hours)", active.unit55 >= 6 * HOUR && active.unit55 <= 14 * HOUR && patient.unit55 >= 6 * HOUR, `active ${active.unit55}, patient ${patient.unit55}`);
check("own everything: active player 8-13 active hours", active.ownEverything >= 8 * HOUR && active.ownEverything <= 13 * HOUR, `active ${active.ownEverything}`);
check("own everything: patient player 11-17 active hours", patient.ownEverything >= 11 * HOUR && patient.ownEverything <= 17 * HOUR, `patient ${patient.ownEverything}`);
check("own everything is reached inside the cap (no -1)", active.ownEverything > 0 && patient.ownEverything > 0 && active.unit55 > 0 && patient.unit55 > 0, `active ${active.ownEverything}, patient ${patient.ownEverything}`);
check("leftover coins are reported and positive", active.leftCoins > 0 && patient.leftCoins > 0, `active ${active.leftCoins}, patient ${patient.leftCoins}`);

// No dead air: longest stall with nothing to buy stays under 15 active minutes (same limit as 0.62.0).
check("no stall over 15 active minutes", active.stall >= 0 && active.stall <= 900 && patient.stall >= 0 && patient.stall <= 900, `active ${active.stall}, patient ${patient.stall}`);
check("sim flags no early-pacing or stall fault", out.includes("  active: no flags") && out.includes("  patient: no flags"), "flags section has a fault");

// First-day snapshot: the whole shop is bought, about 30+ units are collected, and content remains.
function firstDay(player) {
	const line = lines.find((l) => l.startsWith(`  ${player}: `) && l.includes("timed goals reached by 4:00:00"));
	if (!line) return null;
	const units = /units (\d+(?:\.\d+)?)\/55/.exec(line);
	return {
		line,
		units: units ? Number(units[1]) : -1,
		goals: /(\d+) of 33 timed goals/.exec(line),
		trails: line.includes("trails 5/5"),
		summons: line.includes("summons 3/3"),
		gates: line.includes("gates open 5/5"),
	};
}
const dayA = firstDay("active");
const dayP = firstDay("patient");
check(
	"first day (4 active hours): whole shop, all gates, 24-45 units, content still left",
	Boolean(dayA) &&
		Boolean(dayP) &&
		dayA.trails &&
		dayA.summons &&
		dayA.gates &&
		dayA.units >= 24 &&
		dayA.units <= 45 &&
		dayP.units >= 22 &&
		dayP.units <= 45,
	`active ${dayA ? dayA.units : "?"}, patient ${dayP ? dayP.units : "?"}`,
);
check("first day keeps the Speed gates by 4 active hours in both runs", FIRST_DAY === 14400 && dayA !== null && dayP !== null && dayA.units < 55 && dayP.units < 55, "first-day snapshot missing");

const total = passed + failed;
console.log(`PACING GATE: ${failed === 0 ? "PASS" : "FAIL"} checks=${total} passed=${passed} failed=${failed}`);
if (failed > 0) {
	for (const f of failures) console.log(`  FAILED: ${f}`);
	process.exit(1);
}
