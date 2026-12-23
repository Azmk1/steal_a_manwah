--!strict
-- R15AnimClips: loads the custom R15 clips from ServerStorage.AnimCatalog on one rig (once, at spawn)
-- and plays them with the right priority, loop flag and fade time. The rig's Roblox stock clips stay
-- as the fallback: when a custom track is missing or fails, the caller keeps the stock clip.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local AnimCatalog = require(ServerStorage:WaitForChild("AnimCatalog")) :: any

local R15AnimClips = {}

export type TrackMap = { [string]: AnimationTrack }

local PRIORITY: { [string]: Enum.AnimationPriority } = {
	Idle = Enum.AnimationPriority.Idle,
	Movement = Enum.AnimationPriority.Movement,
	Action = Enum.AnimationPriority.Action,
}

-- Build one AnimationTrack per requested clip on this rig's Animator. Call once per spawned rig.
function R15AnimClips.load(humanoid: Humanoid, clipNames: { string }): TrackMap
	local tracks: TrackMap = {}
	local found = humanoid:FindFirstChildOfClass("Animator")
	local animator: Animator
	if found and found:IsA("Animator") then
		animator = found
	else
		local created = Instance.new("Animator")
		created.Parent = humanoid
		animator = created
	end
	for _, name in ipairs(clipNames) do
		local clip = AnimCatalog.get(name)
		if clip then
			local old = animator:FindFirstChild(name)
			if old then
				old:Destroy()
			end
			local anim = Instance.new("Animation")
			anim.Name = name
			anim.AnimationId = clip.assetId
			anim.Parent = animator
			local ok, track = pcall(function()
				return animator:LoadAnimation(anim)
			end)
			if ok and track then
				track.Looped = clip.loop == true
				track.Priority = PRIORITY[clip.priority] or Enum.AnimationPriority.Movement
				tracks[name] = track
			end
		end
	end
	return tracks
end

local function stopOthers(tracks: TrackMap, keep: string)
	for name, track in pairs(tracks) do
		if name ~= keep and track.IsPlaying then
			pcall(function()
				track:Stop(0.1)
			end)
		end
	end
end

-- Play one custom clip and stop the other custom clips and the stock clips of this rig.
-- Returns false when the custom track is missing (caller falls back to the stock clip).
function R15AnimClips.play(
	tracks: TrackMap,
	stockTracks: TrackMap?,
	name: string,
	speedScale: number?,
	fadeTime: number?
): boolean
	local track = tracks[name]
	if not track then
		return false
	end
	stopOthers(tracks, name)
	if stockTracks then
		stopOthers(stockTracks, "")
	end
	local fade = fadeTime or AnimCatalog.FadeLoop
	local speed = speedScale or 1
	local ok = pcall(function()
		if not track.IsPlaying then
			track:Play(fade, 1, speed)
		elseif AnimCatalog.isLoop(name) then
			track:AdjustSpeed(speed)
		else
			-- One-shot action (celebrate, guardian_roar): restart from the first frame.
			track:Stop(0)
			track:Play(fade, 1, speed)
		end
	end)
	return ok
end

-- Stop every custom clip on this rig (the rig returns to its stock Roblox animation).
function R15AnimClips.stopAll(tracks: TrackMap?, stockTracks: TrackMap?)
	if tracks then
		stopOthers(tracks, "")
	end
	if stockTracks then
		stopOthers(stockTracks, "")
	end
end

return R15AnimClips
