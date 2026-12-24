--!strict
-- UnitsPanelState: pure selection and detail-page state for the UNITS panel.
-- No Roblox APIs, so the Lune tests load it directly. Selection is by unit uid; the card id is
-- kept beside it so the HUD only asks the server for a new preview when the model really changes.
-- detailOpen is the unit detail page (larger viewer); open/close start on the grid.

type PanelState = {
	open: boolean,
	selectedUid: number?,
	selectedCardId: string?,
	selectedIndex: number?,
	detailOpen: boolean,
}

type UnitLike = {
	uid: number?,
	cardId: string?,
}

local function new(): PanelState
	return { open = false, selectedUid = nil, selectedCardId = nil, selectedIndex = nil, detailOpen = false }
end

local function copy(state: PanelState?): PanelState
	if type(state) ~= "table" then
		return new()
	end
	local source = state :: PanelState
	return {
		open = source.open == true,
		selectedUid = source.selectedUid,
		selectedCardId = source.selectedCardId,
		selectedIndex = source.selectedIndex,
		detailOpen = source.detailOpen == true,
	}
end

local function indexOf(units: { any }, uid: any): number?
	if type(units) ~= "table" or uid == nil then
		return nil
	end
	for index, unit in ipairs(units) do
		if type(unit) == "table" and unit.uid == uid then
			return index
		end
	end
	return nil
end

local function pick(state: PanelState, units: { any }, index: number?): PanelState
	if index == nil or #units == 0 then
		state.selectedUid = nil
		state.selectedCardId = nil
		state.selectedIndex = nil
		state.detailOpen = false
		return state
	end
	local unit = units[index]
	if type(unit) ~= "table" then
		state.selectedUid = nil
		state.selectedCardId = nil
		state.selectedIndex = nil
		state.detailOpen = false
		return state
	end
	local typed = unit :: UnitLike
	state.selectedUid = typed.uid
	state.selectedCardId = typed.cardId
	state.selectedIndex = index
	return state
end

-- Open the panel on the grid: keep a valid selection, else select the first sorted unit.
local function open(state: PanelState?, units: { any }): PanelState
	local nextState = copy(state)
	nextState.open = true
	nextState.detailOpen = false
	local list = if type(units) == "table" then units else {}
	local index = indexOf(list, nextState.selectedUid)
	if index == nil then
		index = if #list > 0 then 1 else nil
	end
	return pick(nextState, list, index)
end

-- Select one unit by uid and open its detail page. An unknown uid leaves the state unchanged.
local function select(state: PanelState?, uid: any, units: { any }): PanelState
	local nextState = copy(state)
	local list = if type(units) == "table" then units else {}
	local index = indexOf(list, uid)
	if index ~= nil then
		pick(nextState, list, index)
		nextState.detailOpen = true
	end
	return nextState
end

-- Keep the selection valid after the list changes (hide/show, hatch, sell, rebirth):
-- same uid -> keep it; selected uid gone -> the unit at the same slot (or last), else first.
local function sync(state: PanelState?, units: { any }): PanelState
	local nextState = copy(state)
	local list = if type(units) == "table" then units else {}
	if #list == 0 then
		return pick(nextState, list, nil)
	end
	local index = indexOf(list, nextState.selectedUid)
	if index == nil then
		local wanted = nextState.selectedIndex or 1
		wanted = math.clamp(math.floor(wanted), 1, #list)
		index = wanted
	end
	return pick(nextState, list, index)
end

-- Back from the detail page to the grid; selection stays so the card stays highlighted.
local function back(state: PanelState?): PanelState
	local nextState = copy(state)
	nextState.detailOpen = false
	return nextState
end

-- Close the panel: clear selection, the detail page and the preview target.
local function close(state: PanelState?): PanelState
	local nextState = copy(state)
	nextState.open = false
	nextState.selectedUid = nil
	nextState.selectedCardId = nil
	nextState.selectedIndex = nil
	nextState.detailOpen = false
	return nextState
end

-- Card id to load for the detail page viewer (nil when the detail page is closed).
local function previewCardId(state: PanelState?): string?
	if type(state) ~= "table" then
		return nil
	end
	local source = state :: PanelState
	if source.open ~= true or source.detailOpen ~= true then
		return nil
	end
	return source.selectedCardId
end

local function needsPreview(state: PanelState?): boolean
	return previewCardId(state) ~= nil
end

local function showsDetail(state: PanelState?): boolean
	return type(state) == "table" and state.open == true and state.detailOpen == true
end

local UnitsPanelState = {
	new = new,
	open = open,
	select = select,
	sync = sync,
	back = back,
	close = close,
	previewCardId = previewCardId,
	needsPreview = needsPreview,
	showsDetail = showsDetail,
}

return UnitsPanelState
