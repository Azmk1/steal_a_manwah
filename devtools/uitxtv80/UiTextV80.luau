--!strict
-- UiTextV80: the 0.79.0 UI text pass patch table (text labels + TextSizes only).
-- Pure data + pure functions: the caller loads Place1.rbxl, calls UiTextV80.plan(game),
-- then UiTextV80.apply(game) only when the plan has no errors.
--
-- Scope (owner rule): only player-facing text labels and TextSize numbers change.
-- No price, income, Speed, save field, remote, model, script logic or asset id is touched.
--
-- Kinds of edits:
--   script  : exact literal swaps in a script Source inside Place1.rbxl (each anchor must be
--             found once; a script counts as already applied when every old anchor is gone
--             and every new anchor is present)
--   textsize: TextSize table swap in GuiTheme (GuiTheme.Text and GuiTheme.Type)
--   label   : static TextLabel/TextButton .Text in the place (every matching label)

local UiTextV80 = {}

UiTextV80.Version = "0.79.0"
UiTextV80.MarkerName = "UiTextV80"

local function S(old: string, new: string): { string }
	return { old, new }
end

-- ===== Script literal swaps =====
UiTextV80.Scripts = {
	{
		id = "HudClient",
		path = { "StarterGui", "Hud", "HudClient" },
		swaps = {
			-- Action grid labels (two-line anchors keep button name and label together)
			S("\t\"PackButton\",\n\t\"PACK\",", "\t\"PackButton\",\n\t\"Packs\","),
			S("\t\"UnitsButton\",\n\t\"UNITS\",", "\t\"UnitsButton\",\n\t\"Units\","),
			S("\t\"DailyButton\",\n\t\"DAILY\",", "\t\"DailyButton\",\n\t\"Daily\","),
			S("\t\"LeaderboardButton\",\n\t\"LEADERBOARD\",", "\t\"LeaderboardButton\",\n\t\"Ranks\","),
			S("\t\"InvButton\",\n\t\"INV\",", "\t\"InvButton\",\n\t\"Bag\","),
			S("\t\"ShopButton\",\n\t\"SHOP\",", "\t\"ShopButton\",\n\t\"Shop\","),
			S("\t\"IndexButton\",\n\t\"INDEX\",", "\t\"IndexButton\",\n\t\"Card list\","),
			S("\t\"RebirthButton\",\n\t\"REBIRTH\",", "\t\"RebirthButton\",\n\t\"Rebirth\","),
			-- Utility buttons
			S("\t\"TrailsButton\",\n\t\"TRAILS\",", "\t\"TrailsButton\",\n\t\"Trails\","),
			S("\t\"SummonButton\",\n\t\"SUMMON\",", "\t\"SummonButton\",\n\t\"Summon\","),
			S("\"SlowLabel\",\n\t\"SLOW MODE\",", "\"SlowLabel\",\n\t\"Slow mode\","),
			-- Emoji glyphs are drawn icons now, not text
			S("icon = \"🎴\",", "icon = \"\","),
			S("icon = \"🃏\",", "icon = \"\","),
			S("icon = \"🎯\",", "icon = \"\","),
			S("icon = \"🎒\",", "icon = \"\","),
			S("icon = \"🛒\",", "icon = \"\","),
			S("icon = \"📚\",", "icon = \"\","),
			S("icon = \"🔄\",", "icon = \"\","),
			S("icon = \"💨\",", "icon = \"\","),
			S("icon = \"⚔\",", "icon = \"\","),
			-- Panel titles
			S("pack = \"PACK INFO\",", "pack = \"Pack info\","),
			S("shop = \"SHOP & SELL\",", "shop = \"Shop\","),
			S("index = \"INDEX\",", "index = \"Card list\","),
			S("units = \"UNITS\",", "units = \"Units\","),
			S("inv = \"INVENTORY\",", "inv = \"Bag\","),
			S("rebirth = \"REBIRTH\",", "rebirth = \"Rebirth\","),
			S("helpers = \"STUDIO ASSISTANTS\",", "helpers = \"Studio assistants\","),
			S("treadmill = \"SPEED\",", "treadmill = \"Treadmill\","),
			S("upgrades = \"UPGRADE BOARD\",", "upgrades = \"Upgrades\","),
			S("settings = \"SETTINGS\",", "settings = \"Settings\","),
			S("daily = \"DAILY GOALS\",", "daily = \"Daily goals\","),
			S("leaderboard = \"LEADERBOARD\",", "leaderboard = \"Leaderboard\","),
			S("trails = \"TRAILS\",", "trails = \"Trails\","),
			S("summons = \"SUMMON\",", "summons = \"Summon\","),
			-- Settings
			S("\"MUSIC\"", "\"Music\""),
			S("\"EFFECTS\"", "\"Effects\""),
			S("\"AMBIENCE\"", "\"Ambience\""),
			S("\"PERFORMANCE\"", "\"Performance\""),
			S("\"SLOW MODE - less graphics, same speed\"", "\"Slow mode · Less graphics, same speed.\""),
			S("\"FPS METER - frames per second and mode\"", "\"FPS meter · Show frame rate and mode.\""),
			S("\"GAME VERSION\"", "\"Version\""),
			S(
				"\"Sliders move in 10% steps. Mute-all turns off all music and effects. Settings are saved to your player data and load again next visit. Music is calm in the base and on plots, and each zone lane has its own loop.\"",
				"\"Settings save to your account. Music is calm in the base and on plots; each zone lane has its own loop.\""
			),
			-- Units
			S("\"SELECT A UNIT\"", "\"Select a unit\""),
			S("\"NO UNITS YET\"", "\"No units yet\""),
			S("\"  ·  HIDDEN\"", "\" · Hidden\""),
			S("\"LIVE 3D · IDLE · SLOW TURN\"", "\"Live preview\""),
			S("\"SLOW MODE · RENDERED STILL\"", "\"Still preview · Slow mode\""),
			S(
				"\"Hidden units keep earning. Selling a duplicate pays 25% of its hatch value (card income x 40) and never removes your last copy.\"",
				"\"Hidden units still earn coins. Selling a duplicate pays 25% of its hatch value (card income × 40) and never removes your last copy.\""
			),
			-- Pack info
			S("\"  [\"", "\"\""),
			S("\"  ·  Pool: \"", "\" · \""),
			S("\"  ·  Shape: \"", "\" · \""),
			S("\"Shape: \" .. packShapeText(pack)", "\"Chance per card: \" .. packShapeText(pack)"),
			S("\"  |  \"", "\" · \""),
			S(".. (GameConfig.ZoneNames[pack.zone] or \"\")\n\t\t\t\t.. \"  ·  \"", ".. (GameConfig.ZoneNames[pack.zone] or \"\")\n\t\t\t\t.. \" · \""),
			-- Rebirth
			S("\"SPEED NEEDED\"", "\"Speed needed\""),
			S("\"CONFIRM REBIRTH (x\"", "\"Rebirth now (×\""),
			S("\"Income multiplier: x\"", "\"Income multiplier: ×\""),
			S(
				"\"Resets Speed, coins and upgrades. Keeps cards, units, treadmill, helper and rebirths.\"",
				"\"Resets Speed, coins and upgrades. Keeps cards, units, treadmill, assistants and rebirths.\""
			),
			-- Studio assistants
			S("\"Your helper: \"", "\"Your assistant: \""),
			S("\"You already own a better helper.\"", "\"You already own a better assistant.\""),
			S("\"Cannot buy helper.\"", "\"Cannot hire an assistant.\""),
			S("\"Helper purchase failed.\"", "\"Assistant purchase failed.\""),
			S(
				"\"One helper per player. A higher tier replaces the old one: you pay only the price difference. Helper income adds to coins every second.\"",
				"\"You can own one assistant at a time. A higher tier replaces the old one: you pay only the difference. Assistants add coins every second.\""
			),
			-- Treadmill / Speed
			S("\"YOUR SPEED\"", "\"Your speed\""),
			S("\"Next level: $\"", "\"Next level · $\""),
			S("\"Hold TRAIN on your plot treadmill to train.\"", "\"Hold Train on your treadmill to train.\""),
			S("\" on your plot treadmill to train.\"", "\" on your treadmill to train.\""),
			S("\" Speed/s while training on your plot treadmill\"", "\" Speed/s while training on your treadmill\""),
			S("\"TREADMILL MAX LEVEL\"", "\"Treadmill max level\""),
			S("\"UPGRADE TREADMILL  $\"", "\"Upgrade treadmill · $\""),
			S("\"  ·  Upgrade: pay $\"", "\" · Upgrade · $\""),
			S("\"OPEN UPGRADE BOARD\"", "\"Open upgrade board\""),
			S(
				"\"Every plot has its own treadmill in front of the entrance. Stand on your own deck and fill the train bar to earn Speed.\"",
				"\"Every plot has a treadmill at the entrance. Stand on your deck and fill the train bar to add Speed.\""
			),
			-- Shop, packs, trails, summon
			S(
				"\"Free packs only. Take a pack from a zone stand, carry it to the Safe Zone, then open it on your own plot. No Robux packs.\"",
				"\"Every pack is free. Take a pack from a zone stand, carry it to the Safe Zone, then open it there.\""
			),
			S(
				"\"Bring a pack or a stolen card into the Safe Zone to secure it. On your own plot, tap the ground to open a pack or place a card.\"",
				"\"Carry a pack or a stolen card into the Safe Zone to keep it. In the Safe Zone, tap the ground to open a pack or place a card.\""
			),
			S(
				"\"One trail at a time. Shows only while you sprint, slide, dodge or wall run. Slow Mode hides trails.\"",
				"\"One trail at a time. It shows while you sprint, slide, dodge or wall run. Slow mode hides trails.\""
			),
			S(
				"\"One summon at a time. It pulls one guardian for 20s. Works while you steal. Slow Mode keeps the rig, caps its effects.\"",
				"\"One summon at a time. It calls a guardian for 20s and works while you steal. Slow mode keeps the model and caps its effects.\""
			),
			S("\"FRIEND BOOST +0%\"", "\"Friend boost +0%\""),
			S("\"x2 boost comes later.\"", "\"Coin boost comes later.\""),
			S("\"Friend Boost comes later.\"", "\"Friend boost comes later.\""),
			-- Daily, streak, comeback, leaderboard, toasts
			S("\"DAILY STREAK\"", "\"Daily streak\""),
			S("\"DAILY GOAL CLAIMED  +$\"", "\"Daily goal claimed · +$\""),
			S("\"New goals 00:00 UTC\"", "\"New goals every day\""),
			S("\"WELCOME BACK\"", "\"Welcome back\""),
			S("\"CONTINUE\"", "\"Continue\""),
			S("leaderboardEmptyTitle.Text = \"NO SCORES YET\"", "leaderboardEmptyTitle.Text = \"No scores yet\""),
			S("\"TOP 10 · INCOME PER SECOND\"", "\"Top 10 · Income per second\""),
			S("\"PACK OPENED\"", "\"Pack opened\""),
			S("sectionRow(\"SELL DUPLICATES\", P.purple, 22)", "sectionRow(\"Sell duplicates\", P.purple, 22)"),
		},
	},
	{
		id = "FeelLogic",
		path = { "ReplicatedStorage", "FeelLogic" },
		swaps = {
			S("\"GUARDIAN SPOTTED\"", "\"Watch out — guardian!\""),
			S("\"CHASE! RUN HOME\"", "\"RUN TO THE SAFE ZONE!\""),
			S("\"TOO CLOSE!\"", "\"Too close!\""),
			S("\"CAUGHT! CARD LOST\"", "\"Caught — card lost.\""),
			S("\"CAUGHT! PACK RETURNED\"", "\"Caught — pack back on its stand.\""),
			S("\"HATCH STARTED · 30s\"", "\"Hatching\""),
			S("\"HATCHED!\"", "\"Hatched!\""),
			S("\"HATCHED! · \"", "\"Hatched · \""),
			S("\"RARE HATCH!\"", "\"Rare hatch!\""),
			S("\"ZONE OPEN\"", "\"Zone open\""),
			S("\"ZONE OPEN · \"", "\"Zone open · \""),
			S("\"REBIRTH\"", "\"Rebirth\""),
			S("\"REBIRTH · x\"", "\"Rebirth · ×\""),
			S("\"PACK OPENED\"", "\"Pack opened\""),
		},
	},
	{
		id = "FirstHelpLogic",
		path = { "ReplicatedStorage", "FirstHelpLogic" },
		swaps = {
			S("\"Walk to a zone lane.\"", "\"Take a free pack from a stand.\""),
			S("\"Hold PULL on a card pack.\"", "\"Take the cards to your plot pad and tap the ground there.\""),
			S("\"Carry the card to your plot.\"", "\"Tap + to open the Speed panel. Train on your plot treadmill.\""),
			S("\"Tap your plot. Then wait 30s.\"", "\"Take a free pack from a zone stand and open it on your plot pad. The Rebirth Altar on your plot needs 1,000 Speed.\""),
			S("\"Tap your plot. 30s hatch.\"", "\"Steal a buried card, then SPRINT to the Safe Zone.\""),
			S("\"FIRST STEPS\"", "\"First steps\""),
			S("\"SKIP\"", "\"Skip\""),
			S(
				"\"Stand on your plot treadmill and hold TRAIN to get Speed.\"",
				"\"Stand on your treadmill and hold Train to add Speed.\""
			),
			S("\"Buy an Intern to earn coins for you.\"", "\"Hire an Intern at your plot Helper Ring to earn coins for you.\""),
			S(
				"\"Go to a zone lane, hold PULL on a card pack, then tap your plot.\"",
				"\"Hatch your first unit\""
			),
		},
	},
	{
		id = "ReturnLogic",
		path = { "ReplicatedStorage", "ReturnLogic" },
		swaps = {
			S("\"WELCOME BACK\"", "\"Welcome back\""),
			S("\"GOT IT\"", "\"Got it\""),
			S(
				"\"Next: steal a card and place it on your plot to hatch your first unit.\"",
				"\"Next: take a free pack to the Safe Zone and open it.\""
			),
			S("\"Next: hold TRAIN on your plot treadmill to reach \"", "\"Next: hold Train on your treadmill to reach \""),
			S("\" helper for $\"", "\" assistant for $\""),
			S("\" helper.\"", "\" assistant.\""),
			S("\"1 helper (\"", "\"1 assistant (\""),
		},
	},
}

