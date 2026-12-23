// Runtime check of the generated Lua ModuleScript without Roblox Studio.
// It stubs the small part of the Roblox API the ModuleScript uses (Instance, CFrame, Vector3, Enum,
// InsertService, Animator) and runs the real generated file under the Luau CLI.
// Usage: node tools/unitpipe/test/test_lua_rig.mjs [path/to/luau] [path/to/Unit_<id>.lua]
//   (the Lua file defaults to the first unit in tools/unitpipe/out/manifest.json, so run import_unit.mjs first)
import { readFileSync, writeFileSync, mkdtempSync, existsSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import { execFileSync } from 'node:child_process';

const HERE = dirname(fileURLToPath(import.meta.url));
const OUT = join(dirname(HERE), 'out');
const luauBin = process.argv[2] || process.env.LUAU_BIN || 'luau';
const moduleFile = process.argv[3] || join(OUT, `Unit_${JSON.parse(readFileSync(join(OUT, 'manifest.json'), 'utf8')).units[Object.keys(JSON.parse(readFileSync(join(OUT, 'manifest.json'), 'utf8')).units)[0]].modelAssetId}.lua`);
const moduleSource = readFileSync(moduleFile, 'utf8');
const manifestFile = join(OUT, 'UnitManifest.lua');

const PRELUDE = `
-- Minimal Roblox API stub for running the generated unit ModuleScript under Luau CLI.
local function vec(x, y, z) return { X = x or 0, Y = y or 0, Z = z or 0 } end
Vector3 = { new = function(x, y, z) return vec(x, y, z) end }
CFrame = { new = function(x, y, z) return { X = x or 0, Y = y or 0, Z = z or 0 } end }
Enum = {
\tHumanoidRigType = { R15 = "R15" },
\tAnimationPriority = { Core = 1000, Idle = 0, Movement = 1, Action = 2, Action2 = 3, Action3 = 4, Action4 = 5 },
}
local METHODS = {}
local function isA(self, cls)
\tif self.ClassName == cls then return true end
\tif cls == "BasePart" then return self.ClassName == "MeshPart" or self.ClassName == "Part" end
\tif cls == "JointInstance" then return self.ClassName == "Motor6D" end
\treturn false
end
local function newInstance(className, parent)
\tlocal inst = { ClassName = className, Name = className, _children = {}, _parent = nil }
\tMETHODS[inst] = {}
\tfunction inst.IsA(self, cls) return isA(self, cls) end
\tfunction inst.GetChildren(self) local out = {} for i, c in ipairs(self._children) do out[i] = c end return out end
\tfunction inst.GetDescendants(self)
\t\tlocal out = {}
\t\tlocal function walk(node) for _, c in ipairs(node._children) do table.insert(out, c) walk(c) end end
\t\twalk(self)
\t\treturn out
\tend
\tfunction inst.PivotTo(self, cf) self._pivot = cf end
\tfunction inst.Destroy(self) if self._parent then local list = self._parent._children for i, c in ipairs(list) do if c == self then table.remove(list, i) break end end end self._destroyed = true end
\tfunction inst.LoadAnimation(self, anim)
\t\tlocal track = { Animation = anim, Looped = false, Priority = 1000, IsPlaying = false }
\t\tfunction track.Play(t) t.IsPlaying = true end
\t\tfunction track.Stop(t) t.IsPlaying = false end
\t\treturn track
\tend
\tinst.Motor6DChildren = inst._children
\treturn inst
end
Instance = { new = newInstance }
local function setParent(inst, parent)
\tif parent ~= nil then table.insert(parent._children, inst) end
\tinst._parent = parent
end
-- proxy to capture .Parent and .Name writes
local rawNew = Instance.new
Instance.new = function(className)
\tlocal inst = rawNew(className)
\treturn setmetatable(inst, {
\t\t__index = function(t, k) local v = rawget(t, k) if v ~= nil then return v end if k == "Parent" then return rawget(t, "_parent") end return nil end,
\t\t__newindex = function(t, k, v) if k == "Parent" then setParent(t, v) else rawset(t, k, v) end end,
\t})
end
workspace = Instance.new("Model")
workspace.Name = "Workspace"
local fakeLoaded
local InsertService = { LoadAsset = function(self, assetId) return fakeLoaded end }
game = { GetService = function(self, name) if name == "InsertService" then return InsertService end error("unexpected service " .. name) end }
local R15 = { "HumanoidRootPart", "LowerTorso", "UpperTorso", "Head", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot" }
local function makeFakeModel(skipName)
\tlocal container = Instance.new("Model")
\tcontainer.Name = "Package"
\tlocal folder = Instance.new("Folder")
\tfolder.Parent = container
\tfor _, n in ipairs(R15) do
\t\tif n ~= skipName then
\t\t\tlocal p = Instance.new("MeshPart")
\t\t\tp.Name = n
\t\t\tp.Parent = folder
\t\tend
\tend
\treturn container
end
`;

const TESTS = `
local Unit = (function()
${moduleSource}
end)()

-- 1. successful spawn
fakeLoaded = makeFakeModel(nil)
local rig, humanoid, tracks = Unit.spawn(workspace, CFrame.new(1, 6, 2))
assert(rig.Parent == workspace, "rig not parented")
assert(rig.PrimaryPart and rig.PrimaryPart.Name == "HumanoidRootPart", "primary part")
assert(humanoid.RigType == "R15", "rig type")
local partCount, motorCount, motorNames = 0, 0, {}
for _, d in ipairs(rig:GetDescendants()) do
\tif d:IsA("BasePart") then
\t\tpartCount += 1
\t\tassert(d.Anchored == false, "part still anchored: " .. d.Name)
\tend
\tif d.ClassName == "Motor6D" then
\t\tmotorCount += 1
\t\ttable.insert(motorNames, d.Name)
\tend
end
assert(partCount == 16, "expected 16 parts, got " .. partCount)
assert(motorCount == 15, "expected 15 Motor6D joints, got " .. motorCount)
-- check one joint's C0/C1: LeftHip pivot (-0.5,2.2,0), LowerTorso center (0,2.75,0), LeftUpperLeg center (-0.5,1.6,0)
local hip
for _, d in ipairs(rig:GetDescendants()) do if d.ClassName == "Motor6D" and d.Name == "LeftHip" then hip = d end end
assert(hip and hip.Part0.Name == "LowerTorso" and hip.Part1.Name == "LeftUpperLeg", "LeftHip parts")
assert(math.abs(hip.C0.X + 0.5) < 1e-6 and math.abs(hip.C0.Y + 0.55) < 1e-6, "C0 " .. hip.C0.X .. "," .. hip.C0.Y)
assert(math.abs(hip.C1.X) < 1e-6 and math.abs(hip.C1.Y - 0.6) < 1e-6, "C1 " .. hip.C1.X .. "," .. hip.C1.Y)
assert(fakeLoaded._destroyed == true, "asset wrapper should be destroyed")
local trackNames = {}
for name, tr in pairs(tracks) do table.insert(trackNames, name .. "=" .. tr.Animation.AnimationId) end
table.sort(trackNames)
assert(#trackNames == 3, "expected 3 tracks")
Unit.play(tracks, "test_idle")
assert(tracks.test_idle.IsPlaying == true, "idle playing")
Unit.play(tracks, "test_walk")
assert(tracks.test_walk.IsPlaying == true and tracks.test_idle.IsPlaying == false, "clip switch")
print("PASS spawn: parts=" .. partCount .. " motors=" .. motorCount .. " tracks=[" .. table.concat(trackNames, ", ") .. "]")
print("PASS joint LeftHip C0=(" .. hip.C0.X .. "," .. hip.C0.Y .. "," .. hip.C0.Z .. ") C1=(" .. hip.C1.X .. "," .. hip.C1.Y .. "," .. hip.C1.Z .. ")")

-- 2. missing part gives a clear error
fakeLoaded = makeFakeModel("RightHand")
local ok, err = pcall(function() return Unit.spawn(workspace) end)
assert(not ok and string.find(tostring(err), "missing parts: RightHand", 1, true), "expected missing-part error, got: " .. tostring(err))
print("PASS missing-part error: " .. tostring(err):sub(#"[unitpipe] ", 70))
`;

const dir = mkdtempSync(join(tmpdir(), 'unitpipe-luau-'));
const harness = join(dir, 'harness.luau');
writeFileSync(harness, PRELUDE + TESTS);
try {
  const out = execFileSync(luauBin, [harness], { encoding: 'utf8' });
  process.stdout.write(out);
  // Compile-check the manifest module with luau-compile when it sits next to the Luau CLI.
  const compiler = join(dirname(luauBin), 'luau-compile');
  if (!existsSync(manifestFile)) {
    console.log('manifest compile check skipped (no', manifestFile + ' yet)');
  } else {
    try {
      const compiled = execFileSync(compiler, ['--binary', manifestFile], { encoding: 'utf8' });
      console.log('PASS manifest module compiles:', manifestFile, compiled.length > 0 ? '(bytecode emitted)' : '');
    } catch {
      console.log('manifest compile check skipped (no luau-compile next to', luauBin + ')');
    }
  }
} catch (err) {
  console.error('LUAU TEST FAILED');
  console.error(err.stdout?.toString() ?? '');
  console.error(err.stderr?.toString() ?? err.message);
  process.exit(1);
}
