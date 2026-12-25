--!strict
-- check_scale_v80.luau: headless checker for the 0.82.0 model scale pass (SCALE_V80).
--
-- Run from devtools/:
--   lune run scalev80/check_scale_v80.luau                              -- check ../Place1.rbxl
--   lune run scalev80/check_scale_v80.luau --place <path> [--baseline <path>]
--   lune run scalev80/check_scale_v80.luau --place <path> --quiet       -- summary only
--
-- Exit code 0 = PASS (every check), 1 = FAIL (each failed check is printed).
-- The check is read-only. On the unpatched 0.81.0 place it fails on helpers, props, the
-- ScaleV80 module, the ZoneArtServer hook and the PropServer anchors; after --apply on a copy
-- of the place it passes.

local process = require("@lune/process")
local ScaleCheckV80 = require("./ScaleCheckV80")

local placePath = "../Place1.rbxl"
local baselinePath: string? = nil
local quiet = false
local args = process.args
local i = 1
while i <= #args do
	local arg = args[i]
	if arg == "--place" then
		i += 1
		placePath = args[i] or error("--place needs a path")
	elseif arg == "--baseline" then
		i += 1
		baselinePath = args[i] or error("--baseline needs a path")
	elseif arg == "--quiet" then
		quiet = true
	elseif string.sub(arg, 1, 2) ~= "--" then
		placePath = arg
	end
	i += 1
end

local result = ScaleCheckV80.run(placePath, baselinePath)
print("SCALE V80 CHECK  place=" .. placePath .. (if baselinePath then "  baseline=" .. baselinePath else ""))
for _, c in ipairs(result.checks) do
	if not quiet or not c.ok then
		print(string.format("%s  %-36s %s", (if c.ok then "PASS" else "FAIL"), c.name, c.detail))
	end
end
print(string.format("SCALE V80 CHECK: %s (%d passed, %d failed, %d total)", (if result.failed == 0 then "PASS" else "FAIL"), result.passed, result.failed, result.total))
if result.failed > 0 then
	process.exit(1)
end
