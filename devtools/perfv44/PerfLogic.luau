--!strict
-- PerfLogic: pure numbers and helpers for the 0.44.0 performance guard pass.
-- No Roblox APIs, so the Lune tests load this exact file.
-- Sections:
--   1. Budgets per category (measured by devtools/perfv44/measure_place.luau)
--   2. FPS meter state and text (SETTINGS readout, updated about once a second)
--   3. Auto SLOW MODE hint rule (once per session, never again after the answer)
--   4. Startup guard (log and skip a missing model or GUI object instead of erroring)
--   5. Per-zone caps for lights and motes

local PerfLogic: any = {}

PerfLogic.Version = "0.44.0"

-- Owner decision (0.44.0): budgets for a weak phone. Every category is measured from
-- Place1.rbxl by devtools/perfv44/measure_place.luau; the tests fail when a value goes over.
PerfLogic.Budget = {
	parts = 3000, -- rendered Workspace parts, saved place + runtime zone art / props / helper rigs (ZoneDressV80: 2979 / 3000)
	drawCalls = 3000, -- estimate: visible parts (Transparency < 1) + GUI panels with images (ZoneDressV80: 2992 / 3000)
	textures = 30, -- unique image asset ids in replicated content and active VFX/HUD scripts
	lights = 41, -- Light instances in Workspace (1 per zone, 6 card glows, 1 altar orb + 28 ZoneAtmos glow hosts off at rest)
	particleEmitters = 2, -- active emitters at rest (the two ambient breeze emitters)
	perFrameScripts = 5, -- unconditional per-frame RunService hooks (0.67.0: 7 -> 5)
}

-- Per-zone caps enforced at runtime when zone art models load.
PerfLogic.MaxZoneLights = 1
PerfLogic.MaxZoneMotes = 24
PerfLogic.MaxMotesPerZoneModels = 4 -- emitters kept per zone folder (model count)
PerfLogic.MaxHatchMoteRate = 8 -- motes per second for one hatch (was 10)
PerfLogic.MaxAmbientMoteRate = 2 -- leaves + paper scraps per second together

-- ===== 2. FPS meter =====
PerfLogic.MeterSeconds = 1
PerfLogic.LowFps = 24

export type Meter = {
	frames: number,
	elapsed: number,
	fps: number,
	samples: number,
}

function PerfLogic.newMeter(): Meter
	return { frames = 0, elapsed = 0, fps = 0, samples = 0 }
end

-- Feed one frame's delta time. Returns the rounded FPS when a full meter period has passed,
-- otherwise nil. Only the period boundary does any formatting work.
function PerfLogic.markFrame(meter: Meter, dt: any): number?
	if type(dt) ~= "number" or dt <= 0 or dt ~= dt then
		return nil
	end
	meter.frames += 1
	meter.elapsed += dt
	if meter.elapsed < PerfLogic.MeterSeconds then
		return nil
	end
	local fps = meter.frames / meter.elapsed
	meter.elapsed = 0
	meter.frames = 0
	meter.fps = math.floor(fps + 0.5)
	meter.samples += 1
	return meter.fps
end

function PerfLogic.modeText(slowMode: any): string
	if slowMode == true then
		return "SLOW MODE"
	end
	return "FULL"
end

-- Small SETTINGS readout: frames per second and the current mode.
function PerfLogic.meterText(fps: number, slowMode: any): string
	local clean = math.max(0, math.floor((tonumber(fps) or 0) + 0.5))
	return string.format("%d FPS · %s", clean, PerfLogic.modeText(slowMode))
end

-- ===== 3. Auto SLOW MODE hint =====
PerfLogic.HintSeconds = 10 -- low FPS must hold for about ten seconds
PerfLogic.HintText = "Low frame rate? Turn on SLOW MODE for smoother play."
PerfLogic.HintOnText = "TURN ON SLOW MODE"
PerfLogic.HintOffText = "NO THANKS"

export type Hint = {
	decided: boolean,
	shown: boolean,
	answered: string?, -- "on" | "off" | nil
	lowSeconds: number,
}

function PerfLogic.newHint(): Hint
	return { decided = false, shown = false, answered = nil, lowSeconds = 0 }
end

-- Feed one about-once-a-second FPS sample. Returns true only on the single call that
-- should show the banner. Never true again after it has shown, after the player answers,
-- or while SLOW MODE is already on.
function PerfLogic.feedHint(hint: Hint, fps: any, slowMode: any): boolean
	if hint.decided or hint.shown then
		return false
	end
	if slowMode == true then
		hint.lowSeconds = 0
		return false
	end
	local value = tonumber(fps)
	if value == nil or value ~= value then
		hint.lowSeconds = 0
		return false
	end
	if value < PerfLogic.LowFps then
		hint.lowSeconds += 1
	else
		hint.lowSeconds = 0
	end
	if hint.lowSeconds >= PerfLogic.HintSeconds then
		hint.shown = true
		return true
	end
	return false
