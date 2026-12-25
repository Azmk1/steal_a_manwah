--!strict
-- QcHelpersV81: pure data and pure functions for the Helper and NPC Proportion QC pass (QC Helpers V81).
-- No Roblox APIs here (no services, no Instance, no task, no require). Loaded by
-- apply_qchelpersv81.luau, check_qchelpersv81.luau, qchelpersv81_tests.luau and inserted into
-- ReplicatedStorage by the apply script as the edit list marker (attribute QcHelpersV81 = V81-QC-H).
--
-- The repo and Place1.rbxl contain 3 helper characters (Intern, Editor, Producer), not 6.
-- Each helper gets 18 source edits: 16 R15 rig rows + Unit.rootHeight + humanoid.HipHeight.
-- Head is the only part allowed off the R15 box: 1.05 / 1.08 / 1.06 x R15 head (1.0..1.1 band).
-- Body rows, joint attachment points (pivots), rootHeight and HipHeight are the standard R15 values.

local QcHelpersV81: any = {}

QcHelpersV81.Pass = "QC Helpers V81"
QcHelpersV81.Id = "qc_helpers_v81"
QcHelpersV81.Marker = "QcHelpersV81"
QcHelpersV81.MarkerValue = "V81-QC-H"
QcHelpersV81.TriBudget = 3000
QcHelpersV81.BodyTriangles = 192
QcHelpersV81.HeadScaleMin = 1
QcHelpersV81.HeadScaleMax = 1.1
QcHelpersV81.HeightTolerance = 0.02
QcHelpersV81.HeightTolerancePct = 2
QcHelpersV81.Tolerance = 0.0005
QcHelpersV81.RealHelperCount = 3
QcHelpersV81.BriefHelperCount = 6
QcHelpersV81.CountNote =
	"The brief names six helpers; the repo and Place1.rbxl contain three helper characters (Intern, Editor, Producer): 3 specs, 3 ServerStorage modules, 3 PropManifest entries. All three real rigs are audited."
QcHelpersV81.VersionRule = "GameConfig.Version is never touched by this pass"

QcHelpersV81.Place = {
	workspaceParts = 1926,
	baseParts = 1927,
	instances = 4198,
	instancesApplied = 4199,
	partsTotal = 2819,
	drawCallProxies = 2830,
}

QcHelpersV81.Rules = {
	standardR15Only = true,
	accessoriesScaledNotRemodelled = true,
	placeNotEditedByThisPass = true,
	gameConfigVersionUntouched = true,
	noGameplayChanges = true,
	noPublishByThisPass = true,
	noUploadsByThisPass = true,
	noAssetsAdded = true,
	noPartsAdded = true,
	noProxiesAdded = true,
}

QcHelpersV81.R15 = {
	Height = 5.4572,
	Head = { 1.159, 1.182, 1.1606 },
	HeadRatio = 0.2166,
	RootHeight = 3.1924,
	HipHeight = 2.1924,
	HeadCenter = { 0, 4.8662, 0 },
	HeadPivot = { 0, 4.2904, 0 },
	NeckOffset = 0.849,
	UpperTorsoTop = 4.2904,
	ShoulderPivot = { -0.9716, 4.0389, 0 },
	HipPivot = { -0.5, 2.1924, 0 },
	ArmThickness = { 1.0011, 1.2416, 1.0019 },
	LowerArmThickness = { 1.0011, 1.1175, 1.0019 },
	FootSize = { 1.0089, 0.312, 1.0011 },
	LegLength = 2.1924,
	TorsoSize = { 1.9432, 1.698, 1.004 },
	LowerTorsoSize = { 1.9914, 0.4007, 1.004 },
}

QcHelpersV81.R15Rig = {
	{
		name = "HumanoidRootPart",
		parent = nil,
		joint = nil,
		size = { 2, 2, 1 },
		center = { 0, 3.1924, 0 },
		pivot = { 0, 3.1924, 0 },
	},
	{
		name = "LowerTorso",
		parent = "HumanoidRootPart",
		joint = "Root",
		size = { 1.9914, 0.4007, 1.004 },
		center = { 0, 2.3924, 0 },
		pivot = { 0, 2.1924, 0 },
	},
	{
		name = "UpperTorso",
		parent = "LowerTorso",
		joint = "Waist",
		size = { 1.9432, 1.698, 1.004 },
		center = { 0, 3.4414, 0 },
		pivot = { 0, 2.5924, 0 },
	},
	{
		name = "Head",
		parent = "UpperTorso",
		joint = "Neck",
		size = { 1.159, 1.182, 1.1606 },
		center = { 0, 4.8662, 0 },
		pivot = { 0, 4.2904, 0 },
	},
	{
		name = "LeftUpperArm",
		parent = "UpperTorso",
		joint = "LeftShoulder",
		size = { 1.0011, 1.2416, 1.0019 },
		center = { -1.4721, 3.62, 0 },
		pivot = { -0.9716, 4.0389, 0 },
	},
	{
		name = "LeftLowerArm",
		parent = "LeftUpperArm",
		joint = "LeftElbow",
		size = { 1.0011, 1.1175, 1.0019 },
		center = { -1.4721, 2.9903, 0 },
		pivot = { -1.4716, 3.2651, 0 },
	},
	{
		name = "LeftHand",
		parent = "LeftLowerArm",
		joint = "LeftWrist",
		size = { 0.9843, 0.3158, 1.0283 },
		center = { -1.4721, 2.3265, 0 },
		pivot = { -1.4716, 2.4581, 0 },
	},
	{
		name = "RightUpperArm",
		parent = "UpperTorso",
		joint = "RightShoulder",
		size = { 1.0011, 1.2416, 1.0019 },
		center = { 1.4721, 3.62, 0 },
		pivot = { 0.9716, 4.0389, 0 },
	},
	{
		name = "RightLowerArm",
		parent = "RightUpperArm",
		joint = "RightElbow",
		size = { 1.0011, 1.1175, 1.0019 },
		center = { 1.4721, 2.9903, 0 },
		pivot = { 1.4721, 3.265, 0 },
	},
	{
		name = "RightHand",
		parent = "RightLowerArm",
		joint = "RightWrist",
		size = { 0.9843, 0.3158, 1.0283 },
		center = { 1.4721, 2.3265, 0 },
		pivot = { 1.4721, 2.4581, 0 },
	},
	{
		name = "LeftUpperLeg",
		parent = "LowerTorso",
		joint = "LeftHip",
		size = { 0.9928, 1.3629, 0.9727 },
		center = { -0.5, 1.721, 0 },
		pivot = { -0.5, 2.1924, 0 },
	},
	{
		name = "LeftLowerLeg",
		parent = "LeftUpperLeg",
		joint = "LeftKnee",
		size = { 0.9928, 1.3007, 0.9728 },
		center = { -0.5, 0.8585, 0 },
		pivot = { -0.5, 1.2717, 0 },
	},
	{
		name = "LeftFoot",
		parent = "LeftLowerLeg",
		joint = "LeftAnkle",
		size = { 1.0089, 0.312, 1.0011 },
		center = { -0.5, 0.156, 0 },
		pivot = { -0.5, 0.262, 0 },
	},
	{
		name = "RightUpperLeg",
		parent = "LowerTorso",
		joint = "RightHip",
		size = { 0.9928, 1.3629, 0.9727 },
		center = { 0.5, 1.721, 0 },
		pivot = { 0.5, 2.1924, 0 },
	},
	{
		name = "RightLowerLeg",
		parent = "RightUpperLeg",
		joint = "RightKnee",
		size = { 0.9928, 1.3007, 0.9728 },
		center = { 0.5, 0.8584, 0 },
		pivot = { 0.5, 1.2718, 0 },
	},
	{
		name = "RightFoot",
		parent = "RightLowerLeg",
		joint = "RightAnkle",
		size = { 1.0089, 0.312, 1.0011 },
		center = { 0.5, 0.1559, 0 },
		pivot = { 0.5, 0.2619, 0 },
	},
}

QcHelpersV81.Order = { "helper_intern", "helper_editor", "helper_producer" }

