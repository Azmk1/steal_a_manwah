--!strict
-- RigCache: server-side template cache for unit, guardian, helper, prop, pack and preview models.
-- Each module builds its rig once (InsertService:LoadAsset inside mod.spawn); the built template
-- lives in ServerStorage.TemplateCache and every later spawn is a :Clone() with no asset fetch.
-- Preloads start in parallel with task.spawn. Each caller waits at most the hard timeout from
-- AssetCache.TimeoutSeconds, then falls back by returning nil.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local AssetCache = require(ReplicatedStorage:WaitForChild("AssetCache"))

type Builder = (Instance, CFrame) -> any

type Entry = {
	status: string,
	template: Model?,
	err: string?,
	startedAt: number,
}

local entries: { [string]: Entry } = {}

local RigCache = {}

local function templateFolder(): Folder
	local existing = ServerStorage:FindFirstChild("TemplateCache")
	if existing and existing:IsA("Folder") then
		return existing
	end
	local created = Instance.new("Folder")
	created.Name = "TemplateCache"
	created.Parent = ServerStorage
	return created
end

local function loadTracks(rig: Instance): { [string]: AnimationTrack }
	local tracks: { [string]: AnimationTrack } = {}
	local humanoid = rig:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return tracks
	end
	local animatorInstance = humanoid:FindFirstChildOfClass("Animator")
	if not animatorInstance or not animatorInstance:IsA("Animator") then
		return tracks
	end
	local animator = animatorInstance :: Animator
	for _, child in ipairs(animator:GetChildren()) do
		if child:IsA("Animation") then
			local animation = child :: Animation
			local ok, track = pcall(function()
				return animator:LoadAnimation(animation)
			end)
			if ok and track then
				track.Looped = true
				track.Priority = if child.Name == "idle"
					then Enum.AnimationPriority.Idle
					else Enum.AnimationPriority.Movement
				tracks[child.Name] = track
			end
		end
	end
	return tracks
end

local function cloneInto(
	entry: Entry,
	parent: Instance,
	cframe: CFrame?
): (Model?, Humanoid?, { [string]: AnimationTrack }?)
	local template = entry.template
	if not template then
		return nil, nil, nil
	end
	local ok, copy = pcall(function()
		local model = template:Clone()
		model.WorldPivot = template:GetPivot()
		model:PivotTo(cframe or CFrame.new())
		model.Parent = parent
		return model
	end)
	if not ok or not copy then
		return nil, nil, nil
	end
	local humanoid = copy:FindFirstChildOfClass("Humanoid")
	local tracks = loadTracks(copy)
	return copy, humanoid, tracks
end

local function runBuild(entry: Entry, builder: Builder)
	local ok, result = pcall(builder, templateFolder(), CFrame.new())
	if not ok then
		entry.status = "failed"
		entry.err = tostring(result)
		entry.template = nil
		return
	end
	local template = result :: Instance?
	if template == nil or typeof(template) ~= "Instance" or not (template :: Instance):IsA("Model") then
		entry.status = "failed"
		entry.err = "builder returned no Model"
		entry.template = nil
		return
	end
	entry.template = template :: Model
	entry.err = nil
	entry.status = "ready"
end

-- Start one template build in the background (parallel preload). Safe to call more than once per key.
local function preload(key: string?, builder: Builder): boolean
	if type(key) ~= "string" or key == "" or type(builder) ~= "function" then
		return false
	end
	if entries[key] ~= nil then
		return entries[key].status ~= "failed"
	end
	local entry: Entry = { status = "building", template = nil, err = nil, startedAt = os.clock() }
	entries[key] = entry
	task.spawn(function()
		runBuild(entry, builder)
	end)
	return true
end

-- Wait for a template build to finish, at most timeoutSeconds (hard timeout). Returns the entry or nil.
local function ensure(key: string?, builder: Builder?, timeoutSeconds: number?): Entry?
	if type(key) ~= "string" or key == "" then
		return nil
	end
	local entry = entries[key]
	if entry == nil then
		if type(builder) ~= "function" then
			return nil
		end
		preload(key, builder)
		entry = entries[key]
	end
	if entry == nil then
		return nil
	end
	local current = entry
	if current.status == "building" then
		local limit = timeoutSeconds or AssetCache.TimeoutSeconds
		while current.status == "building" do
			if AssetCache.isExpired(current.startedAt, os.clock(), limit) then
				return nil
			end
			task.wait(0.02)
		end
	end
	if current.status ~= "ready" or current.template == nil then
		return nil
	end
	return current
end

-- Clone a built template into parent at cframe. Returns model, humanoid, tracks (or nil on failure).
local function spawn(
	key: string?,
	builder: Builder?,
	parent: Instance,
	cframe: CFrame?,
	timeoutSeconds: number?
): (Model?, Humanoid?, { [string]: AnimationTrack }?)
	local entry = ensure(key, builder, timeoutSeconds)
	if not entry then
		return nil, nil, nil
	end
	return cloneInto(entry, parent, cframe)
end

local function getTemplate(key: string?): Model?
	if type(key) ~= "string" then
		return nil
	end
	local entry = entries[key]
	if entry and entry.status == "ready" then
		return entry.template
	end
	return nil
end

-- Store an already built template (for example a stripped preview model) under its key.
local function putTemplate(key: string?, template: Instance?): boolean
	if type(key) ~= "string" or key == "" then
		return false
	end
	if typeof(template) ~= "Instance" or not template:IsA("Model") then
		return false
	end
	local existing = entries[key]
	if existing and existing.template and existing.template ~= template then
		existing.template:Destroy()
	end
	entries[key] = { status = "ready", template = template, err = nil, startedAt = os.clock() }
	return true
end

local function cloneTemplate(key: string?, parent: Instance, cframe: CFrame?): Model?
	if type(key) ~= "string" then
		return nil
	end
	local entry = entries[key]
	if not entry or entry.status ~= "ready" or not entry.template then
		return nil
	end
	local model = cloneInto(entry, parent, cframe)
	return model
end

RigCache.preload = preload
RigCache.ensure = ensure
RigCache.spawn = spawn
RigCache.getTemplate = getTemplate
RigCache.putTemplate = putTemplate
RigCache.cloneTemplate = cloneTemplate
RigCache.templateFolder = templateFolder

return RigCache
