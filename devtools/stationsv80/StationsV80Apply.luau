--!strict
-- StationsV80Apply.luau: shared apply core for the 0.80.0 Economy Stations Look Pass.
-- Used by apply_stations_v80.luau (CLI) and stationsv80_tests.luau (Lune tests).
-- Places every station by exact path, idempotent (a station that carries the marker is skipped),
-- fails closed (every anchor is validated before anything is changed).

local roblox = require("@lune/roblox")

local StationsV80Apply = {}

export type StationResult = {
	key: string,
	name: string,
	status: string, -- "applied" | "already" | "planned"
	created: number,
	removed: number,
	edited: number,
	attrs: number,
}

export type Result = {
	ok: boolean,
	version: string,
	marker: string,
	changes: number,
	created: number,
	removed: number,
	edited: number,
	attrs: number,
	containers: number,
	appliedStations: number,
	alreadyStations: number,
	errors: { string },
	stations: { StationResult },
}

local MATERIAL: { [string]: any } = {
	SmoothPlastic = roblox.Enum.Material.SmoothPlastic,
	Neon = roblox.Enum.Material.Neon,
	Marble = roblox.Enum.Material.Marble,
	Glass = roblox.Enum.Material.Glass,
	Metal = roblox.Enum.Material.Metal,
}

local SHAPE: { [string]: any } = {
	Block = roblox.Enum.PartType.Block,
	Cylinder = roblox.Enum.PartType.Cylinder,
	Ball = roblox.Enum.PartType.Ball,
}

local function resolve(base: any, rel: string): any?
	local cur: any = base
	for seg in string.gmatch(rel, "[^/]+") do
		if cur == nil then
			return nil
		end
		cur = cur:FindFirstChild(seg)
	end
	return cur
end

local function under(container: any, name: string): { any }
	local out = {}
	for _, c in ipairs(container:GetChildren()) do
		if c.Name == name then
			table.insert(out, c)
		end
	end
	return out
end

local function cframeOf(p: any): any
	return roblox.CFrame.new(p.x, p.y, p.z)
		* roblox.CFrame.Angles(math.rad(p.rx or 0), math.rad(p.ry or 0), math.rad(p.rz or 0))
end

local function attrValue(v: any): any
	if v == "true" then
		return true
	elseif v == "false" then
		return false
	end
	return v
end

local function applySet(part: any, s: { [string]: any })
	local x, y, z = s.x, s.y, s.z
	local rx, ry, rz = s.rx, s.ry, s.rz
	local moved = false
	if x ~= nil and y ~= nil and z ~= nil then
		part.CFrame = roblox.CFrame.new(x, y, z)
			* roblox.CFrame.Angles(math.rad(rx or 0), math.rad(ry or 0), math.rad(rz or 0))
		moved = true
	elseif rx ~= nil or ry ~= nil or rz ~= nil then
		local p = part.CFrame.Position
		part.CFrame = roblox.CFrame.new(p.X, p.Y, p.Z)
			* roblox.CFrame.Angles(math.rad(rx or 0), math.rad(ry or 0), math.rad(rz or 0))
		moved = true
	end
	if s.sx ~= nil and s.sy ~= nil and s.sz ~= nil then
		part.Size = roblox.Vector3.new(s.sx, s.sy, s.sz)
	end
	if s.r ~= nil and s.g ~= nil and s.b ~= nil then
		part.Color = roblox.Color3.fromRGB(s.r, s.g, s.b)
	end
	if s.material ~= nil then
		local m = MATERIAL[s.material]
		if m == nil then
			error("unknown material: " .. tostring(s.material))
		end
		part.Material = m
	end
	if s.transparency ~= nil then
		part.Transparency = s.transparency
	end
	if s.collide ~= nil then
		part.CanCollide = s.collide == true
	end
	if moved then
		-- keep the part anchored and clean after a transform
		part.Anchored = true
	end
end