QcHelpersV81.Helpers = {
	helper_intern = {
		id = "helper_intern",
		name = "Intern",
		tier = 1,
		modelAssetId = "131820464673726",
		moduleName = "Unit_131820464673726",
		headScale = 1.05,
		reason = "tousled hair and hoodie collar need 5% over the R15 head; face and hair stay readable",
		design = "teal hoodie, lanyard + ID badge, notepad + pencil, brown tousled hair, white sneakers",
		oldRootHeight = 2.2497,
		newRootHeight = 3.1924,
		oldHipHeight = 2.0717,
		newHipHeight = 2.1924,
		editCount = 18,
		triangles = {
			total = 15644,
			body = 192,
			accessories = 15452,
			cap = 3000,
			over = 12452,
			currentWithinCap = false,
			proposedAccessories = 2400,
			proposedTotal = 2592,
			withinCapAfterRebuild = true,
			changeThisPass = 0,
		},
		beforeRig = {
			{
				name = "HumanoidRootPart",
				parent = nil,
				joint = nil,
				size = { 0.3559, 0.3559, 0.3559 },
				center = { 0, 2.2497, 0 },
				pivot = { 0, 2.2497, 0 },
			},
			{
				name = "LowerTorso",
				parent = "HumanoidRootPart",
				joint = "Root",
				size = { 1.4567, 0.6204, 0.8576 },
				center = { 0, 2.2675, 0 },
				pivot = { 0, 2.1038, 0 },
			},
			{
				name = "UpperTorso",
				parent = "LowerTorso",
				joint = "Waist",
				size = { 1.9703, 1.2574, 1.0035 },
				center = { 0, 3.2141, -0.0427 },
				pivot = { 0, 2.564, 0 },
			},
			{
				name = "Head",
				parent = "UpperTorso",
				joint = "Neck",
				size = { 1.4899, 1.7603, 1.3736 },
				center = { 0, 4.577, 0.0083 },
				pivot = { 0, 3.6328, 0 },
			},
			{
				name = "LeftUpperArm",
				parent = "UpperTorso",
				joint = "LeftShoulder",
				size = { 0.8529, 0.9846, 0.567 },
				center = { -0.9075, 3.1097, 0 },
				pivot = { -0.7592, 3.3398, 0 },
			},
			{
				name = "LeftLowerArm",
				parent = "LeftUpperArm",
				joint = "LeftElbow",
				size = { 0.5065, 0.8588, 0.5089 },
				center = { -1.0723, 2.3968, 0 },
				pivot = { -1.0723, 2.6174, 0 },
			},
			{
				name = "LeftHand",
				parent = "LeftLowerArm",
				joint = "LeftWrist",
				size = { 0.548, 0.6417, 0.6892 },
				center = { -1.0391, 1.7859, -0.0925 },
				pivot = { -1.0723, 1.9673, 0 },
			},
			{
				name = "RightUpperArm",
				parent = "UpperTorso",
				joint = "RightShoulder",
				size = { 0.8529, 0.9846, 0.567 },
				center = { 0.9075, 3.1097, 0 },
				pivot = { 0.7592, 3.3398, 0 },
			},
			{
				name = "RightLowerArm",
				parent = "RightUpperArm",
				joint = "RightElbow",
				size = { 0.5065, 0.8588, 0.5089 },
				center = { 1.0723, 2.3968, 0 },
				pivot = { 1.0723, 2.6174, 0 },
			},
			{
				name = "RightHand",
				parent = "RightLowerArm",
				joint = "RightWrist",
				size = { 0.548, 0.7022, 0.5979 },
				center = { 1.0391, 1.8784, -0.0474 },
				pivot = { 1.0723, 1.9673, 0 },
			},
			{
				name = "LeftUpperLeg",
				parent = "LowerTorso",
				joint = "LeftHip",
				size = { 0.6133, 1.0996, 0.6429 },
				center = { -0.4164, 1.6483, -0.0083 },
				pivot = { -0.4164, 1.9567, 0 },
			},
			{
				name = "LeftLowerLeg",
				parent = "LeftUpperLeg",
				joint = "LeftKnee",
				size = { 0.5967, 0.9537, 0.6109 },
				center = { -0.4164, 0.8309, 0 },
				pivot = { -0.4164, 1.0978, 0 },
			},
			{
				name = "LeftFoot",
				parent = "LeftLowerLeg",
				joint = "LeftAnkle",
				size = { 0.6963, 0.516, 1.1945 },
				center = { -0.4164, 0.258, -0.2301 },
				pivot = { -0.4164, 0.3541, 0.0214 },
			},
			{
				name = "RightUpperLeg",
				parent = "LowerTorso",
				joint = "RightHip",
				size = { 0.6133, 1.0996, 0.6429 },
				center = { 0.4164, 1.6483, -0.0083 },
				pivot = { 0.4164, 1.9567, 0 },
			},
			{
				name = "RightLowerLeg",
				parent = "RightUpperLeg",
				joint = "RightKnee",
				size = { 0.5967, 0.9537, 0.6109 },
				center = { 0.4164, 0.8309, 0 },
				pivot = { 0.4164, 1.0978, 0 },
			},
			{
				name = "RightFoot",
				parent = "RightLowerLeg",
				joint = "RightAnkle",
				size = { 0.6963, 0.516, 1.1945 },
				center = { 0.4164, 0.258, -0.2301 },
				pivot = { 0.4164, 0.3541, 0.0214 },
			},
		},
		afterRig = {
			{
				name = "HumanoidRootPart",
				parent = nil,
				joint = nil,
				size = { 2, 2, 1 },
				center = { 0, 3.1924, 0 },
				pivot = { 0, 3.1924, 0 },
			},
			{
				name = "LowerTorso",
				parent = "HumanoidRootPart",
				joint = "Root",
				size = { 1.9914, 0.4007, 1.004 },
				center = { 0, 2.3924, 0 },
				pivot = { 0, 2.1924, 0 },
			},
			{
				name = "UpperTorso",
				parent = "LowerTorso",
				joint = "Waist",
				size = { 1.9432, 1.698, 1.004 },
				center = { 0, 3.4414, 0 },
				pivot = { 0, 2.5924, 0 },
			},
			{
				name = "Head",
				parent = "UpperTorso",
				joint = "Neck",
				size = { 1.2169, 1.2411, 1.2186 },
				center = { 0, 4.8958, 0 },
				pivot = { 0, 4.2904, 0 },
			},
			{
				name = "LeftUpperArm",
				parent = "UpperTorso",
				joint = "LeftShoulder",
				size = { 1.0011, 1.2416, 1.0019 },
				center = { -1.4721, 3.62, 0 },
				pivot = { -0.9716, 4.0389, 0 },
			},
			{
				name = "LeftLowerArm",
				parent = "LeftUpperArm",
				joint = "LeftElbow",
				size = { 1.0011, 1.1175, 1.0019 },
				center = { -1.4721, 2.9903, 0 },
				pivot = { -1.4716, 3.2651, 0 },
			},
			{
				name = "LeftHand",
				parent = "LeftLowerArm",
				joint = "LeftWrist",
				size = { 0.9843, 0.3158, 1.0283 },
				center = { -1.4721, 2.3265, 0 },
				pivot = { -1.4716, 2.4581, 0 },
			},
			{
				name = "RightUpperArm",
				parent = "UpperTorso",
				joint = "RightShoulder",
				size = { 1.0011, 1.2416, 1.0019 },
				center = { 1.4721, 3.62, 0 },
				pivot = { 0.9716, 4.0389, 0 },
			},
			{
				name = "RightLowerArm",
				parent = "RightUpperArm",
				joint = "RightElbow",
				size = { 1.0011, 1.1175, 1.0019 },
				center = { 1.4721, 2.9903, 0 },
				pivot = { 1.4721, 3.265, 0 },
			},
			{
				name = "RightHand",
				parent = "RightLowerArm",
				joint = "RightWrist",
				size = { 0.9843, 0.3158, 1.0283 },
				center = { 1.4721, 2.3265, 0 },
				pivot = { 1.4721, 2.4581, 0 },
			},
			{
				name = "LeftUpperLeg",
				parent = "LowerTorso",
				joint = "LeftHip",
				size = { 0.9928, 1.3629, 0.9727 },
				center = { -0.5, 1.721, 0 },
				pivot = { -0.5, 2.1924, 0 },
			},
			{
				name = "LeftLowerLeg",
				parent = "LeftUpperLeg",
				joint = "LeftKnee",
				size = { 0.9928, 1.3007, 0.9728 },
				center = { -0.5, 0.8585, 0 },
				pivot = { -0.5, 1.2717, 0 },
			},
			{
				name = "LeftFoot",
				parent = "LeftLowerLeg",
				joint = "LeftAnkle",
				size = { 1.0089, 0.312, 1.0011 },
				center = { -0.5, 0.156, 0 },
				pivot = { -0.5, 0.262, 0 },
			},
			{
				name = "RightUpperLeg",
				parent = "LowerTorso",
				joint = "RightHip",
				size = { 0.9928, 1.3629, 0.9727 },
				center = { 0.5, 1.721, 0 },
				pivot = { 0.5, 2.1924, 0 },
			},
			{
				name = "RightLowerLeg",
				parent = "RightUpperLeg",
				joint = "RightKnee",
				size = { 0.9928, 1.3007, 0.9728 },
				center = { 0.5, 0.8584, 0 },
				pivot = { 0.5, 1.2718, 0 },
			},
			{
				name = "RightFoot",
				parent = "RightLowerLeg",
				joint = "RightAnkle",
				size = { 1.0089, 0.312, 1.0011 },
				center = { 0.5, 0.1559, 0 },
				pivot = { 0.5, 0.2619, 0 },
			},
		},
	},
	helper_editor = {
		id = "helper_editor",
		name = "Editor",
		tier = 2,
		modelAssetId = "72667551717722",
		moduleName = "Unit_72667551717722",
		headScale = 1.08,
		reason = "navy bob, glasses and the pen behind the ear sit on the head part; 8% keeps them readable",
		design = "blue blazer, gold trim, gold glasses, navy bob, red pen, navy pencil skirt, dark tights",
		oldRootHeight = 2.3326,
		newRootHeight = 3.1924,
		oldHipHeight = 2.1481,
		newHipHeight = 2.1924,
		editCount = 18,
		triangles = {
			total = 15412,
			body = 192,
			accessories = 15220,
			cap = 3000,
			over = 12220,
			currentWithinCap = false,
			proposedAccessories = 2600,
			proposedTotal = 2792,
			withinCapAfterRebuild = true,
			changeThisPass = 0,
		},
		beforeRig = {
			{
				name = "HumanoidRootPart",
				parent = nil,
				joint = nil,
				size = { 0.3689, 0.3689, 0.3689 },
				center = { 0, 2.3326, 0 },
				pivot = { 0, 2.3326, 0 },
			},
			{
				name = "LowerTorso",
				parent = "HumanoidRootPart",
				joint = "Root",
				size = { 2.1143, 0.9944, 1.1876 },
				center = { 0, 2.1995, 0 },
				pivot = { 0, 2.1809, 0 },
			},
			{
				name = "UpperTorso",
				parent = "LowerTorso",
				joint = "Waist",
				size = { 2.1853, 1.3044, 1.0588 },
				center = { 0, 3.3325, -0.0327 },
				pivot = { 0, 2.659, 0 },
			},
			{
				name = "Head",
				parent = "UpperTorso",
				joint = "Neck",
				size = { 1.5991, 1.6253, 1.5271 },
				center = { 0.0065, 4.6445, -0.0022 },
				pivot = { 0, 3.7669, 0 },
			},
			{
				name = "LeftUpperArm",
				parent = "UpperTorso",
				joint = "LeftShoulder",
				size = { 1.0162, 1.0217, 0.7171 },
				center = { -1.0348, 3.2244, 0 },
				pivot = { -0.858, 3.4635, 0 },
			},
			{
				name = "LeftLowerArm",
				parent = "LeftUpperArm",
				joint = "LeftElbow",
				size = { 0.6135, 0.8907, 0.6844 },
				center = { -1.228, 2.4855, -0.0131 },
				pivot = { -1.228, 2.7136, 0 },
			},
			{
				name = "LeftHand",
				parent = "LeftLowerArm",
				joint = "LeftWrist",
				size = { 0.5676, 0.4563, 0.56 },
				center = { -1.1942, 1.8109, -0.0186 },
				pivot = { -1.228, 2.0401, 0 },
			},
			{
				name = "RightUpperArm",
				parent = "UpperTorso",
				joint = "RightShoulder",
				size = { 1.0162, 1.0217, 0.7171 },
				center = { 1.0348, 3.2244, 0 },
				pivot = { 0.858, 3.4635, 0 },
			},
			{
				name = "RightLowerArm",
				parent = "RightUpperArm",
				joint = "RightElbow",
				size = { 0.6135, 0.8907, 0.6844 },
				center = { 1.228, 2.4855, -0.0131 },
				pivot = { 1.228, 2.7136, 0 },
			},
			{
				name = "RightHand",
				parent = "RightLowerArm",
				joint = "RightWrist",
				size = { 0.5676, 0.7117, 0.6342 },
				center = { 1.1942, 1.9386, -0.0568 },
				pivot = { 1.228, 2.0401, 0 },
			},
			{
				name = "LeftUpperLeg",
				parent = "LowerTorso",
				joint = "LeftHip",
				size = { 0.739, 1.1407, 0.8045 },
				center = { -0.4454, 1.7083, 0 },
				pivot = { -0.4454, 2.0292, 0 },
			},
			{
				name = "LeftLowerLeg",
				parent = "LeftUpperLeg",
				joint = "LeftKnee",
				size = { 0.6844, 0.9889, 0.7499 },
				center = { -0.4454, 0.8612, 0 },
				pivot = { -0.4454, 1.1374, 0 },
			},
			{
				name = "LeftFoot",
				parent = "LeftLowerLeg",
				joint = "LeftAnkle",
				size = { 0.8263, 0.5349, 1.2389 },
				center = { -0.4454, 0.2674, -0.239 },
				pivot = { -0.4454, 0.3668, 0.0218 },
			},
			{
				name = "RightUpperLeg",
				parent = "LowerTorso",
				joint = "RightHip",
				size = { 0.739, 1.1407, 0.8045 },
				center = { 0.4454, 1.7083, 0 },
				pivot = { 0.4454, 2.0292, 0 },
			},
			{
				name = "RightLowerLeg",
				parent = "RightUpperLeg",
				joint = "RightKnee",
				size = { 0.6844, 0.9889, 0.7499 },
				center = { 0.4454, 0.8612, 0 },
				pivot = { 0.4454, 1.1374, 0 },
			},
			{
				name = "RightFoot",
				parent = "RightLowerLeg",
				joint = "RightAnkle",
				size = { 0.8263, 0.5349, 1.2389 },
				center = { 0.4454, 0.2674, -0.239 },
				pivot = { 0.4454, 0.3668, 0.0218 },
			},
		},
		afterRig = {
			{
				name = "HumanoidRootPart",
				parent = nil,
				joint = nil,
				size = { 2, 2, 1 },
				center = { 0, 3.1924, 0 },
				pivot = { 0, 3.1924, 0 },
			},
			{
				name = "LowerTorso",
				parent = "HumanoidRootPart",
				joint = "Root",
				size = { 1.9914, 0.4007, 1.004 },
				center = { 0, 2.3924, 0 },
				pivot = { 0, 2.1924, 0 },
			},
			{
				name = "UpperTorso",
				parent = "LowerTorso",
				joint = "Waist",
				size = { 1.9432, 1.698, 1.004 },
				center = { 0, 3.4414, 0 },
				pivot = { 0, 2.5924, 0 },
			},
			{
				name = "Head",
				parent = "UpperTorso",
				joint = "Neck",
				size = { 1.2517, 1.2766, 1.2534 },
				center = { 0, 4.9135, 0 },
				pivot = { 0, 4.2904, 0 },
			},
			{
				name = "LeftUpperArm",
				parent = "UpperTorso",
				joint = "LeftShoulder",
				size = { 1.0011, 1.2416, 1.0019 },
				center = { -1.4721, 3.62, 0 },
				pivot = { -0.9716, 4.0389, 0 },
			},
			{
				name = "LeftLowerArm",
				parent = "LeftUpperArm",
				joint = "LeftElbow",
				size = { 1.0011, 1.1175, 1.0019 },
				center = { -1.4721, 2.9903, 0 },
				pivot = { -1.4716, 3.2651, 0 },
			},
			{
				name = "LeftHand",
				parent = "LeftLowerArm",
				joint = "LeftWrist",
				size = { 0.9843, 0.3158, 1.0283 },
				center = { -1.4721, 2.3265, 0 },
				pivot = { -1.4716, 2.4581, 0 },
			},
			{
				name = "RightUpperArm",
				parent = "UpperTorso",
				joint = "RightShoulder",
				size = { 1.0011, 1.2416, 1.0019 },
				center = { 1.4721, 3.62, 0 },
				pivot = { 0.9716, 4.0389, 0 },
			},
			{
				name = "RightLowerArm",
				parent = "RightUpperArm",
				joint = "RightElbow",
				size = { 1.0011, 1.1175, 1.0019 },
				center = { 1.4721, 2.9903, 0 },
				pivot = { 1.4721, 3.265, 0 },
			},
			{
				name = "RightHand",
				parent = "RightLowerArm",
				joint = "RightWrist",
				size = { 0.9843, 0.3158, 1.0283 },
				center = { 1.4721, 2.3265, 0 },
				pivot = { 1.4721, 2.4581, 0 },
			},
			{
				name = "LeftUpperLeg",
				parent = "LowerTorso",
				joint = "LeftHip",
				size = { 0.9928, 1.3629, 0.9727 },
				center = { -0.5, 1.721, 0 },
				pivot = { -0.5, 2.1924, 0 },
			},
			{
				name = "LeftLowerLeg",
				parent = "LeftUpperLeg",
				joint = "LeftKnee",
				size = { 0.9928, 1.3007, 0.9728 },
				center = { -0.5, 0.8585, 0 },
				pivot = { -0.5, 1.2717, 0 },
			},
			{
				name = "LeftFoot",
				parent = "LeftLowerLeg",
				joint = "LeftAnkle",
				size = { 1.0089, 0.312, 1.0011 },
				center = { -0.5, 0.156, 0 },
				pivot = { -0.5, 0.262, 0 },
			},
			{
				name = "RightUpperLeg",
				parent = "LowerTorso",
				joint = "RightHip",
				size = { 0.9928, 1.3629, 0.9727 },
				center = { 0.5, 1.721, 0 },
				pivot = { 0.5, 2.1924, 0 },
			},
			{
				name = "RightLowerLeg",
				parent = "RightUpperLeg",
				joint = "RightKnee",
				size = { 0.9928, 1.3007, 0.9728 },
				center = { 0.5, 0.8584, 0 },
				pivot = { 0.5, 1.2718, 0 },
			},
			{
				name = "RightFoot",
				parent = "RightLowerLeg",
				joint = "RightAnkle",
				size = { 1.0089, 0.312, 1.0011 },
				center = { 0.5, 0.1559, 0 },
				pivot = { 0.5, 0.2619, 0 },
			},
		},
	},
	helper_producer = {
		id = "helper_producer",
		name = "Producer",
		tier = 3,
		modelAssetId = "126150266012387",
		moduleName = "Unit_126150266012387",
		headScale = 1.06,
		reason = "slick hair and suit collar need 6% over the R15 head; cane and watch are the biggest extras",
		design = "purple suit, gold accents, slick hair, gold watch, gold-topped cane, patent-dark shoes",
		oldRootHeight = 2.2745,
		newRootHeight = 3.1924,
		oldHipHeight = 2.0943,
		newHipHeight = 2.1924,
		editCount = 18,
		triangles = {
			total = 15888,
			body = 192,
			accessories = 15696,
			cap = 3000,
			over = 12696,
			currentWithinCap = false,
			proposedAccessories = 2800,
			proposedTotal = 2992,
			withinCapAfterRebuild = true,
			changeThisPass = 0,
		},
		beforeRig = {
			{
				name = "HumanoidRootPart",
				parent = nil,
				joint = nil,
				size = { 0.3604, 0.3604, 0.3604 },
				center = { 0, 2.2745, 0 },
				pivot = { 0, 2.2745, 0 },
			},
			{
				name = "LowerTorso",
				parent = "HumanoidRootPart",
				joint = "Root",
				size = { 1.8431, 1.1118, 1.1362 },
				center = { 0, 2.0784, 0.0594 },
				pivot = { 0, 2.1261, 0 },
			},
			{
				name = "UpperTorso",
				parent = "LowerTorso",
				joint = "Waist",
				size = { 2.1303, 1.2708, 1.0461 },
				center = { 0, 3.2485, -0.0329 },
				pivot = { 0, 2.5924, 0 },
			},
			{
				name = "Head",
				parent = "UpperTorso",
				joint = "Neck",
				size = { 1.5124, 1.7212, 1.4488 },
				center = { 0, 4.5966, 0.017 },
				pivot = { 0, 3.6724, 0 },
			},
			{
				name = "LeftUpperArm",
				parent = "UpperTorso",
				joint = "LeftShoulder",
				size = { 1.0249, 0.9963, 0.6995 },
				center = { -1.0259, 3.1425, 0 },
				pivot = { -0.8373, 3.3756, 0 },
			},
			{
				name = "LeftLowerArm",
				parent = "LeftUpperArm",
				joint = "LeftElbow",
				size = { 0.5988, 0.8691, 0.6751 },
				center = { -1.1966, 2.4228, -0.017 },
				pivot = { -1.1966, 2.6454, 0 },
			},
			{
				name = "LeftHand",
				parent = "LeftLowerArm",
				joint = "LeftWrist",
				size = { 0.5543, 0.4451, 0.5458 },
				center = { -1.1637, 1.7657, -0.018 },
				pivot = { -1.1966, 1.9883, 0 },
			},
			{
				name = "RightUpperArm",
				parent = "UpperTorso",
				joint = "RightShoulder",
				size = { 1.0249, 0.9963, 0.6995 },
				center = { 1.0259, 3.1425, 0 },
				pivot = { 0.8373, 3.3756, 0 },
			},
			{
				name = "RightLowerArm",
				parent = "RightUpperArm",
				joint = "RightElbow",
				size = { 0.5988, 0.8691, 0.6656 },
				center = { 1.1966, 2.4228, -0.0117 },
				pivot = { 1.1966, 2.6454, 0 },
			},
			{
				name = "RightHand",
				parent = "RightLowerArm",
				joint = "RightWrist",
				size = { 0.5543, 1.9968, 0.5511 },
				center = { 1.1637, 1.0376, -0.0212 },
				pivot = { 1.1966, 1.9883, 0 },
			},
			{
				name = "LeftUpperLeg",
				parent = "LowerTorso",
				joint = "LeftHip",
				size = { 0.7207, 1.1118, 0.7843 },
				center = { -0.4345, 1.665, 0 },
				pivot = { -0.4345, 1.9777, 0 },
			},
			{
				name = "LeftLowerLeg",
				parent = "LeftUpperLeg",
				joint = "LeftKnee",
				size = { 0.7048, 0.9645, 0.7684 },
				center = { -0.4345, 0.8394, 0 },
				pivot = { -0.4345, 1.1086, 0 },
			},
			{
				name = "LeftFoot",
				parent = "LeftLowerLeg",
				joint = "LeftAnkle",
				size = { 0.8055, 0.5214, 1.2072 },
				center = { -0.4345, 0.2607, -0.2332 },
				pivot = { -0.4345, 0.3572, 0.0212 },
			},
			{
				name = "RightUpperLeg",
				parent = "LowerTorso",
				joint = "RightHip",
				size = { 0.7207, 1.1118, 0.7843 },
				center = { 0.4345, 1.665, 0 },
				pivot = { 0.4345, 1.9777, 0 },
			},
			{
				name = "RightLowerLeg",
				parent = "RightUpperLeg",
				joint = "RightKnee",
				size = { 0.7048, 0.9645, 0.7684 },
				center = { 0.4345, 0.8394, 0 },
				pivot = { 0.4345, 1.1086, 0 },
			},
			{
				name = "RightFoot",
				parent = "RightLowerLeg",
				joint = "RightAnkle",
				size = { 0.8055, 0.5214, 1.2072 },
				center = { 0.4345, 0.2607, -0.2332 },
				pivot = { 0.4345, 0.3572, 0.0212 },
			},
		},
		afterRig = {
			{
				name = "HumanoidRootPart",
				parent = nil,
				joint = nil,
				size = { 2, 2, 1 },
				center = { 0, 3.1924, 0 },
				pivot = { 0, 3.1924, 0 },
			},
			{
				name = "LowerTorso",
				parent = "HumanoidRootPart",
				joint = "Root",
				size = { 1.9914, 0.4007, 1.004 },
				center = { 0, 2.3924, 0 },
				pivot = { 0, 2.1924, 0 },
			},
			{
				name = "UpperTorso",
				parent = "LowerTorso",
				joint = "Waist",
				size = { 1.9432, 1.698, 1.004 },
				center = { 0, 3.4414, 0 },
				pivot = { 0, 2.5924, 0 },
			},
			{
				name = "Head",
				parent = "UpperTorso",
				joint = "Neck",
				size = { 1.2285, 1.2529, 1.2302 },
				center = { 0, 4.9017, 0 },
				pivot = { 0, 4.2904, 0 },
			},
			{
				name = "LeftUpperArm",
				parent = "UpperTorso",
				joint = "LeftShoulder",
				size = { 1.0011, 1.2416, 1.0019 },
				center = { -1.4721, 3.62, 0 },
				pivot = { -0.9716, 4.0389, 0 },
			},
			{
				name = "LeftLowerArm",
				parent = "LeftUpperArm",
				joint = "LeftElbow",
				size = { 1.0011, 1.1175, 1.0019 },
				center = { -1.4721, 2.9903, 0 },
				pivot = { -1.4716, 3.2651, 0 },
			},
			{
				name = "LeftHand",
				parent = "LeftLowerArm",
				joint = "LeftWrist",
				size = { 0.9843, 0.3158, 1.0283 },
				center = { -1.4721, 2.3265, 0 },
				pivot = { -1.4716, 2.4581, 0 },
			},
			{
				name = "RightUpperArm",
				parent = "UpperTorso",
				joint = "RightShoulder",
				size = { 1.0011, 1.2416, 1.0019 },
				center = { 1.4721, 3.62, 0 },
				pivot = { 0.9716, 4.0389, 0 },
			},
			{
				name = "RightLowerArm",
				parent = "RightUpperArm",
				joint = "RightElbow",
				size = { 1.0011, 1.1175, 1.0019 },
				center = { 1.4721, 2.9903, 0 },
				pivot = { 1.4721, 3.265, 0 },
			},
			{
				name = "RightHand",
				parent = "RightLowerArm",
				joint = "RightWrist",
				size = { 0.9843, 0.3158, 1.0283 },
				center = { 1.4721, 2.3265, 0 },
				pivot = { 1.4721, 2.4581, 0 },
			},
			{
				name = "LeftUpperLeg",
				parent = "LowerTorso",
				joint = "LeftHip",
				size = { 0.9928, 1.3629, 0.9727 },
				center = { -0.5, 1.721, 0 },
				pivot = { -0.5, 2.1924, 0 },
			},
			{
				name = "LeftLowerLeg",
				parent = "LeftUpperLeg",
				joint = "LeftKnee",
				size = { 0.9928, 1.3007, 0.9728 },
				center = { -0.5, 0.8585, 0 },
				pivot = { -0.5, 1.2717, 0 },
			},
			{
				name = "LeftFoot",
				parent = "LeftLowerLeg",
				joint = "LeftAnkle",
				size = { 1.0089, 0.312, 1.0011 },
				center = { -0.5, 0.156, 0 },
				pivot = { -0.5, 0.262, 0 },
			},
			{
				name = "RightUpperLeg",
				parent = "LowerTorso",
				joint = "RightHip",
				size = { 0.9928, 1.3629, 0.9727 },
				center = { 0.5, 1.721, 0 },
				pivot = { 0.5, 2.1924, 0 },
			},
			{
				name = "RightLowerLeg",
				parent = "RightUpperLeg",
				joint = "RightKnee",
				size = { 0.9928, 1.3007, 0.9728 },
				center = { 0.5, 0.8584, 0 },
				pivot = { 0.5, 1.2718, 0 },
			},
			{
				name = "RightFoot",
				parent = "RightLowerLeg",
				joint = "RightAnkle",
				size = { 1.0089, 0.312, 1.0011 },
				center = { 0.5, 0.1559, 0 },
				pivot = { 0.5, 0.2619, 0 },
			},
		},
	},
}

