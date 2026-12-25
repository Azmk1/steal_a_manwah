// check_prices.mjs: the 0.71.0 price consistency sweep (docs/PRICE_SWEEP_V71.md), extended in 0.72.0
// (docs/CHANGELOG.md 0.72.0) so the new promo outputs (look_v72, hudv2/v72, trailer, clip 4, thumb 05) stay checked.
// One source of truth: it reads the live numbers straight out of Place1.rbxl (pricesweep71/live_numbers.luau
// loads the place's own ModuleScripts and runs the real label functions), then checks every
// player-facing place against those live numbers:
//   - the place's own scripts (label strings, hard-coded price literals, stale 0.69.0 tokens, PACK INFO odds)
//   - docs/: STORE_PAGE, WIKI, LAUNCH_KIT, LAUNCH_PLAN, CONTROLS_GUIDE, PHONE_LAYOUT, LAUNCH_DAY
//   - promo READMEs, captions and the scripts that draw their text; promo/asset_ids.json (promoart manifest)
//   - refsheet manifests (refsheets/out/*.md), propkit/specs/helper_producer.json, asset_ids.json,
//     propkit/ServerStorage/PropManifest.lua
// Rendered images and videos are not scanned (no OCR); docs/PRICE_SWEEP_V71.md lists the ones that
// still show a superseded number.
// Run from devtools/:  node pricesweep71/check_prices.mjs
// Env: PRICE_SWEEP_ROOT (repo root for the text files; default ".."), PRICE_SWEEP_PLACE (place file
// for live_numbers.luau; default "../Place1.rbxl"). The negative test uses both.
import { spawnSync } from "node:child_process";
import { existsSync, readFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const HERE = dirname(fileURLToPath(import.meta.url));
const DEVTOOLS = resolve(HERE, "..");
const ROOT = resolve(process.env.PRICE_SWEEP_ROOT || join(DEVTOOLS, ".."));

function comma(n) {
	const rounded = Math.floor(Number(n) || 0);
	const neg = rounded < 0;
	let text = String(Math.abs(rounded));
	while (true) {
		const next = text.replace(/^(\d+)(\d\d\d)/, "$1,$2");
		if (next === text) break;
		text = next;
	}
	return (neg ? "-" : "") + text;
}
function plain(n) {
	return String(Math.floor(Number(n) || 0));
}
function mmss(seconds) {
	const s = Math.round(seconds);
	return `${Math.floor(s / 60)}:${String(s % 60).padStart(2, "0")}`;
}

// ----- Live numbers straight out of Place1.rbxl -----
const luneEnv = { ...process.env };
if (!luneEnv.PRICE_SWEEP_PLACE) luneEnv.PRICE_SWEEP_PLACE = join(DEVTOOLS, "..", "Place1.rbxl");
const lune = spawnSync("lune", ["run", "pricesweep71/live_numbers.luau"], {
	cwd: DEVTOOLS,
	env: luneEnv,
	encoding: "utf8",
	timeout: 90_000,
	maxBuffer: 32 * 1024 * 1024,
});
if (lune.status !== 0) {
	const err = `${lune.stderr || ""}${lune.error ? lune.error.message : ""}`.trim();
	console.log(`FAIL  live numbers from the place: ${err.split("\n").slice(0, 3).join(" | ") || `lune exit ${lune.status}`}`);
	console.log("PRICE SWEEP: FAIL checks=1 failed=1");
	process.exit(1);
}
const live = JSON.parse(lune.stdout.trim().split("\n").filter((l) => l.trim().startsWith("{")).pop());
const T = Object.fromEntries(live.trails.map((t) => [t.id, t]));
const S = Object.fromEntries(live.summons.map((s) => [s.id, s]));
const H = Object.fromEntries(live.helpers.map((h) => [h.name, h]));
const MAX = live.treadmill.maxLevel;
const COST0 = live.treadmill.costs[0];
const GAIN1 = live.treadmill.gainFirst;
const trailPrices = live.trails.map((t) => t.price);
const summonPrices = live.summons.map((s) => s.price);

// ----- Check runner -----
let passed = 0;
let failed = 0;
const mismatches = [];
function check(name, fn) {
	try {
		const detail = fn();
		passed += 1;
		if (process.env.PRICE_SWEEP_VERBOSE) console.log(`PASS  ${name}${detail ? ` (${detail})` : ""}`);
	} catch (err) {
		failed += 1;
		const msg = err && err.message ? err.message : String(err);
		mismatches.push(`${name}: ${msg}`);
		console.log(`FAIL  ${name}: ${msg}`);
	}
}
function must(cond, msg) {
	if (!cond) throw new Error(msg);
}
const cache = new Map();
function read(rel) {
	if (!cache.has(rel)) {
		const path = join(ROOT, rel);
		if (!existsSync(path)) throw new Error(`file missing: ${rel}`);
		cache.set(rel, readFileSync(path, "utf8").replace(/\r\n/g, "\n"));
	}
	return cache.get(rel);
}
function has(rel, needle, label) {
	const text = read(rel);
	must(text.includes(needle), `${rel}: missing ${label || `"${needle}"`}`);
}
function hasRe(rel, re, label) {
	const text = read(rel);
	must(re.test(text), `${rel}: missing ${label || String(re)}`);
}
function excerpt(text, index, len = 70) {
	return text.slice(Math.max(0, index - 10), index + len).replace(/\n/g, " \\n ");
}

// ----- 1. Place scripts: live label functions and the place's own strings -----
check("place scan: no stale 0.69.0 token in the place's scripts", () => {
	const scan = Array.isArray(live.placeScan) ? live.placeScan : [];
	const bad = scan.filter((f) => f.kind === "stale token");
	must(bad.length === 0, bad.map((f) => `${f.script}:${f.line} "${f.text}"`).join(" ; ").slice(0, 500));
	return "0 findings";
});
check("place scan: no hard-coded price string in place code", () => {
	const scan = Array.isArray(live.placeScan) ? live.placeScan : [];
	const bad = scan.filter((f) => f.kind === "hard-coded price string");
	must(bad.length === 0, bad.map((f) => `${f.script}:${f.line} "${f.text}"`).join(" ; ").slice(0, 500));
	return "every label is built from GameConfig / TrailsLogic / SummonsLogic / CardData";
});
check("place: PACK INFO reads pack odds from CardData", () => {
	const h = live.hud || {};
	must(h.length > 1000, "HudClient source was not read from the place");
	must(h.packOdds, "HudClient packOddsText does not read pack.odds[r]");
	must(h.oddsLabel, 'HudClient does not build "Chance per card: " .. packOddsText(pack)');
	return "live";
});
check("place: TRAILS and SUMMON price and BUY labels read def.price", () => {
	const h = live.hud || {};
	must(h.trailPrice, 'HudClient has no "PRICE $" .. commaNumber(def.price)');
	must(h.trailBuy, 'HudClient has no "BUY $" .. commaNumber(def.price)');
	must(h.helperBuy, 'HudClient has no helper "BUY $" .. commaNumber(cost)');
	return "live";
});
for (const pack of live.packs) {
	check(`place: PACK INFO odds row ${pack.id} sums to 100`, () => {
		const sum = Object.values(pack.odds).reduce((a, b) => a + b, 0);
		must(Math.abs(sum - 100) < 1e-9, `${pack.id} odds sum ${sum}`);
		must(pack.oddsText === `Chance per card: ${["Common", "Rare", "Epic", "Legendary", "Mythic"].map((r) => `${r} ${pack.odds[r] ?? 0}%`).join(" · ")}`, `unexpected odds text ${pack.oddsText}`);
		return pack.oddsText;
	});
}
const tiers = live.helperLabels.length;
for (let tier = 0; tier < tiers; tier += 1) {
	check(`place: helper label tier ${tier} matches live helper prices`, () => {
		const label = live.helperLabels[tier];
		const cur = tier > 0 ? live.helpers[tier - 1] : null;
		const next = tier < live.helpers.length ? live.helpers[tier] : null;
		const title = `HELPER · ${cur ? cur.name.toUpperCase() : "NONE"}`;
		const nowLine = `NOW +$${comma(cur ? cur.income : 0)}/s`;
		const nextLine = next ? `NEXT ${next.name.toUpperCase()} $${comma(next.price - (cur ? cur.price : 0))}` : "MAX TIER";
		const addLine = next ? `ADDS +$${comma(next.income - (cur ? cur.income : 0))}/s · STEP IN` : "NO MORE UPGRADES";
		must(label.title === title, `title "${label.title}", expected "${title}"`);
		must(label.nowLine === nowLine, `nowLine "${label.nowLine}", expected "${nowLine}"`);
		must(label.nextLine === nextLine, `nextLine "${label.nextLine}", expected "${nextLine}" (live ${next ? next.name : "max"} price)`);
		must(label.addLine === addLine, `addLine "${label.addLine}", expected "${addLine}"`);
		return label.nextLine;
	});
}
check("place: Speed ring first-level label matches live cost and gain", () => {
	const expected = { title: "SPEED UPGRADE · LV 0", info: `NEXT $${comma(COST0)}  +${GAIN1} SPEED`, hint: "STEP INTO THE RING" };
	const got = live.treadmill.ringFirst;
	must(got.title === expected.title && got.info === expected.info && got.hint === expected.hint, `got "${got.title}" / "${got.info}" / "${got.hint}", expected "${expected.info}"`);
	return got.info;
});
check(`place: Speed ring max label names level ${MAX}`, () => {
	const expected = { title: "SPEED UPGRADE · MAX", info: "TREADMILL MAX LEVEL", hint: `LEVEL ${MAX}` };
	const got = live.treadmill.ringMax;
	must(got.title === expected.title && got.info === expected.info && got.hint === expected.hint, `got "${got.title}" / "${got.info}" / "${got.hint}", expected hint "LEVEL ${MAX}"`);
	return got.hint;
});
check("place: Upgrade Board treadmill line uses the live max level", () => {
	must(live.board.freshTreadmillLine === "TREADMILL LEVEL 0", `fresh "${live.board.freshTreadmillLine}"`);
	must(live.board.lateTreadmillLine === `TREADMILL LEVEL ${MAX}`, `treadmillLevel 999 shows "${live.board.lateTreadmillLine}", expected "TREADMILL LEVEL ${MAX}"`);
	must(live.board.lateRebirthLine === "REBIRTH 2  ·  +50% INCOME", `rebirth line "${live.board.lateRebirthLine}"`);
	return live.board.lateTreadmillLine;
});
for (const row of live.board.rows) {
	check(`place: Upgrade Board row ${row.key} cost matches live upgrade config`, () => {
		const def = live.upgrades[row.key];
		must(def, `no GameConfig.Upgrades entry for ${row.key}`);
		must(row.maxLevel === def.maxLevel, `${row.key} maxLevel ${row.maxLevel}, expected ${def.maxLevel}`);
		const maxed = row.level >= def.maxLevel;
		const costText = maxed ? "MAX" : `NEXT $${comma(Math.floor(def.baseCost * Math.pow(def.costGrowth, row.level)))}`;
		const expected = `${row.key.toUpperCase()}  LV ${row.level}/${def.maxLevel}  ·  ${costText}`;
		must(row.text === expected, `row "${row.text}", expected "${expected}"`);
		return row.text;
	});
}

// ----- 2. Docs, promo text, refsheets and manifests: superseded numbers must be gone -----
// Each pattern is a superseded 0.69.0 number (or a 0.61.0 treadmill price) in a live-value context.
const STALE = [
	{ re: /2,500 \/ 8,000 \/ 20,000 \/ 60,000 \/ 150,000/g, fix: "trails 2,500 / 30,000 / 100,000 / 220,000 / 380,000" },
	{ re: /2,500\/8,000\/20,000\/60,000\/150,000/g, fix: "trails 2,500/30,000/100,000/220,000/380,000" },
	{ re: /2500 \/ 8000 \/ 20000/g, fix: "trails 2500 / 30000 / 100000 / 220000 / 380000" },
	{ re: /2500 \/ 30000 \/ 100000 \/\s*\n?\s*60000 \/ 150000/g, fix: "trails 2500 / 30000 / 100000 / 220000 / 380000" },
	{ re: /5,000 \/ 25,000 \/ 100,000/g, fix: "summons 5,000 / 60,000 / 260,000" },
	{ re: /5,000\/25,000\/100,000/g, fix: "summons 5,000/60,000/260,000" },
	{ re: /5,000 \/ 25000 \/ 100000/g, fix: "summons 5,000 / 60000 / 260000" },
	{ re: /5000 \/ 25000 \/ 100000/g, fix: "summons 5000 / 60000 / 260000" },
	{ re: /\bGOSU\b[^\n]{0,24}\b25,000\b/g, fix: "GOSU 60,000" },
	{ re: /\bBreaker\b[^\n]{0,24}\b100,000\b/g, fix: "The Breaker 260,000" },
	{ re: /\bTide Dash\b[^\n]{0,40}\b8,000\b/g, fix: "Tide Dash 30,000" },
	{ re: /\bViolet Pulse\b[^\n]{0,40}\b20,000\b/g, fix: "Violet Pulse 100,000" },
	{ re: /\bSolar Streak\b[^\n]{0,40}\b60,000\b/g, fix: "Solar Streak 220,000" },
	{ re: /\bCrimson Break\b[^\n]{0,40}\b150,000\b/g, fix: "Crimson Break 380,000" },
	{ re: /\bProducer\b[^\n]{0,24}\b(60,000|45,000|59,000)\b/g, fix: "Producer 280,000 (upgrade 265,000)" },
	{ re: /Intern (?:straight )?to Producer[^\n]{0,24}\b59,000\b/g, fix: "Intern to Producer 279,000" },
	{ re: /\b(?:69\.5|0\.45|0\.05|2\.8)%/g, fix: "0.70.0 pack odds (WIKI / PACK INFO)" },
	{ re: /\$3,600\b|\b3,600 coins\b/g, fix: "$170 for treadmill level 1" },
	{ re: /treadmill[^\n]{0,60}max(?:imum)? level[^\n]{0,8}\b25\b/gi, fix: "treadmill max level 35" },
	{ re: /\b25 levels\b/gi, fix: "35 treadmill levels" },
	{ re: /\bSELL \$2,500\b|\bBUY \$50,000\b/g, fix: "live sell / helper BUY labels (SELL $150, BUY $265,000)" },
];
function scanStale(rel) {
	const text = read(rel);
	const found = [];
	for (const p of STALE) {
		p.re.lastIndex = 0;
		let m;
		while ((m = p.re.exec(text)) !== null) {
			const line = text.slice(0, m.index).split("\n").length;
			found.push(`${rel}:${line} "${m[0].trim()}" -> should be ${p.fix}`);
			if (m[0].length === 0) break;
		}
	}
	return found;
}

const DOCS = ["docs/STORE_PAGE.md", "docs/WIKI.md", "docs/LAUNCH_KIT.md", "docs/LAUNCH_PLAN.md", "docs/CONTROLS_GUIDE.md", "docs/PHONE_LAYOUT.md", "docs/LAUNCH_DAY.md"];
for (const rel of DOCS) {
	check(`doc has no superseded price or odds: ${rel}`, () => {
		const found = scanStale(rel);
		must(found.length === 0, found.join(" ; ").slice(0, 600));
		return "clean";
	});
}

// Live-value presence in docs.
for (const t of live.trails) {
	check(`WIKI trail row ${t.name} shows live price ${t.priceText}`, () => {
		const re = new RegExp(`^\\| ${t.name} \\|[^\\n]*\\| ${t.priceText} \\|`, "m");
		hasRe("docs/WIKI.md", re, `trail row "${t.name}" with price ${t.priceText}`);
		return t.priceText;
	});
}
for (const s of live.summons) {
	check(`WIKI summon row ${s.name} shows live price ${s.priceText}`, () => {
		const re = new RegExp(`^\\| ${s.name} \\|[^\\n]*\\| ${s.priceText} \\|`, "m");
		hasRe("docs/WIKI.md", re, `summon row "${s.name}" with price ${s.priceText}`);
		return s.priceText;
	});
}
for (const h of live.helpers) {
	check(`WIKI helper row ${h.name} shows live price and upgrade`, () => {
		const row = `| ${h.name} | ${comma(h.price)} coins | ${comma(h.upgradeCost)} coins | +${h.income} coin`;
		has("docs/WIKI.md", row);
		return row;
	});
}
check("WIKI treadmill numbers match the live curve", () => {
	has("docs/WIKI.md", `maximum level is ${MAX}`);
	has("docs/WIKI.md", `gives ${comma(live.treadmill.speedAtMax)} Speed in total`);
	has("docs/WIKI.md", `Level 25 costs ${comma(live.treadmill.costs[25])} coins`);
	has("docs/WIKI.md", `34 to ${MAX}, costs ${comma(live.treadmill.costs[MAX - 1])} coins`);
	has("docs/WIKI.md", `all ${MAX} levels cost ${comma(live.treadmill.totalCost)} coins`);
	return `max ${MAX}, ${comma(live.treadmill.totalCost)} coins total`;
});
check("WIKI ring and helper label examples match live labels", () => {
	has("docs/WIKI.md", `NEXT $${comma(COST0)}  +${GAIN1} SPEED`);
	has("docs/WIKI.md", `NEXT EDITOR $${comma(H.Editor.price - H.Intern.price)}`);
	return "live";
});
check("STORE_PAGE prices match live config", () => {
	has("docs/STORE_PAGE.md", `Producer (${comma(H.Producer.price)} coins`);
	has("docs/STORE_PAGE.md", `Crimson Break at ${comma(T.crimson.price)} coins`);
	has("docs/STORE_PAGE.md", `GOSU (${comma(S.gosu.price)} coins) and The Breaker (${comma(S.breaker.price)} coins)`);
	has("docs/STORE_PAGE.md", `Treadmill level 1 costs ${comma(COST0)} coins and adds ${GAIN1} Speed`);
	return "live";
});
check("LAUNCH_PLAN tables show live trails, summons, helpers and treadmill numbers", () => {
	const trailRow = live.trails.map((t) => `${t.name} ${t.priceText}`).join(" / ");
	const summonRow = live.summons.map((s) => `${s.name} ${s.priceText}`).join(" / ");
	has("docs/LAUNCH_PLAN.md", `| Trails | ${trailRow} coins;`);
	has("docs/LAUNCH_PLAN.md", `| Summons | ${summonRow} coins;`);
	has("docs/LAUNCH_PLAN.md", `Producer ${comma(H.Producer.price)} / +${H.Producer.income}/s (upgrade ${comma(H.Producer.upgradeCost)}, adds +${H.Producer.income - H.Editor.income}/s)`);
	has("docs/LAUNCH_PLAN.md", `all ${MAX} levels ${comma(live.treadmill.totalCost)} coins`);
	return "live";
});
check("PHONE_LAYOUT helper and trail labels show live numbers", () => {
	has("docs/PHONE_LAYOUT.md", `$${comma(T.crimson.price)}`);
	has("docs/PHONE_LAYOUT.md", `BUY $${comma(H.Producer.price - H.Editor.price)}`);
	return "live";
});
check("LAUNCH_DAY trails, summons and helper prices match live config", () => {
	const trailRow = live.trails.map((t) => t.priceText).join(" / ");
	const summonRow = live.summons.map((s) => s.priceText).join(" / ");
	has("docs/LAUNCH_DAY.md", `five trails with prices ${trailRow} coins`);
	has("docs/LAUNCH_DAY.md", `three summons at ${summonRow} coins`);
	has("docs/LAUNCH_DAY.md", `Producer (${comma(H.Producer.price)} coins`);
	return "live";
});
check("CONTROLS_GUIDE treadmill level 1 cost and gain match live config", () => {
	has("docs/CONTROLS_GUIDE.md", `buy Treadmill level 1 for ${comma(COST0)} coins for +${GAIN1} Speed`);
	return "live";
});

// ----- 3. Promo text, captions and the scripts that draw them -----
const PROMO_TEXT = [
	"promo/clips_v59/make_clips_v59.py",
	"promo/clips_v59/README.md",
	"promo/thumbs_v57/make_thumbs_v57.py",
	"promo/trailer/make_trailer_058.py",
	"promo/trailer/make_trailer_v3.py",
	"promo/trailer/make_trailer.py",
	"promo/trailer/README.md",
	"promo/trailer/plan.md",
	"promo/shorts/shorts_scenes.py",
	"promo/shorts/make_shorts.py",
	"promo/shorts/README.md",
	"promo/look_v64/README.md",
	"promo/look_v64/index.md",
	"promo/look_v65/README.md",
	"promo/look_v65/index.md",
	"promo/look_v66/README.md",
	"promo/look_v66/index.md",
	"promo/look_v72/README.md",
	"promo/look_v72/index.md",
	"promo/look_v72/report.txt",
	"promo/hudv2/v72/report.txt",
];
for (const rel of PROMO_TEXT) {
	check(`promo text has no superseded price: ${rel}`, () => {
		const found = scanStale(rel);
		must(found.length === 0, found.join(" ; ").slice(0, 600));
		return "clean";
	});
}
check("promo: clip caption names the live treadmill level 1 price and gain", () => {
	const text = read("promo/clips_v59/make_clips_v59.py");
	const m = /"Next level: \$([\d,]+) for \+(\d+) Speed\."/.exec(text);
	must(m, 'make_clips_v59.py has no "Next level: $X for +Y Speed." caption');
	must(m[0] === `"Next level: $${comma(COST0)} for +${GAIN1} Speed."`, `caption is ${m[0]}, live is "Next level: $${comma(COST0)} for +${GAIN1} Speed."`);
	return m[0];
});
check("promo: clip README caption numbers match the live ring label", () => {
	const text = read("promo/clips_v59/README.md");
	const m = /ring `\$([\d,]+)` for `\+(\d+) Speed`/.exec(text);
	must(m, 'clips README has no "ring `$X` for `+Y Speed`"');
	must(m[0] === `ring \`$${comma(COST0)}\` for \`+${GAIN1} Speed\``, `README says ${m[0]}, live is "ring \`$${comma(COST0)}\` for \`+${GAIN1} Speed\`"`);
	return m[0];
});
for (const rel of ["promo/thumbs_v57/make_thumbs_v57.py", "promo/trailer/make_trailer_058.py"]) {
	check(`promo: drawn treadmill label matches the live ring label: ${rel}`, () => {
		const text = read(rel);
		const matches = [...text.matchAll(/NEXT \$([\d,]+)\s+\+(\d+) SPEED/g)];
		must(matches.length > 0, `${rel}: no drawn "NEXT $X  +Y SPEED" label found`);
		const expected = live.treadmill.ringFirst.info;
		for (const m of matches) {
			must(m[0].replace(/\s+/g, " ") === expected.replace(/\s+/g, " "), `${rel}: label is "${m[0]}", live ring label is "${expected}"`);
		}
		return expected;
	});
}
check("promoart manifest promo/asset_ids.json carries no price or odds field", () => {
	const data = JSON.parse(read("promo/asset_ids.json"));
	const stack = [data];
	while (stack.length > 0) {
		const node = stack.pop();
		if (Array.isArray(node)) {
			stack.push(...node);
		} else if (node && typeof node === "object") {
			for (const [k, v] of Object.entries(node)) {
				must(!/^(price|prices|cost|odds|coins)$/i.test(k), `promo/asset_ids.json has a "${k}" field (live numbers belong to the place config)`);
				stack.push(v);
			}
		}
	}
	return "no price fields";
});

// ----- 3b. 0.72.0 Promo Refresh outputs: the new rendered sets and media exist and stay current -----
const LOOK72_TEXT = ["promo/look_v72/README.md", "promo/look_v72/index.md", "promo/look_v72/report.txt"];
const HUD72_TEXT = ["promo/hudv2/v72/report.txt"];
check("look_v72: current look set README names the 3 contact sheets and the live build 0.71.0", () => {
	for (const rel of LOOK72_TEXT) read(rel);
	const readme = read("promo/look_v72/README.md");
	for (const name of ["contact_sheet_640x360.png", "contact_sheet_844x390.png", "contact_sheet_1080x1920.png"]) {
		must(readme.includes(name), `look_v72 README does not name ${name}`);
		must(existsSync(join(ROOT, "promo/look_v72", name)), `missing promo/look_v72/${name}`);
	}
	must(readme.includes("current look set"), "look_v72 README must name the current look set");
	must(readme.includes("live build stays 0.71.0 (Roblox v64)"), "look_v72 README must state the live build stays 0.71.0 (Roblox v64)");
	must(readme.includes(`LEVEL ${MAX}`), `look_v72 README must name the live max level ${MAX}`);
	for (const tag of ["v64", "v65", "v66"]) {
		must(read(`promo/look_${tag}/README.md`).includes("Superseded by `promo/look_v72/`"), `promo/look_${tag}/README.md is not marked superseded by look_v72`);
	}
	return "current";
});
check("look_v72: every rendered set piece exists (128 PNGs, 3 contact sheets, ring_max at every size)", () => {
	const names = read("promo/look_v72/README.md");
	must(/Files: 128 PNGs \+ 3 contact sheets/.test(names), "look_v72 README file count is not 128 PNGs + 3 contact sheets");
	const mustHave = [
		"contact_sheet_640x360.png", "contact_sheet_844x390.png", "contact_sheet_1080x1920.png",
		"index.md", "README.md", "report.txt",
		"ring_max_640x360.png", "ring_max_844x390.png", "ring_max_1080x1920.png",
		"ring_lv2_640x360.png", "ring_lv2_844x390.png", "ring_lv2_1080x1920.png",
		"treadmill_prompt_next6_640x360.png", "speed_panel_lv2_640x360_s0.png",
		"trails_panel_rich_640x360_s0.png", "summons_panel_rich_640x360_s0.png", "pack_info_panel_640x360_s0.png",
	];
	for (const name of mustHave) must(existsSync(join(ROOT, "promo/look_v72", name)), `missing promo/look_v72/${name}`);
	return `${mustHave.length} files`;
});
check("look_v72 and hudv2/v72 reports show 0 layout faults and the live max ring", () => {
	const look = read("promo/look_v72/report.txt");
	must(look.includes("layout faults: 0"), "promo/look_v72/report.txt does not say layout faults: 0");
	must(look.includes(`LEVEL ${MAX}`) || read("promo/look_v72/README.md").includes(`LEVEL ${MAX}`), "look_v72 does not mention the live max level");
	const hud = read("promo/hudv2/v72/report.txt");
	must(hud.includes("layout faults: 0"), "promo/hudv2/v72/report.txt does not say layout faults: 0");
	must(hud.includes("renders: 128"), "promo/hudv2/v72/report.txt does not say renders: 128");
	for (const size of ["640x360", "844x390", "1080x1920"]) {
		must(hud.includes(`ring_max_${size}`), `hudv2/v72 report has no ring_max_${size}`);
		must(existsSync(join(ROOT, "promo/hudv2/v72", `ring_max_${size}.png`)), `missing promo/hudv2/v72/ring_max_${size}.png`);
	}
	must(existsSync(join(ROOT, "promo/hudv2/v72/hud_topbar_1480_640x360.png")), "missing promo/hudv2/v72/hud_topbar_1480_640x360.png");
	return "2 clean sets";
});
check("0.72.0: thumb 05, trailer v3, poster and clip 4 exist (live numbers re-render)", () => {
	const files = [
		"launch/thumbs_v57/thumb_05_treadmill_speed_ring_1920x1080.png",
		"promo/trailer/out/manhwa_pack_trailer_v3_1080p.mp4",
		"promo/trailer/out/manhwa_pack_trailer_v3_poster.png",
		"promo/clips_v59/out/v59_04_trails_treadmill_1080x1920.mp4",
	];
	for (const rel of files) must(existsSync(join(ROOT, rel)), `missing ${rel}`);
	must(read("promo/trailer/README.md").includes("NEXT $170  +31 SPEED"), "trailer README does not name the live treadmill label");
	must(read("promo/trailer/README.md").includes("0.72.0 Promo Refresh"), "trailer README is not marked 0.72.0 Promo Refresh");
	return "4 media files";
});

// ----- 4. Refsheet manifests, propkit spec and asset ids -----
for (const t of live.trails) {
	check(`refsheet trails_v52 row ${t.id} shows live price ${t.priceText}`, () => {
		const re = new RegExp(`^\\| \`${t.id}\` \\| [^|\\n]+ \\| [^|\\n]+ \\| [^|\\n]+ \\| ${t.priceText} \\|`, "m");
		hasRe("refsheets/out/trails_v52.md", re, `row \`${t.id}\` with price ${t.priceText}`);
		return t.priceText;
	});
}
check("refsheet trails_v52 checklist matches live prices", () => {
	const list = trailPrices.join(" / ");
	hasRe("refsheets/out/trails_v52.md", new RegExp(`prices ${list.replace(/ /g, "\\s+")}`), `checklist prices ${list}`);
	return list;
});
for (const s of live.summons) {
	check(`refsheet summons_v53 row ${s.id} shows live price ${s.priceText}`, () => {
		const re = new RegExp(`^\\| \`${s.id}\` \\|(?:[^|\\n]*\\|){4} ${s.priceText} \\|`, "m");
		hasRe("refsheets/out/summons_v53.md", re, `row \`${s.id}\` with price ${s.priceText}`);
		return s.priceText;
	});
}
check("refsheet summons_v53 checklist and do-not line match live prices", () => {
	const list = summonPrices.map(plain).join(" / ");
	has("refsheets/out/summons_v53.md", `exact prices ${list},`);
	has("refsheets/out/summons_v53.md", `any coin price other than ${summonPrices.map(comma).join(" / ")}.`);
	return list;
});
for (let i = 0; i < live.helpers.length; i += 1) {
	const h = live.helpers[i];
	check(`refsheet plot_machines_v51 helper row ${h.name} matches live price and payback`, () => {
		const prev = i > 0 ? live.helpers[i - 1] : { price: 0, income: 0 };
		const upgradeCost = h.price - prev.price;
		const addIncome = h.income - prev.income;
		const full = `${comma(h.price)} | ${comma(upgradeCost)} | +$${h.income}/s | +$${addIncome}/s | ${comma(Math.round(h.price / h.income))} s (${mmss(h.price / h.income)})`;
		has("refsheets/out/plot_machines_v51.md", `| ${h.name} | ${full}`);
		const upSec = upgradeCost / addIncome;
		has("refsheets/out/plot_machines_v51.md", `| ${comma(Math.round(upSec))} s (${mmss(upSec)}) |`);
		return full;
	});
}
check("refsheet plot_machines_v51 Speed ring max level and Intern-to-Producer match live", () => {
	has("refsheets/out/plot_machines_v51.md", `At level ${MAX}: \`SPEED UPGRADE · MAX\` / \`TREADMILL MAX LEVEL\``);
	const direct = H.Producer.price - H.Intern.price;
	has("refsheets/out/plot_machines_v51.md", `Intern straight to Producer: ${comma(direct)} coins, +$${H.Producer.income}/s (payback ${comma(Math.round(direct / H.Producer.income))} s, ${mmss(direct / H.Producer.income)})`);
	return `level ${MAX}, direct ${comma(direct)}`;
});
check("refsheet rc2_v54 numbers line matches live helpers, treadmill, trails and summons", () => {
	const h = live.helpers;
	has("refsheets/out/rc2_v54.md", `helpers ${comma(h[0].price)}/+${h[0].income}/s, ${comma(h[1].price)}/+${h[1].income}/s, ${comma(h[2].price)}/+${h[2].income}/s; treadmill L1 ${comma(COST0)}/+${GAIN1} Speed;`);
	has("refsheets/out/rc2_v54.md", `trails ${trailPrices.map(comma).join("/")}; summons\n  ${summonPrices.map(comma).join("/")};`);
	return "live";
});
check("propkit spec helper_producer.json price matches live Producer price", () => {
	const spec = JSON.parse(read("propkit/specs/helper_producer.json"));
	must(spec.price === H.Producer.price, `spec price ${spec.price}, live ${H.Producer.price}`);
	has("propkit/specs/helper_producer.json", `Producer, price ${H.Producer.price}, income`);
	return String(spec.price);
});
check("asset_ids.json helper prices match live GameConfig.Helpers", () => {
	const ids = JSON.parse(read("asset_ids.json"));
	for (const [key, name] of [["helper_intern", "Intern"], ["helper_editor", "Editor"], ["helper_producer", "Producer"]]) {
		must(ids.helpers && ids.helpers[key], `asset_ids.json helpers.${key} missing`);
		must(ids.helpers[key].price === H[name].price, `asset_ids.json helpers.${key}.price ${ids.helpers[key].price}, live ${H[name].price}`);
	}
	return "3 helpers";
});
check("propkit ServerStorage/PropManifest.lua helper prices match the place PropManifest", () => {
	const src = read("propkit/ServerStorage/PropManifest.lua");
	const keys = [["helper_intern", "intern"], ["helper_editor", "editor"], ["helper_producer", "producer"]];
	for (const [key, short] of keys) {
		const m = new RegExp(`${key} = \\{[^}]*?price = (\\d+),`).exec(src);
		must(m, `propkit PropManifest has no ${key}.price`);
		must(Number(m[1]) === live.propManifestHelperPrices[short], `propkit ${key} price ${m[1]}, place PropManifest ${live.propManifestHelperPrices[short]}`);
	}
	return "3 helpers";
});

const total = passed + failed;
console.log(`PRICE SWEEP: ${failed === 0 ? "PASS" : "FAIL"} version=${live.version} checks=${total} passed=${passed} failed=${failed}`);
if (failed > 0) {
	for (const m of mismatches) console.log(`  MISMATCH: ${m}`);
	process.exit(1);
}
