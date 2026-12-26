// pacing_sim.mjs: economy pacing simulation for Steal a Manhwa Pack (0.70.0).
// Plain Node (no npm dependency). Models one new player who runs the steal -> hatch loop from a
// fresh save through the whole game: Speed gates, treadmill, helpers, trails, summons and the
// 55-card unit collection up to rebirth.
//
// LIVE NUMBERS: every economy number (costs, gains, prices, odds, shapes, ranks, timings, daily
// goals) and the map positions come from the place itself through pacing_v70/numbers.luau, which
// loads the extracted modules and deserializes Place1.rbxl. Nothing here is a typed-in copy.
// Only player-behaviour assumptions live in this file (the ASSUMPTIONS block below).
// Run from devtools/:  node pacing_sim.mjs
// Optional env: PACING_TRACE=1 (5-minute trace for seed 1), PACING_TRIALS=<n>, PACING_MAX_HOURS=<n>.

import { spawnSync } from "node:child_process";

// ===== Live numbers from the place =====

function loadLiveNumbers() {
	const res = spawnSync("lune", ["run", "pacing_v70/numbers.luau"], {
		cwd: process.cwd(),
		encoding: "utf8",
		maxBuffer: 64 * 1024 * 1024,
	});
	if (res.error) {
		console.error("ERROR: could not run lune to read the live numbers: " + res.error.message);
		process.exit(2);
	}
	if (res.status !== 0) {
		console.error("ERROR: pacing_v70/numbers.luau failed (exit " + res.status + "):\n" + (res.stderr || res.stdout || ""));
		process.exit(2);
	}
	const lines = res.stdout.replace(/\r/g, "").trim().split("\n");
	const jsonLine = [...lines].reverse().find((line) => line.startsWith("{"));
	if (!jsonLine) {
		console.error("ERROR: pacing_v70/numbers.luau printed no JSON");
		process.exit(2);
	}
	return JSON.parse(jsonLine);
}

const LIVE = loadLiveNumbers();

// ===== ASSUMPTIONS (player behaviour; live numbers are NOT here) =====

// Session rhythm in wall time (same as 0.62.0 so early numbers compare directly).
const SESSION_ACTIVE_SECONDS = 5 * 60; // one 5-minute session
const SESSION_IDLE_SECONDS = 15 * 60; // then 20 minutes between session starts (5 on + 15 off)
const FIRST_DAY_SECONDS = 4 * 3600; // a dedicated first day = 4 active hours
const SIM_MAX_SECONDS = Number(process.env.PACING_MAX_HOURS || 48) * 3600; // run until this cap or "own everything"
const STEP_SECONDS = 1;
const TRIALS = Number(process.env.PACING_TRIALS || 40); // deterministic seeds 1..TRIALS; median run shown
const SIM_START_UTC_SECONDS = 18 * 3600; // day 0 at 18:00 UTC (same as 0.62.0)
const RNG_SEED_BASE = 1;
const TRACE_SEED = process.env.PACING_TRACE === "1";
const TRACE_EVERY = 5 * 60;

// Two player types: active sprints every trip; patient walks every trip. Both buy at the plot.
const PLAYERS = [
	{ name: "active", sprint: true },
	{ name: "patient", sprint: false },
];
const SPRINT_MULTIPLIER = 1.5; // MovementMath.SprintMultiplier (live)

// Lower-bound rules (same as 0.62.0): every pull lands (guardians never catch), travel is straight
// line, the player waits at the plot for the 30 s hatch, stand-pack card packs are not opened
// (they add card-collection income, so skipping them is a lower bound on income), no carry of
// more than one item, no travel time to the Rebirth Altar (the 0.62.0 assumption).
const REBIRTH_ALTAR_SECONDS = 0;

// Speed and rebirth policy:
// - Speed comes from treadmill Speed-ring levels and, when no ring level is left to buy, from
//   training on the treadmill deck (live rate from GameConfig.Treadmill + GameLogic.speedPerSecond).
// - The player rebirths at 1,000 Speed while Speed-ring levels remain (as 0.62.0); after the
//   treadmill reaches max level the player keeps Speed so every zone stays open and finishes the
//   collection instead of retraining 1,000 Speed every life.
// - The player buys the cheapest useful thing first, at the plot: Grip, each trail, each summon,
//   the next treadmill level, the next helper tier.
// - Units: the player steals in the highest Speed-open zone that still has a unit missing; when
//   every open zone is complete it trains to the gate of the next zone with a missing unit.
// - Upgrades that reset on rebirth (Treadmill upgrade, Luck, Shelf) are not bought: they are part
//   of what is left to do afterwards, together with more rebirths and rank 5 units.

// Intended feel and flag limits (owner brief 0.62.0, kept in 0.70.0).
const INTENDED = {
	firstUnitTargetSeconds: 30, // 0.113.0: free first pack unit lands about 19 s after the first trip
	firstSpeedGateTargetSeconds: 2 * 60, // 0.113.0: first Speed gate inside about 2 minutes
	firstRebirthTargetSeconds: 18 * 60, // 0.113.0: first rebirth inside about 18 minutes of active play
	stallLimitSeconds: 15 * 60, // no step stalls more than 15 active minutes with nothing to buy
	offFactor: 2,
};

// ===== End of assumptions =====

// ===== Live-number shortcuts =====

