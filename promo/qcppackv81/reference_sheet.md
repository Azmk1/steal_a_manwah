# QCPACK V81 reference sheet

Software renders (Pillow), not Roblox Studio. Camera FOV 70, eye 5.0 studs, 390 pt phone. Views: podium p1 at 3 / 8 / 15 studs, podium p6 at 11 studs, hatch pad plot 1 and plot 5 at 11 studs; before (repo 0.104.0 place) and after (apply_qcppackv81.luau --apply on a copy) with the same camera.

- Phone legibility: BEFORE 12 of 12 pack-box lines below (title 5.9-7.5 pt, cards 10.3-11.8 pt); AFTER 0 of 18 PackSign lines below (title 18.4-23.4 pt, cards 12.6 pt, Take Pack 16.8 pt).
- Zone accents: p1 gold #ffbe3c, p2 cyan #00d4ff, p3 mint #8cffd2, p4 purple #a855f7, p5 blue #1e90ff, p6 gold #ffbe3c.
- Podium: 7x1x7 at y 16.82 (was 5x1x5 at 16.70). Dais ring: 48 Neon segments at y 16.35, each covering about 45 degrees. Trim: 8.4x0.10x8.4 navy3 at y 16.37. Beacon: 5.6x0.14x0.08 Neon at y 17.05, front face z+3.54. PackSign: 11.0x4.6 BillboardGui centred 5.2 studs above the pedestal top.
- Hatch pad: HatchPadCore 0.10 thick at y 16.65 (was 0.04 film at 16.62); 20 stray PerfV81_HatchPadMark parts removed; plot hatch palette (ZONEDRESS_V80) untouched.

| Line | Phase | Text | Cap (pt) | Need (pt) | Margin (studs) | Result |
|---|---|---|---|---|---|---|
| P1.Title.before | before | NEWSSTAND PACK | 5.9 | 16.0 | 0.00 | BELOW |
| P1.Cards.before | before | 9 CARDS | 11.8 | 12.0 | 0.00 | BELOW |
| P2.Title.before | before | BOOKSTORE PACK | 5.9 | 16.0 | 0.00 | BELOW |
| P2.Cards.before | before | 9 CARDS | 11.8 | 12.0 | 0.00 | BELOW |
| P3.Title.before | before | PRINT RUN PACK | 5.9 | 16.0 | 0.00 | BELOW |
| P3.Cards.before | before | 9 CARDS | 11.8 | 12.0 | 0.00 | BELOW |
| P4.Title.before | before | STUDIO PACK | 7.5 | 16.0 | 0.00 | BELOW |
| P4.Cards.before | before | 9 CARDS | 11.8 | 12.0 | 0.00 | BELOW |
| P5.Title.before | before | ARCHIVE PACK | 6.8 | 16.0 | 0.00 | BELOW |
| P5.Cards.before | before | 9 CARDS | 11.8 | 12.0 | 0.00 | BELOW |
| P6.Title.before | before | FINALE PACK | 7.5 | 16.0 | 0.00 | BELOW |
| P6.Cards.before | before | 10 CARDS | 10.3 | 12.0 | 0.00 | BELOW |
| P1.Title.after | after | NEWSSTAND PACK | 18.4 | 16.0 | 0.40 | PASS |
| P1.Cards.after | after | 9 CARDS | 12.6 | 12.0 | 0.40 | PASS |
| P1.Action.after | after | Take Pack | 16.8 | 16.0 | 0.40 | PASS |
| P2.Title.after | after | BOOKSTORE PACK | 18.4 | 16.0 | 0.40 | PASS |
| P2.Cards.after | after | 9 CARDS | 12.6 | 12.0 | 0.40 | PASS |
| P2.Action.after | after | Take Pack | 16.8 | 16.0 | 0.40 | PASS |
| P3.Title.after | after | PRINT RUN PACK | 18.4 | 16.0 | 0.40 | PASS |
| P3.Cards.after | after | 9 CARDS | 12.6 | 12.0 | 0.40 | PASS |
| P3.Action.after | after | Take Pack | 16.8 | 16.0 | 0.40 | PASS |
| P4.Title.after | after | STUDIO PACK | 23.4 | 16.0 | 0.40 | PASS |
| P4.Cards.after | after | 9 CARDS | 12.6 | 12.0 | 0.40 | PASS |
| P4.Action.after | after | Take Pack | 16.8 | 16.0 | 0.40 | PASS |
| P5.Title.after | after | ARCHIVE PACK | 21.5 | 16.0 | 0.40 | PASS |
| P5.Cards.after | after | 9 CARDS | 12.6 | 12.0 | 0.40 | PASS |
| P5.Action.after | after | Take Pack | 16.8 | 16.0 | 0.40 | PASS |
| P6.Title.after | after | FINALE PACK | 23.4 | 16.0 | 0.40 | PASS |
| P6.Cards.after | after | 10 CARDS | 12.6 | 12.0 | 0.40 | PASS |
| P6.Action.after | after | Take Pack | 16.8 | 16.0 | 0.40 | PASS |

Frames: podium_p1_3_before.png, podium_p1_3_after.png, podium_p1_8_before.png, podium_p1_8_after.png, podium_p1_15_before.png, podium_p1_15_after.png, podium_p6_11_before.png, podium_p6_11_after.png, hatch_plot1_before.png, hatch_plot1_after.png, hatch_plot5_before.png, hatch_plot5_after.png, contact_sheet.png, reference_sheet.png
