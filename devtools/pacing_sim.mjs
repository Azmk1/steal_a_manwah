// pacing_sim.mjs: economy pacing simulation for Steal a Manhwa Pack (0.62.0).
// Plain Node (no dependencies). Models one new player who runs the steal -> hatch -> sell loop.
// Every assumption is a visible constant in the ASSUMPTIONS block below.
// Run from devtools/:  node pacing_sim.mjs

// ===== ASSUMPTIONS (change here) =====

// Session rhythm in wall time.
const SESSION_ACTIVE_SECONDS = 5 * 60; // one 5-minute session
const SESSION_IDLE_SECONDS = 15 * 60; // then 20 minutes between session starts (5 on + 15 off)
const SIM_ACTIVE_SECONDS = 120 * 60; // run to 120 active minutes (2 hours of play)
const STEP_SECONDS = 1; // model step
const TRIALS = 40; // deterministic seeds 1..TRIALS; table shows the median run
const SIM_START_UTC_SECONDS = 18 * 3600; // day 0 at 18:00 UTC (no day rollover before 90 active minutes)
const RNG_SEED_BASE = 1;
const TRACE_SEED = process.env.PACING_TRACE === "1"; // set PACING_TRACE=1 to print a 5-minute trace for seed 1

// Player movement (live GameConfig.WalkSpeed 16, MovementMath.SprintMultiplier 1.5, CarrySlowPercent 20).
const WALK_SPEED = 16;
const SPRINT_MULTIPLIER = 1.5;
const CARRY_SLOW_PERCENT = 20;
const PLOT_PAD = { x: -200, z: 705 }; // Plot 1 Pad (place file)
const BURIED_CARDS = [
	{ zone: 1, x: -175.5, z: 345 },
	{ zone: 2, x: -175.5, z: 145 },
	{ zone: 3, x: -175.5, z: -55 },
	{ zone: 4, x: -175.5, z: -255 },
	{ zone: 5, x: -175.5, z: -455 },
	{ zone: 6, x: -175.5, z: -655 },
];
// Two player types: fast sprints every trip; patient walks every trip. Both buy at the plot.
const PLAYERS = [
	{ name: "fast", sprint: true },
	{ name: "patient", sprint: false },
];

// Steal and hatch (live HatchMath).
const PULL_SECONDS = 2.5;
const HATCH_SECONDS = 30;
const STEAL_FAILURE_CHANCE = 0; // the model assumes every pull lands (guardians never catch the player)
const TARGET_HIGHEST_OPEN_ZONE = true; // steal in the highest zone the current Speed opens
const TRAIN_ON_TREADMILL = false; // the model never holds E to train; Speed comes from Speed ring levels

// Gates and rebirth (live GameConfig).
const ZONE_SPEED_REQUIREMENTS = [0, 100, 200, 300, 400, 500]; // index 0 = zone 1
const REBIRTH_SPEED_REQUIRED = 1000;
const REBIRTH_INCOME_BONUS = 0.25; // additive per rebirth
const REBIRTH_WHEN_READY = true; // the player presses Rebirth as soon as Speed reaches 1,000
const REBIRTH_SECONDS = 0; // no walk time to the altar is modeled

// Treadmill Speed ring (live GameConfig.Treadmill, GameLogic.treadmillCost / treadmillSpeedGain).
const TREADMILL_MAX_LEVEL = 25;
const TREADMILL_COST_BASE = 120; // 0.62.0: was 2200
const TREADMILL_COST_QUAD = 50; // 0.62.0: was 1400
const TREADMILL_GAIN_QUAD = 1;
const TREADMILL_GAIN_LINEAR = 10;
const TREADMILL_GAIN_BASE = 20;

// Units, ranks, income and selling (live GameConfig + GameLogic).
const CARD_INCOME = { Common: 1, Rare: 1.5, Epic: 3, Legendary: 7, Mythic: 15 };
const RANK_MULTIPLIERS = [1.0, 1.2, 1.45, 1.75, 2.1]; // copies 1..5
const MAX_CARD_RANK = 5;
const UNIT_HATCH_VALUE_PER_INCOME = 40;
const UNIT_SELL_PERCENT = 0.25;
const SELL_DUPLICATES_ONLY = true; // keep one unit per card, sell every extra copy at once