const RARITY_ORDER = ["Common", "Rare", "Epic", "Legendary", "Mythic"];
const RANK_MULTIPLIERS = LIVE.rankMultipliers;
const MAX_RANK = LIVE.maxCardRank;
const WALK_SPEED = LIVE.walkSpeed;
const CARRY_SLOW = LIVE.carrySlowPercent;
const GRIP = LIVE.upgrades.Grip;
const PACKS = LIVE.packs;
const CARDS = LIVE.cards;
const CARD_BY_ID = new Map(CARDS.map((c) => [c.id, c]));
const CARDS_OF_PACK = LIVE.cardsOfPack;
const TRAILS = LIVE.trails;
const SUMMONS = LIVE.summons;
const HELPERS = LIVE.helpers;
const TREADMILL = LIVE.treadmill;
const GATES = LIVE.zoneSpeedRequirements;
const REBIRTH_SPEED_REQUIRED = LIVE.rebirthSpeedRequired;
const REBIRTH_INCOME_BONUS = LIVE.rebirthIncomeBonus;
const CREW_BONUS_PER_UNIT = LIVE.crewBonusPerUnit;
const CREW_BONUS_CAP = LIVE.crewBonusCap;
const HATCH_COIN_BONUS = LIVE.hatchCoinBonus;
const FIRST_PACK = LIVE.firstPackHatch;
const DAY_SECONDS = LIVE.daily.daySeconds;
const DAILY_SETS = LIVE.daily.goalSets;
const PLOT = LIVE.places.plotPad;
const PULL_SECONDS = LIVE.timings.pullSeconds;
const HATCH_SECONDS = LIVE.timings.incubateSeconds;
const TOTAL_UNITS = CARDS.length;
const ALL_TRAILS = TRAILS.length;
const ALL_SUMMONS = SUMMONS.length;
const ALL_HELPERS = HELPERS.length;

const PACK_BY_ID = new Map(PACKS.map((p) => [p.id, p]));

// ===== Helpers =====

function mulberry32(seed) {
	let a = seed >>> 0;
	return function () {
		a = (a + 0x6d2b79f5) >>> 0;
		let t = a;
		t = Math.imul(t ^ (t >>> 15), t | 1);
		t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
		return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
	};
}

function rankMultiplier(rank) {
	const r = Math.min(MAX_RANK, Math.max(1, Math.floor(rank || 1)));
	return RANK_MULTIPLIERS[r - 1];
}

function upgradeCost(def, level) {
	return Math.floor(def.baseCost * def.costGrowth ** level);
}

function helperUpgradeCost(tier) {
	if (tier >= ALL_HELPERS) return null;
	const credit = tier > 0 ? HELPERS[tier - 1].price : 0;
	return HELPERS[tier].price - credit;
}

function distanceBetween(a, b) {
	const dx = a.x - b.x;
	const dz = a.z - b.z;
	return Math.sqrt(dx * dx + dz * dz);
}

function wallSecondsFor(activeSeconds) {
	return activeSeconds + Math.floor(activeSeconds / SESSION_ACTIVE_SECONDS) * SESSION_IDLE_SECONDS;
}

// Mirror of HatchMath.rollRarity(pack.odds, roll): returns the rarity whose odds slice holds roll.
function rollRarity(odds, r) {
	let total = 0;
	for (const rarity of RARITY_ORDER) total += odds[rarity] || 0;
	if (total <= 0) return null;
	let roll = r * total;
	for (const rarity of RARITY_ORDER) {
		const weight = odds[rarity] || 0;
		if (weight <= 0) continue;
		roll -= weight;
		if (roll < 0) return rarity;
	}
	return null;
}

function moveSpeed(st) {
	return st.sprint ? WALK_SPEED * SPRINT_MULTIPLIER : WALK_SPEED;
}

function carrySlowPercent(st) {
	return Math.max(0, CARRY_SLOW - LIVE.gripSlowPerLevel * st.grip);
}

function trainingRate(st) {
	return TREADMILL.trainRateBase + TREADMILL.trainRatePerLevel * st.treadmillLevel;
}

function unitIncome(st) {
	let total = 0;
	for (const [cardId, rank] of st.units) {
		const card = CARD_BY_ID.get(cardId);
		if (card) {
			// 0.113.0: p1-01 (the free pack card) pays FirstPackHatch.Income.
			const base = cardId === FIRST_PACK.cardId ? FIRST_PACK.income : card.income;
			total += base * rankMultiplier(rank);
		}
	}
	return total;
}

function crewMultiplier(st) {
	return 1 + Math.min(st.units.size * CREW_BONUS_PER_UNIT, CREW_BONUS_CAP);
}

function incomePerSecond(st) {
	const rebirthMult = 1 + REBIRTH_INCOME_BONUS * st.rebirths;
	const helperTotal = st.helperTier > 0 ? HELPERS[st.helperTier - 1].income : 0;
	// 0.111.0 Retention stage 3: Crew bonus multiplies card and unit income before rebirth.
	return unitIncome(st) * crewMultiplier(st) * rebirthMult + helperTotal;
}

function unitMilestoneName(count) {
	for (const n of [10, 20, 30, 40, 50, 55]) {
		if (count === n) return `unit${n}`;
	}
	return null;
}

// ===== State =====

