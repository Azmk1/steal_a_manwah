--!strict
-- QcMoveV81: pure data table and source transform for the Movement Feel QC round 2 pass
-- (design and models only). No Roblox APIs, so the Lune tests, apply, check and render
-- export scripts load this exact file.
--
-- Nothing here edits Place1.rbxl. GameConfig.Version is never changed (no release bump).
-- Stage 1: dash weight and forward send (9 numbers in MovementMath).
-- Stage 2: ground and air weight, landing, slide chain, step-up and wall run (28 edits across
--          MovementMath and MovementClient).
-- Stage 3: plan only (air recovery, camera and phone touch controls); listed in Stage3Plan.
--
-- The pass marker is the ReplicatedStorage attribute QcMoveV81 = "V81-QC". It is not a game
-- version. The publisher applies it to the live place with apply_qcmovev81.luau.

local QcMoveV81: any = {}

QcMoveV81.PassName = "Movement Feel QC round 2 (V81)"
QcMoveV81.Marker = "QcMoveV81"
QcMoveV81.MarkerValue = "V81-QC"

-- Targets in the place, by dot path.
QcMoveV81.Targets = {
	MovementMath = "ReplicatedStorage.MovementMath",
	MovementClient = "StarterPlayer.StarterPlayerScripts.MovementClient",
}

local function num(value: number): string
	if value == math.floor(value) then
		return string.format("%d", value)
	end
	-- shortest exact decimal text used by the source files (1 -> "1.0" where needed)
	local text = string.format("%.6f", value)
	text = string.gsub(text, "0+$", "")
	if string.sub(text, -1) == "." then
		text = text .. "0"
	end
	return text
end

-- Each edit has: key, stage, target, field, before, after, unit, anchor, replacement, note.
-- Numeric constants: `field` names the module field and `after` is the live value after apply.
-- New behaviours: `call` is { functionName, arg1, arg2 } and `after`/`before` are call results.
-- `before = nil` means the value or function does not exist in the pending 0.87.0 code.
local function edit(rec: any): any
	return rec
end

QcMoveV81.Stage1 = {
	edit({
		key = "DodgeDistance",
		stage = 1,
		target = "MovementMath",
		field = "DodgeDistance",
		before = 50,
		after = 60,
		unit = "studs",
		anchor = "MovementMath.DodgeDistance = 50",
		replacement = "MovementMath.DodgeDistance = 60",
		note = "owner note: dash must send you more forward; 60 studs over 0.60 s keeps average 100 studs/s",
	}),
	edit({
		key = "DodgeDuration",
		stage = 1,
		target = "MovementMath",
		field = "DodgeDuration",
		before = 0.5,
		after = 0.6,
		unit = "s",
		anchor = "MovementMath.DodgeDuration = 0.5",
		replacement = "MovementMath.DodgeDuration = 0.6",
		note = "longer window so launch, cruise and slide-out each get room",
	}),
	edit({
		key = "DodgeCooldown",
		stage = 1,
		target = "MovementMath",
		field = "DodgeCooldown",
		before = 1.2,
		after = 1.35,
		unit = "s",
		anchor = "MovementMath.DodgeCooldown = 1.2",
		replacement = "MovementMath.DodgeCooldown = 1.35",
		note = "heavier commitment: a 60-stud dash costs 0.15 s more recovery",
	}),
	edit({
		key = "DodgeRollDegrees",
		stage = 1,
		target = "MovementMath",
		field = "DodgeRollDegrees",
		before = 22,
		after = 18,
		unit = "degrees",
		anchor = "MovementMath.DodgeRollDegrees = 22",
		replacement = "MovementMath.DodgeRollDegrees = 18",
		note = "less camera whip during the longer dash",
	}),
	edit({
		key = "DashLaunchSpeed",
		stage = 1,
		target = "MovementMath",
		field = "DashLaunchSpeed",
		before = 140,
		after = 132,
		unit = "studs/s",
		anchor = "MovementMath.DashLaunchSpeed = 140",
		replacement = "MovementMath.DashLaunchSpeed = 132",
		note = "softer launch burst (less snap) but more sustained speed after it",
	}),
	edit({
		key = "DashCruiseTime",
		stage = 1,
		target = "MovementMath",
		field = "DashCruiseTime",
		before = 0.25,
		after = 0.3,
		unit = "s",
		anchor = "MovementMath.DashCruiseTime = 0.25",
		replacement = "MovementMath.DashCruiseTime = 0.3",
		note = "longer cruise carries the player further forward",
	}),
	edit({
		key = "DashCruiseSpeed",
		stage = 1,
		target = "MovementMath",
		field = "DashCruiseSpeed",
		before = 108,
		after = 116,
		unit = "studs/s",
		anchor = "MovementMath.DashCruiseSpeed = 108",
		replacement = "MovementMath.DashCruiseSpeed = 116",
		note = "higher cruise: 116 studs/s for 0.30 s = 34.8 studs",
	}),
	edit({
		key = "DashSlideOutTime",
		stage = 1,
		target = "MovementMath",
		field = "DashSlideOutTime",
		before = 0.15,
		after = 0.2,
		unit = "s",
		anchor = "MovementMath.DashSlideOutTime = 0.15",
		replacement = "MovementMath.DashSlideOutTime = 0.2",
		note = "longer slide-out tail for weight",
	}),
	edit({
		key = "DashSlideOutEndSpeed",
		stage = 1,
		target = "MovementMath",
		field = "DashSlideOutEndSpeed",
		before = 12,
		after = 4,
		unit = "studs/s",
		anchor = "MovementMath.DashSlideOutEndSpeed = 12",
		replacement = "MovementMath.DashSlideOutEndSpeed = 4",
		note = "dash ends slower; the player settles instead of popping out",
	}),
}

