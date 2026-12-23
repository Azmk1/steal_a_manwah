// check_doc_links.mjs: every relative Markdown link in docs/*.md must point to a real file.
// External http(s) links, mailto links and pure #anchors are skipped.
// Run from the repo root: node devtools/check_doc_links.mjs

import { existsSync, readdirSync, readFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const DEVTOOLS = dirname(fileURLToPath(import.meta.url));
const DOCS = join(DEVTOOLS, "..", "docs");

const linkPattern = /\[[^\]]*\]\(([^)]+)\)/g;
let files = 0;
let links = 0;
const missing = [];

for (const file of readdirSync(DOCS).filter((name) => name.endsWith(".md")).sort()) {
	files += 1;
	const text = readFileSync(join(DOCS, file), "utf8");
	for (const match of text.matchAll(linkPattern)) {
		let target = match[1].trim().split(/\s+/)[0].replace(/^<|>$/g, "");
		if (/^(https?:|mailto:|#)/i.test(target)) {
			continue;
		}
		target = target.split("#")[0];
		if (!target) {
			continue;
		}
		links += 1;
		const full = target.startsWith("/") ? resolve(DEVTOOLS, "..", target.slice(1)) : resolve(DOCS, target);
		if (!existsSync(full)) {
			missing.push(`${file} -> ${target}`);
		}
	}
}

if (missing.length > 0) {
	for (const item of missing) {
		console.error(`MISSING LINK: ${item}`);
	}
	console.error(`DOC LINKS: FAIL (${missing.length} of ${links} relative links missing in ${files} docs)`);
	process.exit(1);
}
console.log(`DOC LINKS: PASS (${links} relative links in ${files} docs, all resolve)`);