function createState(sprint) {
	return {
		coins: 0,
		coinsEarned: 0,
		coinsSpent: 0,
		speed: 0,
		bestSpeed: 0,
		rebirths: 0,
		treadmillLevel: 0,
		helperTier: 0,
		grip: 0,
		trailsOwned: 0,
		summonsOwned: 0,
		units: new Map(), // cardId -> rank (1..MAX_RANK)
		hatchingCard: null,
		packZone: 1,
		phase: "free_travel", // 0.113.0: take the free first stand pack, then 4 s hatch
		phaseRemaining: distanceBetween(PLOT, PACK_BY_ID.get("p1").pedestal) / (WALK_SPEED * (sprint ? SPRINT_MULTIPLIER : 1)),
		trainingGoal: 0,
		sprint,
		daily: null,
		hatchCount: 0,
		purchases: [],
		trace: [],
		stallGap: 0,
		stallMax: 0,
		pullsByZone: {},
		stallAt: 0,
		stallStartAt: 0,
		milestones: {},
		firstDay: null,
		done: false,
		doneAt: null,
		// first time the coin balance reached the price ("affordable") and first time it was owned
		affordable: {},
		owned: {},
	};
}

function setMilestone(st, name, activeSeconds) {
	if (st.milestones[name] === undefined) st.milestones[name] = activeSeconds;
}

function setAffordable(st, key, activeSeconds) {
	if (st.affordable[key] === undefined) st.affordable[key] = activeSeconds;
}

function setOwned(st, key, activeSeconds) {
	if (st.owned[key] === undefined) st.owned[key] = activeSeconds;
	setMilestone(st, key, activeSeconds);
}

// ===== Daily goals =====

function setupDaily(st, activeSeconds) {
	const now = SIM_START_UTC_SECONDS + wallSecondsFor(activeSeconds);
	const day = Math.floor(now / DAY_SECONDS);
	st.daily = {
		day,
		goals: DAILY_SETS[((day % DAILY_SETS.length) + DAILY_SETS.length) % DAILY_SETS.length],
		progress: { hatch: 0, earn: 0, treadmill: 0, steal: 0 },
		claimed: [false, false, false],
	};
}

function rollDay(st, activeSeconds) {
	const now = SIM_START_UTC_SECONDS + wallSecondsFor(activeSeconds);
	const day = Math.floor(now / DAY_SECONDS);
	if (st.daily && st.daily.day === day) return;
	setupDaily(st, activeSeconds);
}

function recordDaily(st, kind, amount) {
	if (!st.daily) return;
	for (let i = 0; i < st.daily.goals.length; i++) {
		const goal = st.daily.goals[i];
		if (goal.kind !== kind || st.daily.claimed[i]) continue;
		st.daily.progress[kind] = Math.min(goal.target, (st.daily.progress[kind] || 0) + amount);
	}
}

function claimDaily(st) {
	if (!st.daily) return;
	for (let i = 0; i < st.daily.goals.length; i++) {
		const goal = st.daily.goals[i];
		if (st.daily.claimed[i]) continue;
		if ((st.daily.progress[goal.kind] || 0) >= goal.target) {
			st.daily.claimed[i] = true;
			st.coins += goal.reward;
			st.coinsEarned += goal.reward;
		}
	}
}

// ===== Purchases (cheapest useful first) =====

function candidates(st) {
	const list = [];
	if (st.grip < GRIP.maxLevel) list.push({ key: "grip", cost: upgradeCost(GRIP, st.grip), kind: "grip" });
	if (st.trailsOwned < ALL_TRAILS) {
		const trail = TRAILS[st.trailsOwned];
		list.push({ key: `trail_${trail.id}`, cost: trail.price, kind: "trail", def: trail });
	}
	if (st.summonsOwned < ALL_SUMMONS) {
		const summon = SUMMONS[st.summonsOwned];
		list.push({ key: `summon_${summon.id}`, cost: summon.price, kind: "summon", def: summon });
	}
	if (st.treadmillLevel < TREADMILL.maxLevel) {
		list.push({ key: "treadmill", cost: TREADMILL.costs[st.treadmillLevel], kind: "ring" });
	}
	const helper = helperUpgradeCost(st.helperTier);
	if (helper !== null) list.push({ key: `helper_${HELPERS[st.helperTier].name}`, cost: helper, kind: "helper" });
	list.sort((a, b) => a.cost - b.cost);
	return list;
}

function markAffordable(st, t) {
	// "Affordable" = the coin balance first reaches the price of the next trail/summon/helper/ring/final ring level.
	for (let i = st.trailsOwned; i < ALL_TRAILS; i++) {
		const trail = TRAILS[i];
		if (st.coins >= trail.price) setAffordable(st, `trail_${trail.id}`, t);
	}
	for (let i = st.summonsOwned; i < ALL_SUMMONS; i++) {
		const summon = SUMMONS[i];
		if (st.coins >= summon.price) setAffordable(st, `summon_${summon.id}`, t);
	}
	for (let i = st.helperTier; i < ALL_HELPERS; i++) {
		const cost = helperUpgradeCost(i);
		if (cost !== null && st.coins >= cost) setAffordable(st, `helper_${HELPERS[i].name}`, t);
	}
	if (st.treadmillLevel < TREADMILL.maxLevel) {
		let remaining = 0;
		for (let lvl = st.treadmillLevel; lvl < TREADMILL.maxLevel; lvl++) remaining += TREADMILL.costs[lvl];
		if (st.coins >= remaining) setAffordable(st, "treadmillMax", t);
	}
}