QcMoveV81.Stage2 = {
	-- ground and air weight
	edit({
		key = "GroundAcceleration",
		stage = 2,
		target = "MovementMath",
		field = "GroundAcceleration",
		before = 64,
		after = 52,
		unit = "studs/s^2",
		anchor = "MovementMath.GroundAcceleration = 64",
		replacement = "MovementMath.GroundAcceleration = 52",
		note = "heavier ramp: walk 0->16 in 0.308 s, sprint 0->24 in 0.462 s",
	}),
	edit({
		key = "GroundFriction",
		stage = 2,
		target = "MovementMath",
		field = "GroundFriction",
		before = 48,
		after = 40,
		unit = "studs/s^2",
		anchor = "MovementMath.GroundFriction = 48",
		replacement = "MovementMath.GroundFriction = 40",
		note = "longer stop: walk 16->0 in 0.40 s, sprint 24->0 in 0.60 s",
	}),
	edit({
		key = "AirAcceleration",
		stage = 2,
		target = "MovementMath",
		field = "AirAcceleration",
		before = 28,
		after = 24,
		unit = "studs/s^2",
		anchor = "MovementMath.AirAcceleration = 28",
		replacement = "MovementMath.AirAcceleration = 24",
		note = "less air steering: commits more to the jump arc",
	}),
	edit({
		key = "AirDrag",
		stage = 2,
		target = "MovementMath",
		field = "AirDrag",
		before = 6,
		after = 4,
		unit = "studs/s^2",
		anchor = "MovementMath.AirDrag = 6",
		replacement = "MovementMath.AirDrag = 4",
		note = "momentum lasts longer in the air",
	}),
	-- slide
	edit({
		key = "SlideSpeed",
		stage = 2,
		target = "MovementMath",
		field = "SlideSpeed",
		before = 34,
		after = 32,
		unit = "studs/s",
		anchor = "MovementMath.SlideSpeed = 34",
		replacement = "MovementMath.SlideSpeed = 32",
		note = "slightly slower slide, closer to sprint; anti-teleport normal cap stays 42",
	}),
	edit({
		key = "TeleportMaxSpeed",
		stage = 2,
		target = "MovementMath",
		field = "TeleportMaxSpeed",
		before = 42,
		after = 42,
		unit = "studs/s",
		anchor = "MovementMath.TeleportMaxSpeed = MovementMath.SlideSpeed + 8",
		replacement = "MovementMath.TeleportMaxSpeed = 42",
		note = "locked fair-play rule: normal anti-teleport cap stays 42 studs/s when SlideSpeed drops to 32",
	}),
	edit({
		key = "SlideDuration",
		stage = 2,
		target = "MovementMath",
		field = "SlideDuration",
		before = 0.55,
		after = 0.6,
		unit = "s",
		anchor = "MovementMath.SlideDuration = 0.55",
		replacement = "MovementMath.SlideDuration = 0.6",
		note = "longer slide covers the whole dash window",
	}),
	edit({
		key = "SlideCooldown",
		stage = 2,
		target = "MovementMath",
		field = "SlideCooldown",
		before = 0.6,
		after = 0.5,
		unit = "s",
		anchor = "MovementMath.SlideCooldown = 0.6",
		replacement = "MovementMath.SlideCooldown = 0.5",
		note = "easier slide into dash chain",
	}),
	edit({
		key = "SlideRollDegrees",
		stage = 2,
		target = "MovementMath",
		field = "SlideRollDegrees",
		before = 10,
		after = 12,
		unit = "degrees",
		anchor = "MovementMath.SlideRollDegrees = 10",
		replacement = "MovementMath.SlideRollDegrees = 12",
		note = "deeper slide lean",
	}),
	-- landing
	edit({
		key = "LandingDip",
		stage = 2,
		target = "MovementMath",
		field = "LandingDip",
		before = 0.9,
		after = 1.15,
		unit = "studs",
		anchor = "MovementMath.LandingDip = 0.9",
		replacement = "MovementMath.LandingDip = 1.15",
		note = "deeper camera dip on touchdown",
	}),
	edit({
		key = "LandingDipTime",
		stage = 2,
		target = "MovementMath",
		field = "LandingDipTime",
		before = 0.18,
		after = 0.24,
		unit = "s",
		anchor = "MovementMath.LandingDipTime = 0.18",
		replacement = "MovementMath.LandingDipTime = 0.24",
		note = "slower dip recovery (0.18 -> 0.24 s)",
	}),
	edit({
		key = "LandingSpeedKeep",
		stage = 2,
		target = "MovementMath",
		field = "LandingSpeedKeep",
		before = nil,
		after = 0.82,
		unit = "fraction",
		anchor = "MovementMath.LandingDipTime = 0.24",
		replacement = "MovementMath.LandingDipTime = 0.24\nMovementMath.LandingSpeedKeep = 0.82",
		note = "landing bleeds 18% of horizontal speed instead of keeping all of it",
	}),
	edit({
		key = "landingDipScale",
		stage = 2,
		target = "MovementMath",
		field = "landingDip",
		call = { "landingDip", 6 },
		before = 0.63,
		after = 0.8625,
		unit = "studs at 6 studs/s",
		anchor = "return MovementMath.LandingDip * (0.7 + 0.5 * impact)",
		replacement = "return MovementMath.LandingDip * (0.75 + 0.55 * impact)",
		note = "dip scale 0.7..1.2 -> 0.75..1.3; hard fall (36 studs/s) = 1.495 studs",
	}),
	edit({
		key = "StepUpHeight",
		stage = 2,
		target = "MovementMath",
		field = "StepUpHeight",
		before = 2.0,
		after = 2.4,
		unit = "studs",
		anchor = "MovementMath.StepUpHeight = 2.0",
		replacement = "MovementMath.StepUpHeight = 2.4",
		note = "deeper step-up over curbs and rubble",
	}),
	edit({
		key = "StepUpProbeDistance",
		stage = 2,
		target = "MovementMath",
		field = "StepUpProbeDistance",
		before = 1.3,
		after = 1.5,
		unit = "studs",
		anchor = "MovementMath.StepUpProbeDistance = 1.3",
		replacement = "MovementMath.StepUpProbeDistance = 1.5",
		note = "probe further ahead so the 2.4-stud step is found at sprint speed",
	}),
	-- wall run and wall jump
	edit({
		key = "WallRunSpeed",
		stage = 2,
		target = "MovementMath",
		field = "WallRunSpeed",
		before = 26,
		after = 27,
		unit = "studs/s",
		anchor = "MovementMath.WallRunSpeed = 26",
		replacement = "MovementMath.WallRunSpeed = 27",
		note = "slightly more forward carry along the wall",
	}),
	edit({
		key = "WallRunMaxTime",
		stage = 2,
		target = "MovementMath",
		field = "WallRunMaxTime",
		before = 1.0,
		after = 1.15,
		unit = "s",
		anchor = "MovementMath.WallRunMaxTime = 1.0",
		replacement = "MovementMath.WallRunMaxTime = 1.15",
		note = "longer wall run: 27 * 1.15 = 31.05 studs (old 26 * 1.0 = 26)",
	}),
	edit({
		key = "WallRunMinDot",
		stage = 2,
		target = "MovementMath",
		field = "WallRunMinDot",
		before = 0.3,
		after = 0.28,
		unit = "dot",
		anchor = "MovementMath.WallRunMinDot = 0.3",
		replacement = "MovementMath.WallRunMinDot = 0.28",
		note = "grabs a little easier at shallow angles",
	}),
	edit({
		key = "WallRunCooldown",
		stage = 2,
		target = "MovementMath",
		field = "WallRunCooldown",
		before = 0.25,
		after = 0.3,
		unit = "s",
		anchor = "MovementMath.WallRunCooldown = 0.25",
		replacement = "MovementMath.WallRunCooldown = 0.3",
		note = "slightly heavier wall re-grab",
	}),
	edit({
		key = "WallJumpPower",
		stage = 2,
		target = "MovementMath",
		field = "WallJumpPower",
		before = 54,
		after = 56,
		unit = "studs/s",
		anchor = "MovementMath.WallJumpPower = 54",
		replacement = "MovementMath.WallJumpPower = 56",
		note = "higher wall jump",
	}),
	edit({
		key = "WallJumpPush",
		stage = 2,
		target = "MovementMath",
		field = "WallJumpPush",
		before = 28,
		after = 30,
		unit = "studs/s",
		anchor = "MovementMath.WallJumpPush = 28",
		replacement = "MovementMath.WallJumpPush = 30",
		note = "more push away from the wall",
	}),
	edit({
		key = "WallJumpForward",
		stage = 2,
		target = "MovementMath",
		field = "WallJumpForward",
		before = 8,
		after = 10,
		unit = "studs/s",
		anchor = "MovementMath.WallJumpForward = 8",
		replacement = "MovementMath.WallJumpForward = 10",
		note = "more forward send from a wall jump",
	}),
	-- slide into dash chain
	edit({
		key = "DashChainExitSpeed",
		stage = 2,
		target = "MovementMath",
		field = "DashChainExitSpeed",
		before = nil,
		after = 10,
		unit = "studs/s",
		anchor = "MovementMath.DashAirUses = 1",
		replacement = "MovementMath.DashChainExitSpeed = 10\nMovementMath.DashAirUses = 1",
		note = "dash launched out of a slide leaves 10 studs/s instead of 4",
	}),
	edit({
		key = "dashExitSpeed",
		stage = 2,
		target = "MovementMath",
		field = "dashExitSpeed",
		call = { "dashExitSpeed", false, true },
		before = nil,
		after = 10,
		unit = "studs/s",
		anchor = "function MovementMath.dodgeSpeed()",
		replacement = "-- Exit speed after a dash: a dash started out of a slide keeps more momentum.\nfunction MovementMath.dashExitSpeed(edgeStop, fromSlide)\n\tif edgeStop then\n\t\treturn 0\n\tend\n\tif fromSlide then\n\t\treturn MovementMath.DashChainExitSpeed\n\tend\n\treturn MovementMath.DashSlideOutEndSpeed\nend\n\nfunction MovementMath.dodgeSpeed()",
		note = "edge stop 0, slide chain 10, normal dash 4",
	}),
	-- client wiring for the new numbers
	edit({
		key = "client_dodgeFromSlideDecl",
		stage = 2,
		target = "MovementClient",
		field = "dodgeFromSlideDecl",
		before = nil,
		after = 1,
		unit = "declarations",
		anchor = "local dodgeStartedGrounded = false\nlocal lastAirVelY = 0",
		replacement = "local dodgeStartedGrounded = false\nlocal dodgeFromSlide = false\nlocal lastAirVelY = 0",
		note = "state flag for a slide-launched dash",
	}),
	edit({
		key = "client_dodgeFromSlideCapture",
		stage = 2,
		target = "MovementClient",
		field = "dodgeFromSlideCapture",
		before = nil,
		after = 1,
		unit = "captures",
		anchor = "\tdodging = true\n\ttransientAnim = nil\n\tsliding = false\n\tdodgeStartedGrounded = grounded",
		replacement = "\tdodging = true\n\ttransientAnim = nil\n\tdodgeFromSlide = sliding\n\tsliding = false\n\tdodgeStartedGrounded = grounded",
		note = "capture the slide state before it is cleared",
	}),
	edit({
		key = "client_dashExitSpeed",
		stage = 2,
		target = "MovementClient",
		field = "dashExitSpeedCall",
		before = nil,
		after = 1,
		unit = "call sites",
		anchor = "local endSpeed = if edgeStop then 0 else MovementMath.DashSlideOutEndSpeed",
		replacement = "local endSpeed = MovementMath.dashExitSpeed(edgeStop, dodgeFromSlide)",
		note = "dash end uses the chain-aware exit speed",
	}),
	edit({
		key = "client_dodgeFromSlideReset",
		stage = 2,
		target = "MovementClient",
		field = "dodgeFromSlideReset",
		before = nil,
		after = 1,
		unit = "resets",
		anchor = "\tdodgeStartedGrounded = false\n\tlastAirVelY = 0",
		replacement = "\tdodgeStartedGrounded = false\n\tdodgeFromSlide = false\n\tlastAirVelY = 0",
		note = "reset on character spawn",
	}),
	edit({
		key = "client_landingSpeedKeep",
		stage = 2,
		target = "MovementClient",
		field = "landingSpeedKeepCall",
		before = nil,
		after = 1,
		unit = "call sites",
		anchor = "\t\t\t\tcurrentSpeed = math.max(currentSpeed, landSpeed)",
		replacement = "\t\t\t\tcurrentSpeed = math.max(currentSpeed, landSpeed * MovementMath.LandingSpeedKeep)",
		note = "landing bleeds 18% of horizontal speed",
	}),
}

