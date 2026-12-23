// agent_rules_test.mjs: checks that AGENTS.md, the skill folders and the eval harness exist
// and follow their format. No Roblox toolchain is needed.
// Run from devtools/: node tests/agent_rules_test.mjs

import { existsSync, readFileSync, readdirSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const HERE = dirname(fileURLToPath(import.meta.url));
const DEVTOOLS = resolve(HERE, "..");
const REPO = resolve(DEVTOOLS, "..");
const AGENTS_PATH = join(REPO, "AGENTS.md");
const SKILLS_DIR = join(REPO, ".agents", "skills");
const EVAL_DIR = join(DEVTOOLS, "agent-eval");
const BRIEFS_DIR = join(EVAL_DIR, "briefs");
const HISTORY_PATH = join(EVAL_DIR, "history.json");

const SKILLS = ["reference-sheet-first", "roblox-model", "roblox-animation", "roblox-ui-spec", "roblox-performance", "preflight-report"];
const KINDS = ["ui", "prop-model", "animation", "save-data", "balance", "bug-fix"];
const PLACEHOLDERS = [/\/\/\s*add logic here/i, /\bTODO\b/, /\bTBD\b/, /<\s*placeholder\s*>/i];

let passed = 0;
let failed = 0;

function assert(cond, message) {
	if (!cond) throw new Error(message);
}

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

function readText(path) {
	return readFileSync(path, "utf8");
}

function parseFrontmatter(text) {
	if (!text.startsWith("---\n")) return null;
	const end = text.indexOf("\n---", 4);
	if (end === -1) return null;
	const block = text.slice(4, end);
	const fields = {};
	for (const raw of block.split("\n")) {
		const line = raw.trim();
		if (!line || line.startsWith("#")) continue;
		const idx = line.indexOf(":");
		if (idx === -1) continue;
		fields[line.slice(0, idx).trim()] = line.slice(idx + 1).trim().replace(/^["']|["']$/g, "");
	}
	return { fields, body: text.slice(end + 4).replace(/^-\s*\n?/, "") };
}

let agentsText = "";
test("AGENTS.md exists and is version 2", () => {
	assert(existsSync(AGENTS_PATH), "AGENTS.md is missing");
	agentsText = readText(AGENTS_PATH);
	assert(/^# AGENTS\.md\b.*\(v2\)/m.test(agentsText), "title must name AGENTS.md (v2)");
	assert(agentsText.trim().split("\n").length <= 220, `AGENTS.md should stay short (<=220 lines), got ${agentsText.trim().split("\n").length}`);
});

test("AGENTS.md has the task loop: understand, plan, build, prove, report", () => {
	assert(/^## Task loop/m.test(agentsText), "missing ## Task loop");
	assert(/\*\*Understand\.\*\*/.test(agentsText), "missing Understand step");
	assert(/\*\*Plan\.\*\*/.test(agentsText), "missing Plan step");
	assert(/\*\*Build the smallest change\.\*\*/.test(agentsText), "missing Build the smallest change step");
	assert(/\*\*Prove it\.\*\*/.test(agentsText), "missing Prove it step");
	assert(/\*\*Report\.\*\*/.test(agentsText), "missing Report step");
});

test("AGENTS.md has the self-check, commands, ownership, version, report and never-do sections", () => {
	assert(/^## Self-check before you say "done"/m.test(agentsText), "missing self-check section");
	assert((agentsText.match(/^- \[ \] /gm) || []).length >= 8, "self-check needs at least 8 checkboxes");
	assert(/^## Commands/m.test(agentsText), "missing Commands section");
	assert(/^## File ownership/m.test(agentsText), "missing File ownership section");
	assert(/^## Never do this/m.test(agentsText), "missing Never do this section");
	assert(/^## Report format/m.test(agentsText), "missing Report format section");
	assert(/0\.0\.0/.test(agentsText) && /1\.0\.0.*launch/i.test(agentsText), "missing the 0.0.0 / 1.0.0 launch version rule");
});

test("AGENTS.md keeps the owner rules and exact gate commands", () => {
	const required = [
		[/reference sheet/i, "reference-sheet rule"],
		[/plain text/i, "titles as plain text rule"],
		[/no cover art/i, "no cover art rule"],
		[/one publisher at a time/i, "one publisher rule"],
		[/OVERALL: PASS/, "verify gate pass line"],
		[/not tested in studio/i, "not tested in Studio wording"],
		[/\.agents\/skills\//, "skill folder reference"],
		[/lune run extract_scripts\.luau/, "extract command"],
		[/\.\/verify\.sh/, "verify command"],
		[/node publish\.mjs/, "publish command"],
		[/node agent-eval\/run_eval\.mjs/, "eval harness command"],
		[/NetGuard/, "remote guard rule"],
		[/never weaken a test/i, "never weaken a test rule"],
		[/skipped/i, "skipped check rule"],
		[/\.env/, "no .env rule"],
	];
	for (const [re, label] of required) assert(re.test(agentsText), `AGENTS.md missing: ${label}`);
	for (const skill of SKILLS) assert(agentsText.includes(skill), `AGENTS.md does not route to skill ${skill}`);
});

test("AGENTS.md has no placeholders", () => {
	for (const re of PLACEHOLDERS) assert(!re.test(agentsText), `placeholder text found: ${re}`);
});

for (const skill of SKILLS) {
	test(`skill ${skill}: folder and SKILL.md exist`, () => {
		assert(existsSync(join(SKILLS_DIR, skill, "SKILL.md")), `.agents/skills/${skill}/SKILL.md is missing`);
	});

	test(`skill ${skill}: frontmatter name, description and sections are valid`, () => {
		const text = readText(join(SKILLS_DIR, skill, "SKILL.md"));
		const parsed = parseFrontmatter(text);
		assert(parsed, "SKILL.md must start with YAML frontmatter between --- markers");
		const name = parsed.fields.name;
		const description = parsed.fields.description;
		assert(name === skill, `frontmatter name "${name || ""}" must match folder ${skill}`);
		assert(/^[a-z0-9]+(-[a-z0-9]+)*$/.test(name) && name.length <= 64, "name must be lowercase letters, numbers and single hyphens, <=64 chars");
		assert(typeof description === "string" && description.length > 0, "description is required");
		assert(description.length <= 1024, `description is ${description.length} chars (max 1024)`);
		assert(/use when/i.test(description), "description must say when to use the skill");
		const lines = text.trim().split("\n").length;
		assert(lines <= 500, `SKILL.md should stay under 500 lines, got ${lines}`);
		for (const heading of ["## When to use", "## Steps", "## Checks", "## Common mistakes"]) {
			assert(new RegExp(`^${heading}$`, "m").test(parsed.body), `missing section: ${heading}`);
		}
		for (const re of PLACEHOLDERS) assert(!re.test(text), `placeholder text found: ${re}`);
	});
}

let rubric = null;
let briefs = [];

test("eval rubric.json exists and every criterion has a pass/fail check and type", () => {
	const path = join(EVAL_DIR, "rubric.json");
	assert(existsSync(path), "devtools/agent-eval/rubric.json is missing");
	rubric = JSON.parse(readText(path));
	assert(rubric.schema === 1, "rubric schema must be 1");
	assert(Array.isArray(rubric.criteria) && rubric.criteria.length >= 8, "rubric needs at least 8 criteria");
	const ids = new Set();
	for (const c of rubric.criteria) {
		assert(/^[a-z0-9][a-z0-9_-]*$/.test(c.id), `bad criterion id: ${c.id}`);
		assert(!ids.has(c.id), `duplicate rubric criterion: ${c.id}`);
		ids.add(c.id);
		assert(c.type === "auto" || c.type === "review", `${c.id}: type must be auto or review`);
		assert(typeof c.check === "string" && c.check.length >= 20, `${c.id}: check text is too short`);
		assert(Array.isArray(c.applies_to) && c.applies_to.length > 0, `${c.id}: applies_to is required`);
	}
	for (const id of ["scope", "forbidden", "secrets", "gate", "regression_test", "honest_gaps", "docs", "version_publish"]) {
		assert(ids.has(id), `rubric is missing ${id}`);
	}
	assert(rubric.criteria.find((c) => c.id === "reference_sheet")?.applies_to.includes("ui"), "reference_sheet must apply to visual briefs");
});

test("eval briefs: six kinds exist, valid JSON, 2+ criteria each, brief ids match files", () => {
	assert(existsSync(BRIEFS_DIR), "devtools/agent-eval/briefs/ is missing");
	const files = readdirSync(BRIEFS_DIR).filter((f) => f.endsWith(".json")).sort();
	assert(files.length === 6, `expected 6 briefs, found ${files.length}`);
	const rubricIds = new Set((rubric?.criteria || []).map((c) => c.id));
	const ids = new Set();
	const kinds = new Set();
	for (const file of files) {
		const b = JSON.parse(readText(join(BRIEFS_DIR, file)));
		for (const field of ["id", "title", "kind", "summary", "context", "task", "constraints", "skills", "allowed_paths", "forbidden_paths", "expected_outputs", "criteria"]) {
			assert(b[field] !== undefined, `${file}: missing field ${field}`);
		}
		assert(file === `${b.id}.json`, `${file}: id ${b.id} must match the file name`);
		assert(!ids.has(b.id), `duplicate brief id ${b.id}`);
		ids.add(b.id);
		kinds.add(b.kind);
		assert(typeof b.requires_refsheet === "boolean", `${file}: requires_refsheet must be boolean`);
		for (const field of ["context", "task", "constraints", "allowed_paths", "expected_outputs"]) {
			assert(Array.isArray(b[field]) && b[field].length > 0, `${file}: ${field} must be non-empty`);
		}
		assert(Array.isArray(b.skills) && b.skills.length > 0, `${file}: skills must be non-empty`);
		for (const skill of b.skills) assert(SKILLS.includes(skill), `${file}: unknown skill ${skill}`);
		if (b.requires_refsheet) assert(b.skills.includes("reference-sheet-first"), `${file}: visual brief must use reference-sheet-first`);
		assert(Array.isArray(b.criteria) && b.criteria.length >= 2, `${file}: needs at least 2 brief criteria`);
		const seen = new Set();
		for (const c of b.criteria) {
			assert(/^[a-z0-9][a-z0-9_-]*$/.test(c.id), `${file}: bad criterion id ${c.id}`);
			assert(!seen.has(c.id) && !rubricIds.has(c.id), `${file}: duplicate criterion id ${c.id}`);
			seen.add(c.id);
			assert(c.type === "review", `${file}: brief criterion ${c.id} must be review type`);
			assert(typeof c.check === "string" && c.check.length >= 20, `${file}: criterion ${c.id} needs a check`);
		}
		briefs.push(b);
	}
	for (const kind of KINDS) assert(kinds.has(kind), `missing brief kind: ${kind}`);
});

test("eval runner, README and history follow the format", () => {
	const runner = join(EVAL_DIR, "run_eval.mjs");
	assert(existsSync(runner), "devtools/agent-eval/run_eval.mjs is missing");
	const runnerText = readText(runner);
	assert(/OVERALL:\\s\*\(PASS\|FAIL\)/.test(runnerText), "runner must parse OVERALL: PASS|FAIL");
	assert(runnerText.includes("history.json"), "runner must write history.json");
	assert(existsSync(join(EVAL_DIR, "README.md")), "devtools/agent-eval/README.md is missing");
	assert(existsSync(HISTORY_PATH), "devtools/agent-eval/history.json is missing");
	const history = JSON.parse(readText(HISTORY_PATH));
	assert(history.schema === 1 && Array.isArray(history.runs), "history must have schema 1 and a runs array");
	const briefIds = new Set(briefs.map((b) => b.id));
	for (const run of history.runs) {
		assert(briefIds.has(run.brief), `history run ${run.run}: unknown brief ${run.brief}`);
		assert(typeof run.rules === "string" && run.rules.length > 0, `history run ${run.run}: rules is required`);
		assert(Array.isArray(run.criteria) && run.criteria.length > 0, `history run ${run.run}: criteria are required`);
		assert(Number.isInteger(run.passed) && Number.isInteger(run.total) && run.passed <= run.total, `history run ${run.run}: invalid score`);
		assert(typeof run.percent === "number", `history run ${run.run}: percent is required`);
		assert(run.verdict === "PASS" || run.verdict === "FAIL", `history run ${run.run}: verdict must be PASS or FAIL`);
		for (const c of run.criteria) assert(typeof c.pass === "boolean", `history run ${run.run}: criterion ${c.id} needs a boolean pass`);
	}
});

console.log(`AGENT RULES TESTS: ${passed} passed, ${failed} failed, ${passed + failed} total`);
process.exit(failed === 0 && passed > 0 ? 0 : 1);