function buy(st, c, t) {
	st.coins -= c.cost;
	st.coinsSpent += c.cost;
	st.purchases.push(c.key);
	if (c.kind === "grip") {
		st.grip += 1;
	} else if (c.kind === "trail") {
		st.trailsOwned += 1;
		setOwned(st, c.key, t);
	} else if (c.kind === "summon") {
		st.summonsOwned += 1;
		setOwned(st, c.key, t);
	} else if (c.kind === "ring") {
		st.treadmillLevel += 1;
		st.speed += TREADMILL.gains[st.treadmillLevel - 1];
		st.bestSpeed = Math.max(st.bestSpeed, st.speed);
		if (st.treadmillLevel <= 3) setMilestone(st, `speedLevel${st.treadmillLevel}`, t);
		recordDaily(st, "treadmill", 1);
		if (st.treadmillLevel === TREADMILL.maxLevel) setOwned(st, "treadmillMax", t);
	} else if (c.kind === "helper") {
		st.helperTier += 1;
		setOwned(st, c.key, t);
	}
}

function buyLoop(st, t) {
	let bought = true;
	while (bought) {
		bought = false;
		const list = candidates(st);
		for (const c of list) {
			if (st.coins >= c.cost) {
				buy(st, c, t);
				claimDaily(st);
				bought = true;
				break; // cheapest useful first, then look again
			}
		}
	}
}

// ===== Trip planning =====

function missingZones(st) {
	const missing = new Set();
	for (const card of CARDS) {
		if (!st.units.has(card.id)) missing.add(card.id.slice(0, 2));
	}
	return missing;
}

function allOwned(st) {
	return (
		st.trailsOwned >= ALL_TRAILS &&
		st.summonsOwned >= ALL_SUMMONS &&
		st.helperTier >= ALL_HELPERS &&
		st.treadmillLevel >= TREADMILL.maxLevel &&
		st.units.size >= TOTAL_UNITS
	);
}

function startTrip(st, zone) {
	const pack = PACK_BY_ID.get(`p${zone}`);
	const dist = distanceBetween(PLOT, pack.buried);
	st.packZone = zone;
	st.phase = "travel_out";
	st.phaseRemaining = dist / moveSpeed(st);
	st.tripDistance = dist;
}

function planAtPlot(st, t) {
	claimDaily(st);
	// Rebirth while Speed-ring levels remain (as 0.62.0); Speed is spent to reset coins and upgrades.
	// 0.111.0 Retention stage 1: bestSpeed is kept, so zones stay open after the rebirth.
	if (st.treadmillLevel < TREADMILL.maxLevel && st.speed >= REBIRTH_SPEED_REQUIRED) {
		st.bestSpeed = Math.max(st.bestSpeed, st.speed);
		st.speed = 0;
		st.coins = 0;
		st.grip = 0; // upgrades reset on rebirth
		st.rebirths += 1;
		// REBIRTH_ALTAR_SECONDS is 0 by the lower-bound assumption.
		t += REBIRTH_ALTAR_SECONDS;
		claimDaily(st);
	}
	buyLoop(st, t);
	const missing = missingZones(st);
	if (missing.size === 0 && allOwned(st)) {
		// Nothing left to collect or buy; finish the run.
		st.done = true;
		return;
	}
	// Highest Speed-open zone that still has a unit missing (zones use saved bestSpeed).
	let target = 0;
	for (const packId of missing) {
		const zone = PACK_BY_ID.get(packId).zone;
		if (st.bestSpeed >= GATES[zone - 1] && zone > target) target = zone;
	}
	if (target > 0) {
		startTrip(st, target);
		return;
	}
	if (missing.size > 0) {
		// Every missing zone is gated: train to the lowest gate that opens one of them.
		let need = Infinity;
		for (const packId of missing) {
			const zone = PACK_BY_ID.get(packId).zone;
			if (st.bestSpeed < GATES[zone - 1] && GATES[zone - 1] < need) need = GATES[zone - 1];
		}
		if (need === Infinity) return;
		st.phase = "training";
		st.trainingGoal = need;
		st.phaseRemaining = 0;
		recordDaily(st, "treadmill", 1);
		return;
	}
	// All units collected: wait out the remaining purchases (buyLoop runs every second at the plot).
	st.phase = "idle";
}

function grantHatch(st) {
	const card = st.hatchingCard;
	st.hatchingCard = null;
	st.hatchCount += 1;
	recordDaily(st, "hatch", 1);
	// 0.111.0 Retention stage 3: hatch coin bonus by rarity.
	const hatchBonus = HATCH_COIN_BONUS[card.rarity] || 0;
	if (hatchBonus > 0) {
		st.coins += hatchBonus;
		st.coinsEarned += hatchBonus;
	}
	const existing = st.units.get(card.id);
	if (existing !== undefined) {
		st.units.set(card.id, Math.min(MAX_RANK, existing + 1));
	} else {
		st.units.set(card.id, 1);
		const ms = unitMilestoneName(st.units.size);
		if (ms) setMilestone(st, ms, st.currentT);
		// First time a whole zone is complete.
		const zone = card.id.slice(0, 2);
		const zoneKey = `zone_${zone}`;
		if (st.milestones[zoneKey] === undefined && CARDS_OF_PACK[zone].every((c) => st.units.has(c.id))) {
			st.milestones[zoneKey] = st.currentT;
			st.zoneDoneAt = st.zoneDoneAt || {};
			st.zoneDoneAt[zone] = st.currentT;
		}
	}
}

