// price_sweep_negative_test.mjs: proves the 0.71.0 price sweep can fail.
// Copies the scanned text files into a scratch root, checks the clean copy passes, then injects one
// deliberately wrong number at a time (a label in the place, a price in the place config, a doc
// line, a promo caption, a refsheet manifest, asset_ids, the propkit spec) and asserts the sweep
// fails and names the file. A checker that cannot fail proves nothing.
// Run from devtools/: node tests/price_sweep_negative_test.mjs
import { spawnSync } from "node:child_process";
import { copyFileSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const HERE = dirname(fileURLToPath(import.meta.url));
const DEVTOOLS = resolve(HERE, "..");
const REPO = resolve(DEVTOOLS, "..");
const CHECKER = join("pricesweep71", "check_prices.mjs");

const SCANNED = [
	"docs/STORE_PAGE.md",
	"docs/WIKI.md",
	"docs/LAUNCH_KIT.md",
	"docs/LAUNCH_PLAN.md",
	"docs/CONTROLS_GUIDE.md",
	"docs/PHONE_LAYOUT.md",
	"docs/LAUNCH_DAY.md",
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
	"promo/asset_ids.json",
	"refsheets/out/trails_v52.md",
	"refsheets/out/summons_v53.md",
	"refsheets/out/plot_machines_v51.md",
	"refsheets/out/rc2_v54.md",
	"propkit/specs/helper_producer.json",
	"propkit/ServerStorage/PropManifest.lua",
	"asset_ids.json",
];

// 0.72.0 outputs the sweep checks by presence (binary renders and media; copied so the clean
// control passes and a later stage keeps them in the check).
const OUTPUTS = [
	"promo/look_v72/contact_sheet_640x360.png",
	"promo/look_v72/contact_sheet_844x390.png",
	"promo/look_v72/contact_sheet_1080x1920.png",
	"promo/look_v72/ring_max_640x360.png",
	"promo/look_v72/ring_max_844x390.png",
	"promo/look_v72/ring_max_1080x1920.png",
	"promo/look_v72/ring_lv2_640x360.png",
	"promo/look_v72/ring_lv2_844x390.png",
	"promo/look_v72/ring_lv2_1080x1920.png",
	"promo/look_v72/treadmill_prompt_next6_640x360.png",
	"promo/look_v72/speed_panel_lv2_640x360_s0.png",
	"promo/look_v72/trails_panel_rich_640x360_s0.png",
	"promo/look_v72/summons_panel_rich_640x360_s0.png",
	"promo/look_v72/pack_info_panel_640x360_s0.png",
	"promo/hudv2/v72/ring_max_640x360.png",
	"promo/hudv2/v72/ring_max_844x390.png",
	"promo/hudv2/v72/ring_max_1080x1920.png",
	"promo/hudv2/v72/hud_topbar_1480_640x360.png",
	"launch/thumbs_v57/thumb_05_treadmill_speed_ring_1920x1080.png",
	"promo/trailer/out/manhwa_pack_trailer_v3_1080p.mp4",
	"promo/trailer/out/manhwa_pack_trailer_v3_poster.png",
	"promo/clips_v59/out/v59_04_trails_treadmill_1080x1920.mp4",
];

const scratch = mkdtempSync(join(tmpdir(), "steam-price-sweep-"));
let passed = 0;
let failed = 0;
function test(name, fn) {
	try {
		fn();
		passed += 1;
		console.log(`PASS ${name}`);
	} catch (err) {
		failed += 1;
		console.log(`FAIL ${name}: ${err && err.message ? err.message : String(err)}`);
	}
}
function assert(cond, message) {
	if (!cond) throw new Error(message);
}

function makeBase(dir) {
	for (const rel of SCANNED.concat(OUTPUTS)) {
		const dest = join(dir, rel);
		mkdirSync(dirname(dest), { recursive: true });
		copyFileSync(join(REPO, rel), dest);
	}
}

function runChecker(root, placePath) {
	const env = { ...process.env, PRICE_SWEEP_ROOT: root };
	if (placePath) env.PRICE_SWEEP_PLACE = placePath;
	else env.PRICE_SWEEP_PLACE = join(REPO, "Place1.rbxl");
	const res = spawnSync(process.execPath || "node", [CHECKER], { cwd: DEVTOOLS, env, encoding: "utf8", timeout: 90_000, maxBuffer: 16 * 1024 * 1024 });
	return { status: res.status, out: `${res.stdout || ""}\n${res.stderr || ""}` };
}

// Tampered place copies are written with Lune (deserialize -> edit ModuleScript.Source -> serialize).
const PLACE_TAMPER = `
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local args = process.args
local game = roblox.deserializePlace(fs.readFile(args[1]))
local rs = game:GetService("ReplicatedStorage")
local mod = rs:FindFirstChild(args[2])
local src = mod.Source
local old = args[3]
local new = args[4]
local i = string.find(src, old, 1, true)
if i == nil then
	error("tamper target not found in " .. args[2] .. ": " .. old)
end
mod.Source = string.sub(src, 1, i - 1) .. new .. string.sub(src, i + #old)
fs.writeFile(args[5], roblox.serializePlace(game))
`;
const TAMPER_SCRIPT = join(scratch, "tamper_place.luau");
writeFileSync(TAMPER_SCRIPT, PLACE_TAMPER);

function tamperPlace(dir, moduleName, old, replacement) {
	const out = join(dir, "Place_tampered.rbxl");
	const res = spawnSync("lune", ["run", TAMPER_SCRIPT, join(REPO, "Place1.rbxl"), moduleName, old, replacement, out], {
		cwd: DEVTOOLS,
		encoding: "utf8",
		timeout: 60_000,
	});
	assert(res.status === 0, `tamper script failed: ${(res.stderr || "").trim().slice(0, 300)}`);
	return out;
}

function tamperFile(dir, rel, old, replacement) {
	const path = join(dir, rel);
	const text = readFileSync(path, "utf8");
	assert(text.includes(old), `${rel} does not contain the tamper target "${old}"`);
	writeFileSync(path, text.replace(old, replacement));
}

try {
	// 0. Clean copy must pass.
	const base = join(scratch, "base");
	makeBase(base);
	test("clean copy of the scanned files passes the sweep", () => {
		const res = runChecker(base);
		assert(res.status === 0, `expected PASS, got exit ${res.status}: ${res.out.trim().slice(0, 300)}`);
		assert(/PRICE SWEEP: PASS .*failed=0/.test(res.out), `no PASS summary: ${res.out.trim().slice(-200)}`);
	});

	const cases = [
		{
			name: "doc line drift: WIKI Tide Dash 30,000 -> 8,000",
			run: (dir) => tamperFile(dir, "docs/WIKI.md", "| Tide Dash | Rare | `#4A8BE0` | 30,000 |", "| Tide Dash | Rare | `#4A8BE0` | 8,000 |"),
			expect: ["docs/WIKI.md", "Tide Dash"],
		},
		{
			name: "doc line drift: STORE_PAGE Producer 280,000 -> 60,000",
			run: (dir) => tamperFile(dir, "docs/STORE_PAGE.md", "Producer (280,000 coins", "Producer (60,000 coins"),
			expect: ["docs/STORE_PAGE.md"],
		},
		{
			name: "doc line drift: PHONE_LAYOUT helper BUY label drifts from live config",
			run: (dir) => tamperFile(dir, "docs/PHONE_LAYOUT.md", "BuyHelper_* BUY $265,000", "BuyHelper_* BUY $265,001"),
			expect: ["docs/PHONE_LAYOUT.md", "BUY $265,000"],
		},
		{
			name: "promo caption drift: clips script treadmill price 170 -> 3600",
			run: (dir) => tamperFile(dir, "promo/clips_v59/make_clips_v59.py", "Next level: $170 for +31 Speed.", "Next level: $3,600 for +31 Speed."),
			expect: ["promo/clips_v59/make_clips_v59.py"],
		},
		{
			name: "promo README drift: ring price 170 -> 3600",
			run: (dir) => tamperFile(dir, "promo/clips_v59/README.md", "ring `$170` for `+31 Speed`", "ring `$3,600` for `+31 Speed`"),
			expect: ["promo/clips_v59/README.md"],
		},
		{
			name: "refsheet manifest drift: trails_v52 Tide Dash 30,000 -> 8,000",
			run: (dir) => tamperFile(dir, "refsheets/out/trails_v52.md", "| `tide` | Tide Dash | Rare | `#4A8BE0` | 30,000 |", "| `tide` | Tide Dash | Rare | `#4A8BE0` | 8,000 |"),
			expect: ["refsheets/out/trails_v52.md"],
		},
		{
			name: "refsheet manifest drift: plot_machines_v51 Producer 280,000 -> 60,000",
			run: (dir) => tamperFile(dir, "refsheets/out/plot_machines_v51.md", "| Producer | 280,000 | 265,000 |", "| Producer | 60,000 | 265,000 |"),
			expect: ["refsheets/out/plot_machines_v51.md"],
		},
		{
			name: "asset_ids drift: helper_producer price 280000 -> 60000",
			run: (dir) => tamperFile(dir, "asset_ids.json", '"price": 280000,', '"price": 60000,'),
			expect: ["asset_ids.json"],
		},
		{
			name: "propkit spec drift: helper_producer price 280000 -> 60000",
			run: (dir) => tamperFile(dir, "propkit/specs/helper_producer.json", '"price": 280000,', '"price": 60000,'),
			expect: ["propkit spec helper_producer.json", "live 280000"],
		},
		{
			name: "new output drift: look_v72 README ring price 320 -> 3,600",
			run: (dir) => tamperFile(dir, "promo/look_v72/README.md", "Speed ring billboard (LV 2, $320)", "Speed ring billboard (LV 2, $3,600)"),
			expect: ["promo/look_v72/README.md", "$3,600"],
		},
		{
			name: "place label drift: helper ring hard-codes NEXT PRODUCER $45,000",
			run: (dir) =>
				tamperPlace(dir, "PlotMachineLogic", 'nextLine = "NEXT " .. string.upper(tostring(nextDef.Name)) .. " $" .. commaNumber(upgradeCost),', 'nextLine = "NEXT PRODUCER $45,000",'),
			expect: ["helper label tier 2", "NEXT PRODUCER $265,000"],
			useTamperedPlace: true,
		},
		{
			name: "place price drift: TrailsLogic Tide Dash 30000 -> 8000 breaks the docs",
			run: (dir) => tamperPlace(dir, "TrailsLogic", "\t\tprice = 30000,", "\t\tprice = 8000,"),
			expect: ["WIKI trail row Tide Dash"],
			useTamperedPlace: true,
		},
	];

	for (const c of cases) {
		test(c.name, () => {
			const dir = join(scratch, `case_${passed + failed}`);
			makeBase(dir);
			c.run(dir);
			const placePath = c.useTamperedPlace ? join(dir, "Place_tampered.rbxl") : join(REPO, "Place1.rbxl");
			const res = runChecker(dir, placePath);
			assert(res.status !== 0, `expected FAIL, got exit 0: ${res.out.trim().slice(-200)}`);
			assert(/PRICE SWEEP: FAIL/.test(res.out), `no FAIL summary: ${res.out.trim().slice(-200)}`);
			for (const needle of c.expect) {
				assert(res.out.includes(needle), `FAIL output does not name "${needle}": ${res.out.trim().split("\n").slice(0, 6).join(" | ").slice(0, 400)}`);
			}
		});
	}
} finally {
	rmSync(scratch, { recursive: true, force: true });
}

const total = passed + failed;
console.log(`PRICE SWEEP NEGATIVE: ${failed === 0 ? "PASS" : "FAIL"} ${passed} passed, ${failed} failed, ${total} total (a wrong price fails the sweep)`);
process.exit(failed === 0 ? 0 : 1);
