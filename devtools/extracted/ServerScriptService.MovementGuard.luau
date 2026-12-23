-- MovementGuard: server-side movement checks.
-- The client tells the server when a dodge starts; the server stamps the i-frame
-- window with the server clock so the guardian catch cannot grab during the dash.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MovementMath = require(ReplicatedStorage:WaitForChild("MovementMath"))
local NetGuard = require(ReplicatedStorage:WaitForChild("NetGuard"))

local remotes = ReplicatedStorage:FindFirstChild("MovementRemotes")
if not remotes then
	remotes = Instance.new("Folder")
	remotes.Name = "MovementRemotes"
	remotes.Parent = ReplicatedStorage
end

local dodgeRemote = remotes:FindFirstChild("Dodge")
if not dodgeRemote then
	dodgeRemote = Instance.new("RemoteEvent")
	dodgeRemote.Name = "Dodge"
	dodgeRemote.Parent = remotes
end

local lastAccepted = {}

local function clearDodgeWin(player)
	player:SetAttribute("DodgeIFrameStart", nil)
end

local function onDodge(player)
	if not NetGuard.check(player, "Dodge") then
		return
	end
	local char = player.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	local now = os.clock()
	local last = lastAccepted[player]
	if last and (now - last) < (MovementMath.DodgeCooldown - 0.05) then
		return
	end
	lastAccepted[player] = now
	clearDodgeWin(player)
	player:SetAttribute("DodgeIFrameStart", now)
end

dodgeRemote.OnServerEvent:Connect(onDodge)

local function onCharacterAdded(player)
	clearDodgeWin(player)
end

local function onPlayerAdded(player)
	player.CharacterAdded:Connect(function()
		onCharacterAdded(player)
	end)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in ipairs(Players:GetPlayers()) do
	onPlayerAdded(player)
end

Players.PlayerRemoving:Connect(function(player)
	lastAccepted[player] = nil
	clearDodgeWin(player)
	NetGuard.clearPlayer(player)
end)