function snapshotForFirstDay(st, t) {
	return {
		at: t,
		coins: st.coins,
		income: incomePerSecond(st),
		rebirths: st.rebirths,
		treadmillLevel: st.treadmillLevel,
		speed: st.speed,
		helperTier: st.helperTier,
		trails: st.trailsOwned,
		summons: st.summonsOwned,
		units: st.units.size,
		hatches: st.hatchCount,
		gatesOpen: GATES.filter((g, i) => i > 0 && st.milestones[`speed${g}`] !== undefined && st.milestones[`speed${g}`] <= t).length,
	};
}

function simulate(player, seed) {
	const rng = mulberry32(seed);
	const st = createState(player.sprint);
	setupDaily(st, 0);
	for (let t = 0; t < SIM_MAX_SECONDS; t += STEP_SECONDS) {
		st.currentT = t;
		if (st.phase === "idle") planAtPlot(st, t);
		rollDay(st, t);
		// Income tick: units (with rebirth multiplier) + helper.
		const income = incomePerSecond(st);
		if (income > 0) {
			st.coins += income;
			st.coinsEarned += income;
			recordDaily(st, "earn", income);
		}
		claimDaily(st);
		// Advance the current action by STEP_SECONDS.
		let remaining = STEP_SECONDS;
		while (remaining > 0) {
			if (st.phase === "idle") break;
			if (st.phase === "training") {
				st.speed += trainingRate(st) * remaining;
				remaining = 0;
				if (st.speed >= st.trainingGoal - 1e-9) {
					st.phase = "idle";
					break;
				}
				break;
			}
			const use = Math.min(remaining, st.phaseRemaining);
			st.phaseRemaining -= use;
			remaining -= use;
			if (st.phaseRemaining > 1e-9) break;
			if (st.phase === "free_travel") {
				// 0.113.0: free first stand pack (live FirstPackHatch): instant take, then its short hatch.
				st.phase = "free_hatch";
				st.phaseRemaining = FIRST_PACK.seconds;
				st.hatchingCard = CARD_BY_ID.get(FIRST_PACK.cardId);
			} else if (st.phase === "free_hatch") {
				grantHatch(st);
				st.phase = "idle";
				st.phaseRemaining = 0;
				break;
			} else if (st.phase === "travel_out") {
				st.phase = "pull";
				st.phaseRemaining = PULL_SECONDS;
			} else if (st.phase === "pull") {
				const pack = PACK_BY_ID.get(`p${st.packZone}`);
				const rarity = rollRarity(pack.odds, rng());
				let pool = CARDS_OF_PACK[pack.id].filter((c) => c.rarity === rarity);
				if (pool.length === 0) pool = CARDS_OF_PACK[pack.id];
				st.hatchingCard = pool[Math.floor(rng() * pool.length)];
				st.pullsByZone[pack.id] = (st.pullsByZone[pack.id] || 0) + 1;
				const carrySpeed = moveSpeed(st) * (1 - carrySlowPercent(st) / 100);
				st.phase = "carry_home";
				st.phaseRemaining = st.tripDistance / carrySpeed;
			} else if (st.phase === "carry_home") {
				st.phase = "hatch";
				st.phaseRemaining = HATCH_SECONDS;
			} else if (st.phase === "hatch") {
				grantHatch(st);
				st.phase = "idle";
				st.phaseRemaining = 0;
				break;
			}
		}
		// The player is at the plot while idle, training or waiting for a hatch.
		const atPlot = st.phase === "idle" || st.phase === "hatch" || st.phase === "training";
		if (atPlot) {
			claimDaily(st);
			if (st.phase === "training" || st.phase === "hatch") buyLoop(st, t);
			markAffordable(st, t);
		}
		const tt = t + STEP_SECONDS;
		if (tt % TRACE_EVERY === 0) {
			st.trace.push({
				at: tt,
				income: incomePerSecond(st),
				coins: st.coins,
				ring: st.treadmillLevel,
				speed: st.speed,
				rebirths: st.rebirths,
				helper: st.helperTier,
				units: st.units.size,
				trails: st.trailsOwned,
				summons: st.summonsOwned,
			});
		}
		if (st.hatchCount >= 1) setMilestone(st, "firstUnit", tt);
		if (incomePerSecond(st) >= 10) setMilestone(st, "income10", tt);
		for (let zone = 2; zone <= 6; zone++) {
			if (st.bestSpeed >= GATES[zone - 1]) setMilestone(st, `speed${GATES[zone - 1]}`, tt);
		}
		if (st.bestSpeed >= 500) setMilestone(st, "speed500", tt);
		if (st.rebirths >= 1) setMilestone(st, "firstRebirth", tt);
		if (st.rebirths >= 2) setMilestone(st, "secondRebirth", tt);
		if (st.milestones.treadmillMax === undefined && st.treadmillLevel >= TREADMILL.maxLevel) setMilestone(st, "treadmillMax", tt);
		if (st.units.size > 0) {
			const ms = unitMilestoneName(st.units.size);
			if (ms) setMilestone(st, ms, tt);
		}
		if (st.firstDay === null && tt === FIRST_DAY_SECONDS) st.firstDay = snapshotForFirstDay(st, tt);
		// Stall tracking: the cheapest next purchase is out of reach with nothing else to buy.
		const list = candidates(st);
		if (list.length > 0 && st.coins < list[0].cost) {
			if (st.stallGap === 0) st.stallStartAt = tt;
			st.stallGap += STEP_SECONDS;
			if (st.stallGap > st.stallMax) {
				st.stallMax = st.stallGap;
				st.stallAt = tt;
				st.stallFrom = st.stallStartAt;
			}
		} else {
			st.stallGap = 0;
		}
		if (allOwned(st) && st.done) {
			st.doneAt = tt;
			setMilestone(st, "ownEverything", tt);
			if (st.firstDay === null) st.firstDay = snapshotForFirstDay(st, tt);
			break;
		}
	}
	st.final = {
		income: incomePerSecond(st),
		unitIncome: unitIncome(st),
		helperTier: st.helperTier,
		rebirths: st.rebirths,
		treadmillLevel: st.treadmillLevel,
		speed: st.speed,
		coins: st.coins,
		coinsEarned: st.coinsEarned,
		coinsSpent: st.coinsSpent,
		unitsHeld: st.units.size,
		hatches: st.hatchCount,
		trails: st.trailsOwned,
		summons: st.summonsOwned,
		gatesOpen: GATES.filter((g, i) => i > 0 && st.milestones[`speed${g}`] !== undefined).length,
		pulls: st.pullsByZone,
		zoneDoneAt: st.zoneDoneAt || {},
	};
	return st;
}