QcHelpersV81.Faults = {
	{
		id = "H1",
		title = "Head too tall",
		helpers = "all 3",
		value = "head height 1.3750-1.4893x R15 head (1.49 Intern, 1.38 Editor, 1.46 Producer)",
		target = "1.00-1.10x",
		severity = "high",
	},
	{
		id = "H2",
		title = "Head too wide and deep",
		helpers = "all 3",
		value = "head width 1.2855-1.3797x, depth 1.1835-1.3258x R15 head",
		target = "1.00-1.10x",
		severity = "high",
	},
	{
		id = "H3",
		title = "Head sits too low against the R15 torso",
		helpers = "all 3",
		value = "head bottom 3.6968 / 3.8318 / 3.7360 vs R15 torso top 4.2904; head centre 0.2217-0.2892 below R15 head centre",
		target = "head bottom on R15 head bottom line 4.2752; head centre = R15 centre + (scale-1) x half R15 head height",
		severity = "high",
	},
	{
		id = "H4",
		title = "Neck joint too low",
		helpers = "all 3",
		value = "Neck pivot 3.6328 / 3.7669 / 3.6724 vs 4.2904; offset from UpperTorso centre 0.4187-0.4344 vs 0.849",
		target = "Neck pivot 4.2904, offset 0.849",
		severity = "high",
	},
	{
		id = "H5",
		title = "Shoulders too narrow",
		helpers = "all 3",
		value = "shoulder pivot x 0.7592 / 0.8580 / 0.8373 vs 0.9716 (0.78x / 0.88x / 0.86x R15 span)",
		target = "x 0.9716, span 1.9432",
		severity = "high",
	},
	{
		id = "H6",
		title = "Shoulders and arms sit too low",
		helpers = "all 3",
		value = "shoulder pivot y 3.3398 / 3.4635 / 3.3756 vs 4.0389 (-0.5754 to -0.6991)",
		target = "4.0389",
		severity = "high",
	},
	{
		id = "H7",
		title = "Torso walls do not match R15",
		helpers = "all 3",
		value = "UpperTorso height 1.2574 / 1.3044 / 1.2708 vs 1.698; LowerTorso height 0.6204 / 0.9944 / 1.1118 vs 0.4007; torso z centre -0.03 to -0.04",
		target = "R15 UpperTorso 1.9432 x 1.698 x 1.004, LowerTorso 1.9914 x 0.4007 x 1.004",
		severity = "high",
	},
	{
		id = "H8",
		title = "Hip joints too low and too narrow",
		helpers = "all 3",
		value = "hip pivot y 1.9567 / 2.0292 / 1.9777 vs 2.1924; x 0.4164 / 0.4454 / 0.4345 vs 0.5",
		target = "y 2.1924, x 0.5",
		severity = "high",
	},
	{
		id = "H9",
		title = "Legs too short",
		helpers = "all 3",
		value = "hip pivot to feet 1.9567 / 2.0292 / 1.9777 vs 2.1924 (0.89x-0.93x)",
		target = "2.1924",
		severity = "medium",
	},
	{
		id = "H10",
		title = "Arms too thin",
		helpers = "all 3",
		value = "upper arm z 0.5670 / 0.7171 / 0.6995 vs 1.0019; lower arm x 0.5065 / 0.6135 / 0.5988 vs 1.0011",
		target = "upper arm 1.0011 x 1.2416 x 1.0019, lower arm 1.0011 x 1.1175 x 1.0019",
		severity = "medium",
	},
	{
		id = "H11",
		title = "Hands and held props off the R15 hand box",
		helpers = "all 3",
		value = "hands 0.548-0.568 wide vs 0.9843; Producer right hand 1.9968 tall holds the cane; notepad/pencil in Intern hands",
		target = "R15 hand 0.9843 x 0.3158 x 1.0283; props ride the standard hand part",
		severity = "medium",
	},
	{
		id = "H12",
		title = "Feet too narrow, tall and long, shifted forward",
		helpers = "all 3",
		value = "foot 0.6963-0.8263 x 0.5160-0.5349 x 1.1945-1.2389 vs 1.0089 x 0.312 x 1.0011; z centre -0.23 to -0.24 vs 0",
		target = "1.0089 x 0.312 x 1.0011, z centre 0",
		severity = "medium",
	},
	{
		id = "H13",
		title = "Rig height settings not R15",
		helpers = "all 3",
		value = "rootHeight 2.2497 / 2.3326 / 2.2745 vs 3.1924; HipHeight 2.0717 / 2.1481 / 2.0943 vs 2.1924",
		target = "rootHeight 3.1924, HipHeight 2.1924",
		severity = "high",
	},
	{
		id = "H14",
		title = "Helper bodies are a hand-built chibi kit, not standard R15 body plus accessories",
		helpers = "all 3",
		value = "propkit/build_helper.py models every body part from scratch (16 custom-proportion R15 parts, 15,412-15,888 triangles)",
		target = "standard R15 body (192 triangles) plus accessories only; this pass scales the R15-sized hosts and attachment points without modelling a new body",
		severity = "high",
	},
	{
		id = "H15",
		title = "Accessory triangle cost far over the 3,000 cap",
		helpers = "all 3",
		value = "accessory triangles 15,452 / 15,220 / 15,696 (x5.07-x5.23 the 3,000 cap)",
		target = "<= 3,000 accessories per helper (proposed rebuild 2,400 / 2,600 / 2,800)",
		severity = "high",
	},
	{
		id = "H16",
		title = "Helper total height is only right because of the 0.82.0 uniform scale",
		helpers = "all 3",
		value = "total height 5.4572 = 1.000x R15 (pass), but proportion is 4.6 / 5.0 / 5.15 chibi kit x 1.18 / 1.09 / 1.06",
		target = "5.4572 +/- 2% with standard R15 proportions",
		severity = "info",
	},
}

