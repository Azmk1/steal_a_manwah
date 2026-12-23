# unitpipe — characters + animations into Roblox with Open Cloud only (no Studio)

`unitpipe` uploads a Blender-built character and its clips to Roblox with the Open Cloud Assets API, and
gives you a server-only Lua ModuleScript that builds the R15 rig (MeshParts + 15 Motor6D joints + Humanoid)
and plays the animations inside the game. It runs from Node 18+ on any machine (PC or cloud chat), needs
only `ROBLOX_API_KEY` (and optionally `ROBLOX_UNIVERSE_ID`), and uses no Roblox Studio and no npm packages.

## Fresh chat quick start

```bash
node tools/unitpipe/import_unit.mjs --glb <unit.glb> --clips <unit.clips.json> --name <unit_name>
```

That is the whole import for one unit: it builds the `.rbxmx` animations, uploads the GLB as a `Model` asset
and each clip as an `Animation` asset, and writes the ids + Lua ModuleScript into `tools/unitpipe/out/`.
Add `--dry-run` to build files only (no uploads), `--model-id <id>` to reuse an uploaded model and re-upload
only the animations, `--only-clips walk,run` to skip clips, `--groupId <id>` / `--userId <id>` to skip the
universe lookup. A missing scope prints the exact 401/403 body and the scope to add.

## Files

| Path | Purpose |
| --- | --- |
| `import_unit.mjs` | Main pipe. GLB + clips JSON in, asset ids + Lua ModuleScript out. |
| `anim_to_rbxmx.mjs` | Converts clip JSON (bone, time, position, rotation) into a Roblox `KeyframeSequence` `.rbxmx`. |
| `probe_upload.mjs` | The real HTTP probes used to find out what the API accepts (writes `out/probe-log.json`). |
| `lib/r15_rig.mjs` | The canonical 16-part R15 rig (15 body parts + `HumanoidRootPart`): hierarchy, joint names, rest centers, joint pivots. |
| `lib/math3d.mjs`, `lib/unit_lua.mjs` | Math helpers and the Lua ModuleScript / manifest generator. |
| `test/make_test_unit.mjs` | Builds the stand-in test character: `test/test_unit/test_unit.glb` + `test_unit.clips.json` (idle 1.000 s, walk 0.933 s, run 0.600 s at 30 fps). |
| `test/test_pose.mjs` | Numeric check that converted poses are correct joint deltas (also writes the test `.rbxmx` files). |
| `test/test_lua_rig.mjs` | Runs a generated `Unit_<id>.lua` under the Luau CLI with a small Roblox API stub (needs a `luau` binary: `LUAU_BIN=...` or first argument). |
| `out/example.json` | Example of the importer output shape for the test unit (asset ids are real test ids). |
| `examples/Unit_97788675523379.lua`, `examples/UnitManifest.lua` | Generated Lua for the test unit, as examples. |
| `out/` (working files) | `<modelAssetId>.json`, `Unit_<modelAssetId>.lua`, `manifest.json`, `UnitManifest.lua`, `rbxmx/<unit>/*.rbxmx`. |

`test/test_unit/` (the stand-in GLB + clips + rbxmx) is generated, not committed. No binaries are stored in
the repo. Never put `.env`, keys, or the API key into any file here.

## Proven API facts (real calls; full log from the probe run is written to `out/probe-log.json`)

All calls: `POST https://apis.roblox.com/assets/v1/assets`, header `x-api-key: $ROBLOX_API_KEY`,
`multipart/form-data` with two fields:

- `request` (JSON text): `{ "assetType": "...", "displayName": "...", "description": "...", "creationContext": { "creator": { "groupId": "5809182" } } }`
- `fileContent` (file): the bytes plus their content type.

The response is an operation (`{ "path": "operations/<id>" }`). Poll `GET /assets/v1/operations/<id>` until
`done: true`; the finished `response` holds `assetId`, `revisionId`, `moderationResult.moderationState`.

The game universe belongs to group `5809182` ("Divine Elements"), so assets are created with
`groupId: "5809182"`. `import_unit.mjs` reads this from `GET /cloud/v2/universes/$ROBLOX_UNIVERSE_ID` when
you do not pass `--groupId`/`--userId`. Use `--groupId <id>` for other group-owned universes.