// ===== Reporting =====

function median(values) {
	const clean = values.filter((v) => v !== undefined && v !== null).sort((a, b) => a - b);
	if (clean.length === 0) return null;
	const mid = Math.floor(clean.length / 2);
	return clean.length % 2 === 1 ? clean[mid] : (clean[mid - 1] + clean[mid]) / 2;
}

function formatTime(seconds) {
	if (seconds === null || seconds === undefined) return "not reached";
	const s = Math.round(seconds);
	const h = Math.floor(s / 3600);
	const m = Math.floor((s % 3600) / 60);
	const r = s % 60;
	return h > 0 ? `${h}:${String(m).padStart(2, "0")}:${String(r).padStart(2, "0")}` : `${m}:${String(r).padStart(2, "0")}`;
}

function formatWall(activeSeconds) {
	return formatTime(activeSeconds === null || activeSeconds === undefined ? null : wallSecondsFor(activeSeconds));
}

function formatCoins(n) {
	const v = Math.floor(n);
	if (v >= 1e9) return `${(v / 1e9).toFixed(2)}B`;
	if (v >= 1e6) return `${(v / 1e6).toFixed(2)}M`;
	if (v >= 1e3) return `${(v / 1e3).toFixed(1)}k`;
	return String(v);
}

// Goal rows: [milestone key, label].
function goalRows() {
	const rows = [
		["firstUnit", "First unit"],
		["income10", "Income 10/s"],
		["speedLevel1", "Treadmill level 1 (first Speed level)"],
		["speedLevel2", "Treadmill level 2 (second Speed level)"],
		["speedLevel3", "Treadmill level 3 (third Speed level)"],
		["speed100", "Speed 100 gate (Zone 2)"],
		["speed200", "Speed 200 gate (Zone 3)"],
		["speed300", "Speed 300 gate (Zone 4)"],
		["speed400", "Speed 400 gate (Zone 5)"],
		["speed500", "Speed 500 gate (Zone 6)"],
		["firstRebirth", "First rebirth (1,000 Speed)"],
		["secondRebirth", "Second rebirth"],
	];
	for (const trail of TRAILS) rows.push([`trail_${trail.id}`, `Trail: ${trail.name} (${trail.price.toLocaleString("en-US")})`]);
	for (const summon of SUMMONS) rows.push([`summon_${summon.id}`, `Summon: ${summon.name} (${summon.price.toLocaleString("en-US")})`]);
	for (const helper of HELPERS) rows.push([`helper_${helper.name}`, `Helper: ${helper.name} (${helper.price.toLocaleString("en-US")})`]);
	rows.push(["treadmillMax", "Treadmill max level"]);
	for (const pack of PACKS) rows.push([`zone_${pack.id}`, `Zone ${pack.zone} complete (last unit)`]);
	rows.push(["unit10", "10 units"]);
	rows.push(["unit20", "20 units"]);
	rows.push(["unit30", "30 units"]);
	rows.push(["unit40", "40 units"]);
	rows.push(["unit50", "50 units"]);
	rows.push(["unit55", "55th unit (all cards)"]);
	rows.push(["ownEverything", "Own everything"]);
	return rows;
}

