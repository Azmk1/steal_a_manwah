--!strict
-- ChurnCheck: pure budget check for instances that an event creates and destroys on every call.
-- Events that reuse pooled objects (pooled = true) cost nothing after warm-up.
-- No Roblox globals live here, so the file runs in Lune for devtools/tests/perf_tests.luau.

local ChurnCheck = {}

ChurnCheck.DEFAULT_BUDGET = {
	maxInstancesPerEvent = 8,
	maxSoundsPerEvent = 2,
	maxEmittersPerEvent = 2,
	maxInstancesPerMinute = 60,
}

-- Event: { name, instances, sounds?, emitters?, perMinute, pooled?, note? }
function ChurnCheck.totalPerEvent(event: any): number
	return (event.instances or 0) + (event.sounds or 0) + (event.emitters or 0)
end

-- Returns { ok, flags = { { name, metric, value, budget } },
--   totals = { instancesPerMinute, soundsPerMinute, emittersPerMinute } }.
function ChurnCheck.check(events: any, budget: any?)
	local limits = {}
	for key, value in pairs(ChurnCheck.DEFAULT_BUDGET) do
		limits[key] = value
	end
	if budget then
		for key, value in pairs(budget) do
			limits[key] = value
		end
	end
	local flags = {}
	local instancesPerMinute, soundsPerMinute, emittersPerMinute = 0, 0, 0
	for _, event in ipairs(events) do
		local name = event.name or "event"
		local instances = event.instances or 0
		local sounds = event.sounds or 0
		local emitters = event.emitters or 0
		local perMinute = event.perMinute or 0
		local pooled = event.pooled == true
		if not pooled then
			local madePerMinute = ChurnCheck.totalPerEvent(event) * perMinute
			instancesPerMinute += instances * perMinute
			soundsPerMinute += sounds * perMinute
			emittersPerMinute += emitters * perMinute
			if instances > limits.maxInstancesPerEvent then
				table.insert(flags, { name = name, metric = "instancesPerEvent", value = instances, budget = limits.maxInstancesPerEvent })
			end
			if sounds > limits.maxSoundsPerEvent then
				table.insert(flags, { name = name, metric = "soundsPerEvent", value = sounds, budget = limits.maxSoundsPerEvent })
			end
			if emitters > limits.maxEmittersPerEvent then
				table.insert(flags, { name = name, metric = "emittersPerEvent", value = emitters, budget = limits.maxEmittersPerEvent })
			end
			if madePerMinute > limits.maxInstancesPerMinute then
				table.insert(flags, {
					name = name,
					metric = "instancesPerMinute",
					value = madePerMinute,
					budget = limits.maxInstancesPerMinute,
				})
			end
		end
	end
	return {
		ok = #flags == 0,
		flags = flags,
		totals = {
			instancesPerMinute = instancesPerMinute,
			soundsPerMinute = soundsPerMinute,
			emittersPerMinute = emittersPerMinute,
		},
	}
end

return ChurnCheck
