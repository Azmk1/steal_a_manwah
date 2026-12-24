# Zone detail pass — 0.43.0 (Roblox v43)

Owner brief: each of the six zones is a lane with props, and they read the same. This pass gives
each lane a clear identity a player can name while running through it: one landmark silhouette
(the 0.32.0 upload, unchanged), three repeat props placed along the lane edges, a ground motif,
wall panels on the canyon faces, one zone light and two Neon accent lines along the road edges.
The layout, lane widths, gate positions, z heights, economy numbers, timings, rigs, guardian
silhouettes (except the g5 tower fix) and HUD look are unchanged. No new models, no paid items,
and the experience is not made public.

Real manhwa titles stay plain text only. The six zone signs carry the featured title as plain
text (unchanged). The two new notice boards show plain zone text (`PRINT HOUSE`, `FINALE SPIRE`)
on the existing blank `Panel`. No cover art, logos or character likeness are added.

## Budget and rules

- **Parts budget: 280 parts per zone.** A zone count is the rendered parts of that lane: the
  existing `ZoneDeco_pN` decor, the six 0.32.0 zone art models (11-part sign + 8-part bin +
  12-part bench + 6-part planter = 37 parts), the zone landmark, the new repeat prop models,
  the new treatment parts and the one zone light part. Before this pass the largest zone was
  p5 at 204 parts. Every zone stays under 280 parts; the new detail is 56 to 78 parts per zone.
- **Reuse first.** All repeat props are existing uploaded models from `zoneprops/` (bin, bench,
  planter, `market_crate_stack`, `market_sandwich_board`) and `propkit/` (`lamp_post`). No new
  asset is uploaded. Models keep their own triangle budgets (street props under 900 triangles,
  sign 1,084, crate stack 528, sandwich board 396, lamp post 1,404; landmarks 3,748 to 8,128).
- **Cheap on a weak phone.** Per zone: 6 repeat props, 9 to 12 flat treatment parts and 1 light.
  Treatment parts are anchored, non-colliding, no shadow, no query, no touch. Materials are only
  `SmoothPlastic` and `Neon` (accent lines and the p6 ground runes).
- **SLOW MODE** hides every small decorative zone prop at any distance: the 18 old bin / bench /
  planter anchors and all 36 new repeat props (54 keys, `ZoneDetailCatalog.SlowModeHide`), and
  marks the anchors with `SlowHide = true`. Landmarks, zone signs, ground/wall treatment and the
  zone light stay. The existing distance hiding still applies to landmarks and signs.
- **Clearance.** Every repeat prop stays at least 1 stud outside the road band
  (x = -200.5..-166.5), at least 2 studs from the guardian nest and buried pack, and inside the
  lane z range. Treatment parts are flat (0.05 to 0.08 studs thick) and non-colliding, so they
  never block a player, a guardian or a unit.

## What each zone became

