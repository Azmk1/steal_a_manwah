-- dump_feel.luau: prints FeelLogic moments as JSON for devtools/feel/render_feel.py.
-- Run from devtools/:  lune run feel/dump_feel.luau

local fs = require("@lune/fs")
local serde = require("@lune/serde")

local src = fs.readFile("extracted/ReplicatedStorage.FeelLogic.luau")
local chunk = loadstring(src, "@FeelLogic")
if not chunk then
	error("Could not compile FeelLogic")
end
local FeelLogic = chunk()

local out = {
	colors = FeelLogic.Colors,
	rarityColors = FeelLogic.RarityColors,
	order = FeelLogic.Order,
	shake = {
		maxDegrees = FeelLogic.ShakeMaxDegrees,
		maxSeconds = FeelLogic.ShakeMaxSeconds,
		maxDegreesPerSecond = FeelLogic.ShakeMaxDegreesPerSecond,
	},
	vfx = FeelLogic.VfxAssets,
	moments = {},
}
for _, id in ipairs(FeelLogic.Order) do
	local def = FeelLogic.Moments[id]
	out.moments[id] = {
		id = id,
		banner = def.banner,
		color = def.color,
		duration = def.duration,
		edgeSeconds = def.edgeSeconds,
		edgeAlpha = def.edgeAlpha,
		tint = def.tint,
		shake = def.shake,
		vfx = def.vfx,
		sheen = def.sheen,
		rarityAware = def.rarityAware,
		full = FeelLogic.effectsFor(id, false, "Mythic"),
		slow = FeelLogic.effectsFor(id, true, "Mythic"),
	}
end
print(serde.encode("json", out))