-- Stage 3 is the plan only (doc/QC_MOVEMENT_V81.md). No apply script touches these yet.
QcMoveV81.Stage3Plan = {
	{ key = "DoubleJumpPower", field = "DoubleJumpPower", before = 55, after = 56, unit = "studs/s" },
	{ key = "DoubleJumpHorizontalAssist", field = "DoubleJumpHorizontalAssist", before = 5, after = 7, unit = "studs/s" },
	{ key = "CoyoteTime", field = "CoyoteTime", before = 0.12, after = 0.14, unit = "s" },
	{ key = "JumpBufferTime", field = "JumpBufferTime", before = 0.14, after = 0.16, unit = "s" },
	{ key = "SprintFOV", field = "SprintFOV", before = 78, after = 80, unit = "degrees" },
	{ key = "SlideFOV", field = "SlideFOV", before = 84, after = 86, unit = "degrees" },
	{ key = "DodgeFOV", field = "DodgeFOV", before = 92, after = 88, unit = "degrees" },
	{ key = "WallRunFOV", field = "WallRunFOV", before = 80, after = 82, unit = "degrees" },
	{ key = "FovLerpSpeed", field = "FovLerpSpeed", before = 10, after = 8, unit = "1/s" },
	{ key = "SprintRollDegrees", field = "SprintRollDegrees", before = 3, after = 4, unit = "degrees" },
	{ key = "DoubleTapWindow", field = "DoubleTapWindow", before = 0.28, after = 0.25, unit = "s" },
	{ key = "TouchButtonSize", field = "touchButtonSize", before = 68, after = 76, unit = "px" },
	{ key = "TouchGap", field = "touchGap", before = 6, after = 8, unit = "px" },
}