-- ===== TextSize table swaps (GuiTheme) =====
local OLD_TEXT_BLOCK = [=[
GuiTheme.Text = {
	PanelTitle = 16,
	Title = 15,
	Button = 14,
	ButtonSmall = 12,
	Body = 14,
	BodySmall = 12,
	Hint = 11,
	ChipLabel = 9,
	ChipValue = 20,
	CardTitle = 13,
	CardInfo = 11,
	Rarity = 10,
}]=]

local NEW_TEXT_BLOCK = [=[
GuiTheme.Text = {
	PanelTitle = 18,
	Title = 18,
	Button = 15,
	ButtonSmall = 13,
	Body = 15,
	BodySmall = 13,
	Hint = 13,
	ChipLabel = 13,
	ChipValue = 18,
	CardTitle = 13,
	CardInfo = 13,
	Rarity = 13,
}]=]

local OLD_TYPE_BLOCK = [=[
GuiTheme.Type = {
	Phone = {
		PanelTitle = 16,
		PanelSubtitle = 13,
		SectionTitle = 12,
		Button = 14,
		ButtonSmall = 12,
		Body = 14,
		BodySmall = 12,
		Caption = 12,
		ChipValue = 20,
		CardTitle = 13,
		Rarity = 12,
		Toast = 13,
	},
	Tablet = {
		PanelTitle = 19,
		PanelSubtitle = 15,
		SectionTitle = 13,
		Button = 16,
		ButtonSmall = 13,
		Body = 16,
		BodySmall = 14,
		Caption = 13,
		ChipValue = 22,
		CardTitle = 15,
		Rarity = 12,
		Toast = 15,
	},
}]=]