| Zone | Identity a player can name | Landmark silhouette | Three repeat props (2 each) | Ground treatment | Wall treatment | Light colour | Accent line | Parts count |
| --- | --- | --- | --- | --- | --- | --- | --- | ---: |
| p1 Newsstand Alley | **Awning Street**: warm orange and sunny yellow newspaper market | `p1` Newsstand Kiosk Tower (12 parts) | newspaper crate stack, orange street bin, sunny planter | 2 sunny yellow side runners (3.0 x 120) + 3 orange cross bands across the road | 4 wall panels, orange/yellow alternating (`#FF8A2B`, `#FFD24A`) | warm orange `#FF8A2B` | orange `#FF8A2B` Neon lines at both road edges | **219** (old 163 + 56) |
| p2 Bookstore Row | **Crosswalk Hall**: cyan and white school street with reading benches | `p2` Lookism High School Gate (12 parts) | cyan reading bench, bookshop planter, crate stack | 5 white crosswalk stripes at the entry + cyan center runner | 4 wall panels, white/cyan alternating (`#F2F7FF`, `#00D4FF`) | cyan `#00D4FF` | cyan `#00D4FF` Neon lines | **219** (old 154 + 65) |
| p3 Print House | **Print Floor**: lime and coral ink plate floor with notice boards | `p3` Wind Breaker Courier Sign (11 parts) | paper ream crate stack, print notice board (`PRINT HOUSE`), lime street bin | 4 lime/coral 6 x 6 registration plates + lime center runner | 4 wall panels, coral/lime alternating (`#FF6A3D`, `#C8F53A`) | lime `#C8F53A` | lime `#C8F53A` Neon lines | **247** (old 187 + 60) |
| p4 Webtoon Studio | **Carpet Gallery**: violet carpet runner with gold borders and gallery lamps | `p4` Noblesse Dark Fountain (15 parts) | violet studio lamp post, violet gallery bench, gold-rim planter | violet center carpet (7 x 140) + 2 gold border strips | 4 wall panels, violet/gold alternating (`#5B33D6`, `#E8C15A`), 10 studs tall | indigo violet `#5B33D6` | violet `#5B33D6` Neon lines | **244** (old 166 + 78) |
| p5 Archive Tower | **Flagstone Terraces**: teal and dark stone inlay with garden planters and benches | `p5` Tower of God Tower Base (9 parts) | teal terrace planter, teal stone bench, teal archive bin | 5 alternating dark/teal flagstone tiles (9 x 12) along the center | 4 wall panels, dark stone/teal alternating (`#24213A`, `#14C7B0`) | jade teal `#14C7B0` | jade teal `#14C7B0` Neon lines | **268** (old 204 + 64) |
| p6 Finale Spire | **Rift Walk**: obsidian strip with crimson rune bars and warning boards | `p6` Solo Leveling Shadow Gate (9 parts) | crimson rift lamp post, red shadow bin, shadow gate warning board (`FINALE SPIRE`) | dark obsidian center strip + 3 crimson rune bars | 4 wall panels, violet/crimson alternating (`#8B4DFF`, `#F0384B`) | crimson `#F0384B` | crimson `#F0384B` Neon lines | **233** (old 158 + 75) |

Locked zone accents are unchanged: p1 `#FF8A2B`, p2 `#00D4FF`, p3 `#C8F53A`, p4 `#5B33D6`,
p5 `#14C7B0`, p6 `#F0384B`.

## Source, build and place

- **One prop list per zone:** `devtools/zonedetail/zone_p1.json` .. `zone_p6.json`. Each file
  lists the zone name, manhwa title (plain text), identity, accent and second colour, light
  colour, landmark, budget, the three repeat prop types, all 6 prop placements (key, model,
  kind, asset id, x/y/z, yaw, width, depth, parts, glow parts, `slowHide`, board text) and every
  treatment part (name, role, colour, material, size, position, transparency, light settings).
  No part is edited by hand in the place.
- **One apply script:** `devtools/zonedetail/apply_zonedetail_v43.luau` (from `devtools/`). It
  reads the six JSON lists, checks prop clearance and the 280-part budget, writes
  `zonedetail/ZoneDetailCatalog.luau`, rebuilds `Workspace.MapAdditions.ZoneDetail` (per zone:
  `Props` anchors, `Treatment` parts and the zone light), applies `ZoneArtServer`,
  `SlowModeLogic`, `SlowModeClient` and `ReplicatedStorage.ZoneDetailCatalog`, marks the 18 old
  bin/bench/planter anchors with `SlowHide = true`, sets `GameConfig.Version = "0.43.0"`, runs
  the world check (all pre-existing Workspace BaseParts keep position and size) and saves
  `Place1.rbxl`.
- **Runtime loading:** `ServerScriptService.ZoneArtServer` loads the 33 existing zone art models
  and the 36 new repeat props from `ZoneDetailCatalog` in parallel at server start, sets Neon on
  the glow parts, puts plain text on the two notice board `Panel` parts and keeps the p6
  `PortalGlow` pulse. A failed asset load keeps a simple non-colliding plinth at the spot and
  logs one warning.
