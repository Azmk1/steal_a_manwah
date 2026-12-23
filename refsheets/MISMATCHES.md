# Reference sheet mismatches (spec vs built model)

Generated 2026-12-23 by `python3 refsheets/make_refsheet.py --all` (refsheets template v1.0). Every line below is also printed on the character's sheet (`out/<cardId>_refsheet.png`) and in `out/<cardId>.md`. Nothing was silently resolved: fix the spec or the builder, then re-run the generator.

- Characters reviewed: **61** (55 units, 6 guardians)
- Characters with at least one disagreement: **32**
- Total disagreement lines: **38**
- Clean characters: `p1-02`, `p1-03`, `p1-08`, `p2-01`, `p2-02`, `p2-03`, `p2-05`, `p3-01`, `p3-02`, `p3-04`, `p3-05`, `p3-08`, `p4-01`, `p4-02`, `p4-03`, `p4-05`, `p4-06`, `p4-07`, `p4-08`, `p5-03`, `p5-07`, `p5-09`, `p6-01`, `p6-03`, `p6-06`, `p6-08`, `g1`, `g4`, `g6`

## Groups

| Group | Count | Cards |
| --- | ---: | --- |
| Hair highlight in spec, never built (messy / spiky hair) | 17 | `p1-01`, `p1-05`, `p2-09`, `p3-06`, `p3-07`, `p3-09`, `p4-04`, `p5-02`, `p5-04`, `p5-06`, `p5-08`, `p6-02`, `p6-04`, `p6-05`, `p6-07`, `p6-09`, `p6-10` |
| Lip colour in spec, not used by the calm / tough mouth | 8 | `p1-04`, `p1-09`, `p2-04`, `p2-07`, `p2-08`, `p5-01`, `p5-05`, `p6-09` |
| Glow buckle requested, skirt removes the belt | 6 | `p1-04`, `p1-06`, `p1-07`, `p2-06`, `p2-07`, `p4-09` |
| Guardian: spec glow2 colour defined but unused on the mesh | 2 | `g2`, `g3` |
| Title says round glasses, model has square frames | 2 | `p1-01`, `p3-03` |
| Guardian: design says left-arm band, model bands both arms | 1 | `g2` |
| Guardian: design says wrist lines, glow plate on right arm only | 1 | `g3` |
| Guardian: spec glow2 (amber) unused; core uses glow instead | 1 | `g5` |

## Units (55 cards)

