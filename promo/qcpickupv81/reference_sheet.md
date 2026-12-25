# QC Pickup V81 - reference sheet (software model, not a Studio screenshot)

All images in `promo/qcpickupv81/` are **software renders**: Pillow box models drawn with a small
perspective renderer. They are **not Roblox Studio screenshots**. No asset was uploaded.

## Palette

| Role | Hex | RGB | Used for |
| --- | --- | --- | --- |
| navy1 | #051428 | 5, 20, 40 | idle pad core, GUI glass |
| navy2 | #0a1932 | 10, 25, 50 | pedestal body, carried pack band |
| navy3 | #142c56 | 20, 44, 86 | idle pad rings, podium trim |
| cyan | #00d4ff | 0, 212, 255 | ready pad, carried pack glow |
| blue | #1e90ff | 30, 144, 255 | hatching pad |
| pack grey | #d7d7de | 215, 215, 222 | podium pack box body = carried pack body |

Zone accents (never used on the hatch pad): p1/p6 gold #ffbe3c, p2 cyan #00d4ff, p3 mint #8cffd2,
p4 purple #a855f7, p5 blue #1e90ff.

## Carried pack model (3 stock Block parts, welded to R15 UpperTorso)

| Part | Size (studs) | Offset from UpperTorso centre | RGB | Material |
| --- | --- | --- | --- | --- |
| PackBody | [2.2, 2.8, 0.7] | [0, 0.0, 0.9] | [215, 215, 222] | SmoothPlastic |
| PackBand | [2.26, 0.42, 0.76] | [0, 0.6, 0.9] | [10, 25, 50] | SmoothPlastic |
| PackGlow | [1.4, 0.14, 0.08] | [0, 0.9, 1.29] | [0, 212, 255] | Neon |

R15 reference: standard Roblox R15 rig, height 5.4572 studs, body 192 tris, UpperTorso 2 x 2 x 1
(back face at local z = +0.5). The pack is 2.2 x 2.8 x 0.7 studs and hangs on the back. One pack
at a time. The model appears when `CarryingPackId` is set and vanishes when it clears (hatch end,
drop, secure, guardian catch, respawn).

## Pickup cue (all reused, 0 uploads, 0 new asset ids)

| Cue | Name | Asset id | Source | Upload needed |
| --- | --- | --- | --- | --- |
| Sound | whoosh | rbxassetid://114293279859922 | AudioLogic.SoundIds.whoosh | No |
| VFX | hatch_land_ring_v81 | rbxassetid://120891337225639 | VfxV81 effects.hatch_land_ring_v81 (ripple_ring) | No |

Cost: 1 host part, 0 particles (a Beam), at most 3 parts per pickup effect.

## Hatch pad states (plot palette only)

| State | Core | Ring | When |
| --- | --- | --- | --- |
| idle | #051428 | #142c56 (navy3) | no player with a pack on the pad and no hatch running |
| ready | #00d4ff | #00d4ff | player stands on own HatchPadCore carrying a pack (in hand or secured) |
| hatching | #1e90ff | #1e90ff | a hatch anchor owned by the player exists (30 s hatch) |

Trigger: stand on the plot hatch pad while carrying a pack -> `openPackAtPlot` opens one pack per
stand; step off the pad to rearm. The existing 30 s card hatch, 2.5 s pull and tap-to-land are
unchanged.

## Do / Don't

- Do use stock Roblox parts and the podium pack colours.
- Do reuse the existing whoosh sound and VFX kit ids.
- Do keep the pad on the plot palette (navy / cyan / blue).
- Don't upload meshes or sounds in this pass.
- Don't colour the pad with the zone accents.
- Don't add Workspace parts for the pad; recolour the saved 17 parts.

## Frames

- `carry_r15_8_before.png` - Carried pack on R15 at 8 studs - BEFORE
- `carry_r15_8_after.png` - Carried pack on R15 at 8 studs - AFTER
- `pickup_effect_before.png` - Pickup at podium 8 studs - BEFORE
- `pickup_effect_after.png` - Pickup effect frame - AFTER
- `hatch_pad_before.png` - Hatch pad BEFORE (zone accent)
- `hatch_pad_idle.png` - Hatch pad - IDLE
- `hatch_pad_ready.png` - Hatch pad - READY
- `hatch_pad_hatching.png` - Hatch pad - HATCHING
- `contact_sheet.png` - all 8 frames
- `reference_sheet.png` - this sheet as an image
