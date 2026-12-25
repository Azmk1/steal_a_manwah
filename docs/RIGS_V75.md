# R15 rig audit - 0.75.0 (Roblox v67)

Every character rig in **Steal a Manhwa Pack** must be a standard Roblox R15 rig model, for animation compatibility. This audit covers the 55 units, the 6 guardians, the player character setup, and every prop or NPC that animates. The headless gate check is `devtools/rigv75/check_rigs_v75.mjs` (run by `devtools/verify.sh`); its negative test is `devtools/tests/rig_v75_negative_test.mjs`.

## What the check proves

- **Humanoid RigType R15** on every module and saved rig.
- **All 16 standard R15 body parts**: HumanoidRootPart, LowerTorso, UpperTorso, Head, LeftUpperArm, LeftLowerArm, LeftHand, RightUpperArm, RightLowerArm, RightHand, LeftUpperLeg, LeftLowerLeg, LeftFoot, RightUpperLeg, RightLowerLeg, RightFoot.
- **15 canonical Motor6D joints in the standard R15 hierarchy**: Root, Waist, Neck, LeftShoulder, LeftElbow, LeftWrist, RightShoulder, RightElbow, RightWrist, LeftHip, LeftKnee, LeftAnkle, RightHip, RightKnee, RightAnkle.
- **No leftover R6 six-part rigs** (no Torso / Left Arm / Right Arm / Left Leg / Right Leg, no `RootJoint`, no `HumanoidRigType.R6`) and **no renamed joints**.
- **Generated R15 modules** also keep the canonical R15 part sizes, rest centres, C0/C1 values and Animator. Official R15 clips: idle 507766666, walk 507777826, run 507767714.

Audit result: **RIG AUDIT V75: PASS** - modules=280, units=55, guardians=6, helpers=3, savedRigs=0, failures=0.

## 55 units (all PASS)

