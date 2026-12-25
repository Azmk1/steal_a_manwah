--!strict
-- export_s3_scene.luau: read-only scene export for the Guardian QC stage 3 software renders.
-- Reads Place1.rbxl (read-only), spec_s3.json and audit_s3.json; writes scene_s3.json.
-- Never writes the place, never uploads.
-- Run from the repo root or devtools/:
--   lune run devtools/qcguardianv81/s3/export_s3_scene.luau

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Qc = require("./QcGuardS3")

local args = process.args
local function flag(name: string): string?
	for i, a in ipairs(args) do
		if a == name then
			return args[i + 1]
		end
	end
	return nil
end
local function isFile(path: string): boolean
	local ok, meta = pcall(function()
		return fs.metadata(path)
	end)
	return ok and meta ~= nil and (type(meta) ~= "table" or meta.exists ~= false)
end

local DEV = if isFile("devtools/qcguardianv81/s3/spec_s3.json") then "devtools/qcguardianv81/s3/"
	elseif isFile("qcguardianv81/s3/spec_s3.json") then "qcguardianv81/s3/"
	else "../devtools/qcguardianv81/s3/"
local PLACE = flag("--place") or (if isFile("Place1.rbxl") then "Place1.rbxl" else "../Place1.rbxl")
local OUT = flag("--out") or (DEV .. "scene_s3.json")
local spec = Qc.loadSpec(DEV .. "spec_s3.json")
local audit = serde.decode("json", fs.readFile(DEV .. "audit_s3.json"))
local game = roblox.deserializePlace(fs.readFile(PLACE)) -- read-only sanity check
local state = Qc.stateOf(game)

local function normOld(p: any): any
	return {
		name = p.name,
		x = p.x,
		y = p.y,
		z = p.z,
		sx = p.sx,
		sy = p.sy,
		sz = p.sz,
		rx = p.rx or 0,
		ry = p.ry or 0,
		rz = p.rz or 0,
		colour = p.colour,
		rgb = { tonumber(string.sub(p.colour, 2, 3), 16) or 0, tonumber(string.sub(p.colour, 4, 5), 16) or 0, tonumber(string.sub(p.colour, 6, 7), 16) or 0 },
		material = p.material,
		transparency = p.transparency,
		shape = p.shape or "Block",
	}
end

local function normNew(p: any): any
	return {
		name = p.name,
		x = p.pos[1],
		y = p.pos[2],
		z = p.pos[3],
		sx = p.size[1],
		sy = p.size[2],
		sz = p.size[3],
		rx = p.rot[1],
		ry = p.rot[2],
		rz = p.rot[3],
		colour = p.colour,
		rgb = p.rgb,
		material = p.material,
		transparency = p.transparency,
		shape = p.shape,
	}
end

local groups: { any } = {}
for i, g in ipairs(spec.guardians) do
	local old = audit.zones[i].oldNestParts
	local oldNorm: { any } = {}
	for _, p in ipairs(old) do
		table.insert(oldNorm, normOld(p))
	end
	local newNorm: { any } = {}
	for _, p in ipairs(g.newParts) do
		table.insert(newNorm, normNew(p))
	end
	table.insert(groups, {
		gid = g.gid,
		zone = g.zone,
		name = g.name,
		manhwa = g.manhwa,
		zoneName = g.zoneName,
		accent = g.accent,
		edge = g.edge,
		shape = g.shape,
		tell = g.tell,
		dusk = g.dusk,
		heightStuds = ({ g1 = 11.4601, g2 = 10.9144, g3 = 10.3687, g4 = 10.9144, g5 = 10.3687, g6 = 11.4601 })[g.gid] or 10.9,
		scale = ({ g1 = 2.1, g2 = 2.0, g3 = 1.9, g4 = 2.0, g5 = 1.9, g6 = 2.1 })[g.gid] or 2.0,
		nest = g.nest,
		pedestal = g.pedestal,
		gateZ = g.gateZ,
		beforeParts = oldNorm,
		afterParts = newNorm,
	})
end

local scene = {
	pass = "Guardian QC pass V81 stage 3",
	caption = "SOFTWARE RENDER - not Roblox Studio",
	placeState = state,
	phone = Qc.Phone,
	view = { width = 390, height = 844, fovDeg = 70, eyeAboveGround = 5.0 },
	groundY = 16.2,
	safeGround = 16.14,
	zones = groups,
	board = spec.summaryBoard,
	spawnB = spec.spawn.spawnB,
	audio = spec.audio,
}
fs.writeFile(OUT, serde.encode("json", scene, true))
print(string.format("[qcguardianv81/s3] scene wrote %s (place state %s)", OUT, state))
