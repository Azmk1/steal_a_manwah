# Polycut — R15 character triangle cut (report)

**Result:** 61 of 61 characters (55 units `p1-01`..`p6-10` + 6 guardians `g1`..`g6`) are at or under the 3,000-triangle budget, with the same part names, material names, colours, R15 sizes and welded joint seams.

| | Before | After | Saved |
|---|---:|---:|---:|
| 55 units | 750,628 | 163,774 | 586,854 (78.2%) |
| 6 guardians | 89,500 | 17,942 | 71,558 (80.0%) |
| **All 61** | **840,128** | **181,716** | **658,412 (78.4%)** |

Average unit: 13,648 → 2,978 tris. After range across all 61: 2,940–3,000 (median 2,982). Before numbers are the original counts in `blender/model_build_facts.json`.

Preview cards (BEFORE / AFTER, front + 3/4 + side, house reference-sheet style): `blender/polycut/previews/<id>_before_after.png` for the 8 worst units (`p4-09`, `p2-06`, `p1-02`, `p1-06`, `p2-05`, `p4-02`, `p3-01`, `p2-03`) and all 6 guardians (`g1`..`g6`), plus `previews/index.json`. The raw 336×420 views are not committed (regenerate with `run_previews.py`); the posed joint proof cards are in `previews/joints/` (rendered by `blender/polycut/joint_check.py`).

## Why the old attempt broke joints, and the fix

The previous pass decimated every part with no memory of the R15 joints and also deleted the cap spheres that sit inside elbows and knees. End rings shrank and rotated off-centre, so a bent elbow or knee showed a hole.

The fix is in `blender/polycut/seamlock.py`, applied after the rig and the rigid 1-bone weights are built:

1. **Lock the seam rings before any decimation.** For every R15 body part the vertex ring on each joint end plane (head/neck, waist, shoulders, elbows, wrists, hips, knees, ankles) is locked: any vertex within `SEAM_BAND = 0.035 × scale` studs of the part's top or bottom end plane, plus the shoulder side bands on `UpperTorso`. Welded `Acc_*` accessories are locked against the plane of their host part, so sleeves, cuffs, knee pads and coat hems cannot pull the seam with them. The polar rings of the joint cap spheres sit on those planes and are locked with them.
2. **Lock small shells and small flat boxes.** Any connected shell with ≤ 36 triangles (flat decal boxes, buttons, trim strips) is locked whole, because Collapse Decimate turns a 12-triangle flat box into a sliver. Compact flat one-segment boxes of 37–48 triangles (collar flaps, ribbon ties, pocket strips; bounding box ≤ 0.65 studs × scale, thinnest side ≤ 30% of the longest) are locked too; long coat and cape panels are not, so they are still decimated.
3. **Decimate only unlocked vertices.** Locked vertices are left out of the `pc_decimatable` vertex group, so the Collapse Decimate modifier (ratio from the budget solver, triangulate on) can only move vertices that are not on a seam. The armature modifier is never applied or touched.
4. **Re-assert the rigid binding.** After decimation each part gets its single bone weight 1.0 again, so skinning stays rigid to the correct R15 bone.
5. **Verify.** Every locked seam vertex is compared with its saved rest-pose world position (`missing` must be 0, tolerance 1e-4 × scale). All 61 builds report `seams_preserved: true`, `seam_missing: 0`, `max_move: 0.0`.

Locked in total across the 61 models: 28,726 seam vertices + 22,044 small-shell vertices = 47,474 of 122,532 vertices (38.7%) never moved.

## What was cut

Two flag-gated stages; both are off by default, so a plain `build_unit.py` / `build_guardian.py` run produces exactly the old full-detail model.

