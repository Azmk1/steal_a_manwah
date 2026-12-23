--!strict
-- JoinBudget: pure join-time estimate built from stage counts (client start, DataStore load, asset loads).
-- No Roblox globals live here, so the file runs in Lune for devtools/tests/perf_tests.luau.

local JoinBudget = {}

-- Target time to a playable join on a mid-range phone.
JoinBudget.DEFAULT_BUDGET_MS = 8000

-- Planning range for one synchronous InsertService:LoadAsset call on the server.
-- Measure it in Studio before you trust the total (see docs/PERFORMANCE_AUDIT.md).
JoinBudget.LOAD_ASSET_MIN_MS = 100
JoinBudget.LOAD_ASSET_MAX_MS = 500

-- One stage for "count calls to one server asset load, back to back".
function JoinBudget.assetStage(label: string, count: number, minEachMs: number?, maxEachMs: number?)
	local lo = minEachMs or JoinBudget.LOAD_ASSET_MIN_MS
	local hi = maxEachMs or JoinBudget.LOAD_ASSET_MAX_MS
	return { label = label, count = count, minMs = count * lo, maxMs = count * hi }
end

-- stages: array of { label, minMs, maxMs, count? }. Returns { minMs, maxMs, rows }.
function JoinBudget.estimate(stages: any)
	local rows = {}
	local minMs, maxMs = 0, 0
	for _, stage in ipairs(stages) do
		local lo = stage.minMs or 0
		local hi = stage.maxMs or 0
		minMs += lo
		maxMs += hi
		table.insert(rows, { label = stage.label or "stage", count = stage.count, minMs = lo, maxMs = hi })
	end
	return { minMs = minMs, maxMs = maxMs, rows = rows }
end

-- Returns { ok, budgetMs, minMs, maxMs, overMs }.
function JoinBudget.check(estimate: any, budgetMs: number?)
	local limit = budgetMs or JoinBudget.DEFAULT_BUDGET_MS
	return {
		ok = estimate.maxMs <= limit,
		budgetMs = limit,
		minMs = estimate.minMs,
		maxMs = estimate.maxMs,
		overMs = math.max(0, estimate.maxMs - limit),
	}
end

return JoinBudget