function StationsV80Apply.apply(game: any, data: any, opts: { dryRun: boolean? }?): Result
	local dryRun = if opts and opts.dryRun ~= nil then opts.dryRun == true else true
	local version: string = data.version
	local marker: string = data.marker
	local res: Result = {
		ok = true,
		version = version,
		marker = marker,
		changes = 0,
		created = 0,
		removed = 0,
		edited = 0,
		attrs = 0,
		containers = 0,
		appliedStations = 0,
		alreadyStations = 0,
		errors = {},
		stations = {},
	}
	local function fail(msg: string)
		table.insert(res.errors, msg)
	end

	local ws = game:GetService("Workspace")
	local root = resolve(ws, "MapAdditions")
	if root == nil then
		fail("anchor missing: Workspace/MapAdditions")
		res.ok = false
		return res
	end
	local rootMarker = root:GetAttribute(marker)
	if rootMarker ~= nil and rootMarker ~= version then
		fail(
			string.format(
				"MapAdditions has %s=%s but this script is %s; refusing to mix versions",
				marker,
				tostring(rootMarker),
				version
			)
		)
		res.ok = false
		return res
	end

	-- ---------------------------------------------------------------- pre-flight: validate every anchor first
	-- New containers (folders / models) are created in order; their parents must exist or be planned earlier.
	type NewBox = { path: string, parentPath: string, name: string, kind: string }
	local boxes: { NewBox } = {}
	local planned: { [string]: string } = {}
	for _, c in ipairs(data.newContainers or {}) do
		local existing = resolve(ws, c.path)
		if existing ~= nil then
			if existing.ClassName ~= c.kind then
				fail(
					string.format(
						"container conflict: Workspace/%s is %s, expected %s",
						c.path,
						existing.ClassName,
						c.kind
					)
				)
			end
		else
			local parentPath = string.match(c.path, "^(.*)/[^/]+$") or ""
			local name = string.match(c.path, "([^/]+)$") or c.path
			if resolve(ws, parentPath) == nil and planned[parentPath] == nil then
				fail("container parent missing: Workspace/" .. parentPath)
			else
				table.insert(boxes, { path = c.path, parentPath = parentPath, name = name, kind = c.kind })
				planned[c.path] = c.kind
			end
		end
	end
	type Plan = { st: any, home: any, already: boolean }
	local plans: { Plan } = {}
	for _, st in ipairs(data.stations) do
		local home = resolve(ws, st.home)
		local wantClass = if st.kind == "Folder" then "Folder" else "Model"
		if home == nil then
			if planned[st.home] ~= wantClass then
				fail("anchor missing: Workspace/" .. st.home)
				continue
			end
		elseif home.ClassName ~= wantClass then
			fail(string.format("anchor invalid: Workspace/%s is %s, expected %s", st.home, home.ClassName, wantClass))
			continue
		end
		for _, c in ipairs(st.companions or {}) do
			if resolve(ws, c) == nil then
				fail("companion anchor missing: Workspace/" .. c)
			end
		end
		if home == nil then
			table.insert(plans, { st = st, home = nil, already = false })
			continue
		end
		local already = home:GetAttribute(marker) == version
		if already then
			for _, a in ipairs(st.add) do
				if home:FindFirstChild(a.name) == nil then
					fail(
						string.format(
							"marker present on Workspace/%s but part %s is missing; restore Place1.rbxl and re-apply",
							st.home,
							a.name
						)
					)
				end
			end
			table.insert(plans, { st = st, home = home, already = true })
			continue
		end
		local removeCount: { [string]: number } = {}
		for _, rn in ipairs(st.remove) do
			removeCount[rn] = (removeCount[rn] or 0) + 1
		end
		for rn, n in pairs(removeCount) do
			local got = #under(home, rn)
			if got ~= n then
				fail(
					string.format(
						"remove anchor mismatch on Workspace/%s: %s found %d, expected %d",
						st.home,
						rn,
						got,
						n
					)
				)
			end
		end
		for _, e in ipairs(st.edits) do
			local hits = under(home, e.name)
			if #hits ~= 1 then
				fail(
					string.format(
						"edit anchor mismatch on Workspace/%s: %s found %d, expected 1",
						st.home,
						e.name,
						#hits
					)
				)
			elseif not hits[1]:IsA("BasePart") then
				fail(string.format("edit anchor is not a BasePart: Workspace/%s/%s", st.home, e.name))
			end
		end
		local seen: { [string]: boolean } = {}
		for _, a in ipairs(st.add) do
			if seen[a.name] then
				fail(string.format("duplicate new part name in spec: %s/%s", st.key, a.name))
			end
			seen[a.name] = true
			local existing = #under(home, a.name)
			local willRemove = removeCount[a.name] or 0
			if existing ~= willRemove then
				fail(
					string.format(
						"anchor conflict: Workspace/%s/%s exists (%d) but only %d removed",
						st.home,
						a.name,
						existing,
						willRemove
					)
				)
			end
			if MATERIAL[a.material or "SmoothPlastic"] == nil then
				fail(string.format("unknown material in spec: %s/%s = %s", st.key, a.name, tostring(a.material)))
			end
			if SHAPE[a.shape or "Block"] == nil then
				fail(string.format("unknown shape in spec: %s/%s = %s", st.key, a.name, tostring(a.shape)))
			end
		end
		table.insert(plans, { st = st, home = home, already = false })
	end
	if #res.errors > 0 then
		res.ok = false
		return res
	end

	-- ---------------------------------------------------------------- dry run: report the plan, mutate nothing
	if dryRun then
		for _, box in ipairs(boxes) do
			local _ = box
			res.containers += 1
			res.attrs += 1
		end
		for _, plan in ipairs(plans) do
			local st = plan.st
			local sr: StationResult = {
				key = st.key,
				name = st.name,
				status = if plan.already then "already" else "planned",
				created = 0,
				removed = 0,
				edited = 0,
				attrs = 0,
			}
			if plan.already then
				res.alreadyStations += 1
			else
				sr.created = #st.add
				sr.removed = #st.remove
				sr.edited = #st.edits
				for _ in pairs(st.attrs or {}) do
					sr.attrs += 1
				end
				sr.attrs += 1 -- station marker
				res.appliedStations += 1
				res.created += sr.created
				res.removed += sr.removed
				res.edited += sr.edited
				res.attrs += sr.attrs
			end
			table.insert(res.stations, sr)
		end
		if root:GetAttribute(marker) ~= version then
			res.attrs += 1
		end
		res.changes = res.created + res.removed + res.edited + res.attrs + res.containers
		return res
	end

	-- ---------------------------------------------------------------- apply (the caller writes the place file)
	for _, box in ipairs(boxes) do
		local parent = resolve(ws, box.parentPath)
		if parent == nil then
			fail("container parent disappeared: Workspace/" .. box.parentPath)
			continue
		end
		local inst = roblox.Instance.new(box.kind)
		inst.Name = box.name
		inst:SetAttribute(marker, version)
		inst.Parent = parent
		res.containers += 1
		res.attrs += 1
	end
	for _, plan in ipairs(plans) do
		local st = plan.st
		local home = plan.home or resolve(ws, st.home)
		if home == nil then
			fail("station home missing after container pass: Workspace/" .. st.home)
			continue
		end
		plan.home = home
		local sr: StationResult = {
			key = st.key,
			name = st.name,
			status = if plan.already then "already" else if dryRun then "planned" else "applied",
			created = 0,
			removed = 0,
			edited = 0,
			attrs = 0,
		}
		if plan.already then
			res.alreadyStations += 1
			table.insert(res.stations, sr)
			continue
		end
		-- 1. remove old non-locked parts by exact name (one child per list entry).
		--    V78* attributes (0.78 restyle markers) of a replaced part are carried to the new same-name part.
		local carried: { [string]: { [string]: any } } = {}
		for _, rn in ipairs(st.remove) do
			local hits = under(home, rn)
			if #hits == 0 then
				fail(string.format("remove anchor disappeared: %s/%s", st.home, rn))
			else
				local old = hits[1]
				local stash: { [string]: any } = {}
				for _, key in ipairs({ "V78Touched", "V78Old_Color", "V78Old_Material", "V78Old_Transparency" }) do
					local v = old:GetAttribute(key)
					if v ~= nil then
						stash[key] = v
					end
				end
				if next(stash) ~= nil then
					carried[rn] = stash
				end
				old:Destroy()
				sr.removed += 1
			end
		end
		-- 2. edit kept parts (keeps their children: prompts, SurfaceGuis, attributes)
		for _, e in ipairs(st.edits) do
			local hits = under(home, e.name)
			if #hits ~= 1 then
				fail(string.format("edit anchor disappeared: %s/%s", st.home, e.name))
				continue
			end
			applySet(hits[1], e.set)
			hits[1]:SetAttribute(marker, version)
			sr.edited += 1
		end
		-- 3. new parts
		for _, a in ipairs(st.add) do
			local part = roblox.Instance.new("Part")
			part.Name = a.name
			part.Anchored = true
			part.Shape = SHAPE[a.shape or "Block"]
			part.Size = roblox.Vector3.new(a.sx, a.sy, a.sz)
			part.CFrame = cframeOf(a)
			part.Color = roblox.Color3.fromRGB(a.r, a.g, a.b)
			part.Material = MATERIAL[a.material or "SmoothPlastic"]
			part.Transparency = a.transparency or 0
			part.CanCollide = a.collide == true
			part.CanQuery = a.collide == true
			part.CanTouch = a.collide == true
			local neon = (a.material or "SmoothPlastic") == "Neon"
			part.CastShadow = (not neon) and (a.transparency or 0) < 0.5 and a.shape ~= "Ball"
			part.TopSurface = roblox.Enum.SurfaceType.Smooth
			part.BottomSurface = roblox.Enum.SurfaceType.Smooth
			part:SetAttribute(marker, version)
			if carried[a.name] ~= nil then
				for key, v in pairs(carried[a.name]) do
					part:SetAttribute(key, v)
				end
			end
			part.Parent = home
			sr.created += 1
		end
		-- 4. model attributes (PropReplaced etc.) + station marker
		for k, v in pairs(st.attrs or {}) do
			home:SetAttribute(k, attrValue(v))
			sr.attrs += 1
		end
		home:SetAttribute(marker, version)
		sr.attrs += 1
		res.appliedStations += 1
		res.created += sr.created
		res.removed += sr.removed
		res.edited += sr.edited
		res.attrs += sr.attrs
		table.insert(res.stations, sr)
	end
	if root:GetAttribute(marker) ~= version then
		root:SetAttribute(marker, version)
		res.attrs += 1
	end
	res.changes = res.created + res.removed + res.edited + res.attrs + res.containers
	if #res.errors > 0 then
		res.ok = false
	end
	return res
end

return StationsV80Apply
