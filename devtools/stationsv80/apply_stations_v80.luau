--!strict
-- apply_stations_v80.luau: 0.80.0 Economy Stations Look Pass (STATIONS_V80), headless, no Studio.
-- Run from devtools/:
--   lune run stationsv80/apply_stations_v80.luau                     -- DRY RUN: checks anchors, prints the plan, writes nothing
--   lune run stationsv80/apply_stations_v80.luau --apply             -- writes ../Place1.rbxl
--   lune run stationsv80/apply_stations_v80.luau --place /tmp/copy.rbxl --apply
-- Optional: --data <path> (default stationsv80/stations_v80.json)
--
-- What it does (Place1.rbxl only, idempotent):
--   * Rebuilds the plain-part economy stations around the 0.78 locked anchors:
--     RebirthAltar, HelperStand, Plot1..5 Treadmill, Plot1..5 HelperStation, UpgradeBoardModel,
--     SectionsV78/Stations/TrailsStop, SectionsV78/Stations/SummonPads, LaneProps/ManhwaStall_1 and _2.
--   * Sets PropReplaced = true on the six stations PropServer would otherwise swap for uploaded props.
--   * Sets MapAdditions.StationsV80 = "0.80.0" (and on each station home). The second run writes nothing.
-- It never edits scripts, prompts, GUIs, locked 0.78 anchors, or any other part of the map.
-- Any missing or duplicated anchor stops the run before the place file is written.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Apply = require("./StationsV80Apply")

local args = process.args
local function flag(name: string): string?
	for i, a in ipairs(args) do
		if a == name then
			return args[i + 1]
		end
	end
	return nil
end

local placePath = flag("--place") or "../Place1.rbxl"
local dataPath = flag("--data") or "stationsv80/stations_v80.json"
local apply = table.find(args, "--apply") ~= nil

local data: any = serde.decode("json", fs.readFile(dataPath))
local bytes = fs.readFile(placePath)
local game = roblox.deserializePlace(bytes)

local res = Apply.apply(game, data, { dryRun = not apply })

for _, st in ipairs(res.stations) do
	print(
		string.format(
			"  %-20s %-8s parts +%d -%d ~%d attrs %d",
			st.key,
			st.status,
			st.created,
			st.removed,
			st.edited,
			st.attrs
		)
	)
end
if not res.ok then
	print(string.format("[stations_v80] FAILED: %d anchor error(s); nothing written", #res.errors))
	for _, e in ipairs(res.errors) do
		print("  ERROR: " .. e)
	end
	process.exit(1)
end

if res.changes == 0 then
	print(
		string.format(
			"[stations_v80] already applied (%s): all %d stations marked, no changes written.",
			data.version,
			#data.stations
		)
	)
	print(string.format("[stations_v80] place file untouched: %s", placePath))
	process.exit(0)
end

if not apply then
	print(
		string.format(
			"[stations_v80] DRY RUN: %d changes planned (%d new parts, %d removed, %d edited, %d attrs, %d new containers across %d stations).",
			res.changes,
			res.created,
			res.removed,
			res.edited,
			res.attrs,
			res.containers,
			res.appliedStations
		)
	)
	print("[stations_v80] nothing written. Add --apply to write " .. placePath)
	process.exit(0)
end

fs.writeFile(placePath, roblox.serializePlace(game))
print(
	string.format(
		"[stations_v80] APPLIED %s: %d changes (%d new parts, %d removed, %d edited, %d attrs across %d stations; %d already marked).",
		placePath,
		res.changes,
		res.created,
		res.removed,
		res.edited,
		res.attrs,
		res.appliedStations,
		res.alreadyStations
	)
)
print(string.format('[stations_v80] marker: Workspace/MapAdditions.%s = "%s"', data.marker, data.version))
