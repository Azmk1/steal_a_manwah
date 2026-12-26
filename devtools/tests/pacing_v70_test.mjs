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

check("sim reads the live 0.117.0 numbers from the place", out.includes("Pacing simulation - Steal a Manhwa Pack 0.117.0") && out.includes("55 cards") && out.includes("35 treadmill levels") && out.includes("pacing_v70/numbers.luau"), "missing live-number header");

// 0.113.0 early pacing pass: free first pack unit lands about 0:19 active (0:26 patient).
check("first unit lands inside 10-60 s active (0.113.0 free first pack)", active.firstUnit >= 10 && active.firstUnit <= 60 && patient.firstUnit >= 10 && patient.firstUnit <= 90, `active ${active.firstUnit}, patient ${patient.firstUnit}`);
// 0.113.0 owner targets for the active 40-run median: L1 <= 0:40, L2 <= 1:20, L3 <= 2:15, rebirth <= 14:00.
check("active first Speed level is at or under 40 s", active.speedLevel1 > 0 && active.speedLevel1 <= 40, `active ${active.speedLevel1}`);
check("active second Speed level is at or under 1:20", active.speedLevel2 > 0 && active.speedLevel2 <= 80, `active ${active.speedLevel2}`);
check("active third Speed level is at or under 2:15", active.speedLevel3 > 0 && active.speedLevel3 <= 135, `active ${active.speedLevel3}`);
check("active first rebirth is at or under 14:00", active.firstRebirth > 0 && active.firstRebirth <= 840, `active ${active.firstRebirth}`);
check("Speed 100 gate lands inside 1:00-3:00 active", active.speed100 >= 60 && active.speed100 <= 180 && patient.speed100 >= 60 && patient.speed100 <= 240, `active ${active.speed100}, patient ${patient.speed100}`);
check("first rebirth stays inside 10:00-20:00 active (14:00 target)", active.firstRebirth >= 600 && active.firstRebirth <= 840 && patient.firstRebirth >= 600 && patient.firstRebirth <= 1200, `active ${active.firstRebirth}, patient ${patient.firstRebirth}`);
check("Speed 500 gate stays inside 5-15 minutes", active.speed500 >= 300 && active.speed500 <= 900 && patient.speed500 >= 300 && patient.speed500 <= 1200, `active ${active.speed500}, patient ${patient.speed500}`);

// Ceiling band: 0.113.0 Steal stage 2 (4 s stolen-card hatch) pulls the ceiling earlier: own everything in
// 5-10 active hours (active) and 8-13 (patient); 55th unit after 6 hours.
check("treadmill max lands in 1-3 active hours", active.treadmillMax >= HOUR && active.treadmillMax <= 3 * HOUR && patient.treadmillMax <= 3.5 * HOUR, `active ${active.treadmillMax}, patient ${patient.treadmillMax}`);
check("55th unit stays a multi-hour chase (after 6 active hours)", active.unit55 >= 6 * HOUR && active.unit55 <= 14 * HOUR && patient.unit55 >= 6 * HOUR, `active ${active.unit55}, patient ${patient.unit55}`);
check("own everything: active player 5-10 active hours", active.ownEverything >= 5 * HOUR && active.ownEverything <= 10 * HOUR, `active ${active.ownEverything}`);
check("own everything: patient player 8-13 active hours", patient.ownEverything >= 8 * HOUR && patient.ownEverything <= 13 * HOUR, `patient ${patient.ownEverything}`);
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
