-- PackRoller: rolls the cards of a pack from CardData. The rarity counts come from the pack shape.
local CardData = require(script.Parent.CardData)

local PackRoller = {}
PackRoller.RarityOrder = { "Common", "Rare", "Epic", "Legendary", "Mythic" }

function PackRoller.getPack(packId)
	for _, pack in ipairs(CardData.packs) do
		if pack.id == packId then
			return pack
		end
	end
	return nil
end

function PackRoller.cardsOfPack(packId)
	local list = {}
	local prefix = packId .. "-"
	for _, card in ipairs(CardData.cards) do
		if string.sub(card.id, 1, #prefix) == prefix then
			table.insert(list, card)
		end
	end
	return list
end

local pools = {}
local function poolFor(packId, rarity)
	local key = packId .. "|" .. rarity
	if not pools[key] then
		local list = {}
		for _, card in ipairs(PackRoller.cardsOfPack(packId)) do
			if card.rarity == rarity then
				table.insert(list, card)
			end
		end
		pools[key] = list
	end
	return pools[key]
end

-- luckChance (0 to 1): chance per card to move up one rarity when the pack has cards of that rarity.
local RARITY_ORDER = { "Common", "Rare", "Epic", "Legendary", "Mythic" }

local function bumpOne(packId, card, luckChance)
	local idx = nil
	for i, r in ipairs(RARITY_ORDER) do
		if r == card.rarity then
			idx = i
			break
		end
	end
	if not idx then
		return card
	end
	for i = idx + 1, #RARITY_ORDER do
		local pool = poolFor(packId, RARITY_ORDER[i])
		if #pool > 0 then
			return pool[math.random(1, #pool)]
		end
	end
	return card
end

function PackRoller.roll(packId, luckChance)
	local pack = PackRoller.getPack(packId)
	if not pack then
		return nil, nil
	end
	local results = {}
	for _, rarity in ipairs(PackRoller.RarityOrder) do
		local count = pack.shape[rarity] or 0
		if count > 0 then
			local pool = poolFor(packId, rarity)
			if #pool == 0 then
				warn("PackRoller: pack " .. packId .. " has no " .. rarity .. " cards")
			else
				for _ = 1, count do
					table.insert(results, pool[math.random(1, #pool)])
				end
			end
		end
	end
	luckChance = luckChance or 0
	if luckChance > 0 then
		for i, card in ipairs(results) do
			if math.random() < luckChance then
				results[i] = bumpOne(packId, card, luckChance)
			end
		end
	end
	return results, pack
end

return PackRoller