| What | assetType | File + content type | Result |
| --- | --- | --- | --- |
| Character mesh from GLB | `Model` | `.glb`, `model/gltf-binary` | **WORKS.** Asset `97788675523379` — Model, Approved, Active. Imported as a Model package of MeshParts. |
| Animation from KeyframeSequence | `Animation` | `.rbxmx`, `model/x-rbxm` | **WORKS.** Assets `76869327633728` (idle), `129612570476154` (walk), `114295123976142` (run) — Animation, Approved, Active. |
| Animation with the MIME the docs print for `.rbxmx` | `Animation` | `.rbxmx`, `model/x-rbxmx` | **FAILS, 400**: `{"code": "INVALID_ARGUMENT", "message": "Creating Animation from a model/x-rbxmx file is not supported yet."}` Use `model/x-rbxm`. |
| Mesh asset from GLB | `Mesh` | `.glb`, `model/gltf-binary` | API accepts it (asset `128119079188008`, AssetTypeId 4 = Mesh, Approved) even though docs say Mesh takes only Roblox mesh data. Contents not verified; **do not use this path**. |
| Mesh asset from GLB with the documented Mesh content type | `Mesh` | `.glb`, `model/x-file-mesh-data` | **FAILS** at operation end: `{"code":"InvalidArgument","message":"Asset content is invalid."}` |

Notes:
- FBX: documented for Model (`model/fbx`) but not tested (the phone path uses GLB). Animations are never
  uploaded as FBX; Roblox has no API for that. FBX animation must be converted to KeyframeSequence first
  (this repo does it from JSON).
- Per-call limits from the docs: 1 asset per call, 20 MB per file (staff post says 30 MB; stay under 20 MB).
- Observed upload time: ~7 s for the 27 KB GLB model, ~8 s per 200–340 KB animation.
- `GET /assets/v1/assets/<id>` works and returns the asset metadata.
- Asset download (`asset-delivery-api` and public `assetdelivery`) is **not** allowed for this key:
  `403 {"errors":[{"code":0,"message":"Scope not authorized."}]}` (Open Cloud key) and
  `403 {"errors":[{"code":1,"message":"User is not authorized to access Asset."}]}` (public). So this pipe
  cannot download its own uploads to inspect them. Add the asset read/delivery scope if you want that.

## Hard limits you hit

1. **No in-engine verification from a cloud chat.** Uploads are accepted and approved by the API, and the
   generated Lua passes a Luau run with stubbed Roblox services (`test/test_lua_rig.mjs`: 16 parts,
   15 Motor6Ds, 3 tracks, correct joint offsets, clear error on a missing part). Playback in a live Roblox
   server is the one check left — do it on the first character in game.
2. **The GLB import is verified by the API, not inspected.** This key cannot download the uploaded Model.
   It is not confirmed which MeshPart names Roblox creates from the GLB nodes (node names are kept in the
   usual 3D Importer, which is the assumption here). The Lua part finder accepts exact names and names with
   a `_`/digit suffix, and if a name is missing it errors with the list of parts the asset really has. If the
   importer merges everything into one MeshPart, that error will say so; the fix is one GLB object per R15 part.
3. **Rig is built in Lua, not by Roblox.** The uploaded Model is only mesh data. `Unit_<id>.lua` normalizes
   each imported part to the rig's rest size/center, reparents the MeshParts into a clean Model, adds a
   Humanoid and 15 Motor6Ds at the R15 joint pivots (`Root, Waist, Neck, LeftShoulder, LeftElbow,
   LeftWrist, RightShoulder, RightElbow, RightWrist, LeftHip, LeftKnee, LeftAnkle, RightHip, RightKnee,
   RightAnkle`). Roblox's automatic R15 avatar / default Animate script is not involved. Your NPC code plays
   the clips.
4. **KeyframeSequence files made outside Studio.** Roblox docs warn that externally built `.rbxm/.rbxmx`
   "might not upload or function". They upload and are approved here. The file follows the Studio-serialized
   layout (root `KeyframeSequence` → `Keyframe` → nested `Pose` items named by R15 part, `CFrame` = joint
   delta). If a clip loads but does not animate in game, check this first.
5. **The loader must get into the place once.** Open Cloud has no "add a script to a place" endpoint other
   than publishing a place version (`POST /universes/v1/{universeId}/places/{placeId}/versions`, needs place
   write scope; not tested here because `Place1.rbxl` belongs to another chat right now). After that one-time
   publish of the loader + `Unit_*.lua` modules, all later units are only asset uploads + manifest data.
6. **`InsertService:LoadAsset` needs matching ownership.** The Model asset is owned by group `5809182`.
   The place that loads it must belong to that group (it does). A user-owned key would need `--userId` instead.
7. **Moderation.** Every asset came back `Approved`, but assets can be moderated later; keep the GLB/clips
   on disk so any rejected asset can be re-uploaded with the same command.