local NEW_TYPE_BLOCK = [=[
GuiTheme.Type = {
	Phone = {
		PanelTitle = 18,
		PanelSubtitle = 13,
		SectionTitle = 13,
		Button = 15,
		ButtonSmall = 13,
		Body = 15,
		BodySmall = 13,
		Caption = 13,
		ChipValue = 18,
		CardTitle = 13,
		Rarity = 13,
		Toast = 15,
	},
	Tablet = {
		PanelTitle = 20,
		PanelSubtitle = 15,
		SectionTitle = 13,
		Button = 16,
		ButtonSmall = 13,
		Body = 16,
		BodySmall = 14,
		Caption = 13,
		ChipValue = 20,
		CardTitle = 15,
		Rarity = 13,
		Toast = 15,
	},
}]=]

UiTextV80.Blocks = {
	{
		id = "GuiTheme.Text",
		path = { "ReplicatedStorage", "GuiTheme" },
		swaps = { S(OLD_TEXT_BLOCK, NEW_TEXT_BLOCK) },
	},
	{
		id = "GuiTheme.Type",
		path = { "ReplicatedStorage", "GuiTheme" },
		swaps = { S(OLD_TYPE_BLOCK, NEW_TYPE_BLOCK) },
	},
}

-- ===== Static label swaps (every matching TextLabel / TextButton) =====
UiTextV80.Labels = {
	S("ZONE 1  ·  NEWSSTAND ALLEY", "ZONE 1 · NEWSSTAND ALLEY"),
	S("ZONE 2  ·  BOOKSTORE ROW", "ZONE 2 · BOOKSTORE ROW"),
	S("ZONE 3  ·  PRINT HOUSE", "ZONE 3 · PRINT HOUSE"),
	S("ZONE 4  ·  WEBTOON STUDIO", "ZONE 4 · WEBTOON STUDIO"),
	S("ZONE 5  ·  ARCHIVE TOWER", "ZONE 5 · ARCHIVE TOWER"),
	S("ZONE 6  ·  FINALE SPIRE", "ZONE 6 · FINALE SPIRE"),
	S("WALK UP AND PRESS E TO HIRE OR UPGRADE", "BUY AT YOUR PLOT ➤"),
}

