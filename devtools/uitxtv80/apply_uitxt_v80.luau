--!strict
-- apply_uitxt_v80.luau: 0.79.0 UI text pass (text labels + TextSizes only).
-- Run from devtools/:
--   lune run uitxtv80/apply_uitxt_v80.luau [placePath]           dry run (default)
--   lune run uitxtv80/apply_uitxt_v80.luau [placePath] --apply   write Place1.rbxl
--
-- Safe to run again: a patched place reports "no changes (already applied)" and is not written.
-- Anchor rule: every old text must be found exactly once in its script, or be fully replaced.
-- Any missing or duplicated anchor stops the run before anything is written.
--
-- What it edits (Place1.rbxl only):
--   StarterGui.Hud.HudClient            label text (action grid, panel titles, buttons, hints, notes)
--   ReplicatedStorage.FeelLogic         banner text
--   ReplicatedStorage.FirstHelpLogic    guide steps and goal text
--   ReplicatedStorage.ReturnLogic       welcome back card text
--   ReplicatedStorage.GuiTheme          TextSize tables (GuiTheme.Text, GuiTheme.Type)
--   static TextLabels                   zone gate tags (double space -> single), assistant board footer
-- What it never edits: prices, income, Speed, odds, save fields, remotes, models, fonts, script logic.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local placePath = "../Place1.rbxl"
local apply = false
for _, arg in ipairs(process.args) do
	if arg == "--apply" then
		apply = true
	elseif not string.find(arg, "^%-") then
		placePath = arg
	end
end

local modulePath = "uitxtv80/UiTextV80.luau"
local chunk = loadstring(fs.readFile(modulePath), "@" .. modulePath)
if not chunk then
	error("Could not load " .. modulePath .. " (run from devtools/)")
end
local UiTextV80 = chunk()

local game = roblox.deserializePlace(fs.readFile(placePath))
local report = UiTextV80.plan(game)

if #report.errors > 0 then
	print("UI text V80: " .. #report.errors .. " error(s); nothing written")
	for _, err in ipairs(report.errors) do
		print("  ERROR " .. err)
	end
	process.exit(1)
end

local nScript, nSize, nLabel = 0, 0, 0
for _, c in ipairs(report.changes) do
	if c.kind == "script" then
		nScript += 1
	elseif c.kind == "textsize" then
		nSize += 1
	elseif c.kind == "label" then
		nLabel += 1
	end
end

if #report.changes == 0 then
	print(
		string.format(
			"UI text V80 (%s): no changes (already applied; %d parts match the V80 text)",
			tostring(report.marker or "no marker"),
			#report.alreadyApplied
		)
	)
	process.exit(0)
end

print(
	string.format(
		"UI text V80: %d edits (%d script text swaps, %d TextSize tables, %d static labels)%s",
		#report.changes,
		nScript,
		nSize,
		nLabel,
		if #report.alreadyApplied > 0 then string.format("; %d parts already applied", #report.alreadyApplied) else ""
	)
)
if not apply then
	print("dry run: nothing written (add --apply to write " .. placePath .. ")")
	process.exit(0)
end

local written = UiTextV80.apply(game)
fs.writeFile(placePath, roblox.serializePlace(game))
print(string.format("wrote %s (%d edits, marker %s=%s)", placePath, written, UiTextV80.MarkerName, UiTextV80.Version))
