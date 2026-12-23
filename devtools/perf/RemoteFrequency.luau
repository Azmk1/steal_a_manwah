--!strict
-- RemoteFrequency: pure traffic-budget checks for remote events, remote functions and replicated attributes.
-- No Roblox globals live here, so the file runs in Lune for devtools/tests/perf_tests.luau.

local RemoteFrequency = {}

RemoteFrequency.DEFAULT_BUDGET = {
	maxBytesPerSecond = 4096, -- steady-state server-to-client traffic per player
	maxFullStateBytes = 1024, -- one full state push should stay small
	maxAttributeWritesPerSecond = 10, -- per replicated attribute
	maxClientCallsPerSecond = 5, -- per remote from one client
}

-- Linear fit to the measured JSON upper bound of a maxed profile
-- (200 units, 55 cards, 7 upgrades, 3 helpers = 20,802 bytes; units 17,893, cards 2,366, rest 543).
RemoteFrequency.JSON_BASE_BYTES = 637
RemoteFrequency.JSON_BYTES_PER_UNIT = 89
RemoteFrequency.JSON_BYTES_PER_CARD = 43
RemoteFrequency.ATTRIBUTE_BYTES = 24 -- roughly one instance attribute change on the wire

-- JSON upper-bound size of one StateChanged push. Roblox binary encoding is smaller.
function RemoteFrequency.stateBytes(units: number, cards: number): number
	return RemoteFrequency.JSON_BASE_BYTES
		+ RemoteFrequency.JSON_BYTES_PER_UNIT * math.max(0, units)
		+ RemoteFrequency.JSON_BYTES_PER_CARD * math.max(0, cards)
end

-- Entry: { name, kind = "server" | "client" | "attribute", rateHz, bytes?, note? }
-- kind "server" = server-to-client remote, "client" = client-to-server remote, "attribute" = replicated attribute.
-- Returns { ok, totalBytesPerSecond, flags = { { name, metric, value, budget } }, rows }.
function RemoteFrequency.check(entries: any, budget: any?)
	local limits = {}
	for key, value in pairs(RemoteFrequency.DEFAULT_BUDGET) do
		limits[key] = value
	end
	if budget then
		for key, value in pairs(budget) do
			limits[key] = value
		end
	end
	local flags = {}
	local rows = {}
	local totalBytesPerSecond = 0
	for _, entry in ipairs(entries) do
		local name = entry.name or "remote"
		local kind = entry.kind or "server"
		local rateHz = entry.rateHz or 0
		local bytes = entry.bytes
		if bytes == nil then
			bytes = if kind == "attribute" then RemoteFrequency.ATTRIBUTE_BYTES else 0
		end
		local bytesPerSecond = rateHz * bytes
		totalBytesPerSecond += bytesPerSecond
		table.insert(rows, {
			name = name,
			kind = kind,
			rateHz = rateHz,
			bytes = bytes,
			bytesPerSecond = bytesPerSecond,
		})
		if kind == "server" and bytes > limits.maxFullStateBytes then
			table.insert(flags, {
				name = name,
				metric = "fullStateBytes",
				value = bytes,
				budget = limits.maxFullStateBytes,
			})
		elseif kind == "client" and rateHz > limits.maxClientCallsPerSecond then
			table.insert(flags, {
				name = name,
				metric = "clientCallsPerSecond",
				value = rateHz,
				budget = limits.maxClientCallsPerSecond,
			})
		elseif kind == "attribute" and rateHz > limits.maxAttributeWritesPerSecond then
			table.insert(flags, {
				name = name,
				metric = "attributeWritesPerSecond",
				value = rateHz,
				budget = limits.maxAttributeWritesPerSecond,
			})
		end
	end
	if totalBytesPerSecond > limits.maxBytesPerSecond then
		table.insert(flags, {
			name = "*",
			metric = "bytesPerSecond",
			value = totalBytesPerSecond,
			budget = limits.maxBytesPerSecond,
		})
	end
	return { ok = #flags == 0, totalBytesPerSecond = totalBytesPerSecond, flags = flags, rows = rows }
end

return RemoteFrequency