// Pack odds and card pools (live CardData; card ids collapse to pack + rarity + slot).
const PACKS = [
	{ zone: 1, odds: { Common: 69.5, Rare: 25, Epic: 5, Legendary: 0.45, Mythic: 0.05 }, shape: { Common: 3, Rare: 2, Epic: 2, Legendary: 1, Mythic: 1 } },
	{ zone: 2, odds: { Common: 49, Rare: 35, Epic: 13, Legendary: 2.8, Mythic: 0.2 }, shape: { Common: 3, Rare: 2, Epic: 2, Legendary: 1, Mythic: 1 } },
	{ zone: 3, odds: { Common: 29, Rare: 38, Epic: 24, Legendary: 8, Mythic: 1 }, shape: { Common: 3, Rare: 2, Epic: 2, Legendary: 1, Mythic: 1 } },
	{ zone: 4, odds: { Common: 14, Rare: 32, Epic: 35, Legendary: 16, Mythic: 3 }, shape: { Common: 3, Rare: 2, Epic: 2, Legendary: 1, Mythic: 1 } },
	{ zone: 5, odds: { Common: 4, Rare: 21, Epic: 40, Legendary: 27, Mythic: 8 }, shape: { Common: 3, Rare: 2, Epic: 2, Legendary: 1, Mythic: 1 } },
	{ zone: 6, odds: { Common: 0, Rare: 10, Epic: 35, Legendary: 40, Mythic: 15 }, shape: { Common: 0, Rare: 2, Epic: 3, Legendary: 3, Mythic: 2 } },
];
const RARITY_ORDER = ["Common", "Rare", "Epic", "Legendary", "Mythic"];

// Helpers (live GameConfig.Helpers). Total helper income is the owned tier's Income.
const HELPERS = [
	{ name: "Intern", price: 1000, income: 1 },
	{ name: "Editor", price: 15000, income: 10 },
	{ name: "Producer", price: 60000, income: 30 },
];

// Upgrades and reward purchases the player buys (cheapest useful first).
const GRIP_BASE_COST = 150;
const GRIP_COST_GROWTH = 2;
const GRIP_MAX_LEVEL = 4;
const GRIP_SLOW_REDUCTION_PER_LEVEL = 5; // percent less carry slow per level
const FIRST_TRAIL_PRICE = 2500; // Dust Runner, the cheapest trail (live TrailsLogic)
const FIRST_SUMMON_PRICE = 5000; // Teenage Mercenary, the cheapest summon (live SummonsLogic)
const BUY_FIRST_TRAIL = true;
const BUY_FIRST_SUMMON = true;
// Shelf and Luck are not bought: they only affect pedestal card packs, and this loop opens none.
// The Treadmill training upgrade is not bought: the model never trains.

// Daily goals (live DailyLogic). Only goals the hatch loop can finish are claimed:
// hatch, earn and treadmill. Steal goals need a pedestal pack and stay open.
const DAY_SECONDS = 86400;
const DAILY_GOALS_ENABLED = true;
const DAILY_STREAK_BONUS = { 3: 300, 7: 700 }; // never reached in a hatch-only day (all 3 goals need a steal)
const DAILY_GOAL_SETS = [
	[
		{ kind: "hatch", target: 3, reward: 200 },
		{ kind: "earn", target: 300, reward: 150 },
		{ kind: "steal", zone: "p1", target: 1, reward: 150 },
	],
	[
		{ kind: "hatch", target: 3, reward: 200 },
		{ kind: "treadmill", target: 1, reward: 250 },
		{ kind: "earn", target: 400, reward: 180 },
	],
	[
		{ kind: "steal", zone: "p2", target: 1, reward: 150 },
		{ kind: "treadmill", target: 1, reward: 250 },
		{ kind: "earn", target: 500, reward: 200 },
	],
	[
		{ kind: "hatch", target: 4, reward: 250 },
		{ kind: "steal", zone: "p3", target: 1, reward: 180 },
		{ kind: "earn", target: 600, reward: 220 },
	],
	[
		{ kind: "treadmill", target: 1, reward: 250 },
		{ kind: "steal", zone: "p4", target: 1, reward: 200 },
		{ kind: "earn", target: 700, reward: 240 },
	],
	[
		{ kind: "hatch", target: 4, reward: 250 },
		{ kind: "treadmill", target: 1, reward: 250 },
		{ kind: "steal", zone: "p5", target: 1, reward: 220 },
	],
];

