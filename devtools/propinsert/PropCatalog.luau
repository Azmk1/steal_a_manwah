-- PropCatalog: pure mapping, treadmill tier, board text and fallback helpers for the real prop models.
-- No Roblox APIs here, so the Lune tests load it straight from extracted/.
-- PropServer uses it to map PropManifest keys to ServerStorage.Pack_<id> / ServerStorage.Unit_<id> modules
-- and keeps the plain-part model when a manifest entry, module, asset or clip fails.
-- TreadmillServer uses treadmillTierPlan to show and hide the Tier1_ / Tier2_ / Tier3_ parts.
-- PropClient uses boardText to fill the SurfaceGui on the Upgrade Board's BoardScreen part.

local PropCatalog = {}

PropCatalog.PropKeys = { "treadmill", "rebirth_altar", "upgrade_board", "lamp_post", "manhwa_stall" }
PropCatalog.HelperKeys = { "helper_intern", "helper_editor", "helper_producer" }
PropCatalog.HelperClip = "idle"
PropCatalog.TierPrefix = "Tier"
PropCatalog.BoardTitle = "UPGRADE BOARD"
PropCatalog.BoardSubtitle = "YOUR LEVELS  ·  NEXT COST"
PropCatalog.BoardHint = "PRESS F OR TAP TO OPEN"
PropCatalog.HelperSignTitle = "STUDIO ASSISTANTS"
PropCatalog.HelperSignHint = "PRESS E OR TAP TO HIRE"

-- Treadmill tiers: every tier with minLevel <= level is visible (cumulative); level 0 hides all.
PropCatalog.DefaultTiers = {
	{ tier = 1, minLevel = 1, prefix = "Tier1_" },
	{ tier = 2, minLevel = 4, prefix = "Tier2_" },
	{ tier = 3, minLevel = 8, prefix = "Tier3_" },
}

-- Fallback upgrade table used when boardText gets no config (mirrors GameConfig.Upgrades).
PropCatalog.DefaultOrder = { "Treadmill", "Grip", "Luck", "Shelf" }
PropCatalog.DefaultUpgrades = {
	Treadmill = { Name = "Treadmill", BaseCost = 100, CostGrowth = 2, MaxLevel = 25 },
	Grip = { Name = "Grip", BaseCost = 150, CostGrowth = 2, MaxLevel = 4 },
	Luck = { Name = "Luck", BaseCost = 200, CostGrowth = 2, MaxLevel = 8 },
	Shelf = { Name = "Shelf", BaseCost = 400, CostGrowth = 1.6, MaxLevel = 25 },
}
PropCatalog.DefaultMaxLevel = 25
PropCatalog.DefaultRebirthBonus = 0.25

local function isAssetId(value)
	if type(value) == "number" then
		return value > 0 and value == math.floor(value)
	end
	return type(value) == "string" and string.match(value, "^%d+$") ~= nil
end

local function isWholeNumber(value)
	return type(value) == "number" and value == value and value >= 0 and value == math.floor(value)
end

local function cleanLevel(value, maxLevel)
	local lvl = tonumber(value)
	if not lvl or lvl ~= lvl then
		lvl = 0
	end
	lvl = math.floor(lvl)
	if lvl < 0 then
		lvl = 0
	end
	if maxLevel and lvl > maxLevel then
		lvl = maxLevel
	end
	return lvl
end

-- ===== Manifest =====

-- Valid PropManifest.props entry for a prop key, or nil when the entry is missing or incomplete.
function PropCatalog.propEntry(manifest, key)
	if type(manifest) ~= "table" or type(key) ~= "string" then
		return nil
	end
	local props = manifest.props
	local entry = type(props) == "table" and props[key] or nil
	if type(entry) ~= "table" or not isAssetId(entry.modelAssetId) then
		return nil
	end
	if type(entry.moduleName) ~= "string" or entry.moduleName == "" then
		return nil
	end
	if type(entry.parts) ~= "table" or #entry.parts == 0 then
		return nil
	end
	for _, partName in ipairs(entry.parts) do
		if type(partName) ~= "string" or partName == "" then
			return nil
		end
	end
	if entry.tiers ~= nil and type(entry.tiers) ~= "table" then
		return nil
	end
	return entry
end

-- Valid PropManifest.helpers entry for a helper key, or nil when the entry is missing or incomplete.
function PropCatalog.helperEntry(manifest, key)
	if type(manifest) ~= "table" or type(key) ~= "string" then
		return nil
	end
	local helpers = manifest.helpers
	local entry = type(helpers) == "table" and helpers[key] or nil
	if type(entry) ~= "table" or not isAssetId(entry.modelAssetId) then
		return nil
	end
	if type(entry.moduleName) ~= "string" or entry.moduleName == "" then
		return nil
	end
	if type(entry.name) ~= "string" or entry.name == "" then
		return nil
	end
	if not isWholeNumber(entry.tier) or entry.tier < 1 then
		return nil
	end
	if not isWholeNumber(entry.price) or not isWholeNumber(entry.income) then
		return nil
	end
	if type(entry.animations) ~= "table" then
		return nil
	end
	if not isAssetId(entry.animations.idle) or not isAssetId(entry.animations.walk) then
		return nil
	end
	return entry