end

-- Record the player's answer ("on" turns SLOW MODE on, "off" dismisses). The hint never
-- appears again in this session after the first answer.
function PerfLogic.answerHint(hint: Hint, choice: string): boolean
	if hint.decided then
		return false
	end
	if choice ~= "on" and choice ~= "off" then
		return false
	end
	hint.decided = true
	hint.answered = choice
	hint.lowSeconds = 0
	return true
end

-- True while the FPS sampler is needed: meter is on, or the hint has not shown/been answered yet.
function PerfLogic.needsSampler(hint: Hint, meterOn: any, slowMode: any): boolean
	if meterOn == true then
		return true
	end
	if slowMode == true then
		return false
	end
	return not hint.shown and not hint.decided
end

-- ===== 4. Startup guard =====
-- Logs one warning and returns nil when a required model or GUI object is missing or has
-- the wrong class, so the caller can skip it instead of erroring.
function PerfLogic.guardChild(parent: any, name: string, className: string?, warnFn: ((string) -> ())?): any
	local log: (string) -> () = if warnFn
		then warnFn
		else function(message: string)
			if warn ~= nil then
				warn(message)
			end
		end
	local parentName = "parent"
	if parent ~= nil then
		local ok, got = pcall(function()
			return parent.Name
		end)
		if ok and type(got) == "string" then
			parentName = got
		end
	else
		log("[StartupGuard] missing parent for " .. tostring(name) .. ", skipped")
		return nil
	end
	local child = nil
	local okFind, found = pcall(function()
		return parent:FindFirstChild(name)
	end)
	if okFind then
		child = found
	end
	if child == nil then
		log("[StartupGuard] missing " .. parentName .. "." .. tostring(name) .. ", skipped")
		return nil
	end
	if className ~= nil then
		local okClass, isA = pcall(function()
			return child:IsA(className)
		end)
		if not okClass or not isA then
			log(
				"[StartupGuard] "
					.. parentName
					.. "."
					.. tostring(name)
					.. " is not a "
					.. tostring(className)
					.. ", skipped"
			)
			return nil
		end
	end
	return child
end

-- Same as guardChild, but searches the whole descendant tree.
function PerfLogic.guardDescendant(parent: any, name: string, className: string?, warnFn: ((string) -> ())?): any
	local log: (string) -> () = if warnFn
		then warnFn
		else function(message: string)
			if warn ~= nil then
				warn(message)
			end
		end
	local parentName = "parent"
	if parent ~= nil then
		local ok, got = pcall(function()
			return parent.Name
		end)
		if ok and type(got) == "string" then
			parentName = got
		end
	else
		log("[StartupGuard] missing parent for " .. tostring(name) .. ", skipped")
		return nil
	end
	local okFind, found = pcall(function()
		return parent:FindFirstChild(name, true)
	end)
	local child = if okFind then found else nil
	if child == nil then
		log("[StartupGuard] missing " .. parentName .. ".*." .. tostring(name) .. ", skipped")
		return nil
	end
	if className ~= nil then
		local okClass, isA = pcall(function()
			return child:IsA(className)
		end)
		if not okClass or not isA then
			log(
				"[StartupGuard] "
					.. parentName
					.. ".*."
					.. tostring(name)
					.. " is not a "
					.. tostring(className)
					.. ", skipped"
			)
			return nil
		end
	end
	return child
end

-- ===== 5. Per-zone caps =====
-- Returns the items to drop so at most `cap` stay (the first `cap` items are kept).
function PerfLogic.capExtras<T>(items: { T }, cap: number): { T }
	local extras: { T } = {}
	local limit = math.max(0, math.floor(tonumber(cap) or 0))
	for index, item in ipairs(items or {}) do
		if index > limit then
			table.insert(extras, item)
		end
	end
	return extras
end

function PerfLogic.moteRate(rate: any, cap: number?): number
	local limit = tonumber(cap) or PerfLogic.MaxHatchMoteRate
	local value = tonumber(rate)
	if value == nil or value ~= value or value < 0 then
		return 0
	end
	return math.min(value, limit)
end

-- Returns a list of budget violations as plain strings. Empty means within budget.
function PerfLogic.budgetViolations(measured: { [string]: number }): { string }
	local out: { string } = {}
	for category, budget in pairs(PerfLogic.Budget) do
		local value = tonumber(measured[category])
		if value == nil then
			table.insert(out, category .. ": not measured (budget " .. tostring(budget) .. ")")
		elseif value > budget then
			table.insert(out, string.format("%s: %d over budget %d", category, value, budget))
		end
	end
	table.sort(out)
	return out
end

return PerfLogic
