#!/usr/bin/env python3
"""Economy model for Steal a Manhwa Pack (live version 27 and the BalanceConfig proposal).

Reads:
  - balance/BalanceConfig.lua (Current and Proposed values, one leaf per number)
  - devtools/extracted/ReplicatedStorage.CardData.luau (cards, packs, shape, odds)

World numbers are copied from the read-only place dump (Place1.rbxl version 27):
  Spawn (-188, 416), Plot1 pad (-200, 705), SafeZoneZ 380,
  pedestals and buried cards at Z 354 / 345 for zone 1, minus 200 per zone.
  Walk 16 studs/s, sprint x1.5 = 24 studs/s, carry slow 20% (minus 5% per Grip level).
  Pack restock 5 s, buried restock 15 s, pull 2.5 s, hatch 30 s, unit caps 12 shown / 200 saved.

Player policy ("Loop", used for both Current and Proposed so the comparison is fair):
  - Runs out from the plot, never waits: alternating one pedestal pack run and one buried card
    (hatch) run. Pack slot takes the lowest open zone with a pack below rank 5; hatch slot takes
    the highest open zone (the best buried odds the player can reach).
  - At each decision point (run done), in order:
      1. Rebirth when Speed >= RebirthSpeedRequired (the HUD invites it, so the player presses it).
      2. Buy the next treadmill level when affordable and Speed is below the rebirth requirement.
      3. Buy the next helper tier when affordable and payback (cost / new income) <= 300 s.
      4. Buy the next Shelf level when affordable and payback <= 180 s.
      5. Buy Grip / Luck / Treadmill upgrade levels when the cost is <= 10 s of income
         (Grip stops at 4 levels, Luck at 8, the others at MaxUpgradeLevel).
  - Trains on the treadmill only when the treadmill is maxed and Speed is below the next target
    (the only case where coins cannot buy Speed any more).
  - Travel is straight-line at sprint speed (24 studs/s, 19.2 while carrying); no guardian catches.

Run with:  python3 balance/economy_model.py            (tables on stdout, writes the .xlsx)
"""

from __future__ import annotations

import math
import random
import re
import statistics
import sys
from collections import defaultdict
from dataclasses import dataclass, field
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CONFIG_PATH = ROOT / "balance" / "BalanceConfig.lua"
CARDDATA_PATH = ROOT / "devtools" / "extracted" / "ReplicatedStorage.CardData.luau"
XLSX_PATH = ROOT / "balance" / "BALANCE.xlsx"

RARITIES = ["Common", "Rare", "Epic", "Legendary", "Mythic"]

# ===== World constants (Place1.rbxl, version 27) =====
PLOT = (-200.0, 705.0)  # Plot1 pad centre (solo player gets plot 1)
SPAWN = (-188.0, 416.0)
SAFE_Z = 380.0
PEDESTAL_X = -183.5
PEDESTAL_Z1 = 354.0
BURIED_X = -175.5
BURIED_Z1 = 345.0
ZONE_DZ = 200.0
SPRINT = 24.0  # WalkSpeed 16 * MovementMath.SprintMultiplier 1.5
CARRY_SLOW = 20.0  # GameConfig.CarrySlowPercent
SLOW_PER_GRIP = 5.0  # GameConfig.Upgrades.Grip.SlowReductionPerLevel
INTERACT = 0.5  # take / place / open click time

# ===== Policy constants =====
HELPER_PAYBACK_LIMIT = 300.0
SHELF_PAYBACK_LIMIT = 180.0
CHEAP_COST_SECONDS = 10.0
GRIP_MAX_USEFUL = 4
LUCK_MAX_USEFUL = 8

TRIALS = 40
HORIZON = 3600.0
DT = 0.25
CHECKPOINT_MINUTES = [1, 5, 10, 20, 30, 60]


# ---------------------------------------------------------------------------
# Lua table parser (only the subset used by BalanceConfig.lua)
# ---------------------------------------------------------------------------
def _tokenize_lua(text: str) -> list[tuple[str, object]]:
    tokens: list[tuple[str, object]] = []
    i, n = 0, len(text)
    while i < n:
        c = text[i]
        if c.isspace():
            i += 1
            continue
        if c == '"':
            j = i + 1
            buf = []
            while j < n and text[j] != '"':
                if text[j] == "\\":
                    j += 1
                buf.append(text[j])
                j += 1
            tokens.append(("str", "".join(buf)))
            i = j + 1
            continue
        if c.isdigit() or (c == "-" and i + 1 < n and (text[i + 1].isdigit() or text[i + 1] == ".")):
            m = re.match(r"-?\d+(?:\.\d+)?(?:[eE][+-]?\d+)?", text[i:])
            assert m is not None
            raw = m.group(0)
            val: object = float(raw)
            if val == int(val) and "." not in raw and "e" not in raw.lower():
                val = int(val)
            tokens.append(("num", val))
            i += m.end()
            continue
        if c.isalpha() or c == "_":
            m = re.match(r"[A-Za-z_][A-Za-z0-9_]*", text[i:])
            assert m is not None
            tokens.append(("id", m.group(0)))
            i += m.end()
            continue
        if c in "{}[]=,;":
            tokens.append((c, c))
            i += 1
            continue
        raise ValueError(f"unexpected character {c!r} in Lua config")
    return tokens


def parse_lua_table(text: str) -> dict:
    text = re.sub(r"--[^\n]*", "", text)
    match = re.search(r"(?:local BalanceConfig = |return )\{\s*\n", text)
    if match is None:
        raise ValueError("BalanceConfig table not found")
    table_start = text.index("{", match.start())
    tokens = _tokenize_lua(text[table_start:])
    pos = 0

    def expect(kind: str) -> None:
        nonlocal pos
        if tokens[pos][0] != kind:
            raise ValueError(f"expected {kind}, got {tokens[pos]}")
        pos += 1

    def parse_value() -> object:
        nonlocal pos
        kind, val = tokens[pos]
        if kind == "{":
            pos += 1
            arr: list[object] = []
            obj: dict[object, object] = {}
            is_obj = False
            while tokens[pos][0] != "}":
                if tokens[pos][0] == "[":
                    pos += 1
                    key = parse_value()
                    expect("]")
                    expect("=")
                    obj[key] = parse_value()  # type: ignore[index]
                    is_obj = True
                elif tokens[pos][0] == "id" and pos + 1 < len(tokens) and tokens[pos + 1][0] == "=":
                    key = tokens[pos][1]
                    pos += 2
                    obj[key] = parse_value()  # type: ignore[index]
                    is_obj = True
                else:
                    arr.append(parse_value())
                if tokens[pos][0] in ",;":
                    pos += 1
            pos += 1
            return obj if is_obj else arr
        if kind in ("str", "num"):
            pos += 1
            return val
        if kind == "id":
            pos += 1
            if val == "true":
                return True
            if val == "false":
                return False
            if val == "nil":
                return None
            raise ValueError(f"unknown identifier {val}")
        raise ValueError(f"unexpected token {tokens[pos]}")

    result = parse_value()
    assert isinstance(result, dict)
    return result


def is_leaf(node: object) -> bool:
    return isinstance(node, dict) and {"Current", "Proposed", "Reason"} <= set(node.keys())


def collect_leaves(node: object, path: tuple = ()) -> dict[tuple, dict]:
    leaves: dict[tuple, dict] = {}
    if is_leaf(node):
        leaves[path] = node  # type: ignore[assignment]
    elif isinstance(node, dict):
        for k, v in node.items():
            leaves.update(collect_leaves(v, path + (k,)))
    elif isinstance(node, list):
        for idx, v in enumerate(node, 1):
            leaves.update(collect_leaves(v, path + (idx,)))
    return leaves


def load_config(path: Path = CONFIG_PATH) -> dict[tuple, dict]:
    tree = parse_lua_table(path.read_text(encoding="utf-8"))
    return collect_leaves(tree)