function summarize(player, seeds) {
	const runs = seeds.map((seed) => simulate(player, seed));
	const out = { name: player.name, milestones: {}, affordable: {}, owned: {}, firstDay: {}, final: {}, stallMax: null, runs };
	const capped = (pick) => {
		const values = runs.map((r) => pick(r));
		const reached = values.filter((v) => v !== undefined && v !== null).length;
		const med = median(values.map((v) => (v === undefined || v === null ? SIM_MAX_SECONDS : v)));
		return reached > runs.length / 2 ? med : null; // fewer than half of the runs reached it in the cap
	};
	for (const key of Object.keys(runs[0].milestones)) out.milestones[key] = capped((r) => r.milestones[key]);
	for (const key of Object.keys(runs[0].affordable)) out.affordable[key] = capped((r) => r.affordable[key]);
	for (const key of Object.keys(runs[0].owned)) out.owned[key] = capped((r) => r.owned[key]);
	for (const key of Object.keys(runs[0].firstDay || {})) {
		if (key === "at") continue;
		out.firstDay[key] = median(runs.map((r) => r.firstDay && r.firstDay[key]));
	}
	for (const key of Object.keys(runs[0].final)) {
		if (key === "pulls" || key === "zoneDoneAt") continue;
		out.final[key] = median(runs.map((r) => r.final[key]));
	}
	out.pulls = {};
	for (const pack of PACKS) out.pulls[pack.id] = median(runs.map((r) => r.final.pulls[pack.id] || 0));
	out.zoneDoneAt = {};
	for (const pack of PACKS) out.zoneDoneAt[pack.id] = capped((r) => r.final.zoneDoneAt[pack.id]);
	out.stallMax = median(runs.map((r) => r.stallMax));
	out.stallFrom = median(runs.map((r) => r.stallFrom || 0));
	out.stallAt = median(runs.map((r) => r.stallAt || 0));
	return out;
}

function flagFor(summary) {
	const flags = [];
	const f = INTENDED.offFactor;
	const unit = summary.milestones.firstUnit;
	const gate = summary.milestones.speed100;
	const rebirth = summary.milestones.firstRebirth;
	if (unit === null || unit > INTENDED.firstUnitTargetSeconds * f) {
		flags.push(`first unit ${formatTime(unit)}: more than ${f}x over the ${formatTime(INTENDED.firstUnitTargetSeconds)} target`);
	} else if (unit < INTENDED.firstUnitTargetSeconds / f) {
		flags.push(`first unit ${formatTime(unit)}: more than ${f}x under the ${formatTime(INTENDED.firstUnitTargetSeconds)} target`);
	}
	if (gate === null || gate > INTENDED.firstSpeedGateTargetSeconds * f) {
		flags.push(`first Speed gate ${formatTime(gate)}: more than ${f}x over the ${formatTime(INTENDED.firstSpeedGateTargetSeconds)} target`);
	} else if (gate < INTENDED.firstSpeedGateTargetSeconds / f) {
		flags.push(`first Speed gate ${formatTime(gate)}: more than ${f}x under the ${formatTime(INTENDED.firstSpeedGateTargetSeconds)} target`);
	}
	if (rebirth === null || rebirth > INTENDED.firstRebirthTargetSeconds * f) {
		flags.push(`first rebirth ${formatTime(rebirth)}: more than ${f}x over the ${formatTime(INTENDED.firstRebirthTargetSeconds)} target`);
	} else if (rebirth < INTENDED.firstRebirthTargetSeconds / f) {
		flags.push(`first rebirth ${formatTime(rebirth)}: more than ${f}x under the ${formatTime(INTENDED.firstRebirthTargetSeconds)} target`);
	}
	if (summary.stallMax > INTENDED.stallLimitSeconds) {
		flags.push(`stall ${formatTime(summary.stallMax)} with nothing to buy: over the ${formatTime(INTENDED.stallLimitSeconds)} limit`);
	}
	return flags;
}

// ===== Run =====

const seeds = Array.from({ length: TRIALS }, (_, i) => RNG_SEED_BASE + i);
const summaries = PLAYERS.map((p) => summarize(p, seeds));
const nameWidth = 44;
const colWidth = 26;

console.log(`Pacing simulation - Steal a Manhwa Pack ${LIVE.version}`);
console.log(
	`Live numbers: ${CARDS.length} cards, ${PACKS.length} packs, ${ALL_TRAILS} trails, ${ALL_SUMMONS} summons, ${ALL_HELPERS} helpers, ${TREADMILL.maxLevel} treadmill levels, 4 upgrade types (read from the place through pacing_v70/numbers.luau).`,
);
console.log(`Trials: ${TRIALS} seeds (${RNG_SEED_BASE}..${RNG_SEED_BASE + TRIALS - 1}), median times in active time; wall time in brackets adds the 15 min idle gaps.`);
console.log(`Session: ${SESSION_ACTIVE_SECONDS / 60} active min every ${(SESSION_ACTIVE_SECONDS + SESSION_IDLE_SECONDS) / 60} min. Run cap: ${SIM_MAX_SECONDS / 3600} active hours. First day = ${FIRST_DAY_SECONDS / 3600} active hours.`);
console.log("");

console.log("Goal table (active time; wall time in brackets). Times are when the goal is owned / reached.");
console.log("Goal".padEnd(nameWidth) + PLAYERS.map((p) => p.name.padEnd(colWidth)).join(""));
for (const [key, label] of goalRows()) {
	const row = summaries.map((s) => {
		const v = s.milestones[key];
		return v === null || v === undefined ? "not reached".padEnd(colWidth) : `${formatTime(v)} (${formatWall(v)})`.padEnd(colWidth);
	});
	console.log(label.padEnd(nameWidth) + row.join(""));
}
console.log(
	"Longest stall with nothing to buy".padEnd(nameWidth) +
		summaries.map((s) => `${formatTime(s.stallMax)} (${formatTime(s.stallFrom)}-${formatTime(s.stallAt)})`.padEnd(colWidth)).join(""),
);
console.log("");

