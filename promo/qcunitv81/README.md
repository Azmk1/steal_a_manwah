# Unit Look QC V81 - software renders

**SOFTWARE RENDER - not Roblox Studio screenshots.** Headless Blender 4.5 Cycles CPU renders
at 390x844 (phone shape), each character next to a standard Roblox R15 dummy. Before and
after frames use the same camera, lights and ground.

- Before: the current live GLB (`blender/units_v76`, `blender/units_v77`, `guardians/out_v78`).
- After stage 1 (15 units): the same GLB with the V81 `MeshPart.Color` tint multiplied into the
  accessory vertex colours and the V81 material set (SmoothPlastic / Neon).
- After stage 2 (10 units + g6, g4): the new model built under `devtools/qcunitv81/models/`.
- The material change is an approximation in this render (emission is dialled down on Neon parts).

## Files

54 frames (`<id>_before.png`, `<id>_after.png`), 27 characters: 15 stage 1 units, 10 stage 2 units, 2 stage 2 guardians.

- `contact_sheet_stage1.png` - 15 pairs
- `contact_sheet_stage2.png` - 10 pairs
- `contact_sheet_guardians.png` - 2 pairs
- `contact_sheet.png` - all 27 pairs

## Characters

| Id | Name | Stage | Before | After |
| --- | --- | --- | --- | --- |
| p5-02 | Days of Hana | 1 | `p5-02_before.png` | `p5-02_after.png` |
| p2-02 | Winter Woods | 1 | `p2-02_before.png` | `p2-02_after.png` |
| p5-01 | Ghost Teller | 1 | `p5-01_before.png` | `p5-01_after.png` |
| p3-05 | Burning Effect | 1 | `p3-05_before.png` | `p3-05_after.png` |
| p3-03 | Spirit Fingers | 1 | `p3-03_before.png` | `p3-03_after.png` |
| p3-07 | Hardcore Leveling Warrior | 1 | `p3-07_before.png` | `p3-07_after.png` |
| p2-04 | Your Throne | 1 | `p2-04_before.png` | `p2-04_after.png` |
| p2-05 | Why Raeliana Ended Up at the Duke's Mansion | 1 | `p2-05_before.png` | `p2-05_after.png` |
| p6-01 | Overgeared | 1 | `p6-01_before.png` | `p6-01_after.png` |
| p6-05 | Lout of Count's Family | 1 | `p6-05_before.png` | `p6-05_after.png` |
| p4-04 | Something About Us | 1 | `p4-04_before.png` | `p4-04_after.png` |
| p1-04 | Nevertheless | 1 | `p1-04_before.png` | `p1-04_after.png` |
| p3-02 | Super Secret | 1 | `p3-02_before.png` | `p3-02_after.png` |
| p3-01 | Orange Marmalade | 1 | `p3-01_before.png` | `p3-01_after.png` |
| p1-05 | Our Beloved Summer | 1 | `p1-05_before.png` | `p1-05_after.png` |
| p4-01 | Daytime Star | 2 | `p4-01_before.png` | `p4-01_after.png` |
| p1-03 | A Good Day to be a Dog | 2 | `p1-03_before.png` | `p1-03_after.png` |
| p5-03 | Refund High School | 2 | `p5-03_before.png` | `p5-03_after.png` |
| p2-06 | Who Made Me a Princess | 2 | `p2-06_before.png` | `p2-06_after.png` |
| p4-03 | Romance 101 | 2 | `p4-03_before.png` | `p4-03_after.png` |
| p6-07 | Eleceed | 2 | `p6-07_before.png` | `p6-07_after.png` |
| p5-04 | Bastard | 2 | `p5-04_before.png` | `p5-04_after.png` |
| p4-07 | Misaeng: Incomplete Life | 2 | `p4-07_before.png` | `p4-07_after.png` |
| p3-06 | GOSU | 2 | `p3-06_before.png` | `p3-06_after.png` |
| p3-04 | Teenage Mercenary | 2 | `p3-04_before.png` | `p3-04_after.png` |
| g6 | Shadow Gatekeeper | 2 (guardian) | `g6_before.png` | `g6_after.png` |
| g4 | Midnight Regent | 2 (guardian) | `g4_before.png` | `g4_after.png` |