# ---------------------------------------------------------------------------
# CardData parser (plain data from the exported Luau source)
# ---------------------------------------------------------------------------
def load_carddata(path: Path = CARDDATA_PATH) -> tuple[dict[str, str], list[dict]]:
    text = path.read_text(encoding="utf-8")
    card_re = re.compile(
        r'\{ id = "(p\d-\d+)", name = "([^"]+)", rarity = "(\w+)", income = ([\d.]+), genre = "([^"]+)" \}'
    )
    cards = {m.group(1): m.group(3) for m in card_re.finditer(text)}
    pack_re = re.compile(
        r'\{\s*id = "(p\d)",\s*name = "([^"]+)",\s*zone = (\d+),\s*cardCount = (\d+),\s*'
        r"shape = \{ ([^}]+) \},\s*odds = \{ ([^}]+) \},\s*\}",
        re.S,
    )

    def pairs(block: str) -> dict[str, float]:
        out = {}
        for part in block.split(","):
            if "=" in part:
                k, v = part.split("=", 1)
                out[k.strip()] = float(v.strip())
        return out

    packs = []
    for m in pack_re.finditer(text):
        packs.append(
            {
                "id": m.group(1),
                "name": m.group(2),
                "zone": int(m.group(3)),
                "cardCount": int(m.group(4)),
                "shape": pairs(m.group(5)),
                "odds": pairs(m.group(6)),
            }
        )
    if len(cards) != 55 or len(packs) != 6:
        raise ValueError(f"CardData parse failed: {len(cards)} cards, {len(packs)} packs")
    packs.sort(key=lambda p: p["zone"])
    for pack in packs:
        by_rarity: dict[str, list[str]] = defaultdict(list)
        for cid, rarity in cards.items():
            if cid.startswith(pack["id"] + "-"):
                by_rarity[rarity].append(cid)
        pack["by_rarity"] = by_rarity
        pack["card_ids"] = [cid for group in by_rarity.values() for cid in group]
    return cards, packs


# ---------------------------------------------------------------------------
# Parameters
# ---------------------------------------------------------------------------
@dataclass
class Params:
    which: str
    income: dict[str, float]
    rank_mult: list[float]
    max_card_rank: int
    max_upgrade_level: int
    treadmill: dict[str, float]
    zone_req: list[float]
    upgrades: dict[str, dict[str, float]]
    unit_hatch_value_per_income: float
    unit_sell_percent: float
    rebirth_speed: float
    rebirth_bonus: float
    helpers: list[dict]
    hatch: dict[str, float]

    def treadmill_cost(self, level: int) -> int | None:
        if level >= self.treadmill["MaxLevel"]:
            return None
        t = self.treadmill
        return int(t["CostBase"] + t["CostQuad"] * (level + 1) * (level + 1))

    def treadmill_gain(self, level: int) -> float:
        if level < 1:
            return 0.0
        lv = min(level, int(self.treadmill["MaxLevel"]))
        t = self.treadmill
        return t["GainQuad"] * lv * lv + t["GainLinear"] * lv + t["GainBase"]

    def upgrade_cost(self, name: str, level: int) -> int:
        u = self.upgrades[name]
        return int(math.floor(u["BaseCost"] * (u["CostGrowth"] ** level)))

    def rank_multiplier(self, rank: int) -> float:
        r = max(1, min(int(rank), self.max_card_rank))
        return self.rank_mult[min(r, len(self.rank_mult)) - 1]

    def sell_value(self, rarity: str) -> int:
        return int(math.floor(self.income[rarity] * self.unit_hatch_value_per_income * self.unit_sell_percent + 0.5))


def params_from_leaves(leaves: dict[tuple, dict], which: str) -> Params:
    key = "Current" if which == "current" else "Proposed"

    def get(*path: object) -> float:
        return leaves[tuple(path)][key]

    income = {r: get("CardIncome", r) for r in RARITIES}
    rank_mult = [get("RankMultipliers", i) for i in range(1, 6)]
    treadmill = {
        name: get("Treadmill", name)
        for name in [
            "MaxLevel",
            "CostBase",
            "CostQuad",
            "GainQuad",
            "GainLinear",
            "GainBase",
            "TrainSeconds",
            "TrainRateBase",
            "TrainRatePerUpgrade",
            "TrainRatePerLevel",
        ]
    }
    zone_req = [get("ZoneSpeedRequirements", i) for i in range(1, 7)]
    upgrades = {
        "Treadmill": {k: get("Upgrades", "Treadmill", k) for k in ["BaseCost", "CostGrowth"]},
        "Grip": {k: get("Upgrades", "Grip", k) for k in ["BaseCost", "CostGrowth", "SlowReductionPerLevel"]},
        "Luck": {
            k: get("Upgrades", "Luck", k) for k in ["BaseCost", "CostGrowth", "ChancePerLevel", "ChanceCap"]
        },
        "Shelf": {
            k: get("Upgrades", "Shelf", k) for k in ["BaseCost", "CostGrowth", "IncomeBonusPerLevel"]
        },
    }
    helpers = []
    for i in range(1, 4):
        helpers.append(
            {
                "Name": leaves[("Helpers", i, "Price")].get("Name") or "",
                "Price": get("Helpers", i, "Price"),
                "Income": get("Helpers", i, "Income"),
            }
        )
    names = ["Intern", "Editor", "Producer"]
    for i, name in enumerate(names):
        helpers[i]["Name"] = name
    hatch = {
        name: get("Hatch", name)
        for name in [
            "PullSeconds",
            "PullRange",
            "BuriedRestockSeconds",
            "IncubateSeconds",
            "RipStartSeconds",
            "WarnSeconds",
            "PackRestockSeconds",
            "UnitModelCap",
        ]
    }
    return Params(
        which=which,
        income=income,
        rank_mult=rank_mult,
        max_card_rank=int(get("MaxCardRank")),
        max_upgrade_level=int(get("MaxUpgradeLevel")),
        treadmill=treadmill,
        zone_req=zone_req,
        upgrades=upgrades,
        unit_hatch_value_per_income=get("UnitHatchValuePerIncome"),
        unit_sell_percent=get("UnitSellPercent"),
        rebirth_speed=get("RebirthSpeedRequired"),
        rebirth_bonus=get("RebirthIncomeBonus"),
        helpers=helpers,
        hatch=hatch,
    )


# ---------------------------------------------------------------------------
# World travel times
# ---------------------------------------------------------------------------
def _dist(a: tuple[float, float], b: tuple[float, float]) -> float:
    return math.hypot(a[0] - b[0], a[1] - b[1])


def carry_speed(p: Params, grip_level: int) -> float:
    slow = max(0.0, CARRY_SLOW - p.upgrades["Grip"]["SlowReductionPerLevel"] * grip_level)
    return SPRINT * (1.0 - slow / 100.0)


def pack_run_time(p: Params, zone: int, grip: int, from_spawn: bool = False) -> float:
    ped = (PEDESTAL_X, PEDESTAL_Z1 - ZONE_DZ * (zone - 1))
    start = SPAWN if from_spawn else PLOT
    outbound = _dist(start, ped) / SPRINT
    carry = (SAFE_Z - ped[1]) / carry_speed(p, grip)
    home = _dist((PEDESTAL_X, SAFE_Z), PLOT) / SPRINT
    return outbound + carry + home + INTERACT


def hatch_run_time(p: Params, zone: int, grip: int, from_spawn: bool = False) -> float:
    card = (BURIED_X, BURIED_Z1 - ZONE_DZ * (zone - 1))
    start = SPAWN if from_spawn else PLOT
    outbound = _dist(start, card) / SPRINT
    pull = p.hatch["PullSeconds"]
    carry = (SAFE_Z - card[1]) / carry_speed(p, grip)
    home = _dist((BURIED_X, SAFE_Z), PLOT) / SPRINT
    return outbound + pull + carry + home + INTERACT


# ---------------------------------------------------------------------------
# Simulation
# ---------------------------------------------------------------------------
@dataclass
class Trial:
    checkpoints: dict[int, dict] = field(default_factory=dict)
    coins_by_minute: list[float] = field(default_factory=list)
    income_by_minute: list[float] = field(default_factory=list)
    speed_by_minute: list[float] = field(default_factory=list)
    units_by_minute: list[int] = field(default_factory=list)
    zone_by_minute: list[int] = field(default_factory=list)
    times: dict[str, float | None] = field(default_factory=dict)
    rebirth_times: list[float] = field(default_factory=list)
    gate_times: dict[int, float | None] = field(default_factory=dict)
    zone_run_times: dict[int, float | None] = field(default_factory=dict)
    purchases: list[tuple[float, str, float]] = field(default_factory=list)


