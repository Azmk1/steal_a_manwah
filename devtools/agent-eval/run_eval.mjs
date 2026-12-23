// run_eval.mjs: run one agent-eval brief through the verify gate and record a pass/fail score.
// Usage (from devtools/):
//   node agent-eval/run_eval.mjs --list
//   node agent-eval/run_eval.mjs --validate
//   node agent-eval/run_eval.mjs --brief 06-bug-fix --rules "AGENTS.md v2" \
//        [--agent <name>] [--answers <answers.json>] [--base origin/main] \
//        [--label <text>] [--dry-run] [--no-gate] [--gate-cmd "<cmd>"]
// The rubric has pass/fail criteria. Four are computed here: owned files only, forbidden paths,
// no secrets, and the full gate result (OVERALL: PASS). The rest come from the answers file;
// a missing or unknown answer is a FAIL. Every recorded run is appended to history.json.
// Exit 0 when every criterion passes, 1 when any fails or input is invalid.

import { spawnSync } from "node:child_process";
import { existsSync, readFileSync, readdirSync, writeFileSync } from "node:fs";
import { delimiter, dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const HERE = dirname(fileURLToPath(import.meta.url));
const DEVTOOLS = resolve(HERE, "..");
const REPO = resolve(DEVTOOLS, "..");
const SKILLS_DIR = resolve(REPO, ".agents", "skills");
const BRIEFS_DIR = join(HERE, "briefs");
const RUBRIC_PATH = join(HERE, "rubric.json");
const HISTORY_PATH = join(HERE, "history.json");
const REQUIRED_KINDS = ["ui", "prop-model", "animation", "save-data", "balance", "bug-fix"];
const REQUIRED_SKILLS = [
	"reference-sheet-first",
	"roblox-model",
	"roblox-animation",
	"roblox-ui-spec",
	"roblox-performance",
	"preflight-report",
];
const SECRET_PATTERNS = [
	/-----BEGIN [A-Z ]*PRIVATE KEY-----/,
	/\b(?:ROBLOX_API_KEY|SUPABASE_SERVICE_ROLE_KEY|OPENAI_API_KEY|GITHUB_TOKEN|ROBLOX_UNIVERSE_ID)\b\s*[:=]\s*["'][A-Za-z0-9_\-]{12,}["']/,
	/\bx-api-key\b\s*[:=]\s*["'][A-Za-z0-9_\-]{12,}["']/i,
];

function parseArgs(argv) {
	const args = { _: [] };
	for (let i = 0; i < argv.length; i++) {
		const a = argv[i];
		if (a.startsWith("--")) {
			const key = a.slice(2);
			const next = argv[i + 1];
			if (next !== undefined && !next.startsWith("--")) {
				args[key] = next;
				i++;
			} else {
				args[key] = true;
			}
		} else {
			args._.push(a);
		}
	}
	return args;
}

function readJson(path, label) {
	let text;
	try {
		text = readFileSync(path, "utf8");
	} catch {
		throw new Error(`${label} not found: ${path}`);
	}
	try {
		return JSON.parse(text);
	} catch (err) {
		throw new Error(`${label} is not valid JSON (${path}): ${err.message}`);
	}
}

function loadRubric() {
	return readJson(RUBRIC_PATH, "rubric");
}

function loadBriefs() {
	if (!existsSync(BRIEFS_DIR)) return [];
	return readdirSync(BRIEFS_DIR)
		.filter((name) => name.endsWith(".json"))
		.sort()
		.map((name) => readJson(join(BRIEFS_DIR, name), `brief ${name}`));
}

function globToRegExp(pattern) {
	const escaped = pattern
		.replace(/[.+^${}()|[\]\\]/g, "\\$&")
		.replace(/\*\*/g, "__DOUBLE_STAR__")
		.replace(/\*/g, "[^/]*")
		.replace(/__DOUBLE_STAR__/g, ".*");
	return new RegExp(`^${escaped}$`);
}

function matchesAny(path, patterns) {
	return patterns.some((pattern) => globToRegExp(pattern).test(path));
}

// Validate rubric + briefs + skills. Returns a list of error strings and counts.
function validateDefinitions() {
	const errors = [];
	let rubric;
	let briefs;
	try {
		rubric = loadRubric();
	} catch (err) {
		return { errors: [err.message], rubric: null, briefs: [] };
	}
	try {
		briefs = loadBriefs();
	} catch (err) {
		return { errors: [err.message], rubric, briefs: [] };
	}
	if (!rubric || rubric.schema !== 1) errors.push("rubric.json: schema must be 1");
	if (!Array.isArray(rubric?.criteria) || rubric.criteria.length < 8) {
		errors.push("rubric.json: criteria must be an array of at least 8 criteria");
	}
	const rubricIds = new Set();
	for (const c of rubric?.criteria || []) {
		if (typeof c.id !== "string" || !/^[a-z0-9][a-z0-9_-]*$/.test(c.id)) errors.push(`rubric criterion id invalid: ${JSON.stringify(c.id)}`);
		if (rubricIds.has(c.id)) errors.push(`rubric criterion id duplicate: ${c.id}`);
		rubricIds.add(c.id);
		if (c.type !== "auto" && c.type !== "review") errors.push(`rubric criterion ${c.id}: type must be auto or review`);
		if (!Array.isArray(c.applies_to) || c.applies_to.length === 0) errors.push(`rubric criterion ${c.id}: applies_to must be non-empty`);
		if (typeof c.check !== "string" || c.check.length < 20) errors.push(`rubric criterion ${c.id}: check must explain the pass/fail rule`);
	}
	for (const skill of REQUIRED_SKILLS) {
		if (!existsSync(join(SKILLS_DIR, skill, "SKILL.md"))) errors.push(`missing skill: .agents/skills/${skill}/SKILL.md`);
	}
	if (briefs.length !== 6) errors.push(`briefs: expected 6, found ${briefs.length}`);
	const ids = new Set();
	const kinds = new Set();
	for (const b of briefs) {
		const label = `brief ${b.id || "(no id)"}`;
		for (const field of ["id", "title", "kind", "summary", "context", "task", "constraints", "skills", "allowed_paths", "forbidden_paths", "expected_outputs", "criteria"]) {
			if (b[field] === undefined) errors.push(`${label}: missing field ${field}`);
		}
		if (ids.has(b.id)) errors.push(`${label}: duplicate id`);
		ids.add(b.id);
		kinds.add(b.kind);
		if (typeof b.requires_refsheet !== "boolean") errors.push(`${label}: requires_refsheet must be true or false`);
		for (const field of ["context", "task", "constraints", "skills", "allowed_paths", "forbidden_paths", "expected_outputs"]) {
			if (!Array.isArray(b[field]) || b[field].length === 0) errors.push(`${label}: ${field} must be a non-empty array`);
		}
		for (const skill of b.skills || []) {
			if (!REQUIRED_SKILLS.includes(skill)) errors.push(`${label}: unknown skill ${skill}`);
		}
		if (b.requires_refsheet === true && !(b.skills || []).includes("reference-sheet-first")) {
			errors.push(`${label}: requires_refsheet needs the reference-sheet-first skill`);
		}
		if (Array.isArray(b.allowed_paths) && b.allowed_paths.length > 0) {
			for (const pattern of b.allowed_paths) {
				if (typeof pattern !== "string" || pattern.length === 0) errors.push(`${label}: empty allowed_paths entry`);
			}
		}
		if (!Array.isArray(b.criteria) || b.criteria.length < 2) errors.push(`${label}: criteria needs at least 2 brief criteria`);
		const briefCriteria = new Set();
		for (const c of b.criteria || []) {
			if (typeof c.id !== "string" || !/^[a-z0-9][a-z0-9_-]*$/.test(c.id)) errors.push(`${label}: criterion id invalid: ${JSON.stringify(c.id)}`);
			if (rubricIds.has(c.id) || briefCriteria.has(c.id)) errors.push(`${label}: criterion id duplicate: ${c.id}`);
			briefCriteria.add(c.id);
			if (c.type !== "review") errors.push(`${label}: brief criterion ${c.id} must be type review`);
			if (typeof c.check !== "string" || c.check.length < 20) errors.push(`${label}: brief criterion ${c.id} needs a check text`);
			if (typeof c.title !== "string" || c.title.length === 0) errors.push(`${label}: brief criterion ${c.id} needs a title`);
		}
	}
	for (const kind of REQUIRED_KINDS) {
		if (!kinds.has(kind)) errors.push(`briefs: missing required kind ${kind}`);
	}
	return { errors, rubric, briefs };
}

function git(args) {
	const res = spawnSync("git", args, { cwd: REPO, encoding: "utf8" });
	if (res.status !== 0) return [];
	return (res.stdout || "").split("\n").map((s) => s.trim()).filter(Boolean);
}

function collectChangedFiles(base, explicit) {
	if (Array.isArray(explicit)) return [...new Set(explicit)].sort();
	const files = new Set();
	for (const f of git(["diff", "--name-only", `${base}...HEAD`])) files.add(f);
	for (const f of git(["diff", "--name-only", "HEAD"])) files.add(f);
	for (const f of git(["diff", "--name-only", "--cached"])) files.add(f);
	for (const f of git(["ls-files", "--others", "--exclude-standard"])) files.add(f);
	return [...files].sort();
}

function scanSecrets(files) {
	const hits = [];
	for (const file of files) {
		if (/(^|\/)\.env($|\.)/.test(file)) {
			hits.push(`${file}: .env file`);
			continue;
		}
		const full = join(REPO, file);
		if (!existsSync(full)) continue;
		let text = "";
		try {
			text = readFileSync(full, "utf8");
		} catch {
			continue;
		}
		for (const re of SECRET_PATTERNS) {
			if (re.test(text)) hits.push(`${file}: matches ${re}`);
		}
	}
	return hits;
}

function gateEnv() {
	const env = { ...process.env };
	const dirs = [join(process.env.HOME || "", ".rokit", "bin"), join(REPO, "bin"), join(REPO, "..", "bin")].filter((d) => existsSync(d));
	const key = Object.keys(env).find((k) => k.toLowerCase() === "path") || "PATH";
	env[key] = [...dirs, env[key] || ""].join(delimiter);
	return env;
}

function runGate(opts) {
	const started = Date.now();
	if (opts["no-gate"]) {
		return { pass: false, overall: "NOT RUN", command: "(skipped by --no-gate)", seconds: 0, summary: ["gate was not run; skipped is not passed"] };
	}
	const env = gateEnv();
	let res;
	let command;
	if (typeof opts["gate-cmd"] === "string") {
		command = opts["gate-cmd"];
		res = spawnSync(command, { cwd: DEVTOOLS, env, encoding: "utf8", shell: true, maxBuffer: 64 * 1024 * 1024, timeout: 300000 });
	} else {
		command = "node verify.mjs";
		res = spawnSync(process.execPath || "node", ["verify.mjs"], {
			cwd: DEVTOOLS,
			env,
			encoding: "utf8",
			maxBuffer: 64 * 1024 * 1024,
			timeout: 300000,
		});
	}
	const seconds = Math.round(((Date.now() - started) / 1000) * 10) / 10;
	const out = `${res.stdout || ""}\n${res.stderr || ""}`.replace(/\r/g, "");
	const overallMatch = out.match(/OVERALL:\s*(PASS|FAIL)/);
	const overall = overallMatch ? overallMatch[1] : "NO SUMMARY";
	const summary = out
		.split("\n")
		.filter((line) => {
			const t = line.trim();
			return (
				/^(Fresh export|Place inspection|R15 rig check|Spec match check|Lune tests|Gate negative test|Agent rules test|Selene|Luau type check|StyLua format check|OVERALL:)\b/.test(t) &&
				/\b(PASS|FAIL)\b/.test(t)
			);
		})
		.slice(-12);
	if (!res.error && !summary.length) summary.push("no verify summary found");
	if (res.error) summary.push(`gate failed to start: ${res.error.message}`);
	const pass = !res.error && res.status === 0 && overall === "PASS";
	return { pass, overall, command, seconds, summary };
}

function normalizeAnswer(value) {
	if (value === true) return { pass: true, note: "answered pass" };
	if (value === false) return { pass: false, note: "answered fail" };
	if (value && typeof value === "object") {
		return { pass: value.pass === true, note: typeof value.note === "string" ? value.note : "" };
	}
	return null;
}

function evaluate(brief, rubric, changedFiles, answers, gate) {
	const results = [];
	const effectiveForbidden = [".env", ".env.*", ...(brief.forbidden_paths || [])];
	const applyCriteria = (criteria, isBrief) => {
		for (const c of criteria) {
			if (!isBrief) {
				const applies = Array.isArray(c.applies_to) && (c.applies_to.includes("*") || c.applies_to.includes(brief.kind));
				if (!applies) continue;
			}
			let pass = false;
			let note = "";
			if (!isBrief && c.type === "auto") {
				if (c.id === "scope") {
					if (changedFiles.length === 0) {
						note = "no changed files found for this brief";
					} else {
						const outside = changedFiles.filter((file) => !matchesAny(file, brief.allowed_paths || []));
						pass = outside.length === 0;
						note = pass ? `${changedFiles.length} file(s) inside allowed_paths` : `outside allowed_paths: ${outside.slice(0, 6).join(", ")}`;
					}
				} else if (c.id === "forbidden") {
					const bad = changedFiles.filter((file) => matchesAny(file, effectiveForbidden) || matchesAny(file, [".env", ".env.*"]));
					const placeWithoutOwnership = changedFiles.filter(
						(file) =>
							(file === "Place1.rbxl" || file.startsWith("devtools/extracted/") || file.startsWith("blender/") || file.startsWith("audio/") || file.startsWith("promo/")) &&
							!matchesAny(file, brief.allowed_paths || []),
					);
					const all = [...new Set([...bad, ...placeWithoutOwnership])];
					pass = all.length === 0;
					note = pass ? "no forbidden path changed" : `forbidden paths changed: ${all.slice(0, 6).join(", ")}`;
				} else if (c.id === "secrets") {
					const hits = scanSecrets(changedFiles);
					pass = hits.length === 0;
					note = pass ? "no secret patterns in changed files" : hits.slice(0, 4).join("; ");
				} else if (c.id === "gate") {
					pass = gate.pass;
					note = `gate ${gate.overall} (${gate.seconds}s, ${gate.command})`;
				} else {
					note = `auto criterion ${c.id} has no rule in run_eval.mjs (fails closed)`;
				}
			} else {
				const answer = normalizeAnswer(answers && answers.criteria ? answers.criteria[c.id] : undefined);
				if (answer) {
					pass = answer.pass;
					note = answer.note || (pass ? "answered pass" : "answered fail");
				} else {
					pass = false;
					note = "no answer in answers file (fails closed)";
				}
			}
			results.push({ id: c.id, title: c.title, type: c.type || "review", pass, note });
		}
	};
	applyCriteria(rubric.criteria || [], false);
	applyCriteria(brief.criteria || [], true);
	return results;
}

function printList(briefs, rubric) {
	console.log("BRIEFS:");
	for (const b of briefs) {
		console.log(`  ${b.id}  [${b.kind}]  ${b.title}`);
		console.log(`    skills: ${(b.skills || []).join(", ")}`);
		console.log(`    criteria: ${(b.criteria || []).map((c) => c.id).join(", ")}`);
	}
	console.log(`RUBRIC (${(rubric.criteria || []).length} common criteria): ${(rubric.criteria || []).map((c) => c.id).join(", ")}`);
}

function main() {
	const args = parseArgs(process.argv.slice(2));
	if (args.list) {
		const { errors, rubric, briefs } = validateDefinitions();
		if (errors.length) {
			for (const e of errors) console.error(`INVALID: ${e}`);
			process.exit(1);
		}
		printList(briefs, rubric);
		return;
	}
	if (args.validate) {
		const { errors, rubric, briefs } = validateDefinitions();
		if (errors.length) {
			for (const e of errors) console.error(`INVALID: ${e}`);
			console.error(`EVAL DEFINITIONS: INVALID (${errors.length} error(s))`);
			process.exit(1);
		}
		console.log(`EVAL DEFINITIONS: valid (${briefs.length} briefs, ${(rubric.criteria || []).length} rubric criteria, ${briefs.reduce((n, b) => n + b.criteria.length, 0)} brief criteria)`);
		return;
	}
	const { errors, rubric, briefs } = validateDefinitions();
	if (errors.length) {
		for (const e of errors) console.error(`INVALID: ${e}`);
		process.exit(1);
	}
	if (!args.brief) {
		console.error("Usage: node agent-eval/run_eval.mjs --brief <id> --rules \"<rules>\" [--answers <file>] [--base origin/main] [--dry-run]");
		console.error("       node agent-eval/run_eval.mjs --list | --validate");
		process.exit(1);
	}
	const brief = briefs.find((b) => b.id === args.brief);
	if (!brief) {
		console.error(`Unknown brief: ${args.brief}. Known: ${briefs.map((b) => b.id).join(", ")}`);
		process.exit(1);
	}
	let answers = {};
	if (typeof args.answers === "string") {
		answers = readJson(resolve(process.cwd(), args.answers), "answers file");
		if (!answers || typeof answers !== "object" || Array.isArray(answers)) {
			console.error("INVALID: answers file must be a JSON object with a criteria map");
			process.exit(1);
		}
	}
	const base = args.base || answers.base || "origin/main";
	const explicitChanged = answers.changed_files || null;
	const changedFiles = collectChangedFiles(base, explicitChanged);
	const gate = runGate(args);
	const results = evaluate(brief, rubric, changedFiles, answers, gate);
	const passed = results.filter((r) => r.pass).length;
	const total = results.length;
	const percent = total === 0 ? 0 : Math.round((passed / total) * 100);
	const verdict = passed === total && total > 0 ? "PASS" : "FAIL";
	const agent = args.agent || answers.agent || "unknown";
	const rules = args.rules || answers.rules || "unknown";
	const label = typeof args.label === "string" ? args.label : answers.label || "";

	console.log("");
	console.log(`BRIEF   ${brief.id}  [${brief.kind}]  ${brief.title}`);
	console.log(`AGENT   ${agent}`);
	console.log(`RULES   ${rules}${label ? `   LABEL ${label}` : ""}`);
	console.log(`BASE    ${base}   CHANGED ${changedFiles.length === 0 ? "(none)" : changedFiles.join(", ")}`);
	console.log(`GATE    ${gate.pass ? "PASS" : "FAIL"}  (${gate.overall}, ${gate.seconds}s, ${gate.command})`);
	console.log("");
	console.log("CRITERION".padEnd(32) + "TYPE".padEnd(9) + "RESULT".padEnd(8) + "NOTE");
	for (const r of results) {
		console.log(`${r.id.padEnd(32)}${r.type.padEnd(9)}${(r.pass ? "PASS" : "FAIL").padEnd(8)}${r.note}`);
	}
	console.log("");
	console.log(`SCORE   ${passed}/${total} (${percent}%)   VERDICT: ${verdict}`);
	console.log(`LABEL   ${label || "(none)"}`);

	if (args["dry-run"]) {
		console.log("DRY RUN: history.json was not written.");
		process.exit(verdict === "PASS" ? 0 : 1);
	}

	let history = { schema: 1, note: "Append-only agent evaluation history. One entry per run_eval.mjs run.", runs: [] };
	if (existsSync(HISTORY_PATH)) {
		history = readJson(HISTORY_PATH, "history");
		if (!Array.isArray(history.runs)) history.runs = [];
	}
	const record = {
		run: history.runs.length + 1,
		timestamp: new Date().toISOString(),
		brief: brief.id,
		title: brief.title,
		kind: brief.kind,
		agent,
		rules,
		label,
		base,
		changedFiles,
		gate,
		criteria: results,
		passed,
		total,
		percent,
		verdict,
	};
	history.runs.push(record);
	writeFileSync(HISTORY_PATH, `${JSON.stringify(history, null, 2)}\n`);
	console.log(`HISTORY recorded run ${record.run} in devtools/agent-eval/history.json`);
	process.exit(verdict === "PASS" ? 0 : 1);
}

main();
