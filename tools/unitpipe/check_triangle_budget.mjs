#!/usr/bin/env node
// check_triangle_budget.mjs: triangle budget gate for the rebuilt low-poly character models.
//
// Budgets:
//   - every unit rig       <= 6,000 triangles
//   - every guardian rig   <= 8,000 triangles
//   - full plot load       <= 5 plots x 12 units + 6 guardians of worst-case rigs
//                          = 60 x 6,000 + 6 x 8,000 = 408,000 triangles
//
// Reads the saved per-model triangle counts from blender/r15_asset_ids.json (55 units) and
// blender/guardians/asset_ids.json (6 guardians). When the built build.json files are on disk
// (blender/units/<id>/build.json, blender/guardians/out/<gid>/build.json) it also confirms the saved
// count matches the rebuilt model.
//
// Prints one line per model over budget, a summary line starting with TRIANGLE BUDGET:, and exits 1
// on any breach. Usage: node tools/unitpipe/check_triangle_budget.mjs

import { existsSync, readFileSync, readdirSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));
const ROOT = resolve(HERE, '..', '..');
const BLENDER = join(ROOT, 'blender');

export const UNIT_BUDGET = 6000;
export const GUARDIAN_BUDGET = 8000;
export const PLOT_COUNT = 5;
export const UNITS_PER_PLOT = 12;
export const GUARDIAN_COUNT = 6;
export const FULL_PLOT_UNITS = PLOT_COUNT * UNITS_PER_PLOT;
export const FULL_PLOT_BUDGET = FULL_PLOT_UNITS * UNIT_BUDGET + GUARDIAN_COUNT * GUARDIAN_BUDGET;

const readJson = (path) => JSON.parse(readFileSync(path, 'utf8'));
const fmt = (n) => Math.round(n).toLocaleString('en-US');

export function checkTriangleBudget({ units, guardians, unitBuilds = {}, guardianBuilds = {} }) {
  const failures = [];
  const unitValues = [];
  const guardValues = [];

  for (const [id, rec] of Object.entries(units)) {
    const tris = Number(rec?.triangles);
    if (!Number.isFinite(tris) || tris <= 0) {
      failures.push(`unit ${id}: missing/zero triangle count (${rec?.triangles})`);
      continue;
    }
    if (tris > UNIT_BUDGET) failures.push(`unit ${id}: ${fmt(tris)} triangles > unit budget ${fmt(UNIT_BUDGET)}`);
    const built = unitBuilds[id];
    if (built !== undefined && built !== tris) {
      failures.push(`unit ${id}: saved ${fmt(tris)} triangles != rebuilt ${fmt(built)} triangles`);
    }
    unitValues.push({ id, tris });
  }
  for (const [id, rec] of Object.entries(guardians)) {
    const tris = Number(rec?.triangles);
    if (!Number.isFinite(tris) || tris <= 0) {
      failures.push(`guardian ${id}: missing/zero triangle count (${rec?.triangles})`);
      continue;
    }
    if (tris > GUARDIAN_BUDGET) {
      failures.push(`guardian ${id}: ${fmt(tris)} triangles > guardian budget ${fmt(GUARDIAN_BUDGET)}`);
    }
    const built = guardianBuilds[id];
    if (built !== undefined && built !== tris) {
      failures.push(`guardian ${id}: saved ${fmt(tris)} triangles != rebuilt ${fmt(built)} triangles`);
    }
    guardValues.push({ id, tris });
  }

  if (unitValues.length === 0) failures.push('no unit triangle counts found');
  if (guardValues.length === 0) failures.push('no guardian triangle counts found');

  const sum = (arr) => arr.reduce((a, b) => a + b.tris, 0);
  const max = (arr) => arr.reduce((a, b) => Math.max(a, b.tris), 0);
  const unitSum = sum(unitValues);
  const guardSum = sum(guardValues);
  const unitAvg = unitValues.length ? unitSum / unitValues.length : 0;
  const guardAvg = guardValues.length ? guardSum / guardValues.length : 0;
  const unitMax = max(unitValues);
  const guardMax = max(guardValues);

  // Full plot load: 5 plots x 12 units + 6 guardians, like the performance audit model.
  const fullPlotAvg = FULL_PLOT_UNITS * unitAvg + GUARDIAN_COUNT * guardAvg;
  const fullPlotWorst = FULL_PLOT_UNITS * unitMax + GUARDIAN_COUNT * guardMax;
  if (fullPlotWorst > FULL_PLOT_BUDGET) {
    failures.push(
      `full plot load worst case: ${fmt(fullPlotWorst)} triangles > budget ${fmt(FULL_PLOT_BUDGET)} ` +
        `(${FULL_PLOT_UNITS} x ${fmt(unitMax)} unit + ${GUARDIAN_COUNT} x ${fmt(guardMax)} guardian)`,
    );
  }

  return {
    ok: failures.length === 0,
    failures,
    counts: { units: unitValues.length, guardians: guardValues.length },
    unitSum, guardSum, unitAvg, guardAvg, unitMax, guardMax,
    fullPlotAvg, fullPlotWorst,
    fullPlotBudget: FULL_PLOT_BUDGET,
  };
}

function readBuildTris(file) {
  if (!existsSync(file)) return undefined;
  const data = readJson(file);
  return Number(data.triangles);
}

function main() {
  const unitSpecs = readdirSync(join(BLENDER, 'specs')).filter((f) => f.endsWith('.json')).map((f) => f.slice(0, -5));
  const guardSpecs = readdirSync(join(BLENDER, 'guardians', 'specs')).filter((f) => f.endsWith('.json')).map((f) => f.slice(0, -5));
  const r15Ids = readJson(join(BLENDER, 'r15_asset_ids.json'));
  const guardIds = readJson(join(BLENDER, 'guardians', 'asset_ids.json'));

  // saved counts: the units section of r15_asset_ids.json and the guardians section of
  // guardians/asset_ids.json (same triangle values as the r15_asset_ids guardians mirror).
  const units = {};
  for (const id of unitSpecs) units[id] = r15Ids.units?.[id] ?? {};
  const guardians = {};
  for (const id of guardSpecs) guardians[id] = guardIds.guardians?.[id] ?? {};

  const unitBuilds = {};
  for (const id of unitSpecs) {
    const t = readBuildTris(join(BLENDER, 'units', id, 'build.json'));
    if (t !== undefined) unitBuilds[id] = t;
  }
  const guardianBuilds = {};
  for (const id of guardSpecs) {
    const t = readBuildTris(join(BLENDER, 'guardians', 'out', id, 'build.json'));
    if (t !== undefined) guardianBuilds[id] = t;
  }

  const res = checkTriangleBudget({ units, guardians, unitBuilds, guardianBuilds });
  for (const f of res.failures) console.log(`FAIL ${f}`);
  const tag = res.ok ? 'PASS' : 'FAIL';
  console.log(
    `TRIANGLE BUDGET: ${res.counts.units} units <= ${fmt(UNIT_BUDGET)} (sum ${fmt(res.unitSum)}, avg ${fmt(res.unitAvg)}, max ${fmt(res.unitMax)}); ` +
      `${res.counts.guardians} guardians <= ${fmt(GUARDIAN_BUDGET)} (sum ${fmt(res.guardSum)}, avg ${fmt(res.guardAvg)}, max ${fmt(res.guardMax)}); ` +
      `full 5-plot load avg ${fmt(res.fullPlotAvg)}, worst ${fmt(res.fullPlotWorst)} (budget ${fmt(res.fullPlotBudget)}) -> ${tag}`,
  );
  process.exit(res.ok ? 0 : 1);
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  main();
}