class Sim:
    def __init__(self, p: Params, cards: dict[str, str], packs: list[dict], seed: int, profile: str):
        self.p = p
        self.cards = cards
        self.packs = packs
        self.rng = random.Random(seed)
        self.profile = profile  # "loop", "pack_only", "hatch_only"
        self.rebirth_policy = "immediate"  # or "after_packs"
        self.hatch_zone_policy = "highest"  # "highest" = best open zone, "same" = the pack slot's zone
        self.t = 0.0
        self.coins = 0.0
        self.speed = 0.0
        self.copies: dict[str, int] = defaultdict(int)
        self.units: list[dict] = []
        self.upgrades = {"Treadmill": 0, "Grip": 0, "Luck": 0, "Shelf": 0}
        self.treadmill_level = 0
        self.helper_tier = 0
        self.rebirths = 0
        self.packs_opened = 0
        self.packs_by_zone = {z: 0 for z in range(1, 7)}
        self.hatches = 0
        self.slot = "pack"
        self.task: dict | None = None
        self.pending_units: list[tuple[float, str]] = []
        self.first_run = True
        self.out = Trial()
        self.out.coins_by_minute = [0.0] * 60
        self.out.income_by_minute = [0.0] * 60
        self.out.speed_by_minute = [0.0] * 60
        self.out.units_by_minute = [0] * 60
        self.out.zone_by_minute = [1] * 60
        self.minute_coins = 0.0
        self.minute_peak_speed = 0.0
        self.minute_peak_zone = 1
        self.next_minute = 1
        self.times: dict[str, float | None] = {}
        self.gate_times: dict[int, float | None] = {z: None for z in range(2, 7)}
        self.zone_run_times: dict[int, float | None] = {z: None for z in range(1, 7)}
        self.rebirth_times: list[float] = []
        self.purchases: list[tuple[float, str, float]] = []
        self.unit_cap_reached = False

    # ----- derived numbers -----
    def card_base_income(self) -> float:
        tot = 0.0
        for cid, c in self.copies.items():
            if c > 0:
                total_rank = min(self.p.max_card_rank, c)
                tot += self.p.income[self.cards[cid]] * self.p.rank_multiplier(total_rank)
        return tot

    def unit_base_income(self) -> float:
        return sum(self.p.income[self.cards[u["cardId"]]] * self.p.rank_multiplier(u["rank"]) for u in self.units)

    def rebirth_mult(self) -> float:
        return 1.0 + self.p.rebirth_bonus * self.rebirths

    def shelf_mult(self) -> float:
        return 1.0 + self.p.upgrades["Shelf"]["IncomeBonusPerLevel"] * self.upgrades["Shelf"]

    def helper_income(self) -> float:
        return self.p.helpers[self.helper_tier - 1]["Income"] if self.helper_tier > 0 else 0.0

    def income(self) -> float:
        card = self.card_base_income() * self.shelf_mult()
        unit = self.unit_base_income()
        return (card + unit) * self.rebirth_mult() + self.helper_income()

    def train_rate(self) -> float:
        t = self.p.treadmill
        return (
            t["TrainRateBase"]
            + t["TrainRatePerUpgrade"] * self.upgrades["Treadmill"]
            + t["TrainRatePerLevel"] * self.treadmill_level
        )

    def unlocked_zone(self) -> int:
        z = 1
        for i, req in enumerate(self.p.zone_req):
            if self.speed + 1e-9 >= req:
                z = i + 1
        return z

    def next_target(self) -> float:
        for req in self.p.zone_req:
            if self.speed + 1e-9 < req:
                return req
        return self.p.rebirth_speed

    # ----- events -----
    def record(self, name: str) -> None:
        if self.times.get(name) is None:
            self.times[name] = self.t

    def do_rebirth(self) -> None:
        self.speed = 0.0
        self.coins = 0.0
        for name in self.upgrades:
            self.upgrades[name] = 0
        self.rebirths += 1
        self.rebirth_times.append(self.t)
        self.record("first_rebirth")
        self.purchases.append((self.t, "Rebirth", 0.0))

    def check_gates(self) -> None:
        for z in range(2, 7):
            req = self.p.zone_req[z - 1]
            if self.gate_times[z] is None and self.speed + 1e-9 >= req:
                self.gate_times[z] = self.t
                self.record(f"gate_{z}")

    def buy_treadmill(self) -> bool:
        cost = self.p.treadmill_cost(self.treadmill_level)
        if cost is None or self.coins < cost or self.speed >= self.p.rebirth_speed:
            return False
        self.coins -= cost
        self.treadmill_level += 1
        gain = self.p.treadmill_gain(self.treadmill_level)
        self.speed += gain
        self.check_gates()
        self.purchases.append((self.t, f"Treadmill level {self.treadmill_level}", float(cost)))
        self.record("first_treadmill")
        if self.treadmill_level == 3:
            self.record("treadmill_3")
        return True

    def buy_helper(self) -> bool:
        nxt = self.helper_tier + 1
        if nxt > len(self.p.helpers):
            return False
        cur_price = self.p.helpers[self.helper_tier - 1]["Price"] if self.helper_tier > 0 else 0.0
        cur_income = self.p.helpers[self.helper_tier - 1]["Income"] if self.helper_tier > 0 else 0.0
        cost = self.p.helpers[nxt - 1]["Price"] - cur_price
        gain = self.p.helpers[nxt - 1]["Income"] - cur_income
        if self.coins < cost or gain <= 0 or cost / gain > HELPER_PAYBACK_LIMIT:
            return False
        self.coins -= cost
        self.helper_tier = nxt
        name = self.p.helpers[nxt - 1]["Name"]
        self.purchases.append((self.t, f"Helper {name}", float(cost)))
        self.record("first_helper")
        if name == "Editor":
            self.record("first_editor")
        if name == "Producer":
            self.record("first_producer")
        return True

    def buy_shelf(self) -> bool:
        level = self.upgrades["Shelf"]
        if level >= self.p.max_upgrade_level:
            return False
        cost = self.p.upgrade_cost("Shelf", level)
        if self.coins < cost:
            return False
        base = (self.card_base_income() + self.unit_base_income()) * self.rebirth_mult()
        gain = self.p.upgrades["Shelf"]["IncomeBonusPerLevel"] * base
        if gain <= 0 or cost / gain > SHELF_PAYBACK_LIMIT:
            return False
        self.coins -= cost
        self.upgrades["Shelf"] = level + 1
        self.purchases.append((self.t, f"Shelf level {level + 1}", float(cost)))
        self.record("first_shelf")
        if level + 1 == 5:
            self.record("shelf_5")
        return True

    def buy_cheap_upgrades(self) -> bool:
        inc = self.income()
        if inc <= 0:
            return False
        limit = CHEAP_COST_SECONDS * inc
        # Treadmill upgrade (training rate)
        level = self.upgrades["Treadmill"]
        if level < self.p.max_upgrade_level:
            cost = self.p.upgrade_cost("Treadmill", level)
            if self.coins >= cost and cost <= limit:
                self.coins -= cost
                self.upgrades["Treadmill"] = level + 1
                self.purchases.append((self.t, f"Treadmill upgrade {level + 1}", float(cost)))
                self.record("first_upgrade")
                return True
        # Grip
        level = self.upgrades["Grip"]
        if level < GRIP_MAX_USEFUL:
            cost = self.p.upgrade_cost("Grip", level)
            if self.coins >= cost and cost <= limit * 0.5:
                self.coins -= cost
                self.upgrades["Grip"] = level + 1
                self.purchases.append((self.t, f"Grip level {level + 1}", float(cost)))
                self.record("first_upgrade")
                return True
        # Luck
        level = self.upgrades["Luck"]
        if level < LUCK_MAX_USEFUL:
            cost = self.p.upgrade_cost("Luck", level)
            if self.coins >= cost and cost <= limit:
                self.coins -= cost
                self.upgrades["Luck"] = level + 1
                self.purchases.append((self.t, f"Luck level {level + 1}", float(cost)))
                self.record("first_upgrade")
                return True
        return False

    def buy_something(self) -> bool:
        if self.buy_treadmill():
            return True
        if self.buy_helper():
            return True
        if self.buy_shelf():
            return True
        if self.buy_cheap_upgrades():
            return True
        return False

    def open_pack(self, zone: int) -> None:
        pack = self.packs[zone - 1]
        luck_pct = min(
            self.p.upgrades["Luck"]["ChanceCap"],
            self.p.upgrades["Luck"]["ChancePerLevel"] * self.upgrades["Luck"],
        )
        luck = luck_pct / 100.0
        order = RARITIES
        for rarity in order:
            count = int(pack["shape"].get(rarity, 0))
            for _ in range(count):
                rolled = rarity
                if luck > 0 and self.rng.random() < luck:
                    idx = order.index(rarity)
                    for nxt in order[idx + 1 :]:
                        if len(pack["by_rarity"].get(nxt, [])) > 0:
                            rolled = nxt
                            break
                pool = pack["by_rarity"].get(rolled) or pack["card_ids"]
                cid = self.rng.choice(pool)
                self.copies[cid] += 1
        self.packs_opened += 1
        self.packs_by_zone[zone] += 1
        if self.packs_by_zone[zone] == 1:
            self.record(f"pack_zone_{zone}")
        pack = self.packs[zone - 1]
        if all(self.copies[cid] >= self.p.max_card_rank for cid in pack["card_ids"]):
            self.record(f"pack_max_zone_{zone}")
        if self.packs_opened == 1:
            self.record("first_pack")

    def pull_card(self, zone: int) -> str:
        pack = self.packs[zone - 1]
        roll = self.rng.random()
        total = sum(pack["odds"].get(r, 0.0) for r in RARITIES)
        target = roll * total
        acc = 0.0
        rarity = RARITIES[0]
        for r in RARITIES:
            w = pack["odds"].get(r, 0.0)
            if w > 0:
                acc += w
                if target < acc:
                    rarity = r
                    break
        pool = pack["by_rarity"].get(rarity) or pack["card_ids"]
        return self.rng.choice(pool)

    def add_unit(self, card_id: str) -> None:
        max_rank = 0
        for u in self.units:
            if u["cardId"] == card_id:
                max_rank = max(max_rank, u["rank"])
        rank = 1 if max_rank < 1 else min(self.p.max_card_rank, max_rank + 1)
        if max_rank >= 1:
            for u in self.units:
                if u["cardId"] == card_id:
                    u["rank"] = rank
        if len(self.units) < 200:
            self.units.append({"cardId": card_id, "rank": rank})
        self.hatches += 1
        if self.hatches == 1:
            self.record("first_hatch_done")
        if self.hatches <= 12:
            self.record(f"unit_{self.hatches}")
        if self.hatches == 12:
            self.record("twelve_units")

    def unlocked_gate_target(self) -> int:
        return self.unlocked_zone()

    def best_pack_zone(self) -> int | None:
        for z in range(1, self.unlocked_zone() + 1):
            pack = self.packs[z - 1]
            for cid in pack["card_ids"]:
                if self.copies[cid] < self.p.max_card_rank:
                    return z
        return None

    def start_run(self, zone: int) -> None:
        kind = "pack" if self.slot == "pack" else "hatch"
        self.slot = "hatch" if kind == "pack" else "pack"
        grip = self.upgrades["Grip"]
        if kind == "pack":
            dur = pack_run_time(self.p, zone, grip, from_spawn=self.first_run)
        else:
            dur = hatch_run_time(self.p, zone, grip, from_spawn=self.first_run)
        self.first_run = False
        self.task = {"kind": kind, "zone": zone, "end": self.t + dur}
        if self.zone_run_times[zone] is None:
            self.zone_run_times[zone] = self.t
            self.record(f"zone_run_{zone}")

    def decide(self) -> None:
        """Pick purchases and the next activity at a decision point."""
        while True:
            if self.speed + 1e-9 >= self.p.rebirth_speed and self.can_rebirth():
                self.do_rebirth()
                continue
            if self.buy_something():
                continue
            break
        if self.first_run:
            self.slot = "pack"
            self.start_run(1)
            return
        # Treadmill maxed and Speed below the next target: the only way forward is to train.
        if self.p.treadmill_cost(self.treadmill_level) is None and self.speed + 1e-9 < self.next_target():
            rate = self.train_rate()
            if rate > 0:
                self.task = {
                    "kind": "train",
                    "target": self.next_target(),
                    "end": self.t + (self.next_target() - self.speed) / rate,
                }
                self.record("first_train")
                return
        if self.profile == "hatch_only":
            self.slot = "hatch"
            self.start_run(self.unlocked_zone())
            return
        if self.profile == "pack_only":
            zone = self.best_pack_zone()
            self.slot = "pack"
            if zone is None:
                self.task = None  # nothing left to do
                return
            self.start_run(zone)
            return
        # Alternate pack (lowest open zone with a pack below rank 5) and hatch.
        if self.slot == "pack":
            zone = self.best_pack_zone()
            if zone is not None:
                self.start_run(zone)
                return
            # Pack side is maxed in every open zone: hatch instead and keep the pack slot next time.
            self.slot = "pack"
            self.start_run(self.hatch_zone())
            return
        self.start_run(self.hatch_zone())

    def hatch_zone(self) -> int:
        if self.hatch_zone_policy == "highest":
            return self.unlocked_zone()
        zone = self.best_pack_zone()
        return zone if zone is not None else self.unlocked_zone()

    def can_rebirth(self) -> bool:
        if self.profile == "pack_only":
            return False
        if self.rebirth_policy == "immediate":
            return True
        return self.best_pack_zone() is None

    def step(self, dt: float) -> None:
        self.t += dt
        inc = self.income()
        earned = inc * dt
        self.coins += earned
        self.minute_coins += earned
        # Speed training (only when the treadmill is maxed and Speed is below the next target)
        if self.task and self.task["kind"] == "train":
            self.speed += self.train_rate() * dt
            self.check_gates()
            if self.speed + 1e-9 >= self.task["target"]:
                self.speed = self.task["target"]
                self.task = None
        # Hatch completions
        if self.pending_units and self.pending_units[0][0] <= self.t:
            due = [c for (when, c) in self.pending_units if when <= self.t]
            self.pending_units = [(when, c) for (when, c) in self.pending_units if when > self.t]
            for cid in due:
                self.add_unit(cid)
        # Gate crossings (first time Speed reaches each threshold)
        for z in range(2, 7):
            req = self.p.zone_req[z - 1]
            if self.gate_times[z] is None and self.speed + 1e-9 >= req:
                self.gate_times[z] = self.t
                self.record(f"gate_{z}")
        # Task end
        if self.task and self.t + 1e-9 >= self.task["end"]:
            kind = self.task["kind"]
            zone = self.task.get("zone", 1)
            self.task = None
            if kind == "pack":
                self.open_pack(zone)
            elif kind == "hatch":
                cid = self.pull_card(zone)
                if self.times.get("first_hatch_placed") is None:
                    self.times["first_hatch_placed"] = self.t
                self.pending_units.append((self.t + self.p.hatch["IncubateSeconds"], cid))
            self.decide()
        elif self.task is None and not self.first_run:
            self.decide()
        # Peak Speed and highest open zone seen during this minute (a rebirth resets Speed to 0).
        if self.speed > self.minute_peak_speed:
            self.minute_peak_speed = self.speed
        z = self.unlocked_zone()
        if z > self.minute_peak_zone:
            self.minute_peak_zone = z

    def snapshot(self) -> dict:
        return {
            "coins": self.coins,
            "income": self.income(),
            "speed": self.minute_peak_speed,
            "zone": self.minute_peak_zone,
            "treadmill": self.treadmill_level,
            "rebirths": self.rebirths,
            "units": len(self.units),
            "shelf": self.upgrades["Shelf"],
            "luck": self.upgrades["Luck"],
            "grip": self.upgrades["Grip"],
            "treadmill_upgrade": self.upgrades["Treadmill"],
            "helper": self.p.helpers[self.helper_tier - 1]["Name"] if self.helper_tier > 0 else "-",
            "packs": self.packs_opened,
            "hatches": self.hatches,
            "multiplier": self.rebirth_mult(),
            "card_income": self.card_base_income() * self.shelf_mult() * self.rebirth_mult(),
            "unit_income": self.unit_base_income() * self.rebirth_mult(),
            "helper_income": self.helper_income(),
        }

    def run(self, horizon: float = HORIZON) -> Trial:
        self.decide()
        steps = int(round(horizon / DT))
        for _ in range(steps):
            self.step(DT)
            if self.t + 1e-9 >= self.next_minute * 60.0 and self.next_minute <= 60:
                m = self.next_minute
                self.out.coins_by_minute[m - 1] = self.minute_coins
                self.out.income_by_minute[m - 1] = self.income()
                self.out.speed_by_minute[m - 1] = self.minute_peak_speed
                self.out.units_by_minute[m - 1] = len(self.units)
                self.out.zone_by_minute[m - 1] = self.minute_peak_zone
                self.minute_coins = 0.0
                self.minute_peak_speed = self.speed
                self.minute_peak_zone = self.unlocked_zone()
                if m * 60 in [c * 60 for c in CHECKPOINT_MINUTES]:
                    snap = self.snapshot()
                    snap["coins_last_min"] = self.out.coins_by_minute[m - 1]
                    snap["minute"] = m
                    self.out.checkpoints[m] = snap
                self.next_minute += 1
        self.out.times = dict(self.times)
        self.out.times["first_hatch_placed"] = self.times.get("first_hatch_placed")
        self.out.rebirth_times = list(self.rebirth_times)
        self.out.gate_times = dict(self.gate_times)
        self.out.zone_run_times = dict(self.zone_run_times)
        self.out.purchases = list(self.purchases)
        # First big upgrade: first Editor helper, Shelf level 5, or Producer helper.
        big = [self.times[k] for k in ("first_editor", "shelf_5", "first_producer") if self.times.get(k) is not None]
        self.out.times["first_big_upgrade"] = min(big) if big else None
        return self.out