| # | Name | Pack / Zone | Parts | Rig type | Joints found | Animated clips | Result |
| ---: | --- | --- | ---: | --- | --- | --- | --- |
| 1 | `p1-01` The Sound of Your Heart | Newsstand Pack / Zone 1 | 16 R15 + 11 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 2 | `p1-02` Seasons of Blossom | Newsstand Pack / Zone 1 | 16 R15 + 11 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 3 | `p1-03` A Good Day to be a Dog | Newsstand Pack / Zone 1 | 16 R15 + 11 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 4 | `p1-04` Nevertheless | Newsstand Pack / Zone 1 | 16 R15 + 11 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 5 | `p1-05` Our Beloved Summer | Newsstand Pack / Zone 1 | 16 R15 + 11 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 6 | `p1-06` See You in My 19th Life | Newsstand Pack / Zone 1 | 16 R15 + 12 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 7 | `p1-07` My ID is Gangnam Beauty! | Newsstand Pack / Zone 1 | 16 R15 + 11 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 8 | `p1-08` Yumi's Cells | Newsstand Pack / Zone 1 | 16 R15 + 12 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 9 | `p1-09` Lookism | Newsstand Pack / Zone 1 | 16 R15 + 14 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 10 | `p2-01` Positively Yours | Bookstore Pack / Zone 2 | 16 R15 + 11 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 11 | `p2-02` Winter Woods | Bookstore Pack / Zone 2 | 16 R15 + 14 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 12 | `p2-03` Whale Star: The Gyeongseong Mermaid | Bookstore Pack / Zone 2 | 16 R15 + 12 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 13 | `p2-04` Your Throne | Bookstore Pack / Zone 2 | 16 R15 + 14 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 14 | `p2-05` Why Raeliana Ended Up at the Duke's Mansion | Bookstore Pack / Zone 2 | 16 R15 + 11 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 15 | `p2-06` Who Made Me a Princess | Bookstore Pack / Zone 2 | 16 R15 + 11 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 16 | `p2-07` Villains Are Destined to Die | Bookstore Pack / Zone 2 | 16 R15 + 12 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 17 | `p2-08` The Remarried Empress | Bookstore Pack / Zone 2 | 16 R15 + 11 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 18 | `p2-09` Omniscient Reader | Bookstore Pack / Zone 2 | 16 R15 + 14 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 19 | `p3-01` Orange Marmalade | Print Run Pack / Zone 3 | 16 R15 + 11 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 20 | `p3-02` Super Secret | Print Run Pack / Zone 3 | 16 R15 + 11 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 21 | `p3-03` Spirit Fingers | Print Run Pack / Zone 3 | 16 R15 + 11 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 22 | `p3-04` Teenage Mercenary | Print Run Pack / Zone 3 | 16 R15 + 13 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 23 | `p3-05` Burning Effect | Print Run Pack / Zone 3 | 16 R15 + 14 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 24 | `p3-06` GOSU | Print Run Pack / Zone 3 | 16 R15 + 12 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 25 | `p3-07` Hardcore Leveling Warrior | Print Run Pack / Zone 3 | 16 R15 + 11 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 26 | `p3-08` The Breaker | Print Run Pack / Zone 3 | 16 R15 + 14 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 27 | `p3-09` The God of High School | Print Run Pack / Zone 3 | 16 R15 + 14 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 28 | `p4-01` Daytime Star | Studio Pack / Zone 4 | 16 R15 + 12 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 29 | `p4-02` Operation: True Love | Studio Pack / Zone 4 | 16 R15 + 11 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 30 | `p4-03` Romance 101 | Studio Pack / Zone 4 | 16 R15 + 11 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 31 | `p4-04` Something About Us | Studio Pack / Zone 4 | 16 R15 + 11 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 32 | `p4-05` The Girl Downstairs | Studio Pack / Zone 4 | 16 R15 + 11 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 33 | `p4-06` What's Wrong with Secretary Kim? | Studio Pack / Zone 4 | 16 R15 + 12 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 34 | `p4-07` Misaeng: Incomplete Life | Studio Pack / Zone 4 | 16 R15 + 11 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 35 | `p4-08` A Business Proposal | Studio Pack / Zone 4 | 16 R15 + 14 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 36 | `p4-09` True Beauty | Studio Pack / Zone 4 | 16 R15 + 13 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 37 | `p5-01` Ghost Teller | Archive Pack / Zone 5 | 16 R15 + 11 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 38 | `p5-02` Days of Hana | Archive Pack / Zone 5 | 16 R15 + 14 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 39 | `p5-03` Refund High School | Archive Pack / Zone 5 | 16 R15 + 11 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 40 | `p5-04` Bastard | Archive Pack / Zone 5 | 16 R15 + 11 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 41 | `p5-05` Pyramid Game | Archive Pack / Zone 5 | 16 R15 + 11 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 42 | `p5-06` The Uncanny Counter | Archive Pack / Zone 5 | 16 R15 + 12 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 43 | `p5-07` Tomb Raider King | Archive Pack / Zone 5 | 16 R15 + 12 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 44 | `p5-08` Sweet Home | Archive Pack / Zone 5 | 16 R15 + 14 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 45 | `p5-09` Noblesse | Archive Pack / Zone 5 | 16 R15 + 14 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 46 | `p6-01` Overgeared | Finale Pack / Zone 6 | 16 R15 + 14 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 47 | `p6-02` The World After the Fall | Finale Pack / Zone 6 | 16 R15 + 12 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 48 | `p6-03` Return of the Blossoming Blade | Finale Pack / Zone 6 | 16 R15 + 12 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 49 | `p6-04` Nano Machine | Finale Pack / Zone 6 | 16 R15 + 12 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 50 | `p6-05` Lout of Count's Family | Finale Pack / Zone 6 | 16 R15 + 12 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 51 | `p6-06` Cheese in the Trap | Finale Pack / Zone 6 | 16 R15 + 12 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 52 | `p6-07` Eleceed | Finale Pack / Zone 6 | 16 R15 + 11 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 53 | `p6-08` Weak Hero | Finale Pack / Zone 6 | 16 R15 + 11 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 54 | `p6-09` Solo Leveling | Finale Pack / Zone 6 | 16 R15 + 13 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |
| 55 | `p6-10` Tower of God | Finale Pack / Zone 6 | 16 R15 + 12 Acc | R15 | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; AnimCatalog unit clips (idle_breathe, idle_look, walk_bouncy, run_fast, celebrate, carry_card, struggle_pull) | PASS |

## 6 guardians (all PASS)