QcHelpersV81.Audit = {
	helper_intern = {
		before = {
			totalHeight = 5.4572,
			feetY = 0,
			headTop = 5.4572,
			headBottom = 3.6968,
			headCenterY = 4.577,
			headScaleX = 1.2855,
			headScaleY = 1.4893,
			headScaleZ = 1.1835,
			headRatio = 1.4893,
			headSize = { 1.4899, 1.7603, 1.3736 },
			headCenter = { 0, 4.577, 0.0083 },
			headPivot = { 0, 3.6328, 0 },
			neckOffset = 0.4187,
			headAboveNeckPivot = 0.9442,
			shoulderHeight = 3.3398,
			shoulderHalfSpan = 0.7592,
			shoulderWidth = 1.5184,
			hipHeight = 1.9567,
			hipHalfSpan = 0.4164,
			hipWidth = 0.8328,
			legLength = 1.9567,
			armThicknessX = 0.8529,
			armThicknessY = 0.9846,
			armThicknessZ = 0.567,
			lowerArmThicknessX = 0.5065,
			handSize = { 0.548, 0.6417, 0.6892 },
			rightHandSize = { 0.548, 0.7022, 0.5979 },
			footSize = { 0.6963, 0.516, 1.1945 },
			footCenter = { -0.4164, 0.258, -0.2301 },
			upperTorsoSize = { 1.9703, 1.2574, 1.0035 },
			lowerTorsoSize = { 1.4567, 0.6204, 0.8576 },
			upperTorsoZ = -0.0427,
			rootHeight = 2.2497,
			hipHeightSetting = 2.0717,
		},
		after = {
			totalHeight = 5.5164,
			feetY = -0.0001,
			headTop = 5.5164,
			headBottom = 4.2753,
			headCenterY = 4.8958,
			headScaleX = 1.05,
			headScaleY = 1.05,
			headScaleZ = 1.05,
			headRatio = 1.05,
			headSize = { 1.2169, 1.2411, 1.2186 },
			headCenter = { 0, 4.8958, 0 },
			headPivot = { 0, 4.2904, 0 },
			neckOffset = 0.849,
			headAboveNeckPivot = 0.6054,
			shoulderHeight = 4.0389,
			shoulderHalfSpan = 0.9716,
			shoulderWidth = 1.9432,
			hipHeight = 2.1924,
			hipHalfSpan = 0.5,
			hipWidth = 1,
			legLength = 2.1925,
			armThicknessX = 1.0011,
			armThicknessY = 1.2416,
			armThicknessZ = 1.0019,
			lowerArmThicknessX = 1.0011,
			handSize = { 0.9843, 0.3158, 1.0283 },
			rightHandSize = { 0.9843, 0.3158, 1.0283 },
			footSize = { 1.0089, 0.312, 1.0011 },
			footCenter = { -0.5, 0.156, 0 },
			upperTorsoSize = { 1.9432, 1.698, 1.004 },
			lowerTorsoSize = { 1.9914, 0.4007, 1.004 },
			upperTorsoZ = 0,
			rootHeight = 3.1924,
			hipHeightSetting = 2.1924,
		},
		triangles = {
			total = 15644,
			body = 192,
			accessories = 15452,
			cap = 3000,
			over = 12452,
			currentWithinCap = false,
			proposedAccessories = 2400,
			proposedTotal = 2592,
			withinCapAfterRebuild = true,
			changeThisPass = 0,
		},
	},
	helper_editor = {
		before = {
			totalHeight = 5.4572,
			feetY = 0,
			headTop = 5.4571,
			headBottom = 3.8318,
			headCenterY = 4.6445,
			headScaleX = 1.3797,
			headScaleY = 1.375,
			headScaleZ = 1.3158,
			headRatio = 1.375,
			headSize = { 1.5991, 1.6253, 1.5271 },
			headCenter = { 0.0065, 4.6445, -0.0022 },
			headPivot = { 0, 3.7669, 0 },
			neckOffset = 0.4344,
			headAboveNeckPivot = 0.8776,
			shoulderHeight = 3.4635,
			shoulderHalfSpan = 0.858,
			shoulderWidth = 1.716,
			hipHeight = 2.0292,
			hipHalfSpan = 0.4454,
			hipWidth = 0.8908,
			legLength = 2.0292,
			armThicknessX = 1.0162,
			armThicknessY = 1.0217,
			armThicknessZ = 0.7171,
			lowerArmThicknessX = 0.6135,
			handSize = { 0.5676, 0.4563, 0.56 },
			rightHandSize = { 0.5676, 0.7117, 0.6342 },
			footSize = { 0.8263, 0.5349, 1.2389 },
			footCenter = { -0.4454, 0.2674, -0.239 },
			upperTorsoSize = { 2.1853, 1.3044, 1.0588 },
			lowerTorsoSize = { 2.1143, 0.9944, 1.1876 },
			upperTorsoZ = -0.0327,
			rootHeight = 2.3326,
			hipHeightSetting = 2.1481,
		},
		after = {
			totalHeight = 5.5519,
			feetY = -0.0001,
			headTop = 5.5518,
			headBottom = 4.2752,
			headCenterY = 4.9135,
			headScaleX = 1.08,
			headScaleY = 1.08,
			headScaleZ = 1.08,
			headRatio = 1.08,
			headSize = { 1.2517, 1.2766, 1.2534 },
			headCenter = { 0, 4.9135, 0 },
			headPivot = { 0, 4.2904, 0 },
			neckOffset = 0.849,
			headAboveNeckPivot = 0.6231,
			shoulderHeight = 4.0389,
			shoulderHalfSpan = 0.9716,
			shoulderWidth = 1.9432,
			hipHeight = 2.1924,
			hipHalfSpan = 0.5,
			hipWidth = 1,
			legLength = 2.1925,
			armThicknessX = 1.0011,
			armThicknessY = 1.2416,
			armThicknessZ = 1.0019,
			lowerArmThicknessX = 1.0011,
			handSize = { 0.9843, 0.3158, 1.0283 },
			rightHandSize = { 0.9843, 0.3158, 1.0283 },
			footSize = { 1.0089, 0.312, 1.0011 },
			footCenter = { -0.5, 0.156, 0 },
			upperTorsoSize = { 1.9432, 1.698, 1.004 },
			lowerTorsoSize = { 1.9914, 0.4007, 1.004 },
			upperTorsoZ = 0,
			rootHeight = 3.1924,
			hipHeightSetting = 2.1924,
		},
		triangles = {
			total = 15412,
			body = 192,
			accessories = 15220,
			cap = 3000,
			over = 12220,
			currentWithinCap = false,
			proposedAccessories = 2600,
			proposedTotal = 2792,
			withinCapAfterRebuild = true,
			changeThisPass = 0,
		},
	},
	helper_producer = {
		before = {
			totalHeight = 5.4572,
			feetY = 0,
			headTop = 5.4572,
			headBottom = 3.736,
			headCenterY = 4.5966,
			headScaleX = 1.3049,
			headScaleY = 1.4562,
			headScaleZ = 1.2483,
			headRatio = 1.4562,
			headSize = { 1.5124, 1.7212, 1.4488 },
			headCenter = { 0, 4.5966, 0.017 },
			headPivot = { 0, 3.6724, 0 },
			neckOffset = 0.4239,
			headAboveNeckPivot = 0.9242,
			shoulderHeight = 3.3756,
			shoulderHalfSpan = 0.8373,
			shoulderWidth = 1.6746,
			hipHeight = 1.9777,
			hipHalfSpan = 0.4345,
			hipWidth = 0.869,
			legLength = 1.9777,
			armThicknessX = 1.0249,
			armThicknessY = 0.9963,
			armThicknessZ = 0.6995,
			lowerArmThicknessX = 0.5988,
			handSize = { 0.5543, 0.4451, 0.5458 },
			rightHandSize = { 0.5543, 1.9968, 0.5511 },
			footSize = { 0.8055, 0.5214, 1.2072 },
			footCenter = { -0.4345, 0.2607, -0.2332 },
			upperTorsoSize = { 2.1303, 1.2708, 1.0461 },
			lowerTorsoSize = { 1.8431, 1.1118, 1.1362 },
			upperTorsoZ = -0.0329,
			rootHeight = 2.2745,
			hipHeightSetting = 2.0943,
		},
		after = {
			totalHeight = 5.5282,
			feetY = -0.0001,
			headTop = 5.5282,
			headBottom = 4.2752,
			headCenterY = 4.9017,
			headScaleX = 1.06,
			headScaleY = 1.06,
			headScaleZ = 1.06,
			headRatio = 1.06,
			headSize = { 1.2285, 1.2529, 1.2302 },
			headCenter = { 0, 4.9017, 0 },
			headPivot = { 0, 4.2904, 0 },
			neckOffset = 0.849,
			headAboveNeckPivot = 0.6113,
			shoulderHeight = 4.0389,
			shoulderHalfSpan = 0.9716,
			shoulderWidth = 1.9432,
			hipHeight = 2.1924,
			hipHalfSpan = 0.5,
			hipWidth = 1,
			legLength = 2.1925,
			armThicknessX = 1.0011,
			armThicknessY = 1.2416,
			armThicknessZ = 1.0019,
			lowerArmThicknessX = 1.0011,
			handSize = { 0.9843, 0.3158, 1.0283 },
			rightHandSize = { 0.9843, 0.3158, 1.0283 },
			footSize = { 1.0089, 0.312, 1.0011 },
			footCenter = { -0.5, 0.156, 0 },
			upperTorsoSize = { 1.9432, 1.698, 1.004 },
			lowerTorsoSize = { 1.9914, 0.4007, 1.004 },
			upperTorsoZ = 0,
			rootHeight = 3.1924,
			hipHeightSetting = 2.1924,
		},
		triangles = {
			total = 15888,
			body = 192,
			accessories = 15696,
			cap = 3000,
			over = 12696,
			currentWithinCap = false,
			proposedAccessories = 2800,
			proposedTotal = 2992,
			withinCapAfterRebuild = true,
			changeThisPass = 0,
		},
	},
}

