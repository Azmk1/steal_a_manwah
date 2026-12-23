// funnel_report.mjs: read a saved funnel log file and print counts and drop-off between steps.
// Usage (from devtools/): node funnel_report.mjs <saved-log.jsonl>
// The file is JSON Lines from Funnel.exportLines() (one { event, userId, at, data } per line).
// A JSON array of entries, or an object with an "events" array, also works.
// No network calls: this script only reads the local file you give it.

import { readFileSync } from "node:fs";

const file = process.argv[2];
if (!file) {
	console.error("Usage: node funnel_report.mjs <saved-log.jsonl>");
	process.exit(1);
}

let raw;
try {
	raw = readFileSync(file, "utf8").replace(/^\uFEFF/, "");
} catch (err) {
	console.error(`ERROR: cannot read ${file}: ${err.message}`);
	process.exit(1);
}

function parseEntries(text) {
	const trimmed = text.trim();
	if (trimmed === "") return [];
	if (trimmed.startsWith("[")) {
		const data = JSON.parse(trimmed);
		return Array.isArray(data) ? data : [];
	}
	if (trimmed.startsWith("{")) {
		// JSON Lines, unless the whole file is one wrapper object with an events array.
		const lines = trimmed.split(/\r?\n/).filter((line) => line.trim() !== "");
		let allLinesParse = true;
		for (const line of lines) {
			try {
				const value = JSON.parse(line);
				if (value && typeof value === "object" && Array.isArray(value.events) && !value.event) {
					return value.events;
				}
			} catch {
				allLinesParse = false;
				break;
			}
		}
		if (allLinesParse) {
			return lines.map((line) => JSON.parse(line));
		}
		const data = JSON.parse(trimmed);
		return Array.isArray(data.events) ? data.events : [];
	}
	return [];
}

let entries;
try {
	entries = parseEntries(raw);
} catch (err) {
	console.error(`ERROR: ${file} is not valid JSON or JSON Lines: ${err.message}`);
	process.exit(1);
}

const EVENTS = [
	"join",
	"guide_step",
	"guide_done",
	"first_pull",
	"first_unit_placed",
	"first_hatch",
	"first_rebirth",
	"session_end",
];

function playerKey(entry, index) {
	if (entry.userId !== undefined && entry.userId !== null) return `u:${entry.userId}`;
	if (entry.playerId !== undefined && entry.playerId !== null) return `u:${entry.playerId}`;
	return `row:${index}`;
}

const eventCounts = new Map(EVENTS.map((name) => [name, 0]));
const playersByEvent = new Map(EVENTS.map((name) => [name, new Set()]));
const stepPlayers = new Map();
for (let step = 1; step <= 4; step++) stepPlayers.set(step, new Set());
const knownPlayers = new Set();
const sessionTimes = [];

entries.forEach((entry, index) => {
	if (!entry || typeof entry !== "object") return;
	const event = String(entry.event || "");
	if (event === "") return;
	const key = playerKey(entry, index);
	knownPlayers.add(key);
	if (!eventCounts.has(event)) {
		eventCounts.set(event, 0);
		playersByEvent.set(event, new Set());
	}
	eventCounts.set(event, eventCounts.get(event) + 1);
	playersByEvent.get(event).add(key);
	const step = Number(entry.data && entry.data.step);
	if (event === "guide_step" && Number.isInteger(step) && step >= 1 && step <= 4) {
		stepPlayers.get(step).add(key);
	}
	if (event === "session_end") {
		const value = Number(entry.data && entry.data.sessionTime);
		if (Number.isFinite(value) && value >= 0) sessionTimes.push(value);
	}
});

function countUnique(event) {
	const set = playersByEvent.get(event);
	return set ? set.size : 0;
}

function pct(part, whole) {
	if (!whole || whole <= 0) return "0.0%";
	return `${((part / whole) * 100).toFixed(1)}%`;
}

function dropLine(label, count, previous) {
	if (previous === null) {
		return `  ${label.padEnd(24)} ${String(count).padStart(5)}  (start)`;
	}
	const dropped = previous - count;
	return `  ${label.padEnd(24)} ${String(count).padStart(5)}  drop ${String(Math.max(0, dropped)).padStart(5)}  kept ${pct(count, previous)}`;
}

console.log(`Funnel report: ${file}`);
console.log(`Entries: ${entries.length}   Players: ${knownPlayers.size}`);
console.log("");
console.log("EVENT COUNTS");
for (const [event, count] of eventCounts) {
	console.log(`  ${event.padEnd(20)} ${String(count).padStart(5)}  players ${String(countUnique(event)).padStart(5)}`);
}
console.log("");
console.log("GUIDE DROP-OFF (unique players)");
const stepCounts = [1, 2, 3, 4].map((step) => stepPlayers.get(step).size);
const guideDone = countUnique("guide_done");
let previous = null;
const guideRows = [
	["guide_step 1", stepCounts[0]],
	["guide_step 2", stepCounts[1]],
	["guide_step 3", stepCounts[2]],
	["guide_step 4", stepCounts[3]],
	["guide_done", guideDone],
];
for (const [label, count] of guideRows) {
	console.log(dropLine(label, count, previous));
	previous = count;
}
console.log("");
console.log("CORE FUNNEL (unique players)");
previous = null;
for (const event of ["join", "first_pull", "first_unit_placed", "first_hatch", "first_rebirth"]) {
	const count = countUnique(event);
	console.log(dropLine(event, count, previous));
	previous = count;
}
if (sessionTimes.length > 0) {
	const total = sessionTimes.reduce((sum, value) => sum + value, 0);
	const avg = total / sessionTimes.length;
	const sorted = [...sessionTimes].sort((a, b) => a - b);
	const median = sorted[Math.floor(sorted.length / 2)];
	console.log("");
	console.log(
		`SESSION TIME: ${sessionTimes.length} ended, avg ${avg.toFixed(1)}s, median ${median.toFixed(1)}s, max ${Math.max(...sessionTimes).toFixed(1)}s`
	);
}