## Clips JSON contract (what Blender must export)

```json
{
  "fps": 30,
  "rest": {
    "LeftUpperLeg": { "position": [-0.5, 1.6, 0], "rotation": [0, 0, 0, 1], "pivot": [-0.5, 2.2, 0],
                      "size": [0.9, 1.2, 0.9], "parent": "LowerTorso", "joint": "LeftHip" }
  },
  "clips": [
    { "name": "walk", "loop": true, "priority": "Movement", "duration": 0.933,
      "keyframes": [ { "bone": "LeftUpperLeg", "time": 0.0, "position": [x, y, z], "rotation": [x, y, z, w] } ] }
  ]
}
```

- `rest` is required for every part; fields other than `position`/`rotation` are optional and fall back to
  the canonical R15 rig in `lib/r15_rig.mjs`. Use `pivot` for the joint position (Blender bone head in
  armature space) and `size`/`center`/`parent`/`joint` when a character's proportions differ from the stand-in.
- Keyframes: `bone` = R15 part name; `position`/`rotation` = armature-space transform of the bone (Blender
  `pose_bone.matrix` after converting Z-up → Y-up), in studs (1 m = 1 stud), quaternion `[x, y, z, w]`.
  `time` in seconds. Missing bones hold their rest transform; missing times are interpolated (linear
  position, slerp rotation).
- Part names (15 + root): `HumanoidRootPart, LowerTorso, UpperTorso, Head, LeftUpperArm, LeftLowerArm,
  LeftHand, RightUpperArm, RightLowerArm, RightHand, LeftUpperLeg, LeftLowerLeg, LeftFoot, RightUpperLeg,
  RightLowerLeg, RightFoot`. Character faces −Z, Y up, left limbs at −X.
- Clip `name` = the clip name used later in `Unit.play(tracks, "<name>")` (e.g. `idle`, `walk`, `run`).
- `priority`: `Core` (1000), `Idle` (0), `Movement` (1), `Action` (2)... `loop` is stored on the KeyframeSequence.

## Steps: Blender character → walking unit in the game

1. **On the PC (Blender, headless):** build the character with one mesh object per R15 part, named exactly
   as above, export `units/<name>/<name>.glb` (vertex colors or textures, Y-up, 1 m = 1 stud) and
   `<name>.clips.json` with the idle/walk/run keyframes and the rig `rest` block. (Stand-in for testing:
   `node tools/unitpipe/test/make_test_unit.mjs`.)