local function fmtNum(x: number): string
	local r = math.floor(x * 10000 + 0.5) / 10000
	if r == 0 then
		return "0"
	end
	local s = string.format("%.4f", r)
	s = string.gsub(s, "0+$", "")
	s = string.gsub(s, "%.$", "")
	return s
end

local function fmtVec(v: { number }): string
	return "{ " .. fmtNum(v[1]) .. ", " .. fmtNum(v[2]) .. ", " .. fmtNum(v[3]) .. " }"
end

function QcHelpersV81.rowNamed(rig: { any }, name: string): any
	for _, row in ipairs(rig) do
		if row.name == name then
			return row
		end
	end
	return nil
end

-- One rig table row in the exact format of the live helper modules.
function QcHelpersV81.rigLine(row: any): string
	local parent = if row.parent == nil then "nil" else '"' .. tostring(row.parent) .. '"'
	local joint = if row.joint == nil then "nil" else '"' .. tostring(row.joint) .. '"'
	return string.format(
		'\t\t{ name = "%s", parent = %s, joint = %s, size = %s, center = %s, pivot = %s },',
		row.name,
		parent,
		joint,
		fmtVec(row.size),
		fmtVec(row.center),
		fmtVec(row.pivot)
	)
end

function QcHelpersV81.rigBlock(rig: { any }): string
	local lines: { string } = {}
	for _, row in ipairs(rig) do
		lines[#lines + 1] = QcHelpersV81.rigLine(row)
	end
	return table.concat(lines, "\n")
end

local function countOccurrences(hay: string, needle: string): number
	local n, pos = 0, 1
	while true do
		local i = string.find(hay, needle, pos, true)
		if i == nil then
			break
		end
		n += 1
		pos = i + #needle
	end
	return n
end

QcHelpersV81.countOccurrences = countOccurrences

local function replaceOnce(src: string, needle: string, repl: string, label: string): (string?, string?)
	local n = countOccurrences(src, needle)
	if n == 0 then
		return nil, "anchor missing: " .. label
	end
	if n > 1 then
		return nil, "anchor found more than once: " .. label
	end
	local i = string.find(src, needle, 1, true) :: number
	return string.sub(src, 1, i - 1) .. repl .. string.sub(src, i + #needle), nil
end

-- Patch one live helper module source from its beforeRig to its afterRig. Returns (newSource, nil) or (nil, error).
function QcHelpersV81.patchSource(src: string, helperId: string): (string?, string?)
	local h = QcHelpersV81.Helpers[helperId]
	if h == nil then
		return nil, "unknown helper " .. tostring(helperId)
	end
	local oldBlock = QcHelpersV81.rigBlock(h.beforeRig)
	local newBlock = QcHelpersV81.rigBlock(h.afterRig)
	local out, err = replaceOnce(src, oldBlock, newBlock, helperId .. " rig block")
	if out == nil then
		return nil, err
	end
	local oldRoot = "Unit.rootHeight = " .. fmtNum(h.oldRootHeight)
	local newRoot = "Unit.rootHeight = " .. fmtNum(h.newRootHeight)
	out, err = replaceOnce(out, oldRoot, newRoot, helperId .. " rootHeight")
	if out == nil then
		return nil, err
	end
	local oldHip = "humanoid.HipHeight = " .. fmtNum(h.oldHipHeight)
	local newHip = "humanoid.HipHeight = " .. fmtNum(h.newHipHeight)
	out, err = replaceOnce(out, oldHip, newHip, helperId .. " HipHeight")
	if out == nil then
		return nil, err
	end
	return out, nil
end

-- True when the source carries the patched rig, rootHeight and HipHeight exactly once and none of the old values.
function QcHelpersV81.sourceIsApplied(src: string, helperId: string): boolean
	local h = QcHelpersV81.Helpers[helperId]
	if h == nil then
		return false
	end
	if countOccurrences(src, QcHelpersV81.rigBlock(h.afterRig)) ~= 1 then
		return false
	end
	if countOccurrences(src, QcHelpersV81.rigBlock(h.beforeRig)) ~= 0 then
		return false
	end
	if countOccurrences(src, "Unit.rootHeight = " .. fmtNum(h.newRootHeight)) ~= 1 then
		return false
	end
	if countOccurrences(src, "Unit.rootHeight = " .. fmtNum(h.oldRootHeight)) ~= 0 then
		return false
	end
	if countOccurrences(src, "humanoid.HipHeight = " .. fmtNum(h.newHipHeight)) ~= 1 then
		return false
	end
	if countOccurrences(src, "humanoid.HipHeight = " .. fmtNum(h.oldHipHeight)) ~= 0 then
		return false
	end
	return true
end

function QcHelpersV81.sourceIsBefore(src: string, helperId: string): boolean
	local h = QcHelpersV81.Helpers[helperId]
	if h == nil then
		return false
	end
	if countOccurrences(src, QcHelpersV81.rigBlock(h.beforeRig)) ~= 1 then
		return false
	end
	if countOccurrences(src, QcHelpersV81.rigBlock(h.afterRig)) ~= 0 then
		return false
	end
	if countOccurrences(src, "Unit.rootHeight = " .. fmtNum(h.oldRootHeight)) ~= 1 then
		return false
	end
	if countOccurrences(src, "humanoid.HipHeight = " .. fmtNum(h.oldHipHeight)) ~= 1 then
		return false
	end
	return true
end

-- Parse the 16 rig rows out of a helper module source (same columns the module writes).
function QcHelpersV81.parseRig(src: string): { any }
	local rows: { any } = {}
	for line in string.gmatch(src, "[^\n]+") do
		if string.find(line, "{ name = ", 1, true) and string.find(line, "size = {", 1, true) then
			local names = string.match(line, 'name = "(%w+)"')
			local parent = string.match(line, 'parent = "(%w+)"')
				or (string.find(line, "parent = nil", 1, true) and nil)
				or false
			local joint = string.match(line, 'joint = "(%w+)"')
				or (string.find(line, "joint = nil", 1, true) and nil)
				or false
			local size = string.match(line, "size = { ([^}]+) }")
			local center = string.match(line, "center = { ([^}]+) }")
			local pivot = string.match(line, "pivot = { ([^}]+) }")
			if names and size and center and pivot then
				local function vec(s: string): { number }
					local t: { number } = {}
					for part in string.gmatch(s, "[^,]+") do
						table.insert(t, tonumber(part) :: number)
					end
					return t
				end
				table.insert(rows, {
					name = names,
					parent = if parent == false then nil else parent,
					joint = if joint == false then nil else joint,
					size = vec(size),
					center = vec(center),
					pivot = vec(pivot),
				})
			end
		end
	end
	return rows
end

-- Measure a rig table: head, neck, shoulders, hips, height, legs, arms, feet.
function QcHelpersV81.metrics(rig: { any }): any
	local byName: { [string]: any } = {}
	local top, bottom = -1e9, 1e9
	for _, row in ipairs(rig) do
		byName[row.name] = row
		local lo = row.center[2] - row.size[2] / 2
		local hi = row.center[2] + row.size[2] / 2
		if hi > top then
			top = hi
		end
		if lo < bottom then
			bottom = lo
		end
	end
	local r15 = QcHelpersV81.R15
	local head = byName.Head
	local ut = byName.UpperTorso
	local lt = byName.LowerTorso
	local lua = byName.LeftUpperArm
	local lla = byName.LeftLowerArm
	local lh = byName.LeftHand
	local lul = byName.LeftUpperLeg
	local lf = byName.LeftFoot
	return {
		rowCount = #rig,
		totalHeight = top - bottom,
		feetY = bottom,
		headTop = top,
		headBottom = head.center[2] - head.size[2] / 2,
		headCenterY = head.center[2],
		headScaleX = head.size[1] / r15.Head[1],
		headScaleY = head.size[2] / r15.Head[2],
		headScaleZ = head.size[3] / r15.Head[3],
		headRatio = head.size[2] / r15.Head[2],
		neckOffset = head.pivot[2] - ut.center[2],
		headAboveNeckPivot = head.center[2] - head.pivot[2],
		shoulderHeight = lua.pivot[2],
		shoulderHalfSpan = math.abs(lua.pivot[1]),
		hipHeight = lul.pivot[2],
		hipHalfSpan = math.abs(lul.pivot[1]),
		legLength = lul.pivot[2] - bottom,
		armThicknessX = lua.size[1],
		armThicknessY = lua.size[2],
		armThicknessZ = lua.size[3],
		lowerArmThicknessX = lla.size[1],
		handSize = lh.size,
		footSize = lf.size,
		footCenter = lf.center,
		upperTorsoSize = ut.size,
		lowerTorsoSize = lt.size,
	}
end

local function near(a: number, b: number, tol: number): boolean
	return math.abs(a - b) <= tol
end

function QcHelpersV81.vecNear(a: { number }, b: { number }, tol: number): boolean
	if type(a) ~= "table" or type(b) ~= "table" or #a < 3 or #b < 3 then
		return false
	end
	return near(a[1], b[1], tol) and near(a[2], b[2], tol) and near(a[3], b[3], tol)
end

-- Check one applied rig against the pass rules. Returns (ok, issues list).
function QcHelpersV81.checkRig(rig: { any }, headScale: number): (boolean, { string })
	local issues: { string } = {}
	local tol = QcHelpersV81.Tolerance
	local r15 = QcHelpersV81.R15
	if #rig ~= 16 then
		table.insert(issues, "rig row count " .. tostring(#rig) .. " ~= 16")
		return false, issues
	end
	local byName: { [string]: any } = {}
	for _, row in ipairs(rig) do
		byName[row.name] = row
	end
	for _, ref in ipairs(QcHelpersV81.R15Rig) do
		local row = byName[ref.name]
		if row == nil then
			table.insert(issues, "missing part " .. ref.name)
		else
			if row.parent ~= ref.parent then
				table.insert(issues, ref.name .. " parent " .. tostring(row.parent) .. " ~= " .. tostring(ref.parent))
			end
			if row.joint ~= ref.joint then
				table.insert(issues, ref.name .. " joint " .. tostring(row.joint) .. " ~= " .. tostring(ref.joint))
			end
			if ref.name == "Head" then
				local wantSize = { r15.Head[1] * headScale, r15.Head[2] * headScale, r15.Head[3] * headScale }
				local wantCenter = { ref.center[1], ref.center[2] + (headScale - 1) * (r15.Head[2] / 2), ref.center[3] }
				if not QcHelpersV81.vecNear(row.size, wantSize, tol + 0.0001) then
					table.insert(issues, "Head size not " .. fmtNum(headScale) .. "x R15 head")
				end
				if not QcHelpersV81.vecNear(row.center, wantCenter, tol + 0.0001) then
					table.insert(issues, "Head center not on the R15 head bottom line")
				end
			else
				if not QcHelpersV81.vecNear(row.size, ref.size, tol) then
					table.insert(issues, ref.name .. " size not standard R15")
				end
				if not QcHelpersV81.vecNear(row.center, ref.center, tol) then
					table.insert(issues, ref.name .. " center not standard R15")
				end
			end
			if not QcHelpersV81.vecNear(row.pivot, ref.pivot, tol) then
				table.insert(issues, ref.name .. " pivot not standard R15")
			end
		end
	end
	if headScale < QcHelpersV81.HeadScaleMin - 1e-6 or headScale > QcHelpersV81.HeadScaleMax + 1e-6 then
		table.insert(issues, "head scale " .. fmtNum(headScale) .. " outside 1.0..1.1")
	end
	local m = QcHelpersV81.metrics(rig)
	if m.headRatio < QcHelpersV81.HeadScaleMin - 0.001 or m.headRatio > QcHelpersV81.HeadScaleMax + 0.001 then
		table.insert(issues, "head ratio " .. fmtNum(m.headRatio) .. " outside 1.0..1.1")
	end
	if math.abs(m.totalHeight / r15.Height - 1) > QcHelpersV81.HeightTolerance then
		table.insert(issues, "total height " .. fmtNum(m.totalHeight) .. " not within 2% of R15")
	end
	if not near(m.shoulderHeight, r15.ShoulderPivot[2], tol + 0.0001) then
		table.insert(issues, "shoulder height " .. fmtNum(m.shoulderHeight))
	end
	if not near(m.shoulderHalfSpan, math.abs(r15.ShoulderPivot[1]), tol + 0.0001) then
		table.insert(issues, "shoulder span " .. fmtNum(m.shoulderHalfSpan))
	end
	if not near(m.hipHeight, r15.HipPivot[2], tol + 0.0001) then
		table.insert(issues, "hip height " .. fmtNum(m.hipHeight))
	end
	if not near(m.hipHalfSpan, math.abs(r15.HipPivot[1]), tol + 0.0001) then
		table.insert(issues, "hip span " .. fmtNum(m.hipHalfSpan))
	end
	if not near(m.neckOffset, r15.NeckOffset, tol + 0.0001) then
		table.insert(issues, "neck offset " .. fmtNum(m.neckOffset))
	end
	if not near(m.legLength, r15.LegLength, tol + 0.001) then
		table.insert(issues, "leg length " .. fmtNum(m.legLength))
	end
	if not near(m.feetY, 0, tol + 0.0001) then
		table.insert(issues, "feet y " .. fmtNum(m.feetY))
	end
	if not near(m.armThicknessX, r15.ArmThickness[1], tol) or not near(m.armThicknessZ, r15.ArmThickness[3], tol) then
		table.insert(issues, "arm thickness")
	end
	if not QcHelpersV81.vecNear(m.footSize, r15.FootSize, tol) then
		table.insert(issues, "foot size")
	end
	return #issues == 0, issues
end

function QcHelpersV81.expectedPatchedSource(src: string, helperId: string): (string?, string?)
	return QcHelpersV81.patchSource(src, helperId)
end

return QcHelpersV81
