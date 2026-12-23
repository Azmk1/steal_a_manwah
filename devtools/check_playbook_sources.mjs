// check_playbook_sources.mjs: every rule in docs/ROBLOX_PLAYBOOK.md must name its source.
// Rule headings are "**XX-N · Title**"; each rule block needs a "- Source:" line with at
// least one http(s) link or a local docs link that exists. Tickets, not: an empty rule list fails.
// Run from devtools/: node check_playbook_sources.mjs

import { readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { checkPlaybookSources } from "./gate_lib.mjs";

const DEVTOOLS = dirname(fileURLToPath(import.meta.url));
const DOCS = join(DEVTOOLS, "..", "docs");
const PLAYBOOK = join(DOCS, "ROBLOX_PLAYBOOK.md");

let markdown = "";
try {
	markdown = readFileSync(PLAYBOOK, "utf8");
} catch (err) {
	console.error(`FAIL: cannot read docs/ROBLOX_PLAYBOOK.md (${err.message})`);
	process.exit(1);
}

const result = checkPlaybookSources(markdown, DOCS);
if (result.count === 0) {
	console.error("FAIL: no rules parsed; rule headings must look like **AG-1 · Title**");
	process.exit(1);
}
if (result.missing.length > 0) {
	for (const rule of result.missing) {
		console.error(`MISSING SOURCE ${rule.id} (line ${rule.line}): ${rule.title}`);
	}
	console.error(`PLAYBOOK SOURCES: FAIL (${result.missing.length} of ${result.count} rules have no valid source link)`);
	process.exit(1);
}
console.log(`PLAYBOOK SOURCES: ${result.count} rules, all with a valid source link (${result.totalLinks} links)`);