end

-- Keys whose manifest entry is missing or incomplete (empty table = manifest is complete).
function PropCatalog.missingKeys(manifest)
	local missing = {}
	for _, key in ipairs(PropCatalog.PropKeys) do
		if not PropCatalog.propEntry(manifest, key) then
			table.insert(missing, key)
		end
	end
	for _, key in ipairs(PropCatalog.HelperKeys) do
		if not PropCatalog.helperEntry(manifest, key) then
			table.insert(missing, key)
		end
	end
	return missing
end

function PropCatalog.propModuleName(manifest, key)
	local entry = PropCatalog.propEntry(manifest, key)
	return entry and entry.moduleName or nil
end

function PropCatalog.helperModuleName(manifest, key)
	local entry = PropCatalog.helperEntry(manifest, key)
	return entry and entry.moduleName or nil
end

-- Helper key for a tier (1 = Intern, 2 = Editor, 3 = Producer). Nil for other tiers.
function PropCatalog.helperKeyForTier(tier)
	local t = tonumber(tier)
	if t == 1 then
		return "helper_intern"
	elseif t == 2 then
		return "helper_editor"
	elseif t == 3 then
		return "helper_producer"
	end
	return nil
end

-- ===== Treadmill tiers =====

-- Tier table from the manifest entry, or the defaults when the entry has no usable tiers.
function PropCatalog.tiersFor(manifest)
	local entry = PropCatalog.propEntry(manifest, "treadmill")
	local tiers = entry and entry.tiers or nil
	if type(tiers) == "table" and #tiers > 0 then
		local ok = true
		for _, t in ipairs(tiers) do
			if type(t) ~= "table" or type(t.prefix) ~= "string" or t.prefix == "" or type(t.minLevel) ~= "number" or type(t.tier) ~= "number" then
				ok = false
				break
			end
		end
		if ok then
			return tiers
		end
	end
	return PropCatalog.DefaultTiers
end

-- Tier numbers shown at a treadmill level, cumulative: every tier with minLevel <= level.
function PropCatalog.tiersShown(manifest, level)
	local lvl = cleanLevel(level)
	local shown = {}
	for _, t in ipairs(PropCatalog.tiersFor(manifest)) do
		if lvl >= t.minLevel then
			table.insert(shown, t.tier)
		end
	end
	return shown
end

-- One entry per tier: { tier, minLevel, prefix, visible }. visible = level >= minLevel.
function PropCatalog.treadmillTierPlan(manifest, level)
	local lvl = cleanLevel(level)
	local plan = {}
	for _, t in ipairs(PropCatalog.tiersFor(manifest)) do
		table.insert(plan, {
			tier = t.tier,
			minLevel = t.minLevel,
			prefix = t.prefix,
			visible = lvl >= t.minLevel,
		})
	end
	return plan
end

-- true / false when partName starts with a tier prefix from the plan; nil for non-tier parts.
function PropCatalog.tierPartVisible(plan, partName)
	if type(plan) ~= "table" or type(partName) ~= "string" then
		return nil
	end
	for _, t in ipairs(plan) do
		local prefix = t.prefix
		if type(prefix) == "string" and #partName >= #prefix and string.sub(partName, 1, #prefix) == prefix then
			return t.visible == true
		end
	end
	return nil
end

-- ===== Text formatting =====

-- Full number with commas, e.g. 12500 -> "12,500".
function PropCatalog.commaNumber(n)
	local value = tonumber(n) or 0
	if value ~= value then
		value = 0
	end
	local negative = value < 0
	local res = tostring(math.floor(math.abs(value)))
	while true do
		local nextRes, count = string.gsub(res, "^(%d+)(%d%d%d)", "%1,%2")
		if count == 0 then
			break
		end
		res = nextRes
	end
	if negative and res ~= "0" then
		return "-" .. res
	end
	return res
end