console.log("What is still left at the 4-hour first-day mark (median state)");
for (const s of summaries) {
	const d = s.firstDay;
	const timedGoals = goalRows().length - 1; // every row except "Own everything"
	const doneByFirstDay = goalRows().filter(([key]) => key !== "ownEverything" && s.milestones[key] != null && s.milestones[key] <= FIRST_DAY_SECONDS).length;
	const done = goalRows().filter(([key]) => key !== "ownEverything" && s.milestones[key] !== null).length;
	console.log(
		`  ${s.name}: ${doneByFirstDay} of ${timedGoals} timed goals reached by ${formatTime(FIRST_DAY_SECONDS)} (${done} by the run cap); income ${d.income.toFixed(1)}/s, coins ${formatCoins(d.coins)}, rebirths ${d.rebirths}, treadmill L${d.treadmillLevel}, Speed ${Math.round(d.speed)}, helper tier ${d.helperTier}, trails ${d.trails}/${ALL_TRAILS}, summons ${d.summons}/${ALL_SUMMONS}, units ${d.units}/${TOTAL_UNITS}, gates open ${d.gatesOpen}/5.`,
	);
}
console.log("");

console.log("Own-everything summary (median)");
for (const s of summaries) {
	const f = s.final;
	const total = s.milestones.ownEverything;
	console.log(
		`  ${s.name}: own everything at ${formatTime(total)} active (${formatWall(total)} wall); coins left ${formatCoins(f.coins)}; income ${f.income.toFixed(1)}/s (units ${f.unitIncome.toFixed(1)}); rebirths ${f.rebirths}; treadmill L${f.treadmillLevel}; Speed ${Math.round(f.speed)}; units ${f.unitsHeld}/${TOTAL_UNITS}; hatches ${f.hatches}; trails ${f.trails}/${ALL_TRAILS}; summons ${f.summons}/${ALL_SUMMONS}; helper tier ${f.helperTier}.`,
	);
}
console.log("");

console.log("Pulls per zone in the whole run (median)");
for (const pack of PACKS) {
	console.log(`  ${pack.id} (Zone ${pack.zone}): ${Math.round(summaries[0].pulls[pack.id])} active / ${Math.round(summaries[1].pulls[pack.id])} patient pulls`);
}
console.log("");

console.log("When the coin balance first reached each price (affordable, median active time)");
console.log("Price".padEnd(nameWidth) + PLAYERS.map((p) => p.name.padEnd(colWidth)).join(""));
for (const key of Object.keys(summaries[0].affordable)) {
	const row = summaries.map((s) => {
		const v = s.affordable[key];
		return v === null || v === undefined ? "-".padEnd(colWidth) : formatTime(v).padEnd(colWidth);
	});
	console.log(key.padEnd(nameWidth) + row.join(""));
}
console.log("");

if (TRACE_SEED) {
	for (const player of PLAYERS) {
		const st = simulate(player, RNG_SEED_BASE);
		console.log(`Trace seed ${RNG_SEED_BASE}, ${player.name} (longest stall ${formatTime(st.stallFrom)} to ${formatTime(st.stallAt)})`);
		for (const row of st.trace) {
			console.log(
				`  ${formatTime(row.at)}  income ${row.income.toFixed(1)}/s  coins ${Math.floor(row.coins)}  ring L${row.ring}  Speed ${row.speed.toFixed(0)}  rebirths ${row.rebirths}  helper ${row.helper}  units ${row.units}  trails ${row.trails}  summons ${row.summons}`,
			);
		}
	}
	console.log("");
}

console.log("Flags (2x off target, or stall over 15 active min)");
for (const s of summaries) {
	const flags = flagFor(s);
	if (flags.length === 0) {
		console.log(`  ${s.name}: no flags`);
	} else {
		for (const flag of flags) console.log(`  ${s.name}: ${flag}`);
	}
}
console.log("");

// Machine-readable summary for the pacing gate check (seconds, median run).
for (const s of summaries) {
	const m = s.milestones;
	const parts = [
		`player=${s.name}`,
		`firstUnit=${Math.round(m.firstUnit ?? -1)}`,
		`speedLevel1=${Math.round(m.speedLevel1 ?? -1)}`,
		`speedLevel2=${Math.round(m.speedLevel2 ?? -1)}`,
		`speedLevel3=${Math.round(m.speedLevel3 ?? -1)}`,
		`speed100=${Math.round(m.speed100 ?? -1)}`,
		`speed500=${Math.round(m.speed500 ?? -1)}`,
		`firstRebirth=${Math.round(m.firstRebirth ?? -1)}`,
		`treadmillMax=${Math.round(m.treadmillMax ?? -1)}`,
		`unit55=${Math.round(m.unit55 ?? -1)}`,
		`ownEverything=${Math.round(m.ownEverything ?? -1)}`,
		`leftCoins=${Math.floor(s.final.coins)}`,
		`stall=${Math.round(s.stallMax ?? -1)}`,
	];
	console.log(`PACING SUMMARY: ${parts.join(" ")}`);
}