2. **Get both files to a machine that can run Node with the secrets** (a cloud chat workspace that has
   `ROBLOX_API_KEY` / `ROBLOX_UNIVERSE_ID`, or Azm's PC). Never commit keys or `.env`.
3. **Run the importer** (one line, see top). It writes:
   - `tools/unitpipe/out/<modelAssetId>.json` — model id, animation ids (with length/loop/priority), rig table;
   - `tools/unitpipe/out/Unit_<modelAssetId>.lua` — the ModuleScript: `Unit.spawn(parent, cframe)` returns
     `rig, humanoid, tracks`; `Unit.play(tracks, "walk")` switches clips;
   - `tools/unitpipe/out/manifest.json` and `tools/unitpipe/out/UnitManifest.lua` — all units imported so far.
4. **In the game (server Script, once per loader set):**
   ```lua
   local UnitManifest = require(ServerStorage.UnitManifest)
   local Unit = require(ServerStorage["Unit_" .. UnitManifest.hero.modelAssetId])
   local npc, humanoid, tracks = Unit.spawn(workspace, CFrame.new(10, 6, 0))
   Unit.play(tracks, "idle")
   -- NPC movement: humanoid:MoveTo(...) and Unit.play(tracks, "walk") / "run"
   ```
   The files from `out/` (`Unit_*.lua`, `UnitManifest.lua`) must be inside the place (as ModuleScripts in
   `ServerStorage`). That is the only part this pipe cannot do by itself, and it is done only when the set
   of units changes.

### What is automated vs. what needs a person

| Step | Automated |
| --- | --- |
| Blender character + animation export | PC script (already built by Azm) |
| GLB → Model asset upload, clips → Animation asset upload, rig Lua, manifest | `node tools/unitpipe/import_unit.mjs` (no Studio) |
| Putting `Unit_*.lua` + `UnitManifest.lua` into the place | one place publish (person, or the chat that publishes the place) |
| Spawning NPCs, movement AI, clip switching | game server script (uses `Unit.spawn` / `Unit.play`) |
| Visual check that the rig walks correctly in game | person, once per first character |

## Shortest reliable path to all 55 characters

1. On the PC, make Blender write, for each of the 55 cards, `units/<id>/<id>.glb` and `units/<id>/<id>.clips.json`
   (idle/walk/run; the clip JSON contract above). Then `git add`/copy `units/` into the cloud project (or run the
   importer on the PC with the same env vars).
2. Loop the importer over the folder (≈ 30 s per unit sequentially, ~28 min for 55; run 3–4 in parallel to cut
   that), keeping one `--name <id>` per card:
   ```bash
   for d in units/*/; do id=$(basename "$d"); node tools/unitpipe/import_unit.mjs --glb "$d$id.glb" --clips "$d$id.clips.json" --name "$id" || echo "FAILED $id"; done
   ```
   `manifest.json` / `UnitManifest.lua` accumulate all 55 units (55 models + 165 animation assets).
3. Put the generated `UnitManifest.lua` and the 55 `Unit_<modelAssetId>.lua` modules into the place once
   (single place publish), then let the server spawner read `UnitManifest` and call `Unit.spawn` / `Unit.play`
   for each unit. No Studio and no per-unit publish after that.

## Test run (no secrets needed)

```
node tools/unitpipe/test/make_test_unit.mjs     # writes test/test_unit/test_unit.glb + test_unit.clips.json
node tools/unitpipe/test/test_pose.mjs          # ALL POSE CHECKS PASSED
LUAU_BIN=<path to luau> node tools/unitpipe/test/test_lua_rig.mjs "$LUAU_BIN" tools/unitpipe/examples/Unit_97788675523379.lua
```

Full test import with real uploads (needs `ROBLOX_API_KEY`):

```
node tools/unitpipe/import_unit.mjs --glb tools/unitpipe/test/test_unit/test_unit.glb --clips tools/unitpipe/test/test_unit/test_unit.clips.json --name test_unit
LUAU_BIN=<path to luau> node tools/unitpipe/test/test_lua_rig.mjs
```

Results of the original run (2026-12-23, group `5809182`, universe `10792638528`):

- Model `97788675523379` (`Unit test_unit`, stand-in humanoid GLB) — Approved / Active
- Animations: idle `76869327633728` (1.000 s), walk `129612570476154` (0.933 s), run `114295123976142` (0.600 s) — all Approved / Active
- Superseded probe assets from the first pass (old pose bug, not referenced anywhere): Model `111285764709560`,
  Mesh-from-GLB `128119079188008`, animations `124416388884307`, `107646723548446`, `73914259310244`, `74333657937821`.

## Standard R15 mode (`--r15`)

```bash
node tools/unitpipe/import_unit.mjs --r15 --groupId 5809182 --glb blender/units/p1-01/p1-01.glb \
  --clips blender/units/p1-01/p1-01.clips.json --name p1-01 --out blender/out/r15_units --kind unit --scale 1
node tools/unitpipe/import_unit.mjs --r15 --groupId 5809182 --glb blender/guardians/out/g1/g1.glb \
  --clips blender/guardians/out/g1/g1.clips.json --name g1 --out blender/out/r15_guardians --kind guardian --scale 1.4
```

`--r15` uploads the GLB as one `Model` (standard Roblox R15 rig: 16 R15 body parts + `Acc_*` accessories) and
writes `Unit_<modelAssetId>.lua` / `Guardian_<modelAssetId>.lua` with:

- `Humanoid.RigType = R15`, `HipHeight = 2.1924 * scale`, `Animator` with the **official Roblox R15 clips**
  `idle 507766666`, `walk 507777826`, `run 507767714` (nothing is uploaded as an `Animation`),
- 16 standard R15 parts at the standard sizes/centres, 15 `Motor6D` joints (`Root`, `Waist`, `Neck`,
  `LeftShoulder`, ..., `RightAnkle`) with Roblox's canonical C0/C1 from `lib/r15_rig.mjs`, `Acc_*` accessories
  welded to their host part,
- `spawn(parent, cframe)` (cframe = HumanoidRootPart centre) and `play(tracks, clip, speedScale?)`.

The clips JSON must carry the standard R15 rest table, the 15 joints and the accessory list (written by
`blender/build_unit.py` / `blender/guardians/build_guardian.py`); the importer rejects sizes, centres or
C0/C1 values that are not standard R15. `--model-id <id>` re-writes the Lua module for an already uploaded
model without uploading again. `node tools/unitpipe/check_r15.mjs` statically checks all 61 R15 modules and
GLBs (part names, joints, sizes, height, fallback). `lib/unit_lua.mjs` also exports `buildR15Module`.
