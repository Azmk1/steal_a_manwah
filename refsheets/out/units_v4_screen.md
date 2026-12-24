# UNITS panel v4 - unit showcase and card art (0.49.0)

Reference sheet for the UNITS panel. Owner brief, approved by Azm for 0.49.0: cards must show the
real R15 unit model idling and slowly turning, tier card art drawn in code, and SLOW MODE must show
a rendered still.

## Layout

- Phone 390x844: navy glass panel, header 78 px with TOTAL / SHOWN / income; grid 2 columns.
- Wide 844x390: same panel, grid 4 columns.
- Grid cards: 3D ViewportFrame top area, then title, tier, rank stars, income and HIDE / SELL.
- Unit detail page: tapped card opens the detail page over the grid: large 3D viewer (120-196 px by
  height), unit name, tier, rank, income per second under the viewer, BACK / HIDE / SELL below.

## Live 3D rules

- Real unit rig from the server (R15 MeshParts + Humanoid + Animator + Motor6D), idle clip playing,
  continuous yaw at 360 / 7.0 = 51.43 degrees per second (one turn every 7.0 s, no loop snap).
- Only visible cards keep a live ViewportFrame. Cap: 6 live previews in normal mode (detail viewer
  takes one slot); SLOW MODE: 0 live 3D previews and the rendered still from the unit still atlas.
- Off-screen and closed viewers are destroyed; the server drops unused preview models (drop:<id>)
  and all previews on close ("none").

## Card art

- Locked tier accents: Common #8E98A6, Rare #4A8BE0, Epic #9B5CF0, Legendary #F2B93B, Mythic #E0362F.
- Distinct code-drawn card back and frame per tier: Common hairline, Rare chevron, Epic facet,
  Legendary sunburst, Mythic crown. Titles stay plain text; no cover art.

## States

- Normal: cyan edge on the selected panel control only.
- Hidden unit: muted title, HIDE becomes SHOW; card art stays tier-led.
- SLOW MODE: no scanlines, no live spin, rendered still image per visible card / detail.
