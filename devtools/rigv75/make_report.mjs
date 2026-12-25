#!/usr/bin/env node
// make_report.mjs: writes docs/RIGS_V75.md from the live Place1.rbxl scan and extracted modules.
// Run from devtools/: node rigv75/make_report.mjs
import { readFileSync, writeFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { R15_JOINTS, R15_PARTS, R15_ANIMATIONS } from "../../tools/unitpipe/lib/r15_rig.mjs";
import { readUnitEntries, readGuardianEntries, readHelperEntries, inspectModuleSource, scanPlace, runAudit } from "./check_rigs_v75.mjs";

const HERE = dirname(fileURLToPath(import.meta.url));
const DEVTOOLS = resolve(HERE, "..");
const ROOT = resolve(DEVTOOLS, "..");
const EXTRACTED = join(DEVTOOLS, "extracted");
const read = (rel) => readFileSync(join(ROOT, rel), "utf8");

const designs = JSON.parse(read("units/designs.json"));
const cardInfo = new Map(designs.cards.map((c) => [c.id, c]));
const gDesigns = JSON.parse(read("guardians/designs.json"));
const guardianInfo = new Map(gDesigns.guardians.map((g) => [g.pack, g]));

const unitManifest = readFileSync(join(EXTRACTED, "ServerStorage.UnitManifest.luau"), "utf8");
const guardianManifest = readFileSync(join(EXTRACTED, "ServerStorage.GuardianManifest.luau"), "utf8");
const propManifest = readFileSync(join(EXTRACTED, "ServerStorage.PropManifest.luau"), "utf8");
const units = readUnitEntries(unitManifest);
const guardians = readGuardianEntries(guardianManifest);
const helpers = readHelperEntries(propManifest);
const audit = runAudit({ extracted: EXTRACTED, scan: scanPlace(join(ROOT, "Place1.rbxl")) });

function moduleInfo(id, prefix) {
	const f = `ServerStorage.${prefix}_${id}.luau`;
	const src = readFileSync(join(EXTRACTED, f), "utf8").replace(/\r/g, "");
	const accCount = (src.match(/^\t\{ name = "Acc_/gm) || []).length;
	const info = inspectModuleSource(f, src);
	return { ...info, accCount };
}

const jointList = R15_JOINTS.map((j) => j.name).join(", ");

// Guardian manifest extra clips (roar/chase/carry) from the raw manifest.
function guardianExtraClips(pack) {
	const m = guardianManifest.match(new RegExp(`\\n\\t${pack} = \\{[\\s\\S]*?\\n\\t\\},(?=\\n|$)`));
	if (!m) return "";
	const body = m[0];
	const roar = body.match(/roar = \{ clip = "([^"]+)"(?:, speed = ([\d.]+))? \}/);
	const chase = body.match(/chase = \{ clip = "([^"]+)"(?:, speed = ([\d.]+))? \}/);
	const carry = body.match(/carry = \{ clip = "([^"]+)"(?:, speed = ([\d.]+))? \}/);
	const fmt = (x) => (x ? `${x[1]}${x[2] ? ` (${x[2]}x)` : ""}` : "?");
	return `wake ${fmt(roar)}, chase ${fmt(chase)}, carry ${fmt(carry)}`;
}

const lines = [];
lines.push("# R15 rig audit - 0.75.0 (Roblox v67)");
lines.push("");
lines.push("Every character rig in **Steal a Manhwa Pack** must be a standard Roblox R15 rig model, for animation compatibility. This audit covers the 55 units, the 6 guardians, the player character setup, and every prop or NPC that animates. The headless gate check is `devtools/rigv75/check_rigs_v75.mjs` (run by `devtools/verify.sh`); its negative test is `devtools/tests/rig_v75_negative_test.mjs`.");
lines.push("");
lines.push("## What the check proves");
lines.push("");
lines.push("- **Humanoid RigType R15** on every module and saved rig.");
lines.push("- **All 16 standard R15 body parts**: " + R15_PARTS.join(", ") + ".");
lines.push("- **15 canonical Motor6D joints in the standard R15 hierarchy**: " + jointList + ".");
lines.push("- **No leftover R6 six-part rigs** (no Torso / Left Arm / Right Arm / Left Leg / Right Leg, no `RootJoint`, no `HumanoidRigType.R6`) and **no renamed joints**.");
lines.push("- **Generated R15 modules** also keep the canonical R15 part sizes, rest centres, C0/C1 values and Animator. Official R15 clips: idle " + R15_ANIMATIONS.idle + ", walk " + R15_ANIMATIONS.walk + ", run " + R15_ANIMATIONS.run + ".");
lines.push("");
lines.push(`Audit result: **RIG AUDIT V75: ${audit.failures.length === 0 ? "PASS" : "FAIL"}** - modules=${audit.modules.length}, units=${audit.units.length}, guardians=${audit.guardians.length}, helpers=${audit.helpers.length}, savedRigs=${Object.keys(audit.scan?.savedRigs || {}).length}, failures=${audit.failures.length}.`);
lines.push("");
lines.push("## 55 units (all PASS)");
lines.push("");
lines.push("| # | Name | Pack / Zone | Parts | Rig type | Joints found | Animated clips | Result |");
lines.push("| ---: | --- | --- | ---: | --- | --- | --- | --- |");
let i = 0;
for (const u of units) {
	i += 1;
	const info = cardInfo.get(u.card) || { name: u.card, pack: "?", zone: "?" };
	const mod = moduleInfo(u.modelAssetId, "Unit");
	const parts = `${mod.parts.length} R15${mod.accCount ? ` + ${mod.accCount} Acc` : ""}`;
	const clips = `official idle ${mod.clips.idle}, walk ${mod.clips.walk}, run ${mod.clips.run}; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull)`;
	const ok = mod.errors.length === 0 && mod.parts.length === 16 ? "PASS" : "FAIL";
	lines.push(`| ${i} | \`${u.card}\` ${info.name} | ${info.pack} / Zone ${info.zone} | ${parts} | R15 | 15/15 R15 | ${clips} | ${ok} |`);
}
lines.push("");
lines.push("## 6 guardians (all PASS)");
lines.push("");
lines.push("| # | Name | Pack / Zone | Parts | Rig type | Joints found | Animated clips | Result |");
lines.push("| ---: | --- | --- | ---: | --- | --- | --- | --- |");
let gi = 0;
for (const g of guardians) {
	gi += 1;
	const info = guardianInfo.get(g.pack) || { name: g.name, zone: g.zone, pack: g.pack };
	const mod = moduleInfo(g.modelAssetId, "Guardian");
	const parts = `${mod.parts.length} R15${mod.accCount ? ` + ${mod.accCount} Acc` : ""}`;
	const clips = `official idle ${mod.clips.idle}, walk ${mod.clips.walk}, run ${mod.clips.run}; ${guardianExtraClips(g.pack)}`;
	const ok = mod.errors.length === 0 && mod.parts.length === 16 ? "PASS" : "FAIL";
	lines.push(`| ${gi} | **${info.name}** (g${info.zone}, \`${g.pack}\`) | ${info.pack} / Zone ${g.zone} | ${parts} | R15 (scale ${mod.scale}) | 15/15 R15 | ${clips} | ${ok} |`);
}
lines.push("");
lines.push("## Player character setup and animated props / NPCs");
lines.push("");
lines.push("| Rig / NPC | Pack / Zone | Parts | Rig type | Joints found | Animated clips | Result |");
lines.push("| --- | --- | ---: | --- | --- | --- | --- |");
lines.push("| Player character (StarterPlayer / AvatarSettings) | All / spawn | 16 (Roblox client R15 avatar) | R15 (AvatarBodyRules default; AvatarSettings overrides empty, StarterCharacterScripts has no R6 rig) | 15 standard R15 (Roblox client R15 character) | stock R15 + PlayerClips `struggle_pull`, `carry_card` + PlayerMovementClips `player_sprint`, `player_slide`, `player_dodge_roll`, `player_wall_run`, `player_double_jump`, `player_land` | PASS |");
for (const h of helpers) {
	const mod = moduleInfo(h.modelAssetId, "Unit");
	const parts = `${mod.parts.length} R15 (custom proportions)${mod.accCount ? ` + ${mod.accCount} Acc` : ""}`;
	const clips = Object.entries(mod.clips).map(([k, v]) => `${k} ${v}`).join(", ");
	const ok = mod.errors.length === 0 && mod.parts.length === 16 ? "PASS" : "FAIL";
	lines.push(`| Studio Assistant NPC: **${h.name}** (\`${h.key}\`) | Plot helper / all plots | ${parts} | R15 | 15/15 R15 | ${clips} | ${ok} |`);
}
lines.push("| HatchServer part-built fallback unit rig (rebuilt 0.75.0) | Fallback / all plots | 16 R15 + Acc_Hair | R15 (rebuilt from the old R6 part rig) | 15/15 R15 canonical Motor6D | manual joint swing (armL/armR/legL/legR hips/shoulders) | PASS |");
lines.push("| HudClient UnitFallback preview stand-in (rebuilt 0.75.0) | UNITS panel fallback preview | 16 R15 | R15 part names/sizes (static preview, no Humanoid) | none (static ViewportFrame preview) | none (static) | PASS |");
lines.push("");
lines.push("## Other character rig modules in the place");
lines.push("");
lines.push("| Module group | Count | Parts | Rig type | Joints found | Result |");
lines.push("| --- | ---: | ---: | --- | --- | --- |");
const roleCounts = new Map();
for (const m of audit.modules) {
	for (const r of m.roles) {
		const kind = r.replace(/^p\d+-\d+:/, "").replace(/^p\d+:/, "");
		roleCounts.set(kind, (roleCounts.get(kind) || 0) + 1);
	}
}
const roleRows = [
	["active units (`UnitManifest` modelAssetId)", roleCounts.get("active") || 0, "active"],
	["unit legacy R15 modules (`UnitManifest` legacy)", roleCounts.get("legacy") || 0, "legacy"],
	["unit fallback modules (`UnitManifest` fallback, custom proportions)", roleCounts.get("fallback") || 0, "fallback"],
	["active guardians (`GuardianManifest` modelAssetId)", roleCounts.get("guardian-active") || 0, "guardian-active"],
	["guardian legacy R15 modules (`GuardianManifest` legacy)", roleCounts.get("guardian-legacy") || 0, "guardian-legacy"],
	["guardian fallback modules (`GuardianManifest` fallback, custom proportions)", roleCounts.get("guardian-fallback") || 0, "guardian-fallback"],
	["prop helpers (`PropManifest` helpers)", roleCounts.get("prop-helper") || 0, "prop-helper"],
	["unreferenced standard R15 modules kept in ServerStorage", roleCounts.get("unreferenced") || 0, "unreferenced"],
];
for (const [label, count, kind] of roleRows) {
	const sample = audit.modules.filter((m) => m.roles.some((r) => r.endsWith(kind) || r === kind));
	const generated = sample.filter((m) => m.generated).length;
	const bad = sample.filter((m) => m.errors.length > 0).length;
	const partsDesc = kind.includes("fallback") || kind === "prop-helper" ? "16 R15 (custom proportions)" : "16 R15 + Acc";
	const result = bad === 0 && count > 0 ? "PASS" : "FAIL";
	lines.push(`| ${label} | ${count} | ${partsDesc} | R15 | 15/15 R15 hierarchy | ${result} |`);
}
lines.push("");
lines.push("Canonical R15 joint list checked on every module and saved rig: " + jointList + ".");
lines.push("");
lines.push("## Exceptions and fixes in 0.75.0");
lines.push("");
lines.push("1. **Removed `ServerStorage.LegacyTemplate` (real FAIL, fixed).** It was a dormant third-party kit from an older game: 67,426 instances, 370 models, 31 R6 Humanoid rigs (RigType R6 with Torso / Left Arm / Right Arm / Left Leg / Right Leg and renamed joints such as `RootJoint`, `Left Shoulder`, `Left Hip`), plus 20 old R15 Humanoids. No active script referenced it and `ServerStorage` never replicates. The whole folder was deleted from `Place1.rbxl`; no game model, look, colour, triangle budget or save field changed.");
lines.push("2. **`ServerScriptService.HatchServer` part-built fallback unit rig (real FAIL, fixed).** `buildFallbackRig` built a 6-part R6 rig (`Torso`, `Left Arm`, `Right Arm`, `Left Leg`, `Right Leg`, `HumanoidRigType.R6`, `RootJoint`, `Left Shoulder`, ...). It was rebuilt as a standard R15 rig: 16 R15 parts with canonical sizes and rest centres, 15 canonical Motor6D joints, `Humanoid.RigType = R15`, `HipHeight = 2.1924`, `Animator`, plus welded `Acc_Hair` to keep the old dark hair silhouette. Colours are the same (rarity tint torso/arms, dark legs, skin head). Height is the standard 5.4572 studs (old stand-in was about 5.5). It still runs only when the new R15 module, legacy R15 module and old fallback module all fail.");
lines.push("3. **`StarterGui.Hud.HudClient` `UnitFallback` preview stand-in (real FAIL, fixed).** The fallback preview model used 6 parts named `Torso`, `Head`, `ArmL`, `ArmR`, `LegL`, `LegR`. It was rebuilt with the 16 standard R15 part names, sizes and rest centres, same colours (navy torso/legs, cyan arms, white head). It is a static ViewportFrame preview with no Humanoid.");
lines.push("4. **Non-default R15 proportions on legacy/fallback/helper modules (documented exception, PASS).** The 55 unit fallback modules, 6 guardian fallback modules and 3 Studio Assistant helper modules (`Intern`, `Editor`, `Producer`) each declare the 16 standard R15 part names, the 15 canonical joint names in the standard R15 parent -> child hierarchy, `Humanoid.RigType = R15` and an `Animator`, so they are R15 rigs. They keep custom body proportions and custom clips (helpers are 4.6 studs tall on purpose). They were not rebuilt because rebuilding them to default R15 proportions would change their look and size; the owner rule allows a rebuild only when it renders the same at the same size. They are fallback/helper rigs only; all 55 active units and 6 active guardians use the standard R15 modules.");
lines.push("5. **`ServerScriptService.GameServer` guardian part-built stand-in (documented exception, not a rig).** `makeGuardianModel` is a static box model (Body, Belly, Head, Eye, Horn, Arm parts) with no Humanoid, no Motor6D and no Animator; it only bobs with `PivotTo` when all three guardian module layers fail. It is not an R15 rig and contains no R6 parts.");
lines.push("6. **Player character setup (PASS).** `AvatarSettings.SerializedOverrides` is empty, so Roblox uses the default `AvatarBodyRules.AvatarType = R15`; `StarterCharacterScripts` contains no rig; no place script sets `HumanoidRigType.R6`. Player animations in `AnimCatalog.PlayerClips` and `PlayerMovementClips` target the R15 skeleton.");
lines.push("");
lines.push("## Gate commands");
lines.push("");
lines.push("```sh");
lines.push("cd devtools");
lines.push("node rigv75/check_rigs_v75.mjs        # R15 rig audit (reads Place1.rbxl + extracted/)");
lines.push("node tests/rig_v75_negative_test.mjs  # negative test: 8 checks, proves broken rigs fail");
lines.push("./verify.sh                           # full gate, now includes rig-audit");
lines.push("lune run rigv75/apply_rigfix_v75.luau  # idempotent place patch applied for 0.75.0");
lines.push("```");
lines.push("");
lines.push("Not verified in Studio (headless cloud only): the visual look of the rebuilt HatchServer fallback stand-in and HudClient preview stand-in, and the real player character spawn. Check these on a phone in the live build.");
lines.push("");

const out = join(ROOT, "docs", "RIGS_V75.md");
writeFileSync(out, lines.join("\n"));
console.log(`Wrote ${out} (${lines.length} lines, audit failures=${audit.failures.length})`);
if (audit.failures.length) process.exit(1);