**Stage 1 — source primitive LOD** (`blender/unit_geom.py`, active only with `--polycut`):
- rounded boxes: bevel segments 2 → 1; thin flat boxes (min side < 0.14 studs) → 0 segments (12-tri plain box);
- spheres (ellipsoids): 18×10 → 8×6 (large, ≥ 0.45), 8×5 (0.12–0.45), 6×4 (0.07–0.12), 5×3 (< 0.07, e.g. eye highlights);
- cylinders: ≤ 10 sides; frustums: ≤ 10 sides (8 when narrow).
- Primitive positions, sizes, colours and material keys are not changed; normals stay smooth.

This alone takes 840,128 → 224,384 tris and already looks like the original (diagnostic LOD-only renders matched the originals).

**Stage 2 — seam-locked Collapse Decimate** (`polycut/seamlock.py`), per model, to reach ≤ 3,000:
- Ratio per part = `clamp(FLOOR, CAP, BASE + m × WEIGHT)`; the solver bisects `m` until the total lands under 2,955 (0.985 × budget), retrying with a tighter target if collapse is non-linear; it keeps the best attempt.
- Categories: **protected** = `Head`, `Acc_Head`, `Hand`, `Acc_Hand`, `Foot`, `Acc_Foot`; **body** = the main body parts; **acc** = other accessories; **root** = hidden `HumanoidRootPart`. `BASE = {protected 0.78, body 0.36, acc 0.22, root 0.30}`, `WEIGHT = {0.60, 0.30, 0.15, 0.10}`, hard floors `{0.54, 0.26, 0.16, 0.25}` and `MIN_TRIS = {128, 48, 28, 12}`; parts ≤ 48 tris are not decimated at all.
- Across the 61 models the final geometry is: protected (face, hair, hands, feet) 97,680 tris (53.8%), body 81,352 (44.8%), hidden root 2,684 (1.5%). Rounded shapes (sleeves, torsos, legs, shoes, hair caps, coats, shoulder pads) carry almost all of the decimation; flat detail shells and bands are locked.
- Biggest remaining parts after the cut: `Acc_Head` 37,768 (hair + glasses + face accessories), `Acc_UpperTorso` 21,652 (coats, collars), `Head` 19,608 (face), feet 26,640 combined, `Acc_LowerTorso` 6,262, hands 10,080 combined.

## Honest limits

- "Full detail" on faces, hair, hands and feet is relative to the 3,000-triangle budget: they keep the highest ratio in the solver, but they do take the Stage 1 source LOD (a sphere head/hair cap is 8×6 instead of 18×10) and, on the hardest models (`g4`, `p4-09`, `g6`, `p6-09`, `p2-06`, `p3-01`), the solver brings protected parts down to 64–79% of that LOD geometry. The preview cards for these models still read the same at reference-sheet size.
- Visible simplifications in the previews: **wrist cuffs** read as sharper 12-triangle bands instead of rounded rings (their shell spans ~1 stud, so it is not one of the locked compact boxes; locking it pushed `p4-09` and `g4` over budget); long hair highlight strips keep square ends; shoe soles and belt edges are sharper. Collar flaps, ribbon ties and pocket strips are locked and look clean in the final cards (this was fixed after the first preview pass showed torn collars).
- Not verified in Roblox: no Studio/runtime here. The joint proof is a Blender pose test on the built `.blend` rigs (`previews/joints/p4-09_posed_before_after.png`, `previews/joints/g4_posed_before_after.png`): arms lifted 60°, elbows bent 80°, knees 70–75°, head 15°. The before and after poses match with no gap at shoulders, elbows, waist, hips, knees or neck.
- No model is left alone or over budget: all 61 are ≤ 3,000. The tightest are `g6` (14,596 → 2,998), `p4-09` (17,084 → 2,992), `p2-06` (16,008 → 2,986) and `g4` (17,112 → 2,984). `g4` hair was checked in the rendered card (the earlier 0.62-floor run lost hair volume; the solver now keeps it at 0.64 and the hair shape matches).

## Ready to swap in

