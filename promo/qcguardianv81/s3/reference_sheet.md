# Guardian QC V81 stage 3 - reference sheet

**SOFTWARE RENDER - not Roblox Studio.** Pillow geometry draws from `Place1.rbxl` (read-only), `spec_s3.json` and
`audit_s3.json`. They are not Roblox Studio screenshots and not in-engine renders.

## 1-4. Views (g1 Newsstand Golem nest)
Front, side, back and 3/4 views are on `reference_sheet.png`; camera 13.5 studs, eye 4.2 studs.

## 5. Silhouette test
Accent ring 8.9 studs wide (zone accent, Neon) + 4-part stock motif on the east/south edge inside
the pad. All parts are flat (<= 5.2 studs above the floor), anchored and non-colliding.

## 6. Palette and sizes

| Guardian | Zone | Accent | Edge | Nest parts | Old -> new | Silhouette motif |
| --- | ---: | --- | --- | ---: | --- | --- |
| Newsstand Golem | 1 | `#FF8A2B` | `#FFD24A` | 9 (max 12) | 10 -> 9 | broadsheet |
| Hallway Tyrant | 2 | `#00D4FF` | `#1E90FF` | 9 (max 12) | 10 -> 9 | locker |
| Courier Cyclone | 3 | `#C8F53A` | `#FF6A3D` | 9 (max 12) | 10 -> 9 | wheel |
| Midnight Regent | 4 | `#5B33D6` | `#8B66FF` | 9 (max 12) | 10 -> 9 | crescent |
| Tower Warden | 5 | `#14C7B0` | `#FFC94A` | 9 (max 12) | 10 -> 9 | spire |
| Shadow Gatekeeper | 6 | `#F0384B` | `#C8ECFF` | 9 (max 12) | 10 -> 9 | wings |

Roles: navy `#051428` pad base, zone accent ring + motif, zone edge / cream `#FFF4D6` highlight,
ice `#EAF6FF` vent lines. No plot palette colour is used.

Exact sizes (studs): pad 8.6 x 0.12 x 8.6; 4 ring bars 8.9 x 0.14 x 0.55 at +/-4.15; motif 4 parts
per guardian, max height 5.2 above zone floor y 16.2. Nest centre stays at (-161.5, gateZ - 8),
8.8 studs from the gate exit and 22.36 studs from the pedestal path.

Safe-room summary board: 15.4 x 13.4 x 0.4 at (-208, 22.54, 400), Back face, SurfaceGui
770 x 670 px (50 px/stud), navy panel `#051428` with cyan border `#00D4FF` and blue top bar
`#1E90FF`, 19 TextLabels: title 16 pt primary, 6 names + 6 zone tags + 6 tell lines at 12 pt
secondary. Weakest line 12.31 pt vs need 12.0 pt; 0 of 19 below threshold at 11 studs.

## 7. Do / don't

- DO use stock Roblox Part / Cylinder only, zone accent colours, CanCollide false, Anchored true,
  <= 12 parts per nest, and keep the live guardian numbers.
- DON'T upload a mesh or asset id, use the plot palette, move the nest off gateZ - 8, edit
  GameServer/GameConfig, or change wake 1.5 s / speed 12 / catch 2.5 / chase 20 s / give-up 40 /
  safe room 16 / overdrive 13.8.

Spawn A: guardian starts at nest centre, 0 extra parts. Spawn B: 12 safe-yard pads behind
`--spawn-b`, off by default. Audio: nest idle `hatch_Hum` `rbxassetid://140154812867827`; nest wake
`guardian_growl` `rbxassetid://115947976559526` + `guardian_alarm` `rbxassetid://135109421614413`.
Uploads needed: 0 (optional dedicated idle listed but not uploaded).
