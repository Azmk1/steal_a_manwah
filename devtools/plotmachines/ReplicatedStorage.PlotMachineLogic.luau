--!strict
-- PlotMachineLogic: pure layout, step-ring and prompt-label rules for the 0.51.0 plot machines.
-- No Roblox APIs here, so the Lune tests load it straight from extracted/.
-- Layout is relative to each plot center X (Plot1..5) and the plot front strip at Z 671.55..685.

local PlotMachineLogic = {}

-- Owner brief 0.51.0: the cluster sits in the right front pocket of every plot, between the plot
-- fence (Z 685) and the lane edge (Z 671.55). The gate path X -8.5..+8.5 stays clear.
PlotMachineLogic.Layout = {
	PlotCenterZ = 705,
	PlotFrontZ = 685,
	WalkwayEdgeZ = 671.55,
	FloorY = 16.1,
	EntryHalfWidth = 8.5,
	DoormatZMin = 680,
	HatchRing = { OffsetX = 0, Z = 705, Radius = 8 },
	Pedestal = { OffsetX = -13, Z = 716, HalfX = 3, HalfZ = 3 },
	Treadmill = {
		OffsetX = 14.2,
		Z = 674.75,
		Yaw = 90,
		HalfX = 4.8,
		HalfZ = 3.2,
		DeckHeight = 0.6,
	},
	SpeedRing = { OffsetX = 11.85, Z = 680.35, Radius = 1.85, TriggerRadius = 1.6, Height = 0.08 },
	HelperRing = { OffsetX = 16.9, Z = 680.35, Radius = 1.85, TriggerRadius = 1.6, Height = 0.08 },
	HelperStation = {
		OffsetX = 16.9,
		Z = 683.4,
		HalfX = 1.9,
		HalfZ = 0.9,
		BaseHeight = 1.0,
		BaseY = 16.6,
		TopY = 17.1,
		BackPanelY = 18.3,
		BackPanelSize = { X = 3.2, Y = 2.4, Z = 0.25 },
		HelperFeet = { OffX = 16.9, OffZ = 683.3 },
	},
	Labels = {
		SpeedSize = { X = 5.4, Y = 2.3 },
		HelperSize = { X = 5.8, Y = 2.9 },
		SpeedOffsetY = 3.3,
		HelperOffsetY = 7.8,
	},
}

-- Axis-aligned footprint of a machine part in plot-local X/Z.
export type Rect = { xMin: number, xMax: number, zMin: number, zMax: number }

function PlotMachineLogic.treadmillRect(): Rect
	local tm = PlotMachineLogic.Layout.Treadmill
	return {
		xMin = tm.OffsetX - tm.HalfX,
		xMax = tm.OffsetX + tm.HalfX,
		zMin = tm.Z - tm.HalfZ,
		zMax = tm.Z + tm.HalfZ,
	}
end

function PlotMachineLogic.helperStationRect(): Rect
	local hs = PlotMachineLogic.Layout.HelperStation
	return {
		xMin = hs.OffsetX - hs.HalfX,
		xMax = hs.OffsetX + hs.HalfX,
		zMin = hs.Z - hs.HalfZ,
		zMax = hs.Z + hs.HalfZ,
	}
end

function PlotMachineLogic.restsOverlap(a: Rect, b: Rect, gap: number?): boolean
	local g = gap or 0
	return a.xMin < b.xMax + g and b.xMin < a.xMax + g and a.zMin < b.zMax + g and b.zMin < a.zMax + g
end

function PlotMachineLogic.circleRect(offsetX: number, z: number, radius: number): Rect
	return { xMin = offsetX - radius, xMax = offsetX + radius, zMin = z - radius, zMax = z + radius }
end

function PlotMachineLogic.circleOverlapsRect(
	offsetX: number,
	z: number,
	radius: number,
	rect: Rect,
	gap: number?
): boolean
	local g = gap or 0
	local nx = math.clamp(offsetX, rect.xMin, rect.xMax)
	local nz = math.clamp(z, rect.zMin, rect.zMax)
	local dx = offsetX - nx
	local dz = z - nz
	return dx * dx + dz * dz < (radius + g) * (radius + g)
