--!strict
-- QcHelpersV81S2: pure mapping for the Helper QC V81 stage 2 rebuild (design and tooling only).
--
-- The 3 Studio Assistant helpers (Intern, Editor, Producer) are rebuilt as the standard
-- Roblox R15 body (192 triangles, untouched) plus welded accessories only, under the 3,000
-- accessory triangle rule. The old helper model ids stay as the legacy fallback.
-- No Roblox APIs here, so Lune tests and tools can load this module directly.
--
-- Decision record (owner, docs/QC_HELPERS_V81.md section 4.1):
--   accessory caps: Intern 2,400 / Editor 2,600 / Producer 2,800; total must stay <= 3,000.

local QcHelpersV81S2 = {}

QcHelpersV81S2.Pass = "QC Helpers V81 Stage 2"
QcHelpersV81S2.Id = "qc_helpers_v81_s2"
QcHelpersV81S2.Marker = "QcHelpersV81S2"
QcHelpersV81S2.MarkerValue = "V81-QC-H-S2"
QcHelpersV81S2.TriBudget = 3000
QcHelpersV81S2.BodyTriangles = 192
QcHelpersV81S2.R15Height = 5.4572
QcHelpersV81S2.PartCount = 16
QcHelpersV81S2.JointCount = 15
QcHelpersV81S2.GroupId = "5809182"

-- Only these 3 are real helpers. Do not invent more.
QcHelpersV81S2.Order = { "helper_intern", "helper_editor", "helper_producer" }

QcHelpersV81S2.Helpers = {
	helper_intern = {
		name = "Intern",
		tier = 1,
		modelAssetId = "137422559062990",
		moduleName = "Unit_137422559062990",
		legacyModelAssetId = "131820464673726",
		legacyModuleName = "Unit_131820464673726",
		displayName = "R15 Unit Helper Intern",
		accessoryCap = 2400,
		accessoryTriangles = 2360,
		bodyTriangles = 192,
		totalTriangles = 2552,
		trianglesBefore = { total = 15644, accessories = 15452 },
	},
	helper_editor = {
		name = "Editor",
		tier = 2,
		modelAssetId = "126501349164833",
		moduleName = "Unit_126501349164833",
		legacyModelAssetId = "72667551717722",
		legacyModuleName = "Unit_72667551717722",
		displayName = "R15 Unit Helper Editor",
		accessoryCap = 2600,
		accessoryTriangles = 2008,
		bodyTriangles = 192,
		totalTriangles = 2200,
		trianglesBefore = { total = 15412, accessories = 15220 },
	},
	helper_producer = {
		name = "Producer",
		tier = 3,
		modelAssetId = "123389423812832",
		moduleName = "Unit_123389423812832",
		legacyModelAssetId = "126150266012387",
		legacyModuleName = "Unit_126150266012387",
		displayName = "R15 Unit Helper Producer",
		accessoryCap = 2800,
		accessoryTriangles = 2142,
		bodyTriangles = 192,
		totalTriangles = 2334,
		trianglesBefore = { total = 15888, accessories = 15696 },
	},
}

-- Entry for a helper key, or nil.
function QcHelpersV81S2.forKey(key: string)
	return QcHelpersV81S2.Helpers[key]
end

-- Accessory triangles at or under the helper's stage 2 cap.
function QcHelpersV81S2.withinCap(key: string): boolean
	local h = QcHelpersV81S2.Helpers[key]
	if h == nil then
		return false
	end
	return h.accessoryTriangles <= h.accessoryCap
end

-- Total triangles (standard R15 body 192 + accessories) at or under 3,000.
function QcHelpersV81S2.within3000(key: string): boolean
	local h = QcHelpersV81S2.Helpers[key]
	if h == nil then
		return false
	end
	return h.bodyTriangles == QcHelpersV81S2.BodyTriangles and h.bodyTriangles + h.accessoryTriangles <= QcHelpersV81S2.TriBudget
end

-- Legacy (old) model asset id kept as fallback for a helper key, or nil.
function QcHelpersV81S2.legacyId(key: string): string?
	local h = QcHelpersV81S2.Helpers[key]
	return h and h.legacyModelAssetId or nil
end

-- Helper key that owns a stage 2 model id, or nil.
function QcHelpersV81S2.helperKeyForModelId(modelAssetId: string): string?
	for _, key in ipairs(QcHelpersV81S2.Order) do
		if QcHelpersV81S2.Helpers[key].modelAssetId == modelAssetId then
			return key
		end
	end
	return nil
end

-- Helper key whose legacy model id is modelAssetId, or nil.
function QcHelpersV81S2.helperKeyForLegacyId(modelAssetId: string): string?
	for _, key in ipairs(QcHelpersV81S2.Order) do
		if QcHelpersV81S2.Helpers[key].legacyModelAssetId == modelAssetId then
			return key
		end
	end
	return nil
end

-- Accessory triangle cut from the live helper mesh (before -> after).
function QcHelpersV81S2.reduction(key: string): number
	local h = QcHelpersV81S2.Helpers[key]
	if h == nil then
		return 0
	end
	return h.trianglesBefore.accessories - h.accessoryTriangles
end

return QcHelpersV81S2