// Intended feel and flag limits (owner brief 0.62.0). A step is flagged when it is more than
// 2x off its target in either direction. Stall limit is 15 active minutes with nothing to buy.
const INTENDED = {
	firstUnitTargetSeconds: 2 * 60, // first unit in the first 2 minutes
	firstSpeedGateTargetSeconds: 10 * 60, // first Speed gate inside 10 minutes
	firstRebirthTargetSeconds: 60 * 60, // first rebirth inside about an hour of active play
	stallLimitSeconds: 15 * 60, // no step stalls more than 15 active minutes with nothing to buy
	offFactor: 2,
};

// ===== End of assumptions =====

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
	const r = Math.min(MAX_CARD_RANK, Math.max(1, Math.floor(rank || 1)));
	return RANK_MULTIPLIERS[r - 1];
}

function treadmillCost(level) {
	if (level >= TREADMILL_MAX_LEVEL) return null;
	return TREADMILL_COST_BASE + TREADMILL_COST_QUAD * (level + 1) * (level + 1);
}

function treadmillSpeedGain(level) {
	const l = Math.min(TREADMILL_MAX_LEVEL, Math.max(1, Math.floor(level)));
	return TREADMILL_GAIN_QUAD * l * l + TREADMILL_GAIN_LINEAR * l + TREADMILL_GAIN_BASE;
}

function unitSellValue(income) {
	return Math.floor(income * UNIT_HATCH_VALUE_PER_INCOME * UNIT_SELL_PERCENT + 0.5);
}

function helperUpgradeCost(tier) {
	if (tier >= HELPERS.length) return null;
	const credit = tier > 0 ? HELPERS[tier - 1].price : 0;
	return HELPERS[tier].price - credit;
}

function gripCost(level) {
	if (level >= GRIP_MAX_LEVEL) return null;
	return GRIP_BASE_COST * GRIP_COST_GROWTH ** level;
}

function travelDistance(zone) {
	const buried = BURIED_CARDS[zone - 1];
	const dx = buried.x - PLOT_PAD.x;
	const dz = buried.z - PLOT_PAD.z;
	return Math.sqrt(dx * dx + dz * dz);
}

function highestOpenZone(speed) {
	if (!TARGET_HIGHEST_OPEN_ZONE) return 1;
	let zone = 1;
	for (let z = 1; z <= ZONE_SPEED_REQUIREMENTS.length; z++) {
		if (speed >= ZONE_SPEED_REQUIREMENTS[z - 1]) zone = z;
	}
	return zone;
}

function rollCard(zone, rng) {
	const pack = PACKS[zone - 1];
	let roll = rng() * 100;
	let rarity = "Common";
	for (const r of RARITY_ORDER) {
		const weight = pack.odds[r] || 0;
		if (weight <= 0) continue;
		rarity = r;
		if (roll < weight) break;
		roll -= weight;
	}
	const slots = pack.shape[rarity] || 0;
	const slot = Math.min(slots, Math.floor(rng() * slots) + 1);
	return { id: `p${zone}-${rarity}-${slot}`, rarity, income: CARD_INCOME[rarity] };
}

function wallSecondsFor(activeSeconds) {
	return activeSeconds + Math.floor(activeSeconds / SESSION_ACTIVE_SECONDS) * SESSION_IDLE_SECONDS;
}

function createState(sprint) {
	return {
		coins: 0,
		speed: 0,
		rebirths: 0,
		treadmillLevel: 0,
		helperTier: 0,
		grip: 0,
		hasTrail: false,
		hasSummon: false,
		units: new Map(), // cardId -> { rarity, income, rank }
		packInHand: null,
		hatchingCard: null,
		packZone: 1,
		phase: "idle",
		phaseRemaining: 0,
		sprint,
		daily: null,
		dailyClaimedCoins: 0,
		hatchCount: 0,
		soldCount: 0,
		sellCoins: 0,
		purchases: [],
		trace: [],
		stallGap: 0,
		stallMax: 0,
		stallAt: 0,
		stallStartAt: 0,
		milestones: {},
	};
}

function unitIncome(st) {
	let total = 0;
	for (const unit of st.units.values()) {
		total += unit.income * rankMultiplier(unit.rank);
	}
	return total;
}

function incomePerSecond(st) {
	const unitTotal = unitIncome(st) * (1 + REBIRTH_INCOME_BONUS * st.rebirths);
	const helperTotal = st.helperTier > 0 ? HELPERS[st.helperTier - 1].income : 0;
	return unitTotal + helperTotal;
}