-- ===== helpers =====
local function countPlain(haystack: string, needle: string): number
	if needle == "" then
		return 0
	end
	local count, pos = 0, 1
	while true do
		local a = string.find(haystack, needle, pos, true)
		if not a then
			break
		end
		count += 1
		pos = a + #needle
	end
	return count
end

UiTextV80.countPlain = countPlain

local function replaceAllPlain(haystack: string, needle: string, replacement: string): string
	local out, pos = {}, 1
	while true do
		local a, b = string.find(haystack, needle, pos, true)
		if not a then
			table.insert(out, string.sub(haystack, pos))
			break
		end
		table.insert(out, string.sub(haystack, pos, a - 1))
		table.insert(out, replacement)
		pos = b + 1
	end
	return table.concat(out)
end

local function findPath(root: any, path: { string }): any
	local node = root
	for _, name in ipairs(path) do
		if node == nil then
			return nil
		end
		node = node:FindFirstChild(name)
	end
	return node
end

local function className(inst: any): string
	local ok, cls = pcall(function()
		return inst.ClassName
	end)
	return if ok then tostring(cls) else ""
end

local function collectDescendants(root: any): { any }
	local out = {}
	local stack = { root }
	while #stack > 0 do
		local node = table.remove(stack)
		for _, child in ipairs(node:GetChildren()) do
			table.insert(out, child)
			table.insert(stack, child)
		end
	end
	return out
