# Unit models - silhouette pack 0.40.0 (Roblox v40)

Every playable unit in **Steal a Manhwa Pack** gets a readable silhouette at phone size.
This file is the silhouette spec: for each card it lists the body mass, the head shape, one
readable prop, the locked accent colour and the reason the unit reads at 390 px tall.
`units/design_table.py` reads the real card list and writes `units/designs.json`; the Blender
builder (`units/build_units.py` + `units/unit_silhouette.py`) and this document both come from
that one table, so the spec and the models cannot drift.

## The real unit list

- Source of truth: `ReplicatedStorage.CardData` in `Place1.rbxl` (extracted copy `devtools/extracted/ReplicatedStorage.CardData.luau`).
- The live game has **55 playable cards**, not 22: zone 1: 9, zone 2: 9, zone 3: 9, zone 4: 9, zone 5: 9, zone 6: 10.
  The task brief said 22; the code and data say 55, and the rule is "do not invent units", so
  this pack covers all 55 real cards and every one of them is built.
- Fields: `tier` = card rarity (Common, Rare, Epic, Legendary, Mythic), `zone` = pack zone 1-6, `name` = card title (plain text only, no cover art or likeness).

## 3 base bodies cover all 55 units

The 16 R15 body parts keep their exact Roblox standard sizes, rest centres and the 15 canonical
Motor6D joints, so the rig, collision footprint, height (5.4572 studs, feet at y = 0, HipHeight
2.1924) and the official idle/walk/run clips do not change. Body mass is carried by welded
`Acc_*` accessory geometry added on top of the existing outfit builder:

| Body | Units | What adds the mass |
| --- | ---: | --- |
| Small frame (`slim` base) | 17 | Narrow neck scarf with a hanging tail, thin cuff rings, one small hip pouch. No shoulder bulk, so the head shape and the tall prop own the outline. |
| Medium frame (`regular` base) | 25 | Small rounded shoulder pads with an accent band, one diagonal chest strap, an accent belt, bracer rings and boot cuffs. |
| Heavy frame (`chunky` base) | 13 | Broad rounded pauldrons with accent bands, a chest plate with a glowing diamond, a thick gorget, hip plates, a back tasset, thick bracers and boot plates. The upper body reads about a third wider than the small frame. |

## Head shapes (13)

| Head shape | Units | Built as (on `Acc_Head`) |
| --- | ---: | --- |
| `cap` | 8 | Domed cap with a dark visor, accent band and round badge |
| `bun` | 5 | Tall top bun with an accent hairpin |
| `ears` | 6 | Two tall pointed ears with accent inner faces |
| `hood` | 4 | Deep hood with accent face rim and a pointed peak leaning back |
| `spikes` | 7 | Six tall swept spikes, the centre one in the accent colour |
| `twintails` | 5 | Two long side tails with accent tie bobbles |
| `halo` | 3 | Glowing eight-piece halo ring floating above the head |
| `tophat` | 3 | Tall dark top hat with an accent band and glowing buckle |
| `helm` | 3 | Rounded accent helmet with a dark visor slit, glowing eye line and top crest |
| `crown` | 5 | Five-point accent crown with a glowing front gem |
| `horns` | 4 | Two curved dark horns |
| `wizard` | 1 | Tall pointed wide-brim hat with an accent band and glowing gem |
| `mask` | 1 | Dark half-face mask under an accent brow bar with band tails |

## Props (19) - one readable prop per unit

| Prop | Units | Built as (on `Acc_RightHand`, `Acc_LeftHand`, `Acc_LeftLowerArm` or `Acc_UpperTorso`) |
| --- | ---: | --- |
| `brush` | 3 | Giant paintbrush over the right shoulder (wood handle, accent ferrule and bristles, glow tip) |
| `tome` | 4 | Thick glowing tome held in front of the chest (accent cover, paper pages, glow diamond) |
| `backpack` | 3 | Big explorer backpack with bedroll, accent strap and side pockets |
| `camera` | 2 | Large camera on the chest with accent lens ring and flash |
| `lantern` | 4 | Hanging lantern in the right hand with a glowing core and accent frame |
| `fan` | 3 | Open folding fan in the right hand with a glow rim |
| `orb` | 4 | Floating glow orb over the right hand with two accent orbit rings |
| `gauntlet` | 6 | Oversize right gauntlet with accent knuckle spikes and a glow plate |
| `hammer` | 3 | Long-handled war hammer over the right shoulder with a dark head and accent band |
| `spear` | 2 | Tall spear with a blade head, accent guard and glow tassel |
| `staff` | 3 | Tall orb staff that rises above the head (wood pole, accent ring, glow orb) |
| `scythe` | 3 | Tall scythe with a wide accent blade and glow joint |
| `banner` | 1 | Tall back banner with a waving accent flag and glow diamond |
| `katana` | 5 | Long katana held in the right hand, blade and glow edge rising past the head |
| `greatsword` | 2 | Oversize greatsword on the back (blade, glow fuller, accent guard and pommel) |
| `mic` | 2 | Stage microphone in the right hand with an accent head and glow ring |
| `shield` | 2 | Big round shield on the left arm (dark rim, accent face, glow boss) |
| `tablet` | 2 | Glowing tablet in the left hand with an accent top bar |
| `goboard` | 1 | Square go board on the back with grid lines, stones and an accent strap |