function candidates(st) {
	const list = [];
	const grip = gripCost(st.grip);
	if (grip !== null) list.push({ key: "grip", cost: grip, kind: "upgrade" });
	if (BUY_FIRST_TRAIL && !st.hasTrail) list.push({ key: "trail", cost: FIRST_TRAIL_PRICE, kind: "reward" });
	if (BUY_FIRST_SUMMON && !st.hasSummon) list.push({ key: "summon", cost: FIRST_SUMMON_PRICE, kind: "reward" });
	const ring = treadmillCost(st.treadmillLevel);
	if (ring !== null) list.push({ key: "ring", cost: ring, kind: "speed" });
	const helper = helperUpgradeCost(st.helperTier);
	if (helper !== null) list.push({ key: "helper", cost: helper, kind: "income" });
	list.sort((a, b) => a.cost - b.cost);
	return list;
}

function setupDaily(st, activeSeconds) {
	const now = SIM_START_UTC_SECONDS + wallSecondsFor(activeSeconds);
	const day = Math.floor(now / DAY_SECONDS);
	st.daily = {
		day,
		goals: DAILY_GOAL_SETS[((day % DAILY_GOAL_SETS.length) + DAILY_GOAL_SETS.length) % DAILY_GOAL_SETS.length],
		progress: { hatch: 0, earn: 0, treadmill: 0, steal: 0 },
		claimed: [false, false, false],
	};
}

function rollDay(st, activeSeconds) {
	if (!DAILY_GOALS_ENABLED) return;
	const now = SIM_START_UTC_SECONDS + wallSecondsFor(activeSeconds);
	const day = Math.floor(now / DAY_SECONDS);
	if (st.daily && st.daily.day === day) return;
	setupDaily(st, activeSeconds);
}

function recordDaily(st, kind, amount) {
	if (!DAILY_GOALS_ENABLED || !st.daily) return;
	for (let i = 0; i < st.daily.goals.length; i++) {
		const goal = st.daily.goals[i];
		if (goal.kind !== kind || st.daily.claimed[i]) continue;
		st.daily.progress[kind] = Math.min(goal.target, (st.daily.progress[kind] || 0) + amount);
	}
}

function claimDaily(st) {
	if (!DAILY_GOALS_ENABLED || !st.daily) return;
	for (let i = 0; i < st.daily.goals.length; i++) {
		const goal = st.daily.goals[i];
		if (st.daily.claimed[i]) continue;
		if ((st.daily.progress[goal.kind] || 0) >= goal.target) {
			st.daily.claimed[i] = true;
			st.coins += goal.reward;
			st.dailyClaimedCoins += goal.reward;
		}
	}
}

function buy(st, candidate) {
	if (st.coins < candidate.cost) return false;
	st.coins -= candidate.cost;
	if (candidate.key === "grip") {
		st.grip += 1;
	} else if (candidate.key === "trail") {
		st.hasTrail = true;
	} else if (candidate.key === "summon") {
		st.hasSummon = true;
	} else if (candidate.key === "ring") {
		st.treadmillLevel += 1;
		st.speed += treadmillSpeedGain(st.treadmillLevel);
		recordDaily(st, "treadmill", 1);
	} else if (candidate.key === "helper") {
		st.helperTier += 1;
	}
	st.purchases.push(candidate.key);
	return true;
}

function tryRebirth(st) {
	if (!REBIRTH_WHEN_READY) return false;
	if (st.speed < REBIRTH_SPEED_REQUIRED) return false;
	st.speed = 0;
	st.coins = 0;
	st.grip = 0; // upgrades reset on rebirth
	st.rebirths += 1;
	st.phaseRemaining -= REBIRTH_SECONDS; // REBIRTH_SECONDS is 0 by default
	return true;
}

function setMilestone(st, name, activeSeconds) {
	if (st.milestones[name] === undefined) st.milestones[name] = activeSeconds;
}

function startCycle(st) {
	const zone = highestOpenZone(st.speed);
	const speed = st.sprint ? WALK_SPEED * SPRINT_MULTIPLIER : WALK_SPEED;
	st.packZone = zone;
	st.phase = "travel_out";
	st.phaseRemaining = travelDistance(zone) / speed;
}

function grantHatch(st) {
	const card = st.hatchingCard;
	st.hatchingCard = null;
	st.hatchCount += 1;
	recordDaily(st, "hatch", 1);
	const existing = st.units.get(card.id);
	if (existing) {
		const nextRank = Math.min(MAX_CARD_RANK, existing.rank + 1);
		existing.rank = nextRank;
		if (SELL_DUPLICATES_ONLY) {
			const value = unitSellValue(card.income);
			st.coins += value;
			st.soldCount += 1;
			st.sellCoins += value;
		}
	} else {
		st.units.set(card.id, { rarity: card.rarity, income: card.income, rank: 1 });
	}
}