- **Generated catalog:** `ReplicatedStorage.ZoneDetailCatalog` (pure, no Roblox APIs):
  `Accents`, `ZoneList`, `Counts`, `BudgetPartsPerZone = 280`, `SlowModeHide`.

## Renders

- `promo/zones_v2/p1.png` .. `p6.png`: each zone from the same play camera (lane centre, eye
  height 7.5 studs above the lane floor, looking down the lane from the gate toward the
  landmark). Proxy render of the lane, road, ground and wall treatment, repeat props, sign title
  (plain text) and landmark massing, with one unit proxy on the lane to check that nothing hides
  a unit. The 0.43.0 guardian g5 fix is shown in the same folder.
- `promo/zones_v2/contact_sheet.png`: all six lanes side by side with the zone name, identity
  and identity colours.
- `promo/zones_v2/g5_before_390.png` / `g5_after_390.png` and
  `promo/zones_v2/g5_before_scale.png` / `g5_after_scale.png`: the g5 Tower Warden before/after
  pair at 390x390 and beside the unit `p1-09` on the same orthographic camera.
- `guardians/sync_repo.py` also rewrites `promo/guardians_v2/` with the updated g5 tile.

## The g5 Tower Warden fix

Old g5 (0.41.0) had a 1.82-stud pre-scale tower shaft hidden behind the head and a tall
six-block crown around the head, so from 60 studs it read as a thin spire over its own head.

New g5 (0.43.0, same R15 rig, same 1.9 scale, same 10.3687-stud rig height, same animations):

- Tower shaft widened from 1.82 to **2.60** studs pre-scale (wider than the head): three stacked
  tiers (2.60 / 2.20 / 1.86 wide), four corner buttresses, three teal bands, a wider pointed
  roof (1.06 radius base) and the same teal beacon lamp. Top stays at 12.69 studs (was 12.64).
- Head crown lowered and shrunk: from a six-block ring at radius 0.66 and y = 0.78 (0.36 blocks)
  to a four-block band at radius 0.54 and y = 0.42 (0.22 blocks). Twin glowing teal eye bars and
  the visor bar are kept.
- Model id `93711675827844` (uploaded to group 5809182); the old id `114207286700876` stays as
  the legacy R15 fallback in `GuardianManifest`. Triangles 4,422 (under the 6,000 cap).
- Render files: `promo/zones_v2/g5_before_390.png`, `g5_after_390.png`,
  `g5_before_scale.png`, `g5_after_scale.png`.

## Checks

- `devtools/tests/zonedetail_tests.luau` (in `verify.mjs`): six zones and accents, three repeat
  prop types and 6 props per zone, asset ids against `zoneprops/asset_ids.json` and
  `propkit/ServerStorage/PropManifest.lua`, clearance from road / nest / pack, prop counts and
  280-part budget per zone against the saved place, SLOW MODE hide list (54 keys, old and new
  props hidden, landmarks and signs kept), `SlowModeLogic.shouldHideProp`, place anchors and
  `SlowHide` attributes, and g5 dimensions (scale 1.9, height 10.3687, feet at 0, 16 parts,
  15 joints, 13 accessories, triangles under 6,000, new model id in manifest and place module).
- `cd devtools && lune run extract_scripts.luau && ./verify.sh` must print `OVERALL: PASS`.

## Not verified in engine

There is no Roblox Studio or phone in the cloud chat. The zone renders are proxy mock renders
from the real prop lists and lane coordinates, not in-engine screenshots. In-game lighting on the
Neon accent lines, the PointLight colour and range in the live bright lighting, the look of the
Model assets behind the run walls, the notice board text fit on the 2.50 x 2.30 stud Panel, the
SLOW MODE hide on a weak phone and the phone frame rate were not tested in Studio. Check on the
first in-game run: run each lane once, confirm the three repeat props read at lane distance and
do not hide the guardian or a unit, toggle SLOW MODE and confirm the small props disappear while
landmarks, signs and treatment stay.