end

-- Plan one swap list on a source string. Returns: alreadyApplied (bool).
local function planSwaps(source: string, swaps: any, where: string, report: any): boolean
	local pending = {}
	local missing = 0
	for _, sw in ipairs(swaps) do
		local old = sw[1]
		local c = countPlain(source, old)
		if c == 1 then
			table.insert(pending, sw)
		elseif c == 0 then
			missing += 1
		else
			table.insert(report.errors, string.format("%s: anchor found %d times: %s", where, c, string.sub(old, 1, 60)))
		end
	end
	if #pending == 0 and missing == #swaps then
		-- every old anchor is gone: accept only when every new anchor is present (already applied)
		local ok = true
		for _, sw in ipairs(swaps) do
			if countPlain(source, sw[2]) < 1 then
				ok = false
				table.insert(
					report.errors,
					string.format("%s: anchor missing and new text absent: %s", where, string.sub(sw[1], 1, 60))
				)
			end
		end
		return ok
	end
	if missing > 0 then
		for _, sw in ipairs(swaps) do
			if countPlain(source, sw[1]) == 0 then
				table.insert(report.errors, string.format("%s: anchor missing: %s", where, string.sub(sw[1], 1, 60)))
			end
		end
		return false
	end
	for _, sw in ipairs(pending) do
		table.insert(report.changes, {
			kind = "script",
			where = where,
			old = sw[1],
			new = sw[2],
		})
	end
	return false
end