function simulate(player, seed) {
	const rng = mulberry32(seed);
	const st = createState(player.sprint);
	setupDaily(st, 0);
	for (let t = 0; t < SIM_ACTIVE_SECONDS; t += STEP_SECONDS) {
		if (st.phase === "idle") startCycle(st);
		rollDay(st, t);
		// Income tick: units (with rebirth multiplier) + helper.
		const income = incomePerSecond(st);
		if (income > 0) {
			st.coins += income;
			recordDaily(st, "earn", income);
		}
		claimDaily(st);
		// Advance the steal -> carry -> hatch cycle by STEP_SECONDS.
		let remaining = STEP_SECONDS;
		while (remaining > 0) {
			if (st.phase === "idle") {
				startCycle(st);
				if (st.phaseRemaining <= 0) {
					st.phase = "travel_out";
				}
			}
			const use = Math.min(remaining, st.phaseRemaining);
			st.phaseRemaining -= use;
			remaining -= use;
			if (st.phaseRemaining > 1e-9) break;
			if (st.phase === "travel_out") {
				st.phase = "pull";
				st.phaseRemaining = PULL_SECONDS;
			} else if (st.phase === "pull") {
				if (STEAL_FAILURE_CHANCE > 0 && rng() < STEAL_FAILURE_CHANCE) {
					st.phase = "idle";
					st.phaseRemaining = 0;
					break;
				}
				st.hatchingCard = rollCard(st.packZone, rng);
				const speed = st.sprint ? WALK_SPEED * SPRINT_MULTIPLIER : WALK_SPEED;
				const carrySlow = Math.max(0, CARRY_SLOW_PERCENT - GRIP_SLOW_REDUCTION_PER_LEVEL * st.grip);
				const carrySpeed = speed * (1 - carrySlow / 100);
				st.phase = "carry_home";
				st.phaseRemaining = travelDistance(st.packZone) / carrySpeed;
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
		// The player is at the plot while idle or waiting for a hatch.
		const atPlot = st.phase === "idle" || st.phase === "hatch";
		if (atPlot) {
			if (REBIRTH_WHEN_READY && st.speed >= REBIRTH_SPEED_REQUIRED) {
				tryRebirth(st);
			}
			claimDaily(st);
			let bought = true;
			while (bought) {
				bought = false;
				const list = candidates(st);
				for (const c of list) {
					if (st.coins >= c.cost) {
						const wasSpeed = st.speed;
						buy(st, c);
						bought = true;
						// Stepping into the ring can push Speed to 1,000: the player rebirths at once.
						if (REBIRTH_WHEN_READY && (st.speed >= REBIRTH_SPEED_REQUIRED || wasSpeed >= REBIRTH_SPEED_REQUIRED)) {
							tryRebirth(st);
						}
						claimDaily(st);
						break; // cheapest useful first, then look again
					}
				}
			}
		}
		// Milestones and stall tracking (checked at the end of the second).
		const tt = t + STEP_SECONDS;
		if (tt % 300 === 0) {
			st.trace.push({
				at: tt,
				income: incomePerSecond(st),
				coins: st.coins,
				ring: st.treadmillLevel,
				nextRing: treadmillCost(st.treadmillLevel),
				speed: st.speed,
				rebirths: st.rebirths,
				helper: st.helperTier,
			});
		}
		if (st.hatchCount >= 1) setMilestone(st, "firstUnit", tt);
		if (incomePerSecond(st) >= 10) setMilestone(st, "income10", tt);
		if (st.speed >= 100) setMilestone(st, "speed100", tt);
		if (st.speed >= 300) setMilestone(st, "speed300", tt);
		if (st.rebirths >= 1) setMilestone(st, "firstRebirth", tt);
		if (st.rebirths >= 2) setMilestone(st, "secondRebirth", tt);
		if (st.hasTrail) setMilestone(st, "firstTrail", tt);
		if (st.hasSummon) setMilestone(st, "firstSummon", tt);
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
	}
	st.final = {
		income: incomePerSecond(st),
		unitIncome: unitIncome(st),
		helperTier: st.helperTier,
		rebirths: st.rebirths,
		treadmillLevel: st.treadmillLevel,
		speed: st.speed,
		coins: st.coins,
		unitsHeld: st.units.size,
		hatches: st.hatchCount,
		sold: st.soldCount,
		packs: PACKS.length,
	};
	return st;
}

function median(values) {
	const clean = values.filter((v) => v !== undefined).sort((a, b) => a - b);
	if (clean.length === 0) return null;
	const mid = Math.floor(clean.length / 2);
	return clean.length % 2 === 1 ? clean[mid] : (clean[mid - 1] + clean[mid]) / 2;
}

function formatTime(seconds) {
	if (seconds === null || seconds === undefined) return "not reached";
	const s = Math.round(seconds);
	const m = Math.floor(s / 60);
	const r = s % 60;
	return `${m}:${String(r).padStart(2, "0")}`;
}

function formatWall(activeSeconds) {
	return formatTime(activeSeconds === null ? null : wallSecondsFor(activeSeconds));
}

const MILESTONES = [
	["firstUnit", "First unit"],
	["income10", "Income 10/s"],
	["speed100", "Speed 100 (Zone 2)"],
	["speed300", "Speed 300"],
	["firstTrail", "First trail"],
	["firstSummon", "First summon"],
	["firstRebirth", "First rebirth (1,000 Speed)"],
	["secondRebirth", "Second rebirth"],
];

function summarize(player, seeds) {
	const runs = seeds.map((seed) => simulate(player, seed));
	const out = { name: player.name, milestones: {}, stallMax: null, final: {} };
	for (const [key] of MILESTONES) {
		out.milestones[key] = median(runs.map((r) => r.milestones[key]));
	}
	out.stallMax = median(runs.map((r) => r.stallMax));
	for (const key of Object.keys(runs[0].final)) {
		out.final[key] = median(runs.map((r) => r.final[key]));
	}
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

const seeds = Array.from({ length: TRIALS }, (_, i) => RNG_SEED_BASE + i);
const summaries = PLAYERS.map((p) => summarize(p, seeds));

console.log("Pacing simulation - Steal a Manhwa Pack 0.62.0");
console.log(`Trials: ${TRIALS} seeds (${RNG_SEED_BASE}..${RNG_SEED_BASE + TRIALS - 1}), median times in active minutes; wall time adds the 15 min idle gaps.`);
console.log(`Session: ${SESSION_ACTIVE_SECONDS / 60} active min every ${(SESSION_ACTIVE_SECONDS + SESSION_IDLE_SECONDS) / 60} min. Run: ${SIM_ACTIVE_SECONDS / 60} active min.`);
console.log("");

console.log("Timing table (active time; wall time in brackets)");
console.log("Milestone".padEnd(30) + PLAYERS.map((p) => p.name.padEnd(24)).join(""));
for (const [key, label] of MILESTONES) {
	const row = summaries.map((s) => {
		const v = s.milestones[key];
		return v === null ? "not reached".padEnd(24) : `${formatTime(v)} (${formatWall(v)})`.padEnd(24);
	});
	console.log(label.padEnd(30) + row.join(""));
}
console.log("Longest stall with nothing to buy".padEnd(30) + summaries.map((s) => formatTime(s.stallMax).padEnd(24)).join(""));
console.log("");

console.log("State at 120 active minutes (median)");
for (const s of summaries) {
	const f = s.final;
	console.log(
		`  ${s.name}: income ${f.income.toFixed(1)}/s (units ${f.unitIncome.toFixed(1)}), rebirths ${f.rebirths}, treadmill L${f.treadmillLevel}, Speed ${f.speed.toFixed(0)}, helper tier ${f.helperTier}, units held ${f.unitsHeld}, hatches ${f.hatches}, duplicates sold ${f.sold}`,
	);
}
console.log("");

if (TRACE_SEED) {
	for (const player of PLAYERS) {
		const st = simulate(player, RNG_SEED_BASE);
		console.log(`Trace seed ${RNG_SEED_BASE}, ${player.name} (longest stall ${formatTime(st.stallFrom)} to ${formatTime(st.stallAt)})`);		for (const row of st.trace) {
			console.log(
				`  ${formatTime(row.at)}  income ${row.income.toFixed(1)}/s  coins ${Math.floor(row.coins)}  ring L${row.ring} (next ${row.nextRing ?? "-"})  Speed ${row.speed.toFixed(0)}  rebirths ${row.rebirths}  helper ${row.helper}`,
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
