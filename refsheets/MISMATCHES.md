# Reference sheet mismatches (spec vs built model)

Generated 2026-12-23 by `refsheets/make_refsheet.py` (refsheets template v1.0). All 55 units and 6 guardians were rebuilt in the low-poly pass; every sheet was regenerated from the current build. Every line below is also printed on the character's sheet (`out/<cardId>_refsheet.png`) and in `out/<cardId>.md`. Nothing was silently resolved: fix the spec or the builder, then re-run the generator.

- Characters reviewed: **61** (55 units, 6 guardians)
- Characters with at least one disagreement: **0**
- Total disagreement lines: **0**
- Clean characters: `p1-01`, `p1-02`, `p1-03`, `p1-04`, `p1-05`, `p1-06`, `p1-07`, `p1-08`, `p1-09`, `p2-01`, `p2-02`, `p2-03`, `p2-04`, `p2-05`, `p2-06`, `p2-07`, `p2-08`, `p2-09`, `p3-01`, `p3-02`, `p3-03`, `p3-04`, `p3-05`, `p3-06`, `p3-07`, `p3-08`, `p3-09`, `p4-01`, `p4-02`, `p4-03`, `p4-04`, `p4-05`, `p4-06`, `p4-07`, `p4-08`, `p4-09`, `p5-01`, `p5-02`, `p5-03`, `p5-04`, `p5-05`, `p5-06`, `p5-07`, `p5-08`, `p5-09`, `p6-01`, `p6-02`, `p6-03`, `p6-04`, `p6-05`, `p6-06`, `p6-07`, `p6-08`, `p6-09`, `p6-10`, `g1`, `g2`, `g3`, `g4`, `g5`, `g6`

## Groups

No spec vs model disagreements remain: every sheet matches its built model.

## Units (55 cards)

| Card | Manhwa | Disagreement on the sheet |
| --- | --- | --- |
| `p1-01` | The Sound of Your Heart | none |
| `p1-02` | Seasons of Blossom | none |
| `p1-03` | A Good Day to be a Dog | none |
| `p1-04` | Nevertheless | none |
| `p1-05` | Our Beloved Summer | none |
| `p1-06` | See You in My 19th Life | none |
| `p1-07` | My ID is Gangnam Beauty! | none |
| `p1-08` | Yumi's Cells | none |
| `p1-09` | Lookism | none |
| `p2-01` | Positively Yours | none |
| `p2-02` | Winter Woods | none |
| `p2-03` | Whale Star: The Gyeongseong Mermaid | none |
| `p2-04` | Your Throne | none |
| `p2-05` | Why Raeliana Ended Up at the Duke's Mansion | none |
| `p2-06` | Who Made Me a Princess | none |
| `p2-07` | Villains Are Destined to Die | none |
| `p2-08` | The Remarried Empress | none |
| `p2-09` | Omniscient Reader | none |
| `p3-01` | Orange Marmalade | none |
| `p3-02` | Super Secret | none |
| `p3-03` | Spirit Fingers | none |
| `p3-04` | Teenage Mercenary | none |
| `p3-05` | Burning Effect | none |
| `p3-06` | GOSU | none |
| `p3-07` | Hardcore Leveling Warrior | none |
| `p3-08` | The Breaker | none |
| `p3-09` | The God of High School | none |
| `p4-01` | Daytime Star | none |
| `p4-02` | Operation: True Love | none |
| `p4-03` | Romance 101 | none |
| `p4-04` | Something About Us | none |
| `p4-05` | The Girl Downstairs | none |
| `p4-06` | What's Wrong with Secretary Kim? | none |
| `p4-07` | Misaeng: Incomplete Life | none |
| `p4-08` | A Business Proposal | none |
| `p4-09` | True Beauty | none |
| `p5-01` | Ghost Teller | none |
| `p5-02` | Days of Hana | none |
| `p5-03` | Refund High School | none |
| `p5-04` | Bastard | none |
| `p5-05` | Pyramid Game | none |
| `p5-06` | The Uncanny Counter | none |
| `p5-07` | Tomb Raider King | none |
| `p5-08` | Sweet Home | none |
| `p5-09` | Noblesse | none |
| `p6-01` | Overgeared | none |
| `p6-02` | The World After the Fall | none |
| `p6-03` | Return of the Blossoming Blade | none |
| `p6-04` | Nano Machine | none |
| `p6-05` | Lout of Count's Family | none |
| `p6-06` | Cheese in the Trap | none |
| `p6-07` | Eleceed | none |
| `p6-08` | Weak Hero | none |
| `p6-09` | Solo Leveling | none |
| `p6-10` | Tower of God | none |

## Guardians (6)

| Id | Guardian | Disagreement on the sheet |
| --- | --- | --- |
| `g1` | Newsstand Golem | none |
| `g2` | Hallway Tyrant | none |
| `g3` | Courier Cyclone | none |
| `g4` | Midnight Regent | none |
| `g5` | Tower Warden | none |
| `g6` | Shadow Gatekeeper | none |

## Cross-file note (not a single-character model mismatch)

- `blender/UNITS.md` groups the unit packs by card set (p2 = fantasy romance, p3 = action / school, p4 = romance / office, p5 = horror / thriller, p6 = action / fantasy, with 9-10 cards each), while `blender/GUARDIANS.md` and the guardian specs name zone 2 pack p2 "Lookism / Bookstore Row" and zone 3 pack p3 "Wind Breaker / Print House". So the buried pack p2 / p3 names in GUARDIANS.md do not match the manhwa titles of the p2 / p3 unit cards. The sheets print each spec's own plain-text title and do not change either file.
- `Place1.rbxl` was not edited by the refsheet or detail-fix work; the reference sheets describe the built models, not the live place. The detail-fix pass rebuilt the changed models, updated the specs and builders, and recorded the new asset ids with the old ids under `legacy`.
