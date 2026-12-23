// Runtime check of the generated Unit_<modelAssetId>.lua ModuleScripts without Roblox Studio.
// Same Roblox API stub as tools/unitpipe/test/test_lua_rig.mjs, adapted for our units: clip names are
// idle / walk / run and the LeftHip C0/C1 check uses the rest values stored in the module itself.
// Usage: node blender/tools/test_lua_unit.mjs <path/to/luau> [unitId ...]   (default: all units in manifest.json)
import { readFileSync, writeFileSync, mkdtempSync, existsSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import { execFileSync } from 'node:child_process';

const HERE = dirname(fileURLToPath(import.meta.url));
const OUT = process.env.UNIT_LUA_DIR || join(HERE, '..', 'game', 'tools', 'unitpipe', 'out');
const luauBin = process.argv[2] || process.env.LUAU_BIN || 'luau';
const manifest = JSON.parse(readFileSync(join(OUT, 'manifest.json'), 'utf8')).units;
const wanted = process.argv.slice(3);
const unitIds = wanted.length ? wanted : Object.keys(manifest).sort();
if (!unitIds.length) { console.error('no units in manifest'); process.exit(1); }

const PRELUDE = `
-- Minimal Roblox API stub for running the generated unit ModuleScript under Luau CLI.
local function vec(x, y, z) return { X = x or 0, Y = y or 0, Z = z or 0 } end
Vector3 = { new = function(x, y, z) return vec(x, y, z) end }
CFrame = { new = function(x, y, z) return { X = x or 0, Y = y or 0, Z = z or 0 } end }
Enum = {
  HumanoidRigType = { R15 = "R15" },
  AnimationPriority = { Core = 1000, Idle = 0, Movement = 1, Action = 2, Action2 = 3, Action3 = 4, Action4 = 5 },
}
local function isA(self, cls)
  if self.ClassName == cls then return true end
  if cls == "BasePart" then return self.ClassName == "MeshPart" or self.ClassName == "Part" end
  if cls == "JointInstance" then return self.ClassName == "Motor6D" end
  return false
end
local function newInstance(className, parent)
  local inst = { ClassName = className, Name = className, _children = {}, _parent = nil }
  function inst.IsA(self, cls) return isA(self, cls) end
  function inst.GetChildren(self) local out = {} for i, c in ipairs(self._children) do out[i] = c end return out end
  function inst.GetDescendants(self)
    local out = {}
    local function walk(node) for _, c in ipairs(node._children) do table.insert(out, c) walk(c) end end
    walk(self)
    return out
  end
  function inst.PivotTo(self, cf) self._pivot = cf end
  function inst.Destroy(self) if self._parent then local list = self._parent._children for i, c in ipairs(list) do if c == self then table.remove(list, i) break end end end self._destroyed = true end
  function inst.LoadAnimation(self, anim)
    local track = { Animation = anim, Looped = false, Priority = 1000, IsPlaying = false }
    function track.Play(t) t.IsPlaying = true end
    function track.Stop(t) t.IsPlaying = false end
    return track
  end
  return inst
end
Instance = { new = newInstance }
local function setParent(inst, parent)
  if parent ~= nil then table.insert(parent._children, inst) end
  inst._parent = parent
end
-- proxy to capture .Parent writes
Instance.new = function(className)
  local inst = newInstance(className)
  return setmetatable(inst, {
    __index = function(t, k) local v = rawget(t, k) if v ~= nil then return v end if k == "Parent" then return rawget(t, "_parent") end return nil end,
    __newindex = function(t, k, v) if k == "Parent" then setParent(t, v) else rawset(t, k, v) end end,
  })
end
workspace = Instance.new("Model")
workspace.Name = "Workspace"
local fakeLoaded
local InsertService = { LoadAsset = function(self, assetId) return fakeLoaded end }
game = { GetService = function(self, name) if name == "InsertService" then return InsertService end error("unexpected service " .. name) end }
local R15 = { "HumanoidRootPart", "LowerTorso", "UpperTorso", "Head", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot" }
local function makeFakeModel(skipName)
  local container = Instance.new("Model")
  container.Name = "Package"
  local folder = Instance.new("Folder")
  folder.Parent = container
  for _, n in ipairs(R15) do
    if n ~= skipName then
      local p = Instance.new("MeshPart")
      p.Name = n
      p.Parent = folder
    end
  end
  return container
end
`;

const makeTests = (moduleSource, expC0, expC1) => `
local Unit = (function()
${moduleSource}
end)()

-- 1. successful spawn
fakeLoaded = makeFakeModel(nil)
local rig, humanoid, tracks = Unit.spawn(workspace, CFrame.new(1, 6, 2))
assert(rig.Parent == workspace, "rig not parented")
assert(rig.PrimaryPart and rig.PrimaryPart.Name == "HumanoidRootPart", "primary part")
assert(humanoid.RigType == "R15", "rig type")
local partCount, motorCount = 0, 0
for _, d in ipairs(rig:GetDescendants()) do
  if d:IsA("BasePart") then
    partCount += 1
    assert(d.Anchored == false, "part still anchored: " .. d.Name)
  end
  if d.ClassName == "Motor6D" then motorCount += 1 end
end
assert(partCount == 16, "expected 16 parts, got " .. partCount)
assert(motorCount == 15, "expected 15 Motor6D joints, got " .. motorCount)
local hip
for _, d in ipairs(rig:GetDescendants()) do if d.ClassName == "Motor6D" and d.Name == "LeftHip" then hip = d end end
assert(hip and hip.Part0.Name == "LowerTorso" and hip.Part1.Name == "LeftUpperLeg", "LeftHip parts")
assert(math.abs(hip.C0.X - (${expC0[0]})) < 1e-6 and math.abs(hip.C0.Y - (${expC0[1]})) < 1e-6 and math.abs(hip.C0.Z - (${expC0[2]})) < 1e-6, "C0 " .. hip.C0.X .. "," .. hip.C0.Y .. "," .. hip.C0.Z)
assert(math.abs(hip.C1.X - (${expC1[0]})) < 1e-6 and math.abs(hip.C1.Y - (${expC1[1]})) < 1e-6 and math.abs(hip.C1.Z - (${expC1[2]})) < 1e-6, "C1 " .. hip.C1.X .. "," .. hip.C1.Y .. "," .. hip.C1.Z)
assert(fakeLoaded._destroyed == true, "asset wrapper should be destroyed")
local trackNames = {}
for name, tr in pairs(tracks) do table.insert(trackNames, name .. "=" .. tr.Animation.AnimationId) end
table.sort(trackNames)
assert(#trackNames == 3, "expected 3 tracks, got " .. #trackNames)
Unit.play(tracks, "idle")
assert(tracks.idle.IsPlaying == true, "idle playing")
Unit.play(tracks, "walk")
assert(tracks.walk.IsPlaying == true and tracks.idle.IsPlaying == false, "clip switch")
print("PASS spawn parts=" .. partCount .. " motors=" .. motorCount .. " tracks=[" .. table.concat(trackNames, ", ") .. "]")

-- 2. missing part gives a clear error
fakeLoaded = makeFakeModel("RightHand")
local ok, err = pcall(function() return Unit.spawn(workspace) end)
assert(not ok and string.find(tostring(err), "missing parts: RightHand", 1, true), "expected missing-part error, got: " .. tostring(err))
print("PASS missing-part error")
`;

function restVec(src, partName, key) {
  const line = src.split('\n').find((l) => l.includes('name = "' + partName + '"'));
  const m = line.match(new RegExp(key + ' = \\{ ([^}]+) \\}'));
  return m[1].split(',').map((v) => Number(v.trim()));
}

let failed = 0;
for (const unitId of unitIds) {
  const entry = manifest[unitId];
  if (!entry) { console.error(`SKIP ${unitId}: not in manifest`); failed++; continue; }
  const moduleFile = join(OUT, `Unit_${entry.modelAssetId}.lua`);
  if (!existsSync(moduleFile)) { console.error(`FAIL ${unitId}: missing ${moduleFile}`); failed++; continue; }
  const moduleSource = readFileSync(moduleFile, 'utf8');
  const torsoC = restVec(moduleSource, 'LowerTorso', 'center');
  const legC = restVec(moduleSource, 'LeftUpperLeg', 'center');
  const pivot = restVec(moduleSource, 'LeftUpperLeg', 'pivot');
  const expC0 = pivot.map((v, i) => v - torsoC[i]);
  const expC1 = pivot.map((v, i) => v - legC[i]);
  const dir = mkdtempSync(join(tmpdir(), 'unitpipe-luau-'));
  const harness = join(dir, 'harness.luau');
  writeFileSync(harness, PRELUDE + makeTests(moduleSource, expC0, expC1));
  try {
    const out = execFileSync(luauBin, [harness], { encoding: 'utf8' });
    const first = out.trim().split('\n').find((l) => l.startsWith('PASS spawn')) || 'PASS';
    const okIds = first.includes(`idle=rbxassetid://${entry.animations.idle}`) && first.includes(`walk=rbxassetid://${entry.animations.walk}`) && first.includes(`run=rbxassetid://${entry.animations.run}`);
    if (!okIds) throw new Error('track ids mismatch: ' + first);
    console.log(`PASS ${unitId} model=${entry.modelAssetId} ${first.replace('PASS spawn ', '')}`);
  } catch (err) {
    failed++;
    console.error(`FAIL ${unitId}:`, err.stdout?.toString() ?? '', err.stderr?.toString() ?? err.message);
  }
}
console.log(`LUA_UNIT_TESTS units=${unitIds.length} failed=${failed}`);
process.exit(failed ? 1 : 0);
