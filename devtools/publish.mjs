// publish.mjs: publish Place1.rbxl to Roblox with the Open Cloud Place Publishing API.
// Needs project secrets ROBLOX_API_KEY (scope universe-places:write) and ROBLOX_UNIVERSE_ID.
// The place id defaults to 135232626548054 and can be changed with ROBLOX_PLACE_ID.
// Pass --saved to upload a Saved version instead of a Published version.
// The key and ids are read from process.env only and are never printed.

import { readFileSync, statSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const DEVTOOLS = dirname(fileURLToPath(import.meta.url));
const PLACE_PATH = join(DEVTOOLS, "..", "Place1.rbxl");
const PLACE_ID = process.env.ROBLOX_PLACE_ID || "135232626548054";
const UNIVERSE_ID = process.env.ROBLOX_UNIVERSE_ID;
const API_KEY = process.env.ROBLOX_API_KEY;
const versionType = process.argv.includes("--saved") ? "Saved" : "Published";

if (!API_KEY) {
	console.error("ERROR: ROBLOX_API_KEY is not set. Add it as a project secret.");
	process.exit(1);
}
if (!UNIVERSE_ID) {
	console.error("ERROR: ROBLOX_UNIVERSE_ID is not set. Add it as a project secret.");
	process.exit(1);
}

const bytes = readFileSync(PLACE_PATH);
const sizeMb = (statSync(PLACE_PATH).size / (1024 * 1024)).toFixed(2);
console.log(`Uploading ${PLACE_PATH} (${sizeMb} MB) to place ${PLACE_ID}, universe ${UNIVERSE_ID} (${versionType})...`);

const url = `https://apis.roblox.com/universes/v1/${UNIVERSE_ID}/places/${PLACE_ID}/versions?versionType=${versionType}`;
const res = await fetch(url, {
	method: "POST",
	headers: {
		"x-api-key": API_KEY,
		"Content-Type": "application/octet-stream",
		Accept: "application/json",
	},
	body: bytes,
});
const text = await res.text();

if (!res.ok) {
	console.error(`ERROR: Publish failed with HTTP ${res.status}.`);
	console.error(text.slice(0, 1000));
	process.exit(1);
}

let data;
try {
	data = JSON.parse(text);
} catch {
	console.error("ERROR: Could not parse publish response:");
	console.error(text.slice(0, 1000));
	process.exit(1);
}

if (typeof data.versionNumber !== "number") {
	console.error("ERROR: Publish response has no versionNumber:");
	console.error(text.slice(0, 1000));
	process.exit(1);
}

console.log(`PUBLISHED: version ${data.versionNumber} (${versionType}) for place ${PLACE_ID}.`);