| # | Name | Pack / Zone | Parts | Rig type | Joints found | Animated clips | Result |
| ---: | --- | --- | ---: | --- | --- | --- | --- |
| 1 | **Newsstand Golem** (g1, `p1`) | p1 / Zone 1 | 16 R15 + 13 Acc | R15 (scale 2.1) | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; wake guardian_roar (0.82x), chase run_fast (0.92x), carry guardian_carry (0.95x) | PASS |
| 2 | **Hallway Tyrant** (g2, `p2`) | p2 / Zone 2 | 16 R15 + 13 Acc | R15 (scale 2) | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; wake guardian_roar (1.12x), chase run_fast (1.08x), carry guardian_carry (1.05x) | PASS |
| 3 | **Courier Cyclone** (g3, `p3`) | p3 / Zone 3 | 16 R15 + 13 Acc | R15 (scale 1.9) | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; wake guardian_carry (1.35x), chase run_fast (1.16x), carry guardian_carry (1.2x) | PASS |
| 4 | **Midnight Regent** (g4, `p4`) | p4 / Zone 4 | 16 R15 + 13 Acc | R15 (scale 2) | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; wake guardian_roar (0.78x), chase guardian_carry (1.0x), carry guardian_carry (0.9x) | PASS |
| 5 | **Tower Warden** (g5, `p5`) | p5 / Zone 5 | 16 R15 + 13 Acc | R15 (scale 1.9) | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; wake guardian_carry (0.85x), chase guardian_carry (0.9x), carry guardian_carry (0.88x) | PASS |
| 6 | **Shadow Gatekeeper** (g6, `p6`) | p6 / Zone 6 | 16 R15 + 13 Acc | R15 (scale 2.1) | 15/15 R15 | official idle 507766666, walk 507777826, run 507767714; wake guardian_roar (1.05x), chase run_fast (1.12x), carry guardian_carry (1.0x) | PASS |

## Player character setup and animated props / NPCs

| Rig / NPC | Pack / Zone | Parts | Rig type | Joints found | Animated clips | Result |
| --- | --- | ---: | --- | --- | --- | --- |
| Player character (StarterPlayer / AvatarSettings) | All / spawn | 16 (Roblox client R15 avatar) | R15 (AvatarBodyRules default; AvatarSettings overrides empty, StarterCharacterScripts has no R6 rig) | 15 standard R15 (Roblox client R15 character) | stock R15 + PlayerClips `struggle_pull`, `carry_card` + PlayerMovementClips `player_sprint`, `player_slide`, `player_dodge_roll`, `player_wall_run`, `player_double_jump`, `player_land` | PASS |
| Studio Assistant NPC: **Intern** (`helper_intern`) | Plot helper / all plots | 16 R15 (custom proportions) | R15 | 15/15 R15 | idle 138536831117782, walk 92401406309099 | PASS |
| Studio Assistant NPC: **Editor** (`helper_editor`) | Plot helper / all plots | 16 R15 (custom proportions) | R15 | 15/15 R15 | idle 132809484128348, walk 95217211244317 | PASS |
| Studio Assistant NPC: **Producer** (`helper_producer`) | Plot helper / all plots | 16 R15 (custom proportions) | R15 | 15/15 R15 | idle 98847069817579, walk 121314947546125 | PASS |
| HatchServer part-built fallback unit rig (rebuilt 0.75.0) | Fallback / all plots | 16 R15 + Acc_Hair | R15 (rebuilt from the old R6 part rig) | 15/15 R15 canonical Motor6D | manual joint swing (armL/armR/legL/legR hips/shoulders) | PASS |
| HudClient UnitFallback preview stand-in (rebuilt 0.75.0) | UNITS panel fallback preview | 16 R15 | R15 part names/sizes (static preview, no Humanoid) | none (static ViewportFrame preview) | none (static) | PASS |

## Other character rig modules in the place

| Module group | Count | Parts | Rig type | Joints found | Result |
| --- | ---: | ---: | --- | --- | --- |
| active units (`UnitManifest` modelAssetId) | 55 | 16 R15 + Acc | R15 | 15/15 R15 hierarchy | PASS |
| unit legacy R15 modules (`UnitManifest` legacy) | 55 | 16 R15 + Acc | R15 | 15/15 R15 hierarchy | PASS |
| unit fallback modules (`UnitManifest` fallback, custom proportions) | 55 | 16 R15 (custom proportions) | R15 | 15/15 R15 hierarchy | PASS |
| active guardians (`GuardianManifest` modelAssetId) | 6 | 16 R15 + Acc | R15 | 15/15 R15 hierarchy | PASS |
| guardian legacy R15 modules (`GuardianManifest` legacy) | 6 | 16 R15 + Acc | R15 | 15/15 R15 hierarchy | PASS |
| guardian fallback modules (`GuardianManifest` fallback, custom proportions) | 6 | 16 R15 (custom proportions) | R15 | 15/15 R15 hierarchy | PASS |
| prop helpers (`PropManifest` helpers) | 3 | 16 R15 (custom proportions) | R15 | 15/15 R15 hierarchy | PASS |
| unreferenced standard R15 modules kept in ServerStorage | 94 | 16 R15 + Acc | R15 | 15/15 R15 hierarchy | PASS |