-- Current upgrade text for BoardScreen.
-- state = { upgrades = { Treadmill = 3, ... }, treadmillLevel = 3, rebirths = 1 } (playerData shape).
-- config = { order, upgrades, maxLevel, treadmillMax, rebirthBonus } built from GameConfig.
-- Returns { title, subtitle, rows = { { key, name, level, maxLevel, levelText, cost, costText, maxed, text } },
--           lines, treadmillLevel, treadmillLine, rebirths, rebirthBonusPercent, rebirthLine, hint }.
function PropCatalog.boardText(state, config)
	config = type(config) == "table" and config or {}
	local order = type(config.order) == "table" and config.order or PropCatalog.DefaultOrder
	local defs = type(config.upgrades) == "table" and config.upgrades or PropCatalog.DefaultUpgrades
	local maxLevel = cleanLevel(config.maxLevel or PropCatalog.DefaultMaxLevel)
	if maxLevel <= 0 then
		maxLevel = PropCatalog.DefaultMaxLevel
	end
	local treadmillMax = cleanLevel(config.treadmillMax or PropCatalog.DefaultMaxLevel)
	if treadmillMax <= 0 then
		treadmillMax = PropCatalog.DefaultMaxLevel
	end
	local rebirthBonus = config.rebirthBonus
	if rebirthBonus == nil then
		rebirthBonus = PropCatalog.DefaultRebirthBonus
	end
	rebirthBonus = tonumber(rebirthBonus) or 0
	if rebirthBonus ~= rebirthBonus or rebirthBonus < 0 then
		rebirthBonus = 0
	end

	local st = type(state) == "table" and state or {}
	local upgrades = type(st.upgrades) == "table" and st.upgrades or {}
	local rows = {}
	local lines = {}
	for _, key in ipairs(order) do
		local def = defs[key]
		if type(def) == "table" then
			-- Each upgrade can stop earlier than the save ceiling (Luck 8, Grip 4).
			local rowMax = cleanLevel(tonumber(def.MaxLevel) or maxLevel)
			if rowMax <= 0 then
				rowMax = maxLevel
			end
			if rowMax > maxLevel then
				rowMax = maxLevel
			end
			local lvl = cleanLevel(upgrades[key], rowMax)
			local maxed = lvl >= rowMax
			local cost = nil
			if not maxed then
				local base = tonumber(def.BaseCost) or 0
				local growth = tonumber(def.CostGrowth) or 2
				cost = math.floor(base * (growth ^ lvl))
			end
			local name = string.upper(tostring(def.Name or key))
			local levelText = "LV " .. lvl .. "/" .. rowMax
			local costText = if maxed then "MAX" else "NEXT $" .. PropCatalog.commaNumber(cost)
			local text = name .. "  " .. levelText .. "  ·  " .. costText
			table.insert(rows, {
				key = key,
				name = name,
				level = lvl,
				maxLevel = rowMax,
				levelText = levelText,
				cost = cost,
				costText = costText,
				maxed = maxed,
				text = text,
			})
			table.insert(lines, text)
		end
	end

	local treadmillLevel = cleanLevel(st.treadmillLevel, treadmillMax)
	local rebirths = cleanLevel(st.rebirths)
	local bonusPct = math.floor(rebirthBonus * rebirths * 100 + 0.5)
	local treadmillLine = "TREADMILL LEVEL " .. treadmillLevel
	local rebirthLine = "REBIRTH " .. rebirths .. "  ·  +" .. bonusPct .. "% INCOME"
	table.insert(lines, treadmillLine)
	table.insert(lines, rebirthLine)

	return {
		title = PropCatalog.BoardTitle,
		subtitle = PropCatalog.BoardSubtitle,
		rows = rows,
		lines = lines,
		treadmillLevel = treadmillLevel,
		treadmillLine = treadmillLine,
		rebirths = rebirths,
		rebirthBonusPercent = bonusPct,
		rebirthLine = rebirthLine,
		hint = PropCatalog.BoardHint,
	}
end

-- Sign text for the helper stand: one row per helper with price and income.
-- config is GameConfig (optional). When given, prices and income come live from config.Helpers,
-- so the helper stand, the board and the prompt always use the same numbers.
function PropCatalog.helperBoardText(manifest, config)
	local rows = {}
	local lines = {}
	local entries = nil
	if type(config) == "table" and type(config.Helpers) == "table" and #config.Helpers > 0 then
		entries = {}
		for index, helper in ipairs(config.Helpers) do
			local key = PropCatalog.helperKeyForTier(index) or ("helper_" .. tostring(index))
			if type(helper) == "table" then
				table.insert(entries, {
					key = key,
					name = helper.Name or helper.name,
					price = helper.Price or helper.price,
					income = helper.Income or helper.income,
				})
			end
		end
	else
		entries = {}
		for _, key in ipairs(PropCatalog.HelperKeys) do
			local entry = PropCatalog.helperEntry(manifest, key)
			if entry then
				table.insert(entries, {
					key = key,
					name = entry.name,
					price = entry.price,
					income = entry.income,
				})
			end
		end
	end
	for _, entry in ipairs(entries) do
		local name = string.upper(tostring(entry.name or ""))
		local price = tonumber(entry.price) or 0
		local income = tonumber(entry.income) or 0
		local priceText = "$" .. PropCatalog.commaNumber(price)
		local incomeText = "+$" .. PropCatalog.commaNumber(income) .. "/s"
		local text = name .. "  " .. priceText .. "  " .. incomeText
		table.insert(rows, {
			key = entry.key,
			name = name,
			price = price,
			income = income,
			priceText = priceText,
			incomeText = incomeText,
			text = text,
		})
		table.insert(lines, text)
	end
	return {
		title = PropCatalog.HelperSignTitle,
		rows = rows,
		lines = lines,
		hint = PropCatalog.HelperSignHint,
	}
