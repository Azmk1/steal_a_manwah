--!strict
-- PackCarryClient: shows the carried pack on the local character from PackCarryV81.Model (stock
-- Block parts only, standard R15 UpperTorso host) and removes it the moment the shared carrying
-- state clears (hatch end, drop, secure, guardian catch or respawn). One pack at a time.
-- Applied to StarterPlayer.StarterPlayerScripts as a LocalScript by apply_qcpickupv81.luau.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PackCarry = require(ReplicatedStorage:WaitForChild("PackCarryV81"))

local player = Players.LocalPlayer
local model: Model? = nil
local attachedHost: BasePart? = nil
local welds: { WeldConstraint } = {}

local function destroyModel()
	for _, weld in ipairs(welds) do
		if weld.Parent ~= nil then
			weld:Destroy()
		end
	end
	table.clear(welds)
	if model ~= nil then
		if model.Parent ~= nil then
			model:Destroy()
		end
		model = nil
	end
	attachedHost = nil
end

local function hostPart(): BasePart?
	local char = player.Character
	if char == nil then
		return nil
	end
	local torso = char:FindFirstChild(PackCarry.Model.host)
	if torso ~= nil and torso:IsA("BasePart") then
		return torso
	end
	local root = char:FindFirstChild(PackCarry.Model.fallbackHost)
	if root ~= nil and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function buildModel(packId: string, host: BasePart)
	local char = player.Character
	if char == nil then
		return
	end
	destroyModel()
	local spec = PackCarry.Model
	local pack = Instance.new("Model")
	pack.Name = spec.name
	pack:SetAttribute("PackId", packId)
	for _, def in ipairs(spec.parts) do
		local part = Instance.new("Part")
		part.Name = def.name
		part.Shape = Enum.PartType.Block
		part.Size = Vector3.new(def.size[1], def.size[2], def.size[3])
		part.Color = Color3.fromRGB(def.rgb[1], def.rgb[2], def.rgb[3])
		part.Material = (Enum.Material :: any)[def.material]
		part.Anchored = false
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Massless = true
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.CFrame = host.CFrame * CFrame.new(def.offset[1], def.offset[2], def.offset[3])
		part.Parent = pack
		local weld = Instance.new("WeldConstraint")
		weld.Name = "PackCarryWeld"
		weld.Part0 = host
		weld.Part1 = part
		weld.Parent = part
		table.insert(welds, weld)
	end
	local firstPart = pack:FindFirstChild(spec.parts[1].name)
	pack.PrimaryPart = if firstPart ~= nil and firstPart:IsA("BasePart") then firstPart else nil
	pack.Parent = char
	model = pack
	attachedHost = host
end

local function refresh()
	local packId = PackCarry.getCarriedPack(player)
	if packId == nil then
		destroyModel()
		return
	end
	local host = hostPart()
	if host == nil then
		destroyModel()
		return
	end
	if model ~= nil and model.Parent ~= nil and attachedHost == host then
		model:SetAttribute("PackId", packId)
		return
	end
	buildModel(packId, host)
end

player:GetAttributeChangedSignal(PackCarry.Attribute):Connect(refresh)
player.CharacterAdded:Connect(function()
	destroyModel()
	task.defer(refresh)
end)
player.CharacterRemoving:Connect(destroyModel)
refresh()