QcMoveV81.Stage3Touch = {
	buttonSizeBefore = 68,
	buttonSizeAfter = 76,
	gapBefore = 6,
	gapAfter = 8,
	orderBefore = { "Dodge", "Slide", "Sprint" },
	orderAfter = { "Sprint", "Slide", "Dodge" },
	-- 390x844 portrait button centres and distance from the bottom-right corner
	dodgeCentreBefore = { x = 194, y = 538, reach = 363 },
	dodgeCentreAfter = { x = 338, y = 534, reach = 314 },
}

function QcMoveV81.allEdits(): { any }
	local out: { any } = {}
	for _, e in ipairs(QcMoveV81.Stage1) do
		table.insert(out, e)
	end
	for _, e in ipairs(QcMoveV81.Stage2) do
		table.insert(out, e)
	end
	return out
end

function QcMoveV81.editsFor(stage: number, target: string): { any }
	local src = if stage == 1 then QcMoveV81.Stage1 else QcMoveV81.Stage2
	local out: { any } = {}
	for _, e in ipairs(src) do
		if e.target == target then
			table.insert(out, e)
		end
	end
	return out
end

local function countOf(haystack: string, needle: string): number
	local n = 0
	local at = 1
	while true do
		local hit = string.find(haystack, needle, at, true)
		if hit == nil then
			break
		end
		n += 1
		at = hit + #needle
	end
	return n