-- Build the plan for a place. Does not mutate the place.
function UiTextV80.plan(game: any): any
	local report = {
		version = UiTextV80.Version,
		changes = {},
		errors = {},
		alreadyApplied = {},
		marker = nil,
	}
	local rs = game:FindFirstChild("ReplicatedStorage")
	if rs then
		local ok, val = pcall(function()
			return rs:GetAttribute(UiTextV80.MarkerName)
		end)
		if ok then
			report.marker = val
		end
	end

	-- scripts
	for _, entry in ipairs(UiTextV80.Scripts) do
		local inst = findPath(game, entry.path)
		local where = table.concat(entry.path, ".")
		if not inst then
			table.insert(report.errors, where .. ": script not found")
		else
			if planSwaps(inst.Source, entry.swaps, where, report) then
				table.insert(report.alreadyApplied, where)
			end
		end
	end

	-- TextSize blocks
	for _, entry in ipairs(UiTextV80.Blocks) do
		local inst = findPath(game, entry.path)
		local where = table.concat(entry.path, ".") .. " [" .. entry.id .. "]"
		if not inst then
			table.insert(report.errors, where .. ": script not found")
		else
			local src = inst.Source
			for _, sw in ipairs(entry.swaps) do
				local cOld = countPlain(src, sw[1])
				local cNew = countPlain(src, sw[2])
				if cOld == 1 then
					table.insert(report.changes, {
						kind = "textsize",
						where = where,
						old = entry.id .. " current sizes",
						new = entry.id .. " V80 sizes",
					})
				elseif cOld == 0 and cNew == 1 then
					table.insert(report.alreadyApplied, where)
				else
					table.insert(report.errors, string.format("%s: block missing or changed (old=%d new=%d)", where, cOld, cNew))
				end
			end
		end
	end

	-- static labels
	local all = collectDescendants(game)
	local labelHits = {}
	for _, inst in ipairs(all) do
		local cls = className(inst)
		if cls == "TextLabel" or cls == "TextButton" or cls == "TextBox" then
			local ok, txt = pcall(function()
				return inst.Text
			end)
			if ok and type(txt) == "string" then
				for _, sw in ipairs(UiTextV80.Labels) do
					if txt == sw[1] then
						labelHits[sw[1]] = (labelHits[sw[1]] or 0) + 1
					end
				end
			end
		end
	end
	for _, sw in ipairs(UiTextV80.Labels) do
		local hits = labelHits[sw[1]] or 0
		if hits > 0 then
			for _ = 1, hits do
				table.insert(report.changes, { kind = "label", where = "static TextLabel", old = sw[1], new = sw[2] })
			end
		else
			local foundNew = false
			for _, inst in ipairs(all) do
				local cls = className(inst)
				if cls == "TextLabel" or cls == "TextButton" or cls == "TextBox" then
					local ok, txt = pcall(function()
						return inst.Text
					end)
					if ok and txt == sw[2] then
						foundNew = true
						break
					end
				end
			end
			if foundNew then
				table.insert(report.alreadyApplied, "label: " .. sw[2])
			else
				table.insert(report.errors, "static label not found: " .. sw[1])
			end
		end
	end

	return report
end

-- Apply the plan. Call only when plan(game).errors is empty. Returns the number of edits.
function UiTextV80.apply(game: any): number
	local report = UiTextV80.plan(game)
	if #report.errors > 0 then
		error("UiTextV80.apply: plan has errors:\n" .. table.concat(report.errors, "\n"))
	end
	if #report.changes == 0 then
		return 0
	end

	-- scripts
	for _, entry in ipairs(UiTextV80.Scripts) do
		local inst = findPath(game, entry.path)
		if inst then
			local src = inst.Source
			local n = 0
			for _, sw in ipairs(entry.swaps) do
				if sw[1] ~= sw[2] and countPlain(src, sw[1]) == 1 then
					src = replaceAllPlain(src, sw[1], sw[2])
					n += 1
				end
			end
			if n > 0 then
				inst.Source = src
			end
		end
	end

	-- TextSize blocks
	for _, entry in ipairs(UiTextV80.Blocks) do
		local inst = findPath(game, entry.path)
		if inst then
			local src = inst.Source
			local n = 0
			for _, sw in ipairs(entry.swaps) do
				if countPlain(src, sw[1]) == 1 then
					src = replaceAllPlain(src, sw[1], sw[2])
					n += 1
				end
			end
			if n > 0 then
				inst.Source = src
			end
		end
	end

	-- static labels
	local newByOld = {}
	for _, sw in ipairs(UiTextV80.Labels) do
		newByOld[sw[1]] = sw[2]
	end
	for _, inst in ipairs(collectDescendants(game)) do
		local cls = className(inst)
		if cls == "TextLabel" or cls == "TextButton" or cls == "TextBox" then
			local ok, txt = pcall(function()
				return inst.Text
			end)
			if ok and type(txt) == "string" and newByOld[txt] ~= nil then
				inst.Text = newByOld[txt]
			end
		end
	end

	-- marker attribute on ReplicatedStorage (same convention as other passes)
	local rs = game:FindFirstChild("ReplicatedStorage")
	if rs then
		pcall(function()
			rs:SetAttribute(UiTextV80.MarkerName, UiTextV80.Version)
		end)
	end

	return #report.changes
end

return UiTextV80