All 61 models are ready for the next publish chat: the 55 units and the 6 guardians all build with `--polycut --budget 3000` into `blender/polycut/out/lp/<id>/` (GLB + build.json with the full per-part and seam report); `out/` and `tmp/` are not committed. `Place1.rbxl`, the place scripts and asset ids are not touched. GLB export format is unchanged from the default build: 27 rigid part nodes per character, `COLOR_0` on every primitive, same material list. The only reservation to pass on is the sharper cuff bands noted above; if a cuff must stay rounded, allow ~60–120 extra triangles for that character.

## How to reproduce

```sh
# unit
cd blender && ./blender --background --factory-startup --python-exit-code 1 \
  --python build_unit.py -- --spec specs/p4-09.json --out polycut/out/lp --no-render --polycut --budget 3000
# guardian
./blender --background --factory-startup --python-exit-code 1 \
  --python guardians/build_guardian.py -- --spec guardians/specs/g4.json --out polycut/out/lp --no-render --polycut --budget 3000
# previews (before/after views + cards) for a list of ids
python3 blender/polycut/run_previews.py p4-09 p2-06 p1-02 p1-06 p2-05 p4-02 p3-01 p2-03 g1 g2 g3 g4 g5 g6
# standalone decimation of an existing .blend
./blender --background --factory-startup --python polycut/decimate_assets.py -- --blend <in.blend> --out <out.blend> --budget 3000
# posed joint proof (before/after bend) + side-by-side card
./blender --background --factory-startup --python polycut/joint_check.py -- \
  --blend polycut/out/lp/p4-09/p4-09.blend --out polycut/tmp/joints --stem p4-09_after --kind unit --height 5.0
python3 polycut/joint_check.py --combine before_posed.png after_posed.png card.png
```

## Per-model numbers

`Source LOD` = triangles after Stage 1 (before decimation). `Protected kept` = after/before triangles of the face, hair, hands and feet parts (Head, Acc_Head, Hand, Acc_Hand, Foot, Acc_Foot).

### Units (55)