end

QcMoveV81.countOf = countOf

-- Apply one staged list to a source string. Idempotent: an edit already present is skipped.
-- Returns newSource, appliedCount, skippedCount. Errors if an anchor is missing or found twice.
function QcMoveV81.applyEdits(source: string, edits: { any }): (string, number, number)
	local out = source
	local applied, skipped = 0, 0
	for _, e in ipairs(edits) do
		local anchor: string = e.anchor
		local replacement: string = e.replacement
		if anchor == replacement then
			error("edit " .. e.key .. ": anchor and replacement are identical")
		end
		local replacementHits = countOf(out, replacement)
		if replacementHits > 1 then
			-- inserted line blocks can repeat? all replacements are unique by construction
			error(string.format("edit %s: replacement found %d times (expected 0 or 1)", e.key, replacementHits))
		end
		if replacementHits == 1 then
			-- this edit is already in the source (also true when the replacement contains the anchor)
			skipped += 1
		else
			local anchorHits = countOf(out, anchor)
			if anchorHits ~= 1 then
				error(string.format("edit %s: anchor found %d times (expected 1): %s", e.key, anchorHits, string.sub(anchor, 1, 60)))
			end
			local hit = string.find(out, anchor, 1, true) :: number
			out = string.sub(out, 1, hit - 1) .. replacement .. string.sub(out, hit + #anchor)
			applied += 1
		end
	end
	return out, applied, skipped
end

-- Build the full stage 1 + stage 2 source for one target from a pending source.
-- Returns newSource, applied, skipped, perEdit (list of { key, stage, status }).
function QcMoveV81.transformTarget(source: string, target: string): (string, number, number, { any })
	local cur = source
	local appliedTotal, skippedTotal = 0, 0
	local perEdit: { any } = {}
	for _, stage in ipairs({ 1, 2 }) do
		for _, e in ipairs(QcMoveV81.editsFor(stage, target)) do
			local nextSource, applied, skipped = QcMoveV81.applyEdits(cur, { e })
			cur = nextSource
			appliedTotal += applied
			skippedTotal += skipped
			table.insert(perEdit, {
				key = e.key,
				stage = stage,
				status = if applied == 1 then "apply" else "already",
			})
		end
	end
	return cur, appliedTotal, skippedTotal, perEdit
end

-- "pending" when the live source still has the old numbers, "applied" when every edit is in.
-- Errors on a partial state so a half-applied place never passes a test quietly.
function QcMoveV81.stateOf(mathSource: string, clientSource: string): string
	local pendingCount = 0
	for _, target in ipairs({ "MovementMath", "MovementClient" }) do
		local src = if target == "MovementMath" then mathSource else clientSource
		local total = 0
		for _, stage in ipairs({ 1, 2 }) do
			total += #QcMoveV81.editsFor(stage, target)
		end
		local _, applied = QcMoveV81.transformTarget(src, target)
		if applied == total then
			pendingCount += 1
		elseif applied ~= 0 then
			error(string.format("partial state on %s: %d of %d edits apply", target, applied, total))
		end
	end
	if pendingCount == 2 then
		return "pending"
	elseif pendingCount == 0 then
		return "applied"
	end
	error("partial state across targets")
end

-- Expected numbers after stage 1 + stage 2 (used by the check script and the doc).
QcMoveV81.ExpectedAfter = {
	DodgeDistance = 60,
	DodgeDuration = 0.6,
	DodgeCooldown = 1.35,
	DodgeRollDegrees = 18,
	DashLaunchSpeed = 132,
	DashLaunchTime = 0.1,
	DashCruiseTime = 0.3,
	DashCruiseSpeed = 116,
	DashSlideOutTime = 0.2,
	DashSlideOutEndSpeed = 4,
	DashChainExitSpeed = 10,
	GroundAcceleration = 52,
	GroundFriction = 40,
	AirAcceleration = 24,
	AirDrag = 4,
	SlideSpeed = 32,
	SlideDuration = 0.6,
	SlideCooldown = 0.5,
	SlideRollDegrees = 12,
	LandingDip = 1.15,
	LandingDipTime = 0.24,
	LandingSpeedKeep = 0.82,
	StepUpHeight = 2.4,
	StepUpProbeDistance = 1.5,
	WallRunSpeed = 27,
	WallRunMaxTime = 1.15,
	WallRunMinDot = 0.28,
	WallRunCooldown = 0.3,
	WallJumpPower = 56,
	WallJumpPush = 30,
	WallJumpForward = 10,
	TeleportMaxSpeed = 42,
	TeleportDashMaxSpeed = 142,
	TeleportDashWindowSeconds = 0.95,
}

-- Dash distance exact segments for the stage 1 profile.
function QcMoveV81.dashSegments()
	local launch = QcMoveV81.ExpectedAfter.DashLaunchSpeed * QcMoveV81.ExpectedAfter.DashLaunchTime
	local cruise = QcMoveV81.ExpectedAfter.DashCruiseSpeed * QcMoveV81.ExpectedAfter.DashCruiseTime
	local slideOut = (QcMoveV81.ExpectedAfter.DashCruiseSpeed + QcMoveV81.ExpectedAfter.DashSlideOutEndSpeed)
		* 0.5
		* QcMoveV81.ExpectedAfter.DashSlideOutTime
	return launch, cruise, slideOut
end

-- Anti-teleport numbers: the dash window allowance and the largest accepted burst.
function QcMoveV81.antiTeleport()
	local a = QcMoveV81.ExpectedAfter
	local creditCap = a.TeleportDashMaxSpeed * a.TeleportDashWindowSeconds + 6
	local normalCap = a.TeleportMaxSpeed * 1.5
	return {
		normalCap = normalCap,
		normalBudget = normalCap + 6,
		dashCreditCap = creditCap,
		window = a.TeleportDashWindowSeconds,
		dashMaxSpeed = a.TeleportDashMaxSpeed,
		dashDistance = QcMoveV81.ExpectedAfter.DodgeDistance,
		margin = creditCap - QcMoveV81.ExpectedAfter.DodgeDistance,
	}
end

-- Format a number like the source files for the doc table.
QcMoveV81.numText = num

return QcMoveV81