## Locked accent palette

The accent colour comes from the card tier and matches `blender/tools/make_specs.py` and the
existing rarity rule. It is used on the head shape, body bands and prop details; the glow
material uses the same hex.

| Tier | Accent hex | Role |
| --- | --- | --- |
| Common | `#8E98A6` | steel grey accent bands, badges and prop trim |
| Rare | `#4A8BE0` | royal blue accent bands, badges and prop trim |
| Epic | `#9B5CF0` | violet accent bands, badges and prop trim |
| Legendary | `#F2B93B` | gold accent bands, badges and prop trim |
| Mythic | `#E0362F` | crimson red accent bands, badges and prop trim |

Extra prop materials: dark metal `#171A23`, wood `#6B4A2F`, paper `#F2EAD4`.

## Silhouette spec: all 55 units

All 55 (body, head, prop) triples are unique. Triangle budget: at most 3,000 per unit
(seam-locked polycut, measured range in `units/build_summary.json`).

| Card | Zone | Tier | Name | Body mass | Head shape | Prop | Accent | Why it reads at 390 px |
| --- | ---: | --- | --- | --- | --- | --- | --- | --- |
| `p1-01` | 1 | Common | The Sound of Your Heart | small | cap (`peaked cap with visor and badge`) | `brush` (giant paintbrush over the right shoulder) | `#8E98A6` steel grey | Small frame: narrow frame, big headgear reads tall and light; peaked cap with visor and badge; giant paintbrush over the right shoulder stands clear of the body line. |
| `p1-02` | 1 | Common | Seasons of Blossom | small | bun (`tall top bun with a hairpin`) | `tome` (thick glowing tome held at the chest) | `#8E98A6` steel grey | Small frame: narrow frame, big headgear reads tall and light; tall top bun with a hairpin; thick glowing tome held at the chest stands clear of the body line. |
| `p1-03` | 1 | Common | A Good Day to be a Dog | medium | ears (`two pointed animal ears`) | `backpack` (big explorer backpack with bedroll) | `#8E98A6` steel grey | Medium frame: balanced frame, shoulder pads and chest strap mark the middle mass; two pointed animal ears; big explorer backpack with bedroll stands clear of the body line. |
| `p1-04` | 1 | Rare | Nevertheless | small | hood (`deep pointed hood with accent rim`) | `brush` (giant paintbrush over the right shoulder) | `#4A8BE0` royal blue | Small frame: narrow frame, big headgear reads tall and light; deep pointed hood with accent rim; giant paintbrush over the right shoulder stands clear of the body line. |
| `p1-05` | 1 | Rare | Our Beloved Summer | medium | spikes (`tall swept spike crown`) | `camera` (large camera slung on the chest) | `#4A8BE0` royal blue | Medium frame: balanced frame, shoulder pads and chest strap mark the middle mass; tall swept spike crown; large camera slung on the chest stands clear of the body line. |
| `p1-06` | 1 | Epic | See You in My 19th Life | medium | halo (`floating glowing halo ring`) | `lantern` (hanging glowing lantern in the right hand) | `#9B5CF0` violet | Medium frame: balanced frame, shoulder pads and chest strap mark the middle mass; floating glowing halo ring; hanging glowing lantern in the right hand stands clear of the body line. |
| `p1-07` | 1 | Epic | My ID is Gangnam Beauty! | small | twintails (`two long side tails with accent ties`) | `fan` (open folding fan in the right hand) | `#9B5CF0` violet | Small frame: narrow frame, big headgear reads tall and light; two long side tails with accent ties; open folding fan in the right hand stands clear of the body line. |
| `p1-08` | 1 | Legendary | Yumi's Cells | medium | tophat (`tall top hat with accent band`) | `orb` (floating glowing orb over the right hand) | `#F2B93B` gold | Medium frame: balanced frame, shoulder pads and chest strap mark the middle mass; tall top hat with accent band; floating glowing orb over the right hand stands clear of the body line. |
| `p1-09` | 1 | Mythic | Lookism | heavy | spikes (`tall swept spike crown`) | `gauntlet` (oversize glowing right gauntlet) | `#E0362F` crimson red | Heavy frame: broad pauldrons, chest plate, bracers and boots widen the silhouette by a third; tall swept spike crown; oversize glowing right gauntlet stands clear of the body line. |
| `p2-01` | 2 | Common | Positively Yours | medium | bun (`tall top bun with a hairpin`) | `backpack` (big explorer backpack with bedroll) | `#8E98A6` steel grey | Medium frame: balanced frame, shoulder pads and chest strap mark the middle mass; tall top bun with a hairpin; big explorer backpack with bedroll stands clear of the body line. |
| `p2-02` | 2 | Common | Winter Woods | heavy | hood (`deep pointed hood with accent rim`) | `hammer` (long-handled war hammer over the right shoulder) | `#8E98A6` steel grey | Heavy frame: broad pauldrons, chest plate, bracers and boots widen the silhouette by a third; deep pointed hood with accent rim; long-handled war hammer over the right shoulder stands clear of the body line. |
| `p2-03` | 2 | Common | Whale Star: The Gyeongseong Mermaid | medium | helm (`rounded crested helmet with visor`) | `lantern` (hanging glowing lantern in the right hand) | `#8E98A6` steel grey | Medium frame: balanced frame, shoulder pads and chest strap mark the middle mass; rounded crested helmet with visor; hanging glowing lantern in the right hand stands clear of the body line. |
| `p2-04` | 2 | Rare | Your Throne | heavy | crown (`five-point crown with front gem`) | `spear` (tall spear with accent tassel) | `#4A8BE0` royal blue | Heavy frame: broad pauldrons, chest plate, bracers and boots widen the silhouette by a third; five-point crown with front gem; tall spear with accent tassel stands clear of the body line. |
| `p2-05` | 2 | Rare | Why Raeliana Ended Up at the Duke's Mansion | small | halo (`floating glowing halo ring`) | `staff` (tall orb staff above the head) | `#4A8BE0` royal blue | Small frame: narrow frame, big headgear reads tall and light; floating glowing halo ring; tall orb staff above the head stands clear of the body line. |
| `p2-06` | 2 | Epic | Who Made Me a Princess | small | crown (`five-point crown with front gem`) | `fan` (open folding fan in the right hand) | `#9B5CF0` violet | Small frame: narrow frame, big headgear reads tall and light; five-point crown with front gem; open folding fan in the right hand stands clear of the body line. |
| `p2-07` | 2 | Epic | Villains Are Destined to Die | medium | horns (`two curved horns`) | `scythe` (tall scythe with a wide accent blade) | `#9B5CF0` violet | Medium frame: balanced frame, shoulder pads and chest strap mark the middle mass; two curved horns; tall scythe with a wide accent blade stands clear of the body line. |
| `p2-08` | 2 | Legendary | The Remarried Empress | medium | crown (`five-point crown with front gem`) | `banner` (tall back banner with a waving flag) | `#F2B93B` gold | Medium frame: balanced frame, shoulder pads and chest strap mark the middle mass; five-point crown with front gem; tall back banner with a waving flag stands clear of the body line. |
| `p2-09` | 2 | Mythic | Omniscient Reader | heavy | hood (`deep pointed hood with accent rim`) | `scythe` (tall scythe with a wide accent blade) | `#E0362F` crimson red | Heavy frame: broad pauldrons, chest plate, bracers and boots widen the silhouette by a third; deep pointed hood with accent rim; tall scythe with a wide accent blade stands clear of the body line. |
| `p3-01` | 3 | Common | Orange Marmalade | small | twintails (`two long side tails with accent ties`) | `orb` (floating glowing orb over the right hand) | `#8E98A6` steel grey | Small frame: narrow frame, big headgear reads tall and light; two long side tails with accent ties; floating glowing orb over the right hand stands clear of the body line. |
| `p3-02` | 3 | Common | Super Secret | small | spikes (`tall swept spike crown`) | `katana` (long held katana rising past the head) | `#8E98A6` steel grey | Small frame: narrow frame, big headgear reads tall and light; tall swept spike crown; long held katana rising past the head stands clear of the body line. |
| `p3-03` | 3 | Common | Spirit Fingers | small | ears (`two pointed animal ears`) | `brush` (giant paintbrush over the right shoulder) | `#8E98A6` steel grey | Small frame: narrow frame, big headgear reads tall and light; two pointed animal ears; giant paintbrush over the right shoulder stands clear of the body line. |
| `p3-04` | 3 | Rare | Teenage Mercenary | heavy | cap (`peaked cap with visor and badge`) | `shield` (big round shield on the left arm) | `#4A8BE0` royal blue | Heavy frame: broad pauldrons, chest plate, bracers and boots widen the silhouette by a third; peaked cap with visor and badge; big round shield on the left arm stands clear of the body line. |
| `p3-05` | 3 | Rare | Burning Effect | medium | horns (`two curved horns`) | `gauntlet` (oversize glowing right gauntlet) | `#4A8BE0` royal blue | Medium frame: balanced frame, shoulder pads and chest strap mark the middle mass; two curved horns; oversize glowing right gauntlet stands clear of the body line. |
| `p3-06` | 3 | Epic | GOSU | medium | hood (`deep pointed hood with accent rim`) | `staff` (tall orb staff above the head) | `#9B5CF0` violet | Medium frame: balanced frame, shoulder pads and chest strap mark the middle mass; deep pointed hood with accent rim; tall orb staff above the head stands clear of the body line. |
| `p3-07` | 3 | Epic | Hardcore Leveling Warrior | medium | spikes (`tall swept spike crown`) | `greatsword` (oversize greatsword on the back) | `#9B5CF0` violet | Medium frame: balanced frame, shoulder pads and chest strap mark the middle mass; tall swept spike crown; oversize greatsword on the back stands clear of the body line. |
| `p3-08` | 3 | Legendary | The Breaker | heavy | helm (`rounded crested helmet with visor`) | `katana` (long held katana rising past the head) | `#F2B93B` gold | Heavy frame: broad pauldrons, chest plate, bracers and boots widen the silhouette by a third; rounded crested helmet with visor; long held katana rising past the head stands clear of the body line. |
| `p3-09` | 3 | Mythic | The God of High School | heavy | spikes (`tall swept spike crown`) | `spear` (tall spear with accent tassel) | `#E0362F` crimson red | Heavy frame: broad pauldrons, chest plate, bracers and boots widen the silhouette by a third; tall swept spike crown; tall spear with accent tassel stands clear of the body line. |
| `p4-01` | 4 | Common | Daytime Star | medium | tophat (`tall top hat with accent band`) | `mic` (stage microphone in the right hand) | `#8E98A6` steel grey | Medium frame: balanced frame, shoulder pads and chest strap mark the middle mass; tall top hat with accent band; stage microphone in the right hand stands clear of the body line. |
| `p4-02` | 4 | Common | Operation: True Love | small | twintails (`two long side tails with accent ties`) | `tome` (thick glowing tome held at the chest) | `#8E98A6` steel grey | Small frame: narrow frame, big headgear reads tall and light; two long side tails with accent ties; thick glowing tome held at the chest stands clear of the body line. |
| `p4-03` | 4 | Common | Romance 101 | small | bun (`tall top bun with a hairpin`) | `backpack` (big explorer backpack with bedroll) | `#8E98A6` steel grey | Small frame: narrow frame, big headgear reads tall and light; tall top bun with a hairpin; big explorer backpack with bedroll stands clear of the body line. |
| `p4-04` | 4 | Rare | Something About Us | medium | cap (`peaked cap with visor and badge`) | `camera` (large camera slung on the chest) | `#4A8BE0` royal blue | Medium frame: balanced frame, shoulder pads and chest strap mark the middle mass; peaked cap with visor and badge; large camera slung on the chest stands clear of the body line. |
| `p4-05` | 4 | Rare | The Girl Downstairs | small | ears (`two pointed animal ears`) | `mic` (stage microphone in the right hand) | `#4A8BE0` royal blue | Small frame: narrow frame, big headgear reads tall and light; two pointed animal ears; stage microphone in the right hand stands clear of the body line. |
| `p4-06` | 4 | Epic | What's Wrong with Secretary Kim? | medium | bun (`tall top bun with a hairpin`) | `tablet` (glowing tablet in the left hand) | `#9B5CF0` violet | Medium frame: balanced frame, shoulder pads and chest strap mark the middle mass; tall top bun with a hairpin; glowing tablet in the left hand stands clear of the body line. |
| `p4-07` | 4 | Epic | Misaeng: Incomplete Life | medium | cap (`peaked cap with visor and badge`) | `goboard` (square go board carried under the left arm) | `#9B5CF0` violet | Medium frame: balanced frame, shoulder pads and chest strap mark the middle mass; peaked cap with visor and badge; square go board carried under the left arm stands clear of the body line. |
| `p4-08` | 4 | Legendary | A Business Proposal | heavy | tophat (`tall top hat with accent band`) | `orb` (floating glowing orb over the right hand) | `#F2B93B` gold | Heavy frame: broad pauldrons, chest plate, bracers and boots widen the silhouette by a third; tall top hat with accent band; floating glowing orb over the right hand stands clear of the body line. |
| `p4-09` | 4 | Mythic | True Beauty | small | twintails (`two long side tails with accent ties`) | `lantern` (hanging glowing lantern in the right hand) | `#E0362F` crimson red | Small frame: narrow frame, big headgear reads tall and light; two long side tails with accent ties; hanging glowing lantern in the right hand stands clear of the body line. |
| `p5-01` | 5 | Common | Ghost Teller | small | wizard (`tall pointed wide-brim hat`) | `lantern` (hanging glowing lantern in the right hand) | `#8E98A6` steel grey | Small frame: narrow frame, big headgear reads tall and light; tall pointed wide-brim hat; hanging glowing lantern in the right hand stands clear of the body line. |
| `p5-02` | 5 | Common | Days of Hana | heavy | ears (`two pointed animal ears`) | `gauntlet` (oversize glowing right gauntlet) | `#8E98A6` steel grey | Heavy frame: broad pauldrons, chest plate, bracers and boots widen the silhouette by a third; two pointed animal ears; oversize glowing right gauntlet stands clear of the body line. |
| `p5-03` | 5 | Common | Refund High School | medium | twintails (`two long side tails with accent ties`) | `tome` (thick glowing tome held at the chest) | `#8E98A6` steel grey | Medium frame: balanced frame, shoulder pads and chest strap mark the middle mass; two long side tails with accent ties; thick glowing tome held at the chest stands clear of the body line. |
| `p5-04` | 5 | Rare | Bastard | medium | cap (`peaked cap with visor and badge`) | `tome` (thick glowing tome held at the chest) | `#4A8BE0` royal blue | Medium frame: balanced frame, shoulder pads and chest strap mark the middle mass; peaked cap with visor and badge; thick glowing tome held at the chest stands clear of the body line. |
| `p5-05` | 5 | Rare | Pyramid Game | small | ears (`two pointed animal ears`) | `fan` (open folding fan in the right hand) | `#4A8BE0` royal blue | Small frame: narrow frame, big headgear reads tall and light; two pointed animal ears; open folding fan in the right hand stands clear of the body line. |
| `p5-06` | 5 | Epic | The Uncanny Counter | medium | halo (`floating glowing halo ring`) | `gauntlet` (oversize glowing right gauntlet) | `#9B5CF0` violet | Medium frame: balanced frame, shoulder pads and chest strap mark the middle mass; floating glowing halo ring; oversize glowing right gauntlet stands clear of the body line. |
| `p5-07` | 5 | Epic | Tomb Raider King | medium | cap (`peaked cap with visor and badge`) | `katana` (long held katana rising past the head) | `#9B5CF0` violet | Medium frame: balanced frame, shoulder pads and chest strap mark the middle mass; peaked cap with visor and badge; long held katana rising past the head stands clear of the body line. |
| `p5-08` | 5 | Legendary | Sweet Home | heavy | horns (`two curved horns`) | `hammer` (long-handled war hammer over the right shoulder) | `#F2B93B` gold | Heavy frame: broad pauldrons, chest plate, bracers and boots widen the silhouette by a third; two curved horns; long-handled war hammer over the right shoulder stands clear of the body line. |
| `p5-09` | 5 | Mythic | Noblesse | heavy | crown (`five-point crown with front gem`) | `scythe` (tall scythe with a wide accent blade) | `#E0362F` crimson red | Heavy frame: broad pauldrons, chest plate, bracers and boots widen the silhouette by a third; five-point crown with front gem; tall scythe with a wide accent blade stands clear of the body line. |
| `p6-01` | 6 | Rare | Overgeared | heavy | cap (`peaked cap with visor and badge`) | `hammer` (long-handled war hammer over the right shoulder) | `#4A8BE0` royal blue | Heavy frame: broad pauldrons, chest plate, bracers and boots widen the silhouette by a third; peaked cap with visor and badge; long-handled war hammer over the right shoulder stands clear of the body line. |
| `p6-02` | 6 | Rare | The World After the Fall | medium | helm (`rounded crested helmet with visor`) | `katana` (long held katana rising past the head) | `#4A8BE0` royal blue | Medium frame: balanced frame, shoulder pads and chest strap mark the middle mass; rounded crested helmet with visor; long held katana rising past the head stands clear of the body line. |
| `p6-03` | 6 | Epic | Return of the Blossoming Blade | medium | bun (`tall top bun with a hairpin`) | `katana` (long held katana rising past the head) | `#9B5CF0` violet | Medium frame: balanced frame, shoulder pads and chest strap mark the middle mass; tall top bun with a hairpin; long held katana rising past the head stands clear of the body line. |
| `p6-04` | 6 | Epic | Nano Machine | medium | crown (`five-point crown with front gem`) | `gauntlet` (oversize glowing right gauntlet) | `#9B5CF0` violet | Medium frame: balanced frame, shoulder pads and chest strap mark the middle mass; five-point crown with front gem; oversize glowing right gauntlet stands clear of the body line. |
| `p6-05` | 6 | Epic | Lout of Count's Family | medium | spikes (`tall swept spike crown`) | `staff` (tall orb staff above the head) | `#9B5CF0` violet | Medium frame: balanced frame, shoulder pads and chest strap mark the middle mass; tall swept spike crown; tall orb staff above the head stands clear of the body line. |
| `p6-06` | 6 | Legendary | Cheese in the Trap | medium | mask (`half-face mask with brow band`) | `tablet` (glowing tablet in the left hand) | `#F2B93B` gold | Medium frame: balanced frame, shoulder pads and chest strap mark the middle mass; half-face mask with brow band; glowing tablet in the left hand stands clear of the body line. |
| `p6-07` | 6 | Legendary | Eleceed | small | ears (`two pointed animal ears`) | `gauntlet` (oversize glowing right gauntlet) | `#F2B93B` gold | Small frame: narrow frame, big headgear reads tall and light; two pointed animal ears; oversize glowing right gauntlet stands clear of the body line. |
| `p6-08` | 6 | Legendary | Weak Hero | small | cap (`peaked cap with visor and badge`) | `shield` (big round shield on the left arm) | `#F2B93B` gold | Small frame: narrow frame, big headgear reads tall and light; peaked cap with visor and badge; big round shield on the left arm stands clear of the body line. |
| `p6-09` | 6 | Mythic | Solo Leveling | heavy | spikes (`tall swept spike crown`) | `greatsword` (oversize greatsword on the back) | `#E0362F` crimson red | Heavy frame: broad pauldrons, chest plate, bracers and boots widen the silhouette by a third; tall swept spike crown; oversize greatsword on the back stands clear of the body line. |
| `p6-10` | 6 | Mythic | Tower of God | medium | horns (`two curved horns`) | `orb` (floating glowing orb over the right hand) | `#E0362F` crimson red | Medium frame: balanced frame, shoulder pads and chest strap mark the middle mass; two curved horns; floating glowing orb over the right hand stands clear of the body line. |

## Rules kept

- **Standard Roblox R15 rigs.** 16 R15 parts (exact standard sizes and rest centres), 15 canonical
  Motor6D joints (`Root`, `Waist`, `Neck`, shoulders, elbows, wrists, hips, knees, ankles), `Humanoid`
  `RigType = R15`, `Animator`, and the official Roblox R15 clips `idle 507766666`, `walk 507777826`,
  `run 507767714`. The silhouette layer only adds `Acc_*` parts welded to their host R15 part.
- **Same ground footprint.** No silhouette piece changes the R15 body footprint, HipHeight,
  root height or plot layout numbers; only the model ids in `UnitManifest` change.
- **Triangle budget.** Every unit is at or under 3,000 triangles (seam-locked polycut, joint seams
  verified unmoved).
- **Plain-text titles only.** No cover art, no logos, no character likeness from any real series.
- **No paid items, no public setting.** This pack adds no Robux item and does not change the
  experience visibility.