end

function PlotMachineLogic.circlesOverlap(
	ax: number,
	az: number,
	ar: number,
	bx: number,
	bz: number,
	br: number,
	gap: number?
): boolean
	local g = gap or 0
	local dx = ax - bx
	local dz = az - bz
	local r = ar + br + g
	return dx * dx + dz * dz < r * r
end

-- True when a standing character's X/Z is inside a step ring. Callers check the height separately.
function PlotMachineLogic.insideRing(dx: number, dz: number, triggerRadius: number?): boolean
	if type(dx) ~= "number" or type(dz) ~= "number" then
		return false
	end
	if dx ~= dx or dz ~= dz or math.abs(dx) == math.huge or math.abs(dz) == math.huge then
		return false
	end
	local r = triggerRadius or PlotMachineLogic.Layout.SpeedRing.TriggerRadius
	return dx * dx + dz * dz <= r * r
end

local function commaNumber(n: number): string
	local rounded = math.floor(tonumber(n) or 0)
	local negative = rounded < 0
	local text = tostring(math.abs(rounded))
	while true do
		local nextText, count = string.gsub(text, "^(%d+)(%d%d%d)", "%1,%2")
		if count == 0 then
			break
		end
		text = nextText
	end
	return (if negative then "-" else "") .. text
end

PlotMachineLogic.commaNumber = commaNumber

-- Speed upgrade ring label. Shows the current treadmill level, the next Speed upgrade and its coin price.
function PlotMachineLogic.speedLabel(level: number?, cost: number?, gain: number?)
	local lvl = math.max(0, math.floor(tonumber(level) or 0))
	local price = tonumber(cost) or 0
	local speedGain = tonumber(gain) or 0
	if price <= 0 then
		return {
			title = "SPEED UPGRADE · MAX",
			info = "TREADMILL MAX LEVEL",
			hint = "LEVEL " .. tostring(lvl),
		}
	end
	return {
		title = "SPEED UPGRADE · LV " .. tostring(lvl),
		info = "NEXT $" .. commaNumber(price) .. "  +" .. tostring(math.floor(speedGain)) .. " SPEED",
		hint = "STEP INTO THE RING",
	}
end

-- Helper station label. Takes the owned tier (0..3) and the GameConfig.Helpers table.
-- Shows tier, current income per second, next tier price and the income the next tier adds.
function PlotMachineLogic.helperLabel(tier: number?, helpers: { any }?)
	local list = helpers or {}
	local owned = math.clamp(math.floor(tonumber(tier) or 0), 0, #list)
	local current = owned > 0 and list[owned] or nil
	local nextDef = list[owned + 1]
	local curIncome = if current then tonumber(current.Income) or 0 else 0
	local curName = if current then string.upper(tostring(current.Name)) else "NONE"
	local title = "HELPER · " .. curName
	local nowLine = "NOW +$" .. commaNumber(curIncome) .. "/s"
	if not nextDef then
		return {
			title = title,
			nowLine = nowLine,
			nextLine = "MAX TIER",
			addLine = "NO MORE UPGRADES",
		}
	end
	local nextIncome = tonumber(nextDef.Income) or 0
	local nextPrice = tonumber(nextDef.Price) or 0
	local upgradeCost = math.max(0, nextPrice - (if current then tonumber(current.Price) or 0 else 0))
	return {
		title = title,
		nowLine = nowLine,
		nextLine = "NEXT " .. string.upper(tostring(nextDef.Name)) .. " $" .. commaNumber(upgradeCost),
		addLine = "ADDS +$" .. commaNumber(nextIncome - curIncome) .. "/s · STEP IN",
	}
end

function PlotMachineLogic.visitorHelperLabel(tier: number?, helpers: { any }?)
	local list = helpers or {}
	local owned = math.clamp(math.floor(tonumber(tier) or 0), 0, #list)
	local current = owned > 0 and list[owned] or nil
	local curName = if current then string.upper(tostring(current.Name)) else "NONE"
	return {
		title = "HELPER STATION · " .. curName,
		nowLine = "OWN PLOT TO UPGRADE",
		nextLine = "",
		addLine = "",
	}
end

return PlotMachineLogic