| Card | Manhwa | Disagreement on the sheet |
| --- | --- | --- |
| `p1-01` | The Sound of Your Heart | Spec sets hair.highlight #4A3020 for the 'messy' hair, but the 'messy' hair builder never uses the hair_hi colour: the highlight is missing on the model.<br>Title says 'round glasses', but unit_parts.py builds the glasses from square boxes (0.43 x 0.335 frames), not round lenses. |
| `p1-02` | Seasons of Blossom | none |
| `p1-03` | A Good Day to be a Dog | none |
| `p1-04` | Nevertheless | Spec sets face.lip #C4566E, but the 'calm' expression draws the mouth with the mouth colour only: the lip colour is not on the model.<br>Spec asks for glow.buckle = true, but the skirt replaces the belt: the model has no belt buckle to glow. |
| `p1-05` | Our Beloved Summer | Spec sets hair.highlight #3A3038 for the 'messy' hair, but the 'messy' hair builder never uses the hair_hi colour: the highlight is missing on the model. |
| `p1-06` | See You in My 19th Life | Spec asks for glow.buckle = true, but the skirt replaces the belt: the model has no belt buckle to glow. |
| `p1-07` | My ID is Gangnam Beauty! | Spec asks for glow.buckle = true, but the skirt replaces the belt: the model has no belt buckle to glow. |
| `p1-08` | Yumi's Cells | none |
| `p1-09` | Lookism | Spec sets face.lip #8C4A45, but the 'tough' expression draws the mouth with the mouth colour only: the lip colour is not on the model. |
| `p2-01` | Positively Yours | none |
| `p2-02` | Winter Woods | none |
| `p2-03` | Whale Star: The Gyeongseong Mermaid | none |
| `p2-04` | Your Throne | Spec sets face.lip #C8566E, but the 'calm' expression draws the mouth with the mouth colour only: the lip colour is not on the model. |
| `p2-05` | Why Raeliana Ended Up at the Duke's Mansion | none |
| `p2-06` | Who Made Me a Princess | Spec asks for glow.buckle = true, but the skirt replaces the belt: the model has no belt buckle to glow. |
| `p2-07` | Villains Are Destined to Die | Spec sets face.lip #C2384F, but the 'calm' expression draws the mouth with the mouth colour only: the lip colour is not on the model.<br>Spec asks for glow.buckle = true, but the skirt replaces the belt: the model has no belt buckle to glow. |
| `p2-08` | The Remarried Empress | Spec sets face.lip #C2385A, but the 'calm' expression draws the mouth with the mouth colour only: the lip colour is not on the model. |
| `p2-09` | Omniscient Reader | Spec sets hair.highlight #3A4058 for the 'messy' hair, but the 'messy' hair builder never uses the hair_hi colour: the highlight is missing on the model. |
| `p3-01` | Orange Marmalade | none |
| `p3-02` | Super Secret | none |
| `p3-03` | Spirit Fingers | Title says 'round glasses', but unit_parts.py builds the glasses from square boxes (0.43 x 0.335 frames), not round lenses. |
| `p3-04` | Teenage Mercenary | none |
| `p3-05` | Burning Effect | none |
| `p3-06` | GOSU | Spec sets hair.highlight #3A3A4A for the 'messy' hair, but the 'messy' hair builder never uses the hair_hi colour: the highlight is missing on the model. |
| `p3-07` | Hardcore Leveling Warrior | Spec sets hair.highlight #E86A4A for the 'spiky' hair, but the 'spiky' hair builder never uses the hair_hi colour: the highlight is missing on the model. |
| `p3-08` | The Breaker | none |
| `p3-09` | The God of High School | Spec sets hair.highlight #C2382F for the 'spiky' hair, but the 'spiky' hair builder never uses the hair_hi colour: the highlight is missing on the model. The title also names this streak. |
| `p4-01` | Daytime Star | none |
| `p4-02` | Operation: True Love | none |
| `p4-03` | Romance 101 | none |
| `p4-04` | Something About Us | Spec sets hair.highlight #7A5538 for the 'messy' hair, but the 'messy' hair builder never uses the hair_hi colour: the highlight is missing on the model. |
| `p4-05` | The Girl Downstairs | none |
| `p4-06` | What's Wrong with Secretary Kim? | none |
| `p4-07` | Misaeng: Incomplete Life | none |
| `p4-08` | A Business Proposal | none |
| `p4-09` | True Beauty | Spec asks for glow.buckle = true, but the skirt replaces the belt: the model has no belt buckle to glow. |
| `p5-01` | Ghost Teller | Spec sets face.lip #B07A8A, but the 'calm' expression draws the mouth with the mouth colour only: the lip colour is not on the model. |
| `p5-02` | Days of Hana | Spec sets hair.highlight #A9723F for the 'messy' hair, but the 'messy' hair builder never uses the hair_hi colour: the highlight is missing on the model. |
| `p5-03` | Refund High School | none |
| `p5-04` | Bastard | Spec sets hair.highlight #3A3A4A for the 'messy' hair, but the 'messy' hair builder never uses the hair_hi colour: the highlight is missing on the model. |
| `p5-05` | Pyramid Game | Spec sets face.lip #C2385A, but the 'calm' expression draws the mouth with the mouth colour only: the lip colour is not on the model. |
| `p5-06` | The Uncanny Counter | Spec sets hair.highlight #45353A for the 'messy' hair, but the 'messy' hair builder never uses the hair_hi colour: the highlight is missing on the model. |
| `p5-07` | Tomb Raider King | none |
| `p5-08` | Sweet Home | Spec sets hair.highlight #3A3A4A for the 'messy' hair, but the 'messy' hair builder never uses the hair_hi colour: the highlight is missing on the model. |
| `p5-09` | Noblesse | none |
| `p6-01` | Overgeared | none |
| `p6-02` | The World After the Fall | Spec sets hair.highlight #3A4058 for the 'messy' hair, but the 'messy' hair builder never uses the hair_hi colour: the highlight is missing on the model. |
| `p6-03` | Return of the Blossoming Blade | none |
| `p6-04` | Nano Machine | Spec sets hair.highlight #4A3A8A for the 'messy' hair, but the 'messy' hair builder never uses the hair_hi colour: the highlight is missing on the model. |
| `p6-05` | Lout of Count's Family | Spec sets hair.highlight #C4622D for the 'messy' hair, but the 'messy' hair builder never uses the hair_hi colour: the highlight is missing on the model. |
| `p6-06` | Cheese in the Trap | none |
| `p6-07` | Eleceed | Spec sets hair.highlight #8A5A32 for the 'messy' hair, but the 'messy' hair builder never uses the hair_hi colour: the highlight is missing on the model. |
| `p6-08` | Weak Hero | none |
| `p6-09` | Solo Leveling | Spec sets hair.highlight #26375C for the 'spiky' hair, but the 'spiky' hair builder never uses the hair_hi colour: the highlight is missing on the model.<br>Spec sets face.lip #8A5550, but the 'calm' expression draws the mouth with the mouth colour only: the lip colour is not on the model. |
| `p6-10` | Tower of God | Spec sets hair.highlight #5A3B26 for the 'messy' hair, but the 'messy' hair builder never uses the hair_hi colour: the highlight is missing on the model. |

## Guardians (6)

| Id | Guardian | Disagreement on the sheet |
| --- | --- | --- |
| `g1` | Newsstand Golem | none |
| `g2` | Hallway Tyrant | Design text says 'crimson left-arm band', but guardian_models.py (_g2 arm_extra and the _arm band) puts the crimson band on BOTH upper arms.<br>Spec colors.glow2 #FFE066 is defined, but no face of the built model uses the glow2 colour. |
| `g3` | Courier Cyclone | Design text says 'glowing shin and wrist lines', but the glowing forearm plate in _g3 is added only when sx > 0: it is on the right arm only, the left arm has just its cuff ring.<br>Spec colors.glow2 #FFE14D is defined, but no face of the built model uses the glow2 colour. |
| `g4` | Midnight Regent | none |
| `g5` | Tower Warden | Design text says 'amber diamond core' and colors.glow2 is amber #FF9F1C, but glow2 is not used by the model: the core and lights use glow #FFE066 (pale yellow). |
| `g6` | Shadow Gatekeeper | none |

## Cross-file note (not a single-character model mismatch)

- `blender/UNITS.md` groups the unit packs by card set (p2 = fantasy romance, p3 = action / school, p4 = romance / office, p5 = horror / thriller, p6 = action / fantasy, with 9-10 cards each), while `blender/GUARDIANS.md` and the guardian specs name zone 2 pack p2 "Lookism / Bookstore Row" and zone 3 pack p3 "Wind Breaker / Print House". So the buried pack p2 / p3 names in GUARDIANS.md do not match the manhwa titles of the p2 / p3 unit cards. The sheets print each spec's own plain-text title and do not change either file.
- `blender/` model scripts and `Place1.rbxl` were not edited by the refsheet work; these items are listed so the model owner can decide which side is right.
