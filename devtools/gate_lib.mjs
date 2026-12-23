// gate_lib.mjs: pure helpers for verify.mjs and the gate negative test.
// No side effects on import. Kept separate so tests/gate_negative_test.mjs can prove
// the comparison, parser and "skipped is not passed" logic really fail on bad input.

import { createHash } from "node:crypto";
import { existsSync, readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";

export function sha256(data) {
	return createHash("sha256").update(data).digest("hex");
}

export function listLuauFiles(dir) {
	return readdirSync(dir, { withFileTypes: true })
		.filter((entry) => entry.isFile() && entry.name.endsWith(".luau"))
		.map((entry) => entry.name)
		.sort();
}

export function hashDir(dir) {
	const hashes = new Map();
	for (const name of listLuauFiles(dir)) {
		hashes.set(name, sha256(readFileSync(join(dir, name))));
	}
	return hashes;
}

// Compare the fresh export from Place1.rbxl (freshDir) with the tracked copies (trackedDir).
// Any name mismatch or hash mismatch makes ok false. Nothing is silently ignored.
export function compareExports(freshDir, trackedDir) {
	const fresh = hashDir(freshDir);
	const tracked = existsSync(trackedDir) ? hashDir(trackedDir) : new Map();
	const changed = [];
	const missing = [];
	const extra = [];
	for (const [name, freshHash] of fresh) {
		if (!tracked.has(name)) {
			missing.push({ name, freshHash });
		} else if (tracked.get(name) !== freshHash) {
			changed.push({ name, freshHash, trackedHash: tracked.get(name) });
		}
	}
	for (const [name, trackedHash] of tracked) {
		if (!fresh.has(name)) {
			extra.push({ name, trackedHash });
		}
	}
	return {
		ok: changed.length === 0 && missing.length === 0 && extra.length === 0,
		changed,
		missing,
		extra,
		freshCount: fresh.size,
		trackedCount: tracked.size,
	};
}

export function formatStaleReport(compare, trackedLabel = "devtools/extracted") {
	const lines = [];
	for (const entry of compare.changed) {
		lines.push(
			`STALE   ${trackedLabel}/${entry.name}: tracked sha256 ${entry.trackedHash} != Place1.rbxl sha256 ${entry.freshHash}`,
		);
	}
	for (const entry of compare.missing) {
		lines.push(
			`MISSING ${trackedLabel}/${entry.name}: in Place1.rbxl (sha256 ${entry.freshHash}) but missing from ${trackedLabel}/`,
		);
	}
	for (const entry of compare.extra) {
		lines.push(
			`EXTRA   ${trackedLabel}/${entry.name}: in ${trackedLabel}/ (sha256 ${entry.trackedHash}) but not in Place1.rbxl`,
		);
	}
	return lines;
}

// Build a temporary Rojo project that maps extracted/<path>.luau into a DataModel tree,
// so `rojo sourcemap` gives luau-lsp the game/instance paths for require and script types.
export function buildRojoProject(files) {
	const tree = { $className: "DataModel" };
	for (const file of files) {
		const parts = file.replace(/\.luau$/, "").split(".");
		let node = tree;
		for (let i = 0; i < parts.length - 1; i++) {
			const part = parts[i];
			if (!node[part]) {
				node[part] = i === 0 ? {} : { $className: "Folder" };
			}
			node = node[part];
		}
		node[parts[parts.length - 1]] = { $path: `extracted/${file}` };
	}
	return `${JSON.stringify({ name: "SteamGateExtracted", tree }, null, 2)}\n`;
}

export function normalizeMessage(message) {
	return message.replace(/\s+/g, " ").trim();
}

export function fileBase(path) {
	return path.replace(/\\/g, "/").split("/").pop();
}

const DIAGNOSTIC_RE = /^(.*\.luau)(?: \[[^\]]+\])?\((\d+),(\d+)\): ([A-Za-z][A-Za-z0-9_]*): (.*)$/;

// Parse `luau-lsp analyze` text output. Errors (TypeError, SyntaxError, ...) are kept apart
// from lint warnings (LocalUnused, LocalShadow, ...). The Luau type checker sometimes emits
// "Code is too complex to typecheck!" non-deterministically on deep generated tables; those
// are counted as solver-limit notes so they are visible but never make the gate flaky.
export function parseLuauDiagnostics(output) {
	const diagnostics = [];
	let current = null;
	const flush = () => {
		if (!current) return;
		const message = normalizeMessage(current.message);
		diagnostics.push({
			file: current.file,
			line: current.line,
			column: current.column,
			kind: current.kind,
			message,
			complexity: message.includes("Code is too complex to typecheck!"),
		});
		current = null;
	};
	for (const rawLine of output.replace(/\r/g, "").split("\n")) {
		const match = rawLine.match(DIAGNOSTIC_RE);
		if (match) {
			flush();
			current = {
				file: fileBase(match[1]),
				line: Number(match[2]),
				column: Number(match[3]),
				kind: match[4],
				message: match[5],
			};
			continue;
		}
		if (!current) continue;
		if (/^\[(INFO|WARN|ERROR)\]/.test(rawLine)) {
			flush();
			continue;
		}
		current.message += ` ${rawLine.trim()}`;
	}
	flush();
	const errors = diagnostics.filter((diag) => /Error$/.test(diag.kind) && !diag.complexity);
	const warnings = diagnostics.filter((diag) => !/Error$/.test(diag.kind));
	const complexityNotes = diagnostics.filter((diag) => diag.complexity);
	return { diagnostics, errors, warnings, complexityNotes };
}