Canonical R15 joint list checked on every module and saved rig: Root, Waist, Neck, LeftShoulder, LeftElbow, LeftWrist, RightShoulder, RightElbow, RightWrist, LeftHip, LeftKnee, LeftAnkle, RightHip, RightKnee, RightAnkle.

## Exceptions and fixes in 0.75.0

1. **Removed `ServerStorage.LegacyTemplate` (real FAIL, fixed).** It was a dormant third-party kit from an older game: 67,426 instances, 370 models, 31 R6 Humanoid rigs (RigType R6 with Torso / Left Arm / Right Arm / Left Leg / Right Leg and renamed joints such as `RootJoint`, `Left Shoulder`, `Left Hip`), plus 20 old R15 Humanoids. No active script referenced it and `ServerStorage` never replicates. The whole folder was deleted from `Place1.rbxl`; no game model, look, colour, triangle budget or save field changed.
2. **`ServerScriptService.HatchServer` part-built fallback unit rig (real FAIL, fixed).** `buildFallbackRig` built a 6-part R6 rig (`Torso`, `Left Arm`, `Right Arm`, `Left Leg`, `Right Leg`, `HumanoidRigType.R6`, `RootJoint`, `Left Shoulder`, ...). It was rebuilt as a standard R15 rig: 16 R15 parts with canonical sizes and rest centres, 15 canonical Motor6D joints, `Humanoid.RigType = R15`, `HipHeight = 2.1924`, `Animator`, plus welded `Acc_Hair` to keep the old dark hair silhouette. Colours are the same (rarity tint torso/arms, dark legs, skin head). Height is the standard 5.4572 studs (old stand-in was about 5.5). It still runs only when the new R15 module, legacy R15 module and old fallback module all fail.
3. **`StarterGui.Hud.HudClient` `UnitFallback` preview stand-in (real FAIL, fixed).** The fallback preview model used 6 parts named `Torso`, `Head`, `ArmL`, `ArmR`, `LegL`, `LegR`. It was rebuilt with the 16 standard R15 part names, sizes and rest centres, same colours (navy torso/legs, cyan arms, white head). It is a static ViewportFrame preview with no Humanoid.
4. **Non-default R15 proportions on legacy/fallback/helper modules (documented exception, PASS).** The 55 unit fallback modules, 6 guardian fallback modules and 3 Studio Assistant helper modules (`Intern`, `Editor`, `Producer`) each declare the 16 standard R15 part names, the 15 canonical joint names in the standard R15 parent -> child hierarchy, `Humanoid.RigType = R15` and an `Animator`, so they are R15 rigs. They keep custom body proportions and custom clips (helpers are 4.6 studs tall on purpose). They were not rebuilt because rebuilding them to default R15 proportions would change their look and size; the owner rule allows a rebuild only when it renders the same at the same size. They are fallback/helper rigs only; all 55 active units and 6 active guardians use the standard R15 modules.
5. **`ServerScriptService.GameServer` guardian part-built stand-in (documented exception, not a rig).** `makeGuardianModel` is a static box model (Body, Belly, Head, Eye, Horn, Arm parts) with no Humanoid, no Motor6D and no Animator; it only bobs with `PivotTo` when all three guardian module layers fail. It is not an R15 rig and contains no R6 parts.
6. **Player character setup (PASS).** `AvatarSettings.SerializedOverrides` is empty, so Roblox uses the default `AvatarBodyRules.AvatarType = R15`; `StarterCharacterScripts` contains no rig; no place script sets `HumanoidRigType.R6`. Player animations in `AnimCatalog.PlayerClips` and `PlayerMovementClips` target the R15 skeleton.

## Gate commands

```sh
cd devtools
node rigv75/check_rigs_v75.mjs        # R15 rig audit (reads Place1.rbxl + extracted/)
node tests/rig_v75_negative_test.mjs  # negative test: 8 checks, proves broken rigs fail
./verify.sh                           # full gate, now includes rig-audit
lune run rigv75/apply_rigfix_v75.luau  # idempotent place patch applied for 0.75.0
```

Not verified in Studio (headless cloud only): the visual look of the rebuilt HatchServer fallback stand-in and HudClient preview stand-in, and the real player character spawn. Check these on a phone in the live build.