| Model | Before (orig tris) | Source LOD tris | After tris | Saved | Protected parts kept |
|---|---:|---:|---:|---:|---:|
| `p1-01` | 12,700 | 3,408 | 2,986 | 76.5% | 100% |
| `p1-02` | 15,388 | 4,032 | 2,986 | 80.6% | 83% |
| `p1-03` | 13,032 | 3,432 | 2,982 | 77.1% | 100% |
| `p1-04` | 13,360 | 3,516 | 2,980 | 77.7% | 100% |
| `p1-05` | 12,440 | 3,276 | 2,948 | 76.3% | 100% |
| `p1-06` | 15,388 | 4,032 | 2,986 | 80.6% | 83% |
| `p1-07` | 14,216 | 3,780 | 2,976 | 79.1% | 93% |
| `p1-08` | 13,884 | 3,592 | 2,986 | 78.5% | 96% |
| `p1-09` | 14,208 | 3,492 | 2,996 | 78.9% | 100% |
| `p2-01` | 14,288 | 3,868 | 2,982 | 79.1% | 90% |
| `p2-02` | 12,044 | 3,312 | 2,982 | 75.2% | 100% |
| `p2-03` | 15,280 | 4,020 | 2,986 | 80.5% | 84% |
| `p2-04` | 14,028 | 3,736 | 2,962 | 78.9% | 90% |
| `p2-05` | 15,388 | 4,032 | 2,986 | 80.6% | 83% |
| `p2-06` | 16,008 | 4,220 | 2,986 | 81.3% | 77% |
| `p2-07` | 13,360 | 3,516 | 2,980 | 77.7% | 100% |
| `p2-08` | 13,036 | 3,552 | 2,988 | 77.1% | 100% |
| `p2-09` | 13,144 | 3,628 | 2,988 | 77.3% | 98% |
| `p3-01` | 15,376 | 4,156 | 2,984 | 80.6% | 79% |
| `p3-02` | 12,836 | 3,384 | 2,966 | 76.9% | 100% |
| `p3-03` | 13,268 | 3,528 | 2,968 | 77.6% | 95% |
| `p3-04` | 12,476 | 3,360 | 2,986 | 76.1% | 100% |
| `p3-05` | 12,340 | 3,336 | 2,962 | 76.0% | 100% |
| `p3-06` | 13,340 | 3,520 | 2,998 | 77.5% | 99% |
| `p3-07` | 13,140 | 3,724 | 2,962 | 77.5% | 86% |
| `p3-08` | 12,836 | 3,384 | 2,966 | 76.9% | 100% |
| `p3-09` | 13,896 | 3,940 | 2,964 | 78.7% | 79% |
| `p4-01` | 12,460 | 3,288 | 2,940 | 76.4% | 100% |
| `p4-02` | 15,388 | 4,032 | 2,986 | 80.6% | 83% |
| `p4-03` | 14,456 | 3,840 | 2,980 | 79.4% | 90% |
| `p4-04` | 13,208 | 3,460 | 2,982 | 77.4% | 100% |
| `p4-05` | 13,736 | 3,596 | 2,966 | 78.4% | 92% |
| `p4-06` | 14,396 | 3,848 | 2,976 | 79.3% | 90% |
| `p4-07` | 13,780 | 3,408 | 2,958 | 78.5% | 100% |
| `p4-08` | 12,828 | 3,504 | 2,972 | 76.8% | 100% |
| `p4-09` | 17,084 | 4,556 | 2,992 | 82.5% | 67% |
| `p5-01` | 14,424 | 3,756 | 2,986 | 79.3% | 94% |
| `p5-02` | 12,008 | 3,228 | 2,948 | 75.4% | 100% |
| `p5-03` | 14,504 | 3,908 | 2,984 | 79.4% | 82% |
| `p5-04` | 13,208 | 3,460 | 2,982 | 77.4% | 100% |
| `p5-05` | 13,360 | 3,516 | 2,980 | 77.7% | 100% |
| `p5-06` | 13,060 | 3,464 | 2,994 | 77.1% | 100% |
| `p5-07` | 13,696 | 3,660 | 3,000 | 78.1% | 91% |
| `p5-08` | 12,980 | 3,496 | 2,990 | 77.0% | 100% |
| `p5-09` | 12,828 | 3,504 | 2,972 | 76.8% | 100% |
| `p6-01` | 11,936 | 3,140 | 2,944 | 75.3% | 100% |
| `p6-02` | 13,144 | 3,628 | 2,988 | 77.3% | 98% |
| `p6-03` | 14,056 | 3,684 | 2,990 | 78.7% | 89% |
| `p6-04` | 13,960 | 3,708 | 2,998 | 78.5% | 90% |
| `p6-05` | 13,748 | 3,680 | 2,982 | 78.3% | 93% |
| `p6-06` | 12,704 | 3,324 | 2,950 | 76.8% | 100% |
| `p6-07` | 12,440 | 3,276 | 2,948 | 76.3% | 100% |
| `p6-08` | 12,836 | 3,352 | 2,990 | 76.7% | 100% |
| `p6-09` | 13,952 | 4,088 | 2,992 | 78.6% | 75% |
| `p6-10` | 13,748 | 3,680 | 2,982 | 78.3% | 93% |

### Guardians (6)

| Model | Before (orig tris) | Source LOD tris | After tris | Saved | Protected parts kept |
|---|---:|---:|---:|---:|---:|
| `g1` | 15,988 | 4,372 | 2,996 | 81.3% | 84% |
| `g2` | 14,820 | 3,948 | 2,986 | 79.9% | 92% |
| `g3` | 13,048 | 3,776 | 2,996 | 77.0% | 100% |
| `g4` | 17,112 | 4,508 | 2,984 | 82.6% | 64% |
| `g5` | 13,936 | 3,672 | 2,982 | 78.6% | 100% |
| `g6` | 14,596 | 4,248 | 2,998 | 79.5% | 69% |