export function errorFingerprint(diag) {
	return `${diag.file}|${diag.kind}|${normalizeMessage(diag.message)}`;
}

// typecheck-baseline.jsonl: one JSON object per known error, no line numbers (they move).
export function parseTypeBaseline(text) {
	const baseline = new Set();
	for (const rawLine of text.replace(/\r/g, "").split("\n")) {
		const line = rawLine.trim();
		if (!line || line.startsWith("#")) continue;
		const entry = JSON.parse(line);
		baseline.add(errorFingerprint({ file: entry.file, kind: entry.kind, message: entry.message }));
	}
	return baseline;
}

export function compareTypeErrors(errors, baseline) {
	const newErrors = errors.filter((diag) => !baseline.has(errorFingerprint(diag)));
	const current = new Set(errors.map((diag) => errorFingerprint(diag)));
	let staleBaseline = 0;
	for (const fingerprint of baseline) {
		if (!current.has(fingerprint)) staleBaseline += 1;
	}
	return {
		newErrors,
		knownCount: errors.length - newErrors.length,
		staleBaseline,
	};
}

export function parseStyluaCheck(output) {
	const files = new Set();
	for (const rawLine of output.replace(/\r/g, "").split("\n")) {
		const match = rawLine.match(/^Diff in (.+):$/);
		if (match) files.add(fileBase(match[1]));
	}
	return { files: [...files].sort() };
}

// stylua-baseline.txt: one unformatted file name per line; # starts a comment.
export function parseNameBaseline(text) {
	const names = new Set();
	for (const rawLine of text.replace(/\r/g, "").split("\n")) {
		const line = rawLine.trim();
		if (!line || line.startsWith("#")) continue;
		names.add(fileBase(line));
	}
	return names;
}

export function compareFormat(files, baseline) {
	const current = new Set(files);
	const newFiles = files.filter((name) => !baseline.has(name));
	const fixedFiles = [...baseline].filter((name) => !current.has(name)).sort();
	return { newFiles, fixedFiles };
}

// "Skipped is not passed": a check that did not run can never count as PASS.
export function finalStatus(check) {
	if (!check || check.ran !== true) return "FAIL";
	return check.pass === true ? "PASS" : "FAIL";
}

export function skippedNotPassed(id, reason) {
	return `SKIPPED is not PASS: ${id} did not run (${reason}) -> gate FAIL`;
}

// ROBLOX_PLAYBOOK.md rules: a line "**ID · Title**" starts a rule. It must carry a "- Source:"
// line with at least one markdown link that resolves: an http(s) URL, or a local file under
// docsDir. No rules parsed counts as a failure, not a pass.
export function checkPlaybookSources(markdown, docsDir) {
	const lines = markdown.replace(/\r/g, "").split("\n");
	const rules = [];
	let current = null;
	const flush = () => {
		if (current) rules.push(current);
		current = null;
	};
	for (let i = 0; i < lines.length; i++) {
		const line = lines[i];
		if (/^##\s/.test(line)) {
			flush();
			continue;
		}
		const heading = line.match(/^\*\*([A-Z]{2,3}-\d+) · (.+?)\*\*\s*$/);
		if (heading) {
			flush();
			current = { id: heading[1], title: heading[2], line: i + 1, links: [] };
			continue;
		}
		if (!current) continue;
		if (/^- Source:/.test(line)) {
			for (const match of line.matchAll(/\[[^\]]+\]\(([^)]+)\)/g)) {
				current.links.push(match[1].trim());
			}
		}
	}
	flush();
	for (const rule of rules) {
		rule.validLinks = rule.links.filter((target) => {
			if (/^https?:\/\//.test(target)) return true;
			if (!docsDir) return false;
			const local = target.split("#")[0];
			return local.length > 0 && existsSync(join(docsDir, local));
		});
	}
	const missing = rules.filter((rule) => rule.validLinks.length === 0);
	const totalLinks = rules.reduce((sum, rule) => sum + rule.validLinks.length, 0);
	return { rules, missing, count: rules.length, totalLinks };
}