# ---------------------------------------------------------------------------
# Aggregation and reports
# ---------------------------------------------------------------------------
def median_time(trials: list[Trial], getter) -> float | None:
    vals = [getter(tr) for tr in trials]
    vals = [v for v in vals if v is not None]
    if not vals:
        return None
    return statistics.median(vals)


def pct_time(trials: list[Trial], getter, q: float) -> float | None:
    vals = sorted(v for v in (getter(tr) for tr in trials) if v is not None)
    if not vals:
        return None
    idx = min(len(vals) - 1, max(0, int(round(q * (len(vals) - 1)))))
    return vals[idx]


def fmt_time(sec: float | None) -> str:
    if sec is None:
        return "not reached"
    sec = float(sec)
    m = int(sec // 60)
    s = int(round(sec - m * 60))
    if s == 60:
        m += 1
        s = 0
    return f"{m}:{s:02d}"


def fmt_num(x: float) -> str:
    if x >= 1000:
        return f"{x:,.0f}"
    if x >= 100:
        return f"{x:.0f}"
    if x >= 10:
        return f"{x:.1f}"
    return f"{x:.2f}"


def run_scenario(p: Params, cards: dict[str, str], packs: list[dict], profile: str, trials: int = TRIALS):
    out = []
    for seed in range(1, trials + 1):
        sim = Sim(p, cards, packs, seed, profile)
        out.append(sim.run())
    return out


def aggregate_checkpoints(trials: list[Trial]) -> dict[int, dict]:
    res: dict[int, dict] = {}
    for minute in CHECKPOINT_MINUTES:
        keys = trials[0].checkpoints[minute].keys()
        agg = {}
        for k in keys:
            vals = [tr.checkpoints[minute][k] for tr in trials]
            if isinstance(vals[0], (int, float)):
                agg[k] = statistics.mean(vals)
            else:
                agg[k] = vals[0]
        res[minute] = agg
    return res


def aggregate_series(trials: list[Trial], attr: str) -> list[float]:
    return [statistics.mean(tr.__dict__[attr][i] for tr in trials) for i in range(60)]


def build_report(cfg: dict[tuple, dict], cards: dict[str, str], packs: list[dict]) -> dict:
    cur = params_from_leaves(cfg, "current")
    prop = params_from_leaves(cfg, "proposed")
    report: dict = {"params": {"current": cur, "proposed": prop}}
    for which, p in (("current", cur), ("proposed", prop)):
        trials = run_scenario(p, cards, packs, "loop")
        report[which] = {
            "trials": trials,
            "checkpoints": aggregate_checkpoints(trials),
            "coins_by_minute": aggregate_series(trials, "coins_by_minute"),
            "income_by_minute": aggregate_series(trials, "income_by_minute"),
            "speed_by_minute": aggregate_series(trials, "speed_by_minute"),
            "units_by_minute": aggregate_series(trials, "units_by_minute"),
            "zone_by_minute": aggregate_series(trials, "zone_by_minute"),
            "gates": {
                z: median_time(trials, lambda tr, z=z: tr.gate_times[z]) for z in range(2, 7)
            },
            "gate_p10": {z: pct_time(trials, lambda tr, z=z: tr.gate_times[z], 0.10) for z in range(2, 7)},
            "gate_p90": {z: pct_time(trials, lambda tr, z=z: tr.gate_times[z], 0.90) for z in range(2, 7)},
            "zone_runs": {
                z: median_time(trials, lambda tr, z=z: tr.zone_run_times[z]) for z in range(1, 7)
            },
            "milestones": {},
        }
        for key in [
            "first_pack",
            "first_treadmill",
            "first_upgrade",
            "first_helper",
            "first_shelf",
            "first_editor",
            "first_producer",
            "first_big_upgrade",
            "shelf_5",
            "first_train",
            "first_hatch_placed",
            "first_hatch_done",
            "twelve_units",
            "first_rebirth",
            "gate_2",
            "gate_3",
            "gate_4",
            "gate_5",
            "gate_6",
            "zone_run_6",
            "pack_zone_1",
            "pack_zone_2",
            "pack_zone_3",
            "pack_zone_4",
            "pack_zone_5",
            "pack_zone_6",
            "pack_max_zone_1",
            "pack_max_zone_2",
            "pack_max_zone_3",
            "pack_max_zone_4",
            "pack_max_zone_5",
            "pack_max_zone_6",
        ]:
            report[which]["milestones"][key] = median_time(trials, lambda tr, key=key: tr.times.get(key))
        report[which]["rebirth_count_60"] = statistics.mean(len(tr.rebirth_times) for tr in trials)
        report[which]["rebirth2"] = median_time(
            trials, lambda tr: tr.rebirth_times[1] if len(tr.rebirth_times) > 1 else None
        )
    # Diagnostics: pack-only and hatch-only in the current economy, and pure training times.
    for which, p in (("current", cur), ("proposed", prop)):
        po = run_scenario(p, cards, packs, "pack_only", trials=10)
        ho = run_scenario(p, cards, packs, "hatch_only", trials=10)
        report[which]["pack_only"] = {
            "gate_6": median_time(po, lambda tr: tr.gate_times[6]),
            "income_60": statistics.mean(tr.checkpoints[60]["income"] for tr in po),
            "units_60": statistics.mean(tr.checkpoints[60]["units"] for tr in po),
        }
        report[which]["hatch_only"] = {
            "gate_6": median_time(ho, lambda tr: tr.gate_times[6]),
            "income_60": statistics.mean(tr.checkpoints[60]["income"] for tr in ho),
            "units_60": statistics.mean(tr.checkpoints[60]["units"] for tr in ho),
            "twelve_units": median_time(ho, lambda tr: tr.times.get("twelve_units")),
        }
        rate0 = p.treadmill["TrainRateBase"]
        report[which]["train_only_gates"] = {
            z: p.zone_req[z - 1] / rate0 if rate0 > 0 else None for z in range(2, 7)
        }
        t = p.treadmill
        report[which]["train_only_rebirth_L0"] = p.rebirth_speed / rate0 if rate0 > 0 else None
        rate10 = t["TrainRateBase"] + t["TrainRatePerLevel"] * 10
        report[which]["train_only_rebirth_L10"] = p.rebirth_speed / rate10 if rate10 > 0 else None
        rate25 = t["TrainRateBase"] + t["TrainRatePerLevel"] * t["MaxLevel"]
        report[which]["train_only_rebirth_L25"] = p.rebirth_speed / rate25 if rate25 > 0 else None
    return report


def print_report(report: dict) -> None:
    for which, title in (("current", "CURRENT (live version 27)"), ("proposed", "PROPOSED (BalanceConfig)")):
        r = report[which]
        print(f"\n=== {title} ===")
        print("Checkpoints (mean over trials):")
        hdr = f"{'min':>4} {'coins':>9} {'coins/min':>10} {'income/s':>10} {'speed':>7} {'zone':>4} {'tmil':>4} {'reb':>4} {'units':>5} {'shelf':>5} {'helper':>8} {'mult':>5}"
        print(hdr)
        for m in CHECKPOINT_MINUTES:
            c = r["checkpoints"][m]
            print(
                f"{m:>4} {fmt_num(c['coins']):>9} {fmt_num(c['coins_last_min']):>10} {fmt_num(c['income']):>10} "
                f"{fmt_num(c['speed']):>7} {c['zone']:>4} {c['treadmill']:>4} {c['rebirths']:>4.0f} {c['units']:>5.1f} "
                f"{c['shelf']:>5.1f} {c['helper']:>8} {c['multiplier']:>5.2f}"
            )
        print("Milestones (median time):")
        for key, val in r["milestones"].items():
            if key.startswith("gate_") or key.startswith("zone_run") or key.startswith("pack_"):
                continue
            print(f"  {key:<20} {fmt_time(val)}")
        print("Pack zones (first pack / zone maxed = every card rank 5):")
        for z in range(1, 7):
            print(f"  Zone {z}: {fmt_time(r['milestones'].get(f'pack_zone_{z}'))} / {fmt_time(r['milestones'].get(f'pack_max_zone_{z}'))}")
        print("Gates (Speed threshold first reached):")
        for z in range(2, 7):
            p10 = fmt_time(r["gate_p10"][z])
            p90 = fmt_time(r["gate_p90"][z])
            print(
                f"  Zone {z} ({report['params'][which].zone_req[z - 1]:.0f} Speed): {fmt_time(r['gates'][z])}  (p10 {p10}, p90 {p90})  first run in zone: {fmt_time(r['zone_runs'][z])}"
            )
        print(f"  Rebirths in 60 min: {r['rebirth_count_60']:.2f} (2nd rebirth at {fmt_time(r['rebirth2'])})")
        print(
            f"  Pack-only: gate 6 {fmt_time(r['pack_only']['gate_6'])}, income@60 {fmt_num(r['pack_only']['income_60'])}, units@60 {r['pack_only']['units_60']:.1f}"
        )
        print(
            f"  Hatch-only: gate 6 {fmt_time(r['hatch_only']['gate_6'])}, income@60 {fmt_num(r['hatch_only']['income_60'])}, units@60 {r['hatch_only']['units_60']:.1f}, 12 units {fmt_time(r['hatch_only']['twelve_units'])}"
        )
        tr = r["train_only_gates"]
        print("  Pure training to each gate (level 0, no coins): " + ", ".join(f"z{z} {fmt_time(tr[z])}" for z in range(2, 7)))
        print(
            f"  Pure training to rebirth: L0 {fmt_time(r['train_only_rebirth_L0'])}, "
            f"L10 {fmt_time(r['train_only_rebirth_L10'])}, L25 {fmt_time(r['train_only_rebirth_L25'])}"
        )


def main() -> int:
    cfg = load_config()
    cards, packs = load_carddata()
    report = build_report(cfg, cards, packs)
    print_report(report)
    if "--no-xlsx" not in sys.argv:
        try:
            write_xlsx(cfg, report)
            print(f"\nWrote {XLSX_PATH.relative_to(ROOT)}")
        except ImportError:
            print("\nopenpyxl not installed: skipped BALANCE.xlsx")
    return 0


def write_xlsx(cfg: dict[tuple, dict], report: dict) -> None:
    from openpyxl import Workbook
    from openpyxl.styles import Alignment, Font, PatternFill

    openpyxl = __import__("openpyxl")
    wb = Workbook()
    bold = Font(bold=True)
    head_fill = PatternFill("solid", fgColor="DDEBF7")
    wrap = Alignment(wrap_text=True, vertical="top")

    def style_header(ws, row: int, ncols: int) -> None:
        for c in range(1, ncols + 1):
            cell = ws.cell(row=row, column=c)
            cell.font = bold
            cell.fill = head_fill
            cell.alignment = wrap

    def set_widths(ws, widths: list[int]) -> None:
        for i, w in enumerate(widths, 1):
            ws.column_dimensions[openpyxl.utils.get_column_letter(i)].width = w

    # --- README sheet ---
    ws = wb.active
    ws.title = "README"
    lines = [
        ["Steal a Manhwa Pack - balance sheet and tuning proposal"],
        ["Live place: version 27 (repo main 9df37e7). Model: balance/economy_model.py."],
        ["Config: balance/BalanceConfig.lua (Current, Proposed, Reason per field)."],
        ["Doc: balance/BALANCE.md."],
        [],
        ["Sheets"],
        ["Checkpoints: key state at 1, 5, 10, 20, 30 and 60 minutes, mean of 40 trials, Current vs Proposed."],
        ["PerMinute: minute-by-minute coins, income, peak Speed, highest open zone, units and rebirths."],
        ["Gates: time to each Speed gate, first hatch, first big upgrade, 12 units, first rebirth, Mythic zone."],
        ["Changes: every tuned number with Current, Proposed and Reason."],
        ["Problems: where the current curve is off, with evidence."],
        ["WatchList: the 10 numbers a playtest should watch."],
        [],
        ["Model policy (same for Current and Proposed)"],
        ["Solo player on Plot 1, starts at spawn with 0 coins, 0 cards, 0 units, 0 Speed."],
        ["Alternates one pedestal pack run and one buried card (hatch) run, never waits."],
        ["Pack slot: lowest open zone with a pack below rank 5. Hatch slot: highest open zone."],
        ["A pack keeps paying until every card in the zone is rank 5; Luck procs can divert cards and add packs."],
        ["Buys: rebirth as soon as Speed allows; next treadmill level when affordable; helper when payback <= 300 s;"],
        ["Shelf when payback <= 180 s; Grip/Luck/Treadmill upgrade when cost <= 10 s of income."],
        ["Trains only when the treadmill is maxed and Speed is below the next target."],
        ["Travel is straight-line at sprint speed (24 studs/s, 19.2 while carrying) from place positions; no guardian catches."],
        ["Checkpoint Speed and zone are the peak values seen during that minute (a rebirth resets Speed to 0)."],
    ]
    for row in lines:
        ws.append(row)
    ws["A1"].font = Font(bold=True, size=14)
    ws["A6"].font = bold
    ws["A13"].font = bold
    set_widths(ws, [120])

    # --- Checkpoints ---
    ws = wb.create_sheet("Checkpoints")
    cols = [
        ("Scenario", 10),
        ("Minute", 8),
        ("Coins", 11),
        ("Coins in last minute", 12),
        ("Income/s", 11),
        ("Peak Speed (min)", 9),
        ("Highest zone open (min)", 8),
        ("Treadmill level", 9),
        ("Rebirths", 9),
        ("Multiplier", 9),
        ("Units", 8),
        ("Shelf level", 8),
        ("Helper", 10),
        ("Packs opened", 9),
        ("Hatches", 8),
        ("Card income/s", 11),
        ("Unit income/s", 11),
        ("Helper income/s", 11),
    ]
    ws.append([c[0] for c in cols])
    style_header(ws, 1, len(cols))
    for which in ("current", "proposed"):
        for m in CHECKPOINT_MINUTES:
            c = report[which]["checkpoints"][m]
            ws.append(
                [
                    which.title(),
                    m,
                    round(c["coins"], 1),
                    round(c["coins_last_min"], 1),
                    round(c["income"], 2),
                    round(c["speed"], 1),
                    int(c["zone"]),
                    round(c["treadmill"], 1),
                    round(c["rebirths"], 2),
                    round(c["multiplier"], 3),
                    round(c["units"], 2),
                    round(c["shelf"], 2),
                    c["helper"],
                    round(c["packs"], 2),
                    round(c["hatches"], 2),
                    round(c["card_income"], 2),
                    round(c["unit_income"], 2),
                    round(c["helper_income"], 2),
                ]
            )
    set_widths(ws, [c[1] for c in cols])
    ws.freeze_panes = "A2"

    # --- Gates ---
    ws = wb.create_sheet("Gates")
    ws.append(["Milestone", "Target (genre fit)", "Current", "Proposed", "Current p10", "Current p90", "Proposed p10", "Proposed p90"])
    style_header(ws, 1, 8)
    gate_rows = [
        ("First pack opened", "0:15 - 0:30", "first_pack"),
        ("First helper (Intern)", "0:30 - 2:00", "first_helper"),
        ("First Shelf level", "0:30 - 2:00", "first_shelf"),
        ("First hatch placed", "0:30 - 1:30", "first_hatch_placed"),
        ("First hatch done (unit 1)", "under 3:00", "first_hatch_done"),
        ("First treadmill level", "2:00 - 4:00", "first_treadmill"),
        ("Zone 2 gate (100 Speed)", "6:00 - 9:00", "gate_2"),
        ("First big upgrade (Editor/Shelf 5)", "8:00 - 12:00", "first_big_upgrade"),
        ("Zone 3 gate (200 Speed)", "10:00 - 13:00", "gate_3"),
        ("Zone 4 gate (300 Speed)", "13:00 - 16:00", "gate_4"),
        ("12 units in plot", "14:00 - 20:00", "twelve_units"),
        ("First Producer helper", "15:00 - 20:00", "first_producer"),
        ("Zone 5 gate (400 Speed)", "17:00 - 21:00", "gate_5"),
        ("Zone 6 gate = Mythic zone (500 Speed)", "19:00 - 24:00", "gate_6"),
        ("First run inside zone 6", "20:00 - 25:00", "zone_run_6"),
        ("First rebirth", "30:00 - 40:00 (inside 1 hour)", "first_rebirth"),
        ("Second rebirth", "50:00 - 60:00", "rebirth2"),
    ]
    for label, target, key in gate_rows:
        if key == "rebirth2":
            cval = report["current"]["rebirth2"]
            pval = report["proposed"]["rebirth2"]
            cp10 = cp90 = pp10 = pp90 = None
        elif key.startswith("gate_"):
            z = int(key.split("_")[1])
            cval = report["current"]["gates"][z]
            pval = report["proposed"]["gates"][z]
            cp10 = report["current"]["gate_p10"][z]
            cp90 = report["current"]["gate_p90"][z]
            pp10 = report["proposed"]["gate_p10"][z]
            pp90 = report["proposed"]["gate_p90"][z]
        else:
            cval = report["current"]["milestones"].get(key)
            pval = report["proposed"]["milestones"].get(key)
            cp10 = cp90 = pp10 = pp90 = None
        ws.append([label, target, fmt_time(cval), fmt_time(pval), fmt_time(cp10), fmt_time(cp90), fmt_time(pp10), fmt_time(pp90)])
    ws.append([])
    ws.append(["Rebirths in the first 60 min (mean)", "", round(report["current"]["rebirth_count_60"], 2), round(report["proposed"]["rebirth_count_60"], 2)])
    ws.append(["Pack-only player: zone 6 gate", "", fmt_time(report["current"]["pack_only"]["gate_6"]), fmt_time(report["proposed"]["pack_only"]["gate_6"])])
    ws.append(["Pack-only player: income at 60 min", "", round(report["current"]["pack_only"]["income_60"], 1), round(report["proposed"]["pack_only"]["income_60"], 1)])
    ws.append(["Hatch-only player: zone 6 gate", "", fmt_time(report["current"]["hatch_only"]["gate_6"]), fmt_time(report["proposed"]["hatch_only"]["gate_6"])])
    ws.append(["Hatch-only player: income at 60 min", "", round(report["current"]["hatch_only"]["income_60"], 1), round(report["proposed"]["hatch_only"]["income_60"], 1)])
    ws.append(["Hatch-only player: 12 units", "", fmt_time(report["current"]["hatch_only"]["twelve_units"]), fmt_time(report["proposed"]["hatch_only"]["twelve_units"])])
    for z in range(1, 7):
        ws.append([
            f"Zone {z} first pack / zone maxed (all cards rank 5)",
            "",
            f'{fmt_time(report["current"]["milestones"].get(f"pack_zone_{z}"))} / {fmt_time(report["current"]["milestones"].get(f"pack_max_zone_{z}"))}',
            f'{fmt_time(report["proposed"]["milestones"].get(f"pack_zone_{z}"))} / {fmt_time(report["proposed"]["milestones"].get(f"pack_max_zone_{z}"))}',
        ])
    for z in range(2, 7):
        ct = report["current"]["train_only_gates"][z]
        pt = report["proposed"]["train_only_gates"][z]
        ws.append([f"Pure training, level 0, to {report['params']['current'].zone_req[z-1]:.0f} Speed", "", fmt_time(ct), fmt_time(pt)])
    set_widths(ws, [42, 30, 14, 14, 14, 14, 14, 14])

    # --- PerMinute ---
    ws = wb.create_sheet("PerMinute")
    ws.append(
        [
            "Minute",
            "Cur coins earned",
            "Cur income/s",
            "Cur Speed",
            "Cur zone",
            "Cur rebirths",
            "Cur units",
            "Prop coins earned",
            "Prop income/s",
            "Prop Speed",
            "Prop zone",
            "Prop rebirths",
            "Prop units",
        ]
    )
    style_header(ws, 1, 13)
    for i in range(60):
        cr = report["current"]
        pr = report["proposed"]
        ws.append(
            [
                i + 1,
                round(cr["coins_by_minute"][i], 1),
                round(cr["income_by_minute"][i], 2),
                round(cr["speed_by_minute"][i], 1),
                int(round(cr["zone_by_minute"][i])),
                None,
                round(cr["units_by_minute"][i], 1),
                round(pr["coins_by_minute"][i], 1),
                round(pr["income_by_minute"][i], 2),
                round(pr["speed_by_minute"][i], 1),
                int(round(pr["zone_by_minute"][i])),
                None,
                round(pr["units_by_minute"][i], 1),
            ]
        )
    # Rebirths per minute: count from trials
    for i in range(60):
        for col, which in ((6, "current"), (12, "proposed")):
            counts = [sum(1 for t in tr.rebirth_times if t <= (i + 1) * 60) for tr in report[which]["trials"]]
            ws.cell(row=i + 2, column=col, value=round(statistics.mean(counts), 2))
    set_widths(ws, [8, 15, 12, 10, 9, 10, 9, 15, 12, 10, 9, 10, 9])
    ws.freeze_panes = "B2"

    # --- Changes ---
    ws = wb.create_sheet("Changes")
    ws.append(["Section", "Field", "Current", "Proposed", "Reason"])
    style_header(ws, 1, 5)
    for path, leaf in cfg.items():
        section = ".".join(str(x) for x in path[:-1]) if len(path) > 1 else "Root"
        name = str(path[-1])
        ws.append([section, name, leaf["Current"], leaf["Proposed"], leaf["Reason"]])
    set_widths(ws, [28, 28, 12, 12, 90])
    for row in ws.iter_rows(min_row=2, min_col=5, max_col=5):
        for cell in row:
            cell.alignment = wrap
    ws.freeze_panes = "A2"

    # --- Problems ---
    ws = wb.create_sheet("Problems")
    ws.append(["#", "Where", "Problem", "Evidence (current model / code)", "Fix in proposal"])
    style_header(ws, 1, 5)
    for i, row in enumerate(PROBLEMS, 1):
        ws.append([i, *row])
    set_widths(ws, [4, 30, 45, 60, 60])
    for row in ws.iter_rows(min_row=2):
        for cell in row:
            cell.alignment = wrap

    # --- WatchList ---
    ws = wb.create_sheet("WatchList")
    ws.append(["#", "Number to watch", "Current (live)", "Proposed target", "Why it matters"])
    style_header(ws, 1, 5)
    for i, row in enumerate(WATCHLIST, 1):
        ws.append([i, *row])
    set_widths(ws, [4, 30, 20, 26, 70])
    for row in ws.iter_rows(min_row=2):
        for cell in row:
            cell.alignment = wrap

    wb.save(XLSX_PATH)


PROBLEMS = [
    (
        "First free pack",
        "Every p1-p5 pack is free and rolls 3 Commons + 2 Rare + 2 Epic + 1 Legendary + 1 Mythic, so one p1 pack pays 351/s from 0:18.",
        "Pack value = 3*1 + 2*4 + 2*15 + 60 + 250 = 351/s; maxed zone (rank 5) = 614/s; all 55 cards = 4,354/s. Intern (500, +5/s) is 70x smaller than the first pack; treadmill L1..L3 cost 13 s of it.",
        "CardIncome 1/1.5/3/7/15: p1 pack 34/s, maxed zone 71.4/s, p6 pack 63/s, all cards 489/s. Intern is ~15% of early income.",
    ),
    (
        "Speed gates all at once",
        "All six zones and the rebirth are open by 0:52: treadmill L1..L6 cost 5,150 coins in total and give 25/45/75/115/165/225 Speed.",
        "Model: zones 2-6 first crossed at 0:52 (p10 = p90 = 0:52), first rebirth 0:52. L1..L6 = 5,150 coins = 15 s of first-pack income; L6 alone (650 Speed) passes every gate and the rebirth requirement.",
        "Treadmill CostBase 2,200, CostQuad 1,400: L1..L10 cost 3,600..142,200 (561,000 coins to 1,000 Speed). Model: zone 2 at 7:12, zone 3 at 11:42, zone 6 at 21:28, first rebirth 34:00.",
    ),
    (
        "Treadmill levels skip gates",
        "Cumulative Speed 25/70/145/260/425/650 against gates 100/200/300/400/500 crosses at L3, L4, L5, L5, L6: one level opens zones 4 and 5 together, and L6 also passes 500 Speed.",
        "L5 gives 165 Speed, more than the 100-point gate step; cumulative Speed after L5 is 425 (zones 4 and 5) and after L6 is 650 (zone 6 + rebirth requirement).",
        "GainQuad 1, GainLinear 10, GainBase 20: gains 31/44/59/76/95/116/139/164/191/220, cumulative 31/75/134/210/305/421/560/724/915/1135: one gate per level L3..L7, then 1,000 Speed at L10.",
    ),
    (
        "Rebirth + training loop",
        "Rebirth needs 500 Speed (the last gate) and keeps the treadmill level; training gives 2 + 1 x treadmill upgrade level + 1 x treadmill level Speed/s, so re-reaching 500 Speed gets cheaper every rebirth.",
        "Treadmill L25 is reached at 9:52 in the model; training then gives 27/s, so 500 Speed takes 18.5 s. Model: 211 rebirths in 60 min (0:52 first, 18 by 10:00), multiplier 53.8x, income 61,431/s at 60 min. Treadmill L25 is the last level, so training is the only Speed source left; a player who never trains is stuck at Speed 0.",
        "RebirthSpeedRequired 1,000 (L10). TrainRateBase 0.2, TrainRatePerUpgrade 0.02, TrainRatePerLevel 0.02: pure training from level 0 takes 8:20 to zone 2, 41:40 to zone 6, 83:20 to rebirth. Model: first rebirth 34:00, second 55:50, 1.9 rebirths in 60 min.",
    ),
    (
        "Treadmill upgrade is a training shortcut",
        "The Treadmill upgrade (100 x 2^level) gives +1 Speed/s per level: 6 levels cost 6,300 coins and raise the level-0 training rate from 2/s to 8/s, which is what makes the rebirth loop above trivial.",
        "GameConfig.Upgrades.Treadmill: BaseCost 100, CostGrowth 2; TrainRatePerUpgrade 1. In the model the player buys upgrade levels 1..6 between 0:52 and 14:55; 6,300 coins is 18 s of first-pack income.",
        "TrainRatePerUpgrade 0.02; BaseCost 100 and CostGrowth 2 stay. The upgrade is an early coin sink (+0.02 Speed/s per level), not a way to skip treadmill levels.",
    ),
    (
        "Buried cards vs pedestals",
        "The namesake hatch loop pays about 120x less than the free pedestal pack next to it: a p1 buried pull is worth 2.84/s (69.5% Common) for a 30 s hatch, one p1 pack is 351/s.",
        "Buried EV per pull: p1 2.84/s (0.085/s per run), p6 67.15/s (0.53/s per run). Pack value per run: p1 11.7/s. In Current the main loop player stops at 9 units by 10 min; only a hatch-only player reaches 12 units (7:30).",
        "Card income drops ~10x: p1 buried EV 1.26/s, p6 6.25/s, p1 pack 34/s. Units repeat with no cap in the first hour: 12 units at 15:46, 33 units by 60 min, unit income 174/s of 989/s at 60 min.",
    ),
    (
        "Helpers age badly",
        "Helper income is a flat add that rebirth does not multiply, and the tiers are mispriced for the new income scale: Intern is 1.4 s of first-pack income and Producer's +200/s is 0.3% of 60-minute income in the Current model.",
        "GameLogic adds helper income flat after the rebirth multiplier. Current model at 60 min: income 61,431/s, Producer adds 200/s. In the model all helpers are first bought at 9:56 because treadmill levels take every coin before that.",
        "Editor 13,000/+48 (upgrade 12,500 for +43/s, 291 s payback) is the 9:02 big upgrade; Producer 50,000/+200 stays (bought 16:52, 20% of 60-minute income); Intern 500/+5 stays.",
    ),
    (
        "Shelf wall",
        "Shelf doubles in cost per level for +10% of card income only (units are not multiplied): level 10 costs 128,000, level 15 costs 4.1M, level 20 costs 131M.",
        "GameConfig.Upgrades.Shelf: BaseCost 250, CostGrowth 2, IncomeBonusPerLevel 0.10; GameLogic multiplies cards only. Current model reaches Shelf 8-10 and the next level costs 64,000-128,000.",
        "BaseCost 400, CostGrowth 1.6, IncomeBonusPerLevel 0.12: level 10 costs 27,490, level 15 costs 288,240. Model: Shelf 5 at 11:42, Shelf 7-8 by 60 min.",
    ),
    (
        "Pack cap and pack shapes",
        "Packs stop paying once every card in a zone is rank 5 (5 packs, more when Luck diverts cards), so 30 packs end the card economy; p1-p5 all roll the same 9-card shape while the run grows from 30 s to 105 s.",
        "All 55 cards at rank 5 = 4,354/s (Current) / 489/s (Proposed). Pack value per second of run: p1 11.7/s, p5 3.3/s (Current); p1 1.13/s, p5 0.32/s (Proposed); p6 0.51/s. With Luck bumps diverting Commons, the Current model opens about 10 p1 packs in 10 minutes and only maxes zone 1 at 6:41.",
        "MaxCardRank 5 kept. Proposed model: zone 1 maxed 7:42, zone 2 29:12, zone 3 48:45. Pack shape and odds live in CardData, outside this config: a later data pass should make p4/p5 packs worth the longer run (for example 2 Commons -> 2 Epics) and the HUD should say when a zone is maxed.",
    ),
    (
        "Plot display cap",
        "Only 12 unit models show in a plot, but up to 200 units are saved and all of them pay income (GameLogic.MaxUnits 200); nothing tells the player that unit 13+ is invisible.",
        "HatchMath.UnitModelCap 12; HatchServer.spawnUnit adds the record and its income even when no model spawns. Proposed model: 33 units by 60 min, so 21 units are hidden and still pay (174/s of 989/s).",
        "Cap 12 kept; watchlist row 6 tracks 12 units. A later UI pass should show saved units vs visible models (for example 33/12 in the HUD).",
    ),
]

WATCHLIST = [
    ("Time to first hatch (unit 1)", "1:22", "under 3:00 (model 1:22)", "The core steal-and-hatch loop must beat the 3-minute first-session rule."),
    ("First pack income (p1 pack value)", "351/s", "30 - 40/s (model 34/s)", "One free pack must not buy the first treadmill levels and three zones."),
    ("Time to first treadmill level", "0:52", "2:00 - 4:00 (model 2:59)", "First Speed purchase should need a few pack and hatch runs, not spare change."),
    ("Time to zone 2 gate (100 Speed)", "0:52", "6:00 - 9:00 (model 7:12)", "First wall: checks treadmill L1..L3 cost against income at 5-9 minutes."),
    ("First big upgrade (Editor or Shelf 5)", "9:56 (after treadmill L25)", "8:00 - 12:00 (model Editor 9:02, Shelf 5 11:42)", "The 8-12 minute milestone: one purchase should visibly change income."),
    ("Time to 12 units in the plot", "not reached in 60 min by the loop player (9 units; hatch-only 7:30)", "14:00 - 20:00 (model 15:46)", "The plot should fill through the hour; check units 13+ still pay while hidden."),
    ("Time to Mythic zone (zone 6, 500 Speed)", "0:52", "19:00 - 24:00 (model 21:28)", "The last zone should be a mid-session goal, not a first-minute side effect."),
    ("Time to first rebirth / rebirths in 60 min", "0:52 / 211", "30:00 - 40:00 / 1 - 4 (model 34:00 / 1.9)", "Prestige inside the hour; check the +25% additive bonus and that Speed must be re-earned."),
    ("Pure training time, level 0, to 500 Speed", "4:10 (0:19 at L25)", "30:00+ (model 41:40; 23:49 at L25)", "Holding E must never beat stealing; the treadmill should be a top-up, not a Speed path."),
    ("Income at 60 minutes (card / unit / helper)", "61,431/s, mult 53.8x", "800 - 1,200/s (model 989/s: 585 / 174 / 200)", "Total growth should be about 25-30x in the hour, not 50x from rebirth spam."),
]


if __name__ == "__main__":
    raise SystemExit(main())
