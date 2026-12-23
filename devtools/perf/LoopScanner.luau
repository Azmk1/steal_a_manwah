--!strict
-- LoopScanner: finds RunService frame hooks and while-true loops in Lua script sources.
-- Pure Lua: no Roblox globals, runs in Lune for devtools/tests/perf_tests.luau.

local LoopScanner = {}

local HOOKS = {
	{ pattern = "RunService%.Heartbeat:Connect", kind = "Heartbeat" },
	{ pattern = "RunService%.RenderStepped:Connect", kind = "RenderStep" },
	{ pattern = "RunService%.Stepped:Connect", kind = "Stepped" },
	{ pattern = "RunService%.PreRender:Connect", kind = "PreRender" },
}
local BIND_PATTERN = "RunService:BindToRenderStep%s*%(%s*[\"']([^\"']+)[\"']"
local LOOP_PATTERN = "while%s+true%s+do"

local function trim(text: string): string
	return (string.gsub(text, "^%s*(.-)%s*$", "%1"))
end

local function lineAt(source: string, position: number): number
	local _, count = string.gsub(string.sub(source, 1, position), "\n", "")
	return count + 1
end

local function lineTextAt(source: string, position: number): string
	local startPos = position
	while startPos > 1 and string.sub(source, startPos - 1, startPos - 1) ~= "\n" do
		startPos -= 1
	end
	local endPos = string.find(source, "\n", position, true) or (#source + 1)
	return trim(string.sub(source, startPos, endPos - 1))
end

local function isComment(line: string): boolean
	return string.sub(line, 1, 2) == "--"
end

local function callbackName(source: string, afterCall: number): string
	local rest = trim(string.match(string.sub(source, afterCall, afterCall + 120), "^[^\r\n]*") or "")
	rest = trim(string.gsub(rest, "^%(%s*", ""))
	if rest == "" or string.match(rest, "^function") then
		return "anonymous"
	end
	return string.match(rest, "^([%w_%.]+)") or "anonymous"
end

-- Scan one source string. Returns findings sorted by line:
-- { { file, line, kind = "Heartbeat" | "RenderStep" | "Stepped" | "PreRender" | "Loop", name, text } }.
function LoopScanner.scan(source: string, file: string?)
	assert(type(source) == "string", "source must be a string")
	file = file or "<source>"
	local findings = {}
	local function add(position: number, kind: string, name: string)
		local text = lineTextAt(source, position)
		if not isComment(text) then
			table.insert(findings, { file = file, line = lineAt(source, position), kind = kind, name = name, text = text })
		end
	end
	for _, hook in ipairs(HOOKS) do
		local init = 1
		while true do
			local s, e = string.find(source, hook.pattern, init)
			if not s then
				break
			end
			add(s, hook.kind, callbackName(source, e + 1))
			init = e + 1
		end
	end
	do
		local init = 1
		while true do
			local s, e = string.find(source, BIND_PATTERN, init)
			if not s then
				break
			end
			local name = string.match(string.sub(source, s, e), "[\"']([^\"']+)[\"']$") or "anonymous"
			add(s, "RenderStep", name)
			init = e + 1
		end
	end
	do
		local init = 1
		while true do
			local s, e = string.find(source, LOOP_PATTERN, init)
			if not s then
				break
			end
			add(s, "Loop", "while true")
			init = e + 1
		end
	end
	table.sort(findings, function(a, b)
		return a.line < b.line
	end)
	return findings
end

-- sources: array of { file = "...", source = "..." }. Returns all findings in input order.
function LoopScanner.scanAll(sources: any)
	local all = {}
	for _, item in ipairs(sources) do
		for _, finding in ipairs(LoopScanner.scan(item.source, item.file)) do
			table.insert(all, finding)
		end
	end
	return all
end

function LoopScanner.countHooks(findings: any)
	local counts = {
		Heartbeat = 0,
		RenderStep = 0,
		Stepped = 0,
		PreRender = 0,
		Loop = 0,
		runService = 0,
		total = 0,
	}
	for _, finding in ipairs(findings) do
		if counts[finding.kind] ~= nil then
			counts[finding.kind] += 1
		end
		if finding.kind ~= "Loop" then
			counts.runService += 1
		end
		counts.total += 1
	end
	return counts
end

function LoopScanner.format(finding: any): string
	return string.format("%s:%d %s(%s)", finding.file, finding.line, finding.kind, finding.name)
end

return LoopScanner