end

-- ===== Module loading and fallback =====

-- Load a prop module through loader(moduleName). Returns module or (nil, warning). Never throws.
function PropCatalog.loadPropModule(manifest, key, loader)
	local moduleName = PropCatalog.propModuleName(manifest, key)
	if not moduleName then
		return nil, "PropManifest has no prop model for " .. tostring(key)
	end
	if type(loader) ~= "function" then
		return nil, "no module loader for " .. moduleName
	end
	local ok, mod = pcall(loader, moduleName)
	if not ok then
		return nil, "Prop module " .. moduleName .. " failed to load: " .. tostring(mod)
	end
	if type(mod) ~= "table" or type(mod.spawn) ~= "function" then
		return nil, "Prop module " .. moduleName .. " has no spawn function"
	end
	return mod
end

-- Load a helper module through loader(moduleName). Returns module or (nil, warning). Never throws.
function PropCatalog.loadHelperModule(manifest, key, loader)
	local moduleName = PropCatalog.helperModuleName(manifest, key)
	if not moduleName then
		return nil, "PropManifest has no helper model for " .. tostring(key)
	end
	if type(loader) ~= "function" then
		return nil, "no module loader for " .. moduleName
	end
	local ok, mod = pcall(loader, moduleName)
	if not ok then
		return nil, "Helper module " .. moduleName .. " failed to load: " .. tostring(mod)
	end
	if type(mod) ~= "table" or type(mod.spawn) ~= "function" or type(mod.play) ~= "function" then
		return nil, "Helper module " .. moduleName .. " has no spawn/play functions"
	end
	return mod
end

-- Spawn a static prop model. Returns model or (nil, warning). Never throws.
-- The caller keeps its plain-part model when this returns nil.
function PropCatalog.spawnProp(manifest, key, loader, parent, cframe)
	local mod, err = PropCatalog.loadPropModule(manifest, key, loader)
	if not mod then
		return nil, err
	end
	local ok, model = pcall(mod.spawn, parent, cframe)
	if not ok then
		return nil, "Prop model " .. tostring(key) .. " failed to spawn: " .. tostring(model)
	end
	if model == nil then
		return nil, "Prop model " .. tostring(key) .. " spawn returned no model"
	end
	return model
end

-- Rig pivot (HumanoidRootPart centre) height above the feet for a loaded helper module.
function PropCatalog.rootHeight(mod)
	local h = type(mod) == "table" and tonumber(mod.rootHeight) or 0
	if not h or h ~= h or h < 0 then
		return 0
	end
	return h
end

-- Spawn a loaded helper module at rootCFrame (HumanoidRootPart centre) and start clip. Never throws.
-- Returns rig, humanoid, tracks or (nil, warning).
function PropCatalog.spawnHelperRig(mod, key, parent, rootCFrame, clip)
	if type(mod) ~= "table" or type(mod.spawn) ~= "function" or type(mod.play) ~= "function" then
		return nil, "Helper module for " .. tostring(key) .. " has no spawn/play functions"
	end
	local ok, rig, humanoid, tracks = pcall(mod.spawn, parent, rootCFrame)
	if not ok then
		return nil, "Helper model " .. tostring(key) .. " failed to spawn: " .. tostring(rig)
	end
	if rig == nil then
		return nil, "Helper model " .. tostring(key) .. " spawn returned no rig"
	end
	local clipName = clip or PropCatalog.HelperClip
	local okPlay, playErr = pcall(mod.play, tracks, clipName)
	if not okPlay then
		return nil, "Helper model " .. tostring(key) .. " failed to play " .. clipName .. ": " .. tostring(playErr)
	end
	return rig, humanoid, tracks
end

-- Load and spawn a helper in one call (rootCFrame = HumanoidRootPart centre). Never throws.
function PropCatalog.spawnHelper(manifest, key, loader, parent, rootCFrame, clip)
	local mod, err = PropCatalog.loadHelperModule(manifest, key, loader)
	if not mod then
		return nil, err
	end
	return PropCatalog.spawnHelperRig(mod, key, parent, rootCFrame, clip)
end

return PropCatalog
