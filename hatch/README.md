# Steal a Manhwa Pack — Hatch Kit

Visuals and sounds for the card-hatching animation: the player clicks the ground in their plot while holding a card, the card floats, a 30 second timer counts down above it, the card shakes and glows harder, the top rips off, the card bursts, and a character NPC stands up in its place.

Everything here is new and lives only in `hatch/`. No existing `game/`, `assets/`, `ui/` or `audio/` folder was changed.

**Style:** Solo Leveling "system window" glass. Navy `#051428` to `#0a1932`, cyan `#00d4ff`, blue `#1e90ff`, purple for high rarity (Epic), gold for Legendary, crimson `#ff335f` for Mythic and for the last-5-seconds warning. Every card is wordless.

## Contents

```
hatch/
  README.md                  this file
  asset_ids.json             Roblox asset IDs for all 20 uploaded files
  build_hatch_assets.py      reproducible generator (Pillow + NumPy + SciPy)
  vfx/                       9 transparent sprites
  cards/                     5 rank card backs, 512 x 720
  audio/                     6 WAV sounds, 44.1 kHz mono 16-bit
  preview/                   local review sheets only (not in git, not game assets)
```

All 20 game assets are uploaded to Roblox (creator group `5809182`). The live IDs are in `asset_ids.json` and in `HATCH_IDS` in the script below.

Regenerate everything with:

```bash
python3 -m pip install pillow numpy scipy
python3 hatch/build_hatch_assets.py
```

If your system Python blocks global pip installs, make a virtual environment first: `python3 -m venv /tmp/hatch-venv`, then use `/tmp/hatch-venv/bin/pip install pillow numpy scipy` and `/tmp/hatch-venv/bin/python hatch/build_hatch_assets.py`.

Useful flags: `--only vfx`, `--only cards`, `--only audio`, `--only previews`, `--only verify`.

## 1. VFX sprites — `hatch/vfx/`

All sprites are RGBA PNGs with straight alpha. Every pixel on the outer border has alpha `0` (checked for all 9 files). These sizes work for Roblox particle textures and UI images.

| File | Size | Bytes | What it is | How a Roblox script uses it |
| --- | --- | ---: | --- | --- |
| `card_glow_halo.png` | 512 x 512 | 79,817 | Soft cyan card-shaped glow halo | **UI.** `ImageLabel` behind the card. Lower `ImageTransparency` from about `0.42` to `0` as the timer runs, and grow the label slightly. |
| `energy_ring.png` | 512 x 512 | 202,149 | Cyan segmented energy ring with ticks, nodes and inner arcs | **UI.** `ImageLabel` centred on the card, behind the card. Rotate with `Rotation`; spin faster and fade in as the timer runs. Square texture, so keep the label square. |
| `crack_overlay.png` | 512 x 720 | 197,917 | Jagged cyan/white rip line near the top plus a branching crack network | **UI.** `ImageLabel` exactly on top of the card at the same position and size (1:1 with the 512 x 720 card). Fade in over the last third of the timer. Crop from the top to animate the rip. |
| `burst_flash.png` | 512 x 512 | 143,634 | White-hot burst flash with cyan rays, shock arcs and sparkles | **UI (preferred):** flash `ImageLabel` on top at burst, scale up and fade out over about 0.45 s. **Particle optional:** one-shot `ParticleEmitter` texture with `Speed = 0`, short lifetime. |
| `particle_streak.png` | 256 x 256 | 5,856 | Horizontal radial energy streak, white core to cyan to transparent ends | **Particle.** `ParticleEmitter.Texture` for rising motes and outward burst streaks. Use `Orientation = VelocityParallel` so the streak follows its velocity. |
| `shard_cyan.png` | 256 x 256 | 22,940 | Tall faceted cyan crystal shard | **Particle.** `ParticleEmitter.Texture` for broken card shards. Use white `Color` so the built-in cyan stays true. |
| `shard_blue.png` | 256 x 256 | 25,738 | Slanted hex blue crystal shard | **Particle.** Same as above, mixed with cyan/violet shards for variety. |
| `shard_violet.png` | 256 x 256 | 23,219 | Kite-shaped violet crystal shard | **Particle.** Good for Epic / high-rarity bursts. |
| `shadow_blob.png` | 512 x 512 | 8,687 | Soft dark elliptical shadow blob on a transparent square | **UI.** `ImageLabel` at ground level or a flat `Decal` part under the card. It is an ellipse inside a square texture: size the label about `1.8 : 1`, or use the layout in the sample script. |

### Particles vs UI at a glance

- **On `ParticleEmitter.Texture`:** `particle_streak.png`, `shard_cyan.png`, `shard_blue.png`, `shard_violet.png`. `burst_flash.png` can be a one-shot particle, but the sample below uses it as an `ImageLabel` for exact timing.
- **As `ImageLabel` / UI images:** `card_glow_halo.png`, `energy_ring.png`, `shadow_blob.png`, `crack_overlay.png`, `burst_flash.png`, and all five cards.
- **Not sprites:** the timer bar and countdown text are built in code (see "Timer bar and countdown text" below).

## 2. Card backs — `hatch/cards/`

Every card is **512 x 720**, RGBA PNG, 100% opaque inside the rounded card silhouette, with clean transparent corners and a soft rank-coloured outer glow. Each one has a metallic crimped booster-pack silhouette with a tear notch, an open manhwa book, a floating crystal, comic-panel speed-line and halftone motifs, a top crest, and 1–5 rank pips at the bottom. **No text, letters or numbers are drawn on any card.**

| Rank | File | Trim colour | Accent | Pips | Bytes |
| --- | --- | --- | --- | ---: | ---: |
| Common | `common.png` | Steel silver `#9fb6c9` | Ice cyan `#7fd9ff` | 1 | 282,195 |
| Rare | `rare.png` | Blue `#1e90ff` | Cyan `#00d4ff` | 2 | 277,632 |
| Epic | `epic.png` | Purple `#9d4edd` | Lilac `#d38aff` | 3 | 289,847 |
| Legendary | `legendary.png` | Gold `#ffb627` | Orange `#ff7a1a` | 4 | 292,888 |
| Mythic | `mythic.png` | Crimson `#ff335f` | Gold `#ffb627` | 5 | 293,411 |

Crack overlay alignment: `crack_overlay.png` is also 512 x 720 and was drawn on the same origin as the cards. Put both `ImageLabel`s at the same `Position` and `Size` with the same `AnchorPoint`. The main tear line sits at about **y = 108 px** from the top; cropping the top 108–118 px removes the crest, the upper border and the tear line, leaving the crack network below it.

## 3. Audio — `hatch/audio/`

All files are **WAV, 16-bit PCM, 44.1 kHz, mono**. Roblox Creator Hub currently accepts `.wav` audio uploads (along with MP3, OGG and FLAC) under its size and length limits. If your upload flow asks for another format, export OGG or MP3 from the WAV.

Measured with `python3 hatch/build_hatch_assets.py --only verify` (full-scale = 0 dBFS, no clipping, all files contain a real non-silent body):

| File | Length | Peak | RMS | Bytes | Loop? | Purpose and suggested starting `Sound.Volume` |
| --- | ---: | ---: | ---: | ---: | --- | --- |
| `card_hum_loop.wav` | 2.000 s | -6.00 dBFS | -10.80 dBFS | 176,444 | **Yes** | Low buzzing energy bed (55 Hz hum, 110/165/220 Hz buzz, electric crackle). Set `Looped = true`; start at **0.28**. |
| `tick.wav` | 0.240 s | -1.50 dBFS | -17.52 dBFS | 21,212 | No | Crisp system-window tick for each second. Start at **0.35**. |
| `shake_rattle.wav` | 0.550 s | -1.20 dBFS | -14.80 dBFS | 48,554 | No | Card shaking rattle: 15 foil slaps with low paper flutter. Play once per second and raise Volume from **0.25 to 0.70** as the timer runs. |
| `rip_tear.wav` | 1.200 s | -1.00 dBFS | -19.06 dBFS | 105,884 | No | Paper tearing build-up with a sharp snap at about 0.98 s. Start at **0.65** at the rip phase. |
| `burst.wav` | 2.200 s | -1.00 dBFS | -11.37 dBFS | 194,084 | No | Sub impact, explosion crack and a bright rising D-major bell chime. Start at **0.85** at 30 s. |
| `character_appear.wav` | 1.500 s | -1.00 dBFS | -14.67 dBFS | 132,344 | No | Short heroic sting: whoosh, impact, D-major synth hit and glassy bells. Start at **0.70**, about 0.12 s after the burst. |

Notes from the measurements:

- No file is silent. The share of samples below -60 dBFS is 0.14% for the hum (just the quietest trough) and 3.7–7.5% for the one-shots, which are only attack/release tails.
- **Hum loop safety:** every oscillator and tremolo in `card_hum_loop.wav` completes a whole number of cycles in 2.000 s, so the waveform is periodic. The measured wrap step from the last sample to the first is `0.00964` full-scale, below the file's 99.9th-percentile ordinary sample-to-sample step of `0.02577`. It loops without a click in the WAV. Roblox may re-encode on upload, so audition it once in Studio with `Looped = true`.
- All peaks are below 0 dBFS, so no sample is clipped. The hum is intentionally mastered lower (-6 dBFS peak) because it stays on for the whole 30 s.
- Level differences between files are on purpose. Use the suggested volumes above as a starting mix, then adjust in Studio by ear.

## 4. How it fits the 30-second hatch

| Time | Phase | UI layers | Timer | Particles | Audio |
| --- | --- | --- | --- | --- | --- |
| 0.0–0.6 s | Summon | Shadow fades in; halo/ring fade in; card rises and turns from -7° to 0° | Show panel at `30` | Rising streak motes on, low rate | `card_hum_loop` starts looping |
| 0.6–16 s | Float | Card floats; ring spins slowly; halo about 0.40 transparency | Bar shrinks in real time; `30` down to `15` | Motes rise from the ground/card | First `tick` + quiet `shake_rattle` at 0.6 s, then one of each every second; volume creeps up |
| 16–28.4 s | Unstable | `crack_overlay` fades in (starts about 15.6 s, nearly full at 27.6 s); halo grows and brightens; ring spins faster; shake amplitude grows | Bar continues; warning red at 5 s left (`05` down to `01`) | Mote rate rises with intensity | `tick` + louder `shake_rattle`; hum continues |
| 28.4–30 s | Rip | Crop card + crack overlay from the top down to the tear line (`RIP_PIXELS = 118`); small rotation jitter on the overlay | Bar reaches 0; text ends on `00` at burst | Motes rise fast | `rip_tear.wav` starts at 28.4 s; its snap lands near 29.4 s |
| 30.0 s | Burst | Hide card, cracks, halo, ring and timer; show `burst_flash` and expand it while fading | Panel hidden | Stop motes; `Emit` streak + shard bursts | Stop hum; play `burst.wav`; `character_appear.wav` at 30.12 s |
| 30.3 s+ | Character | Shadow fades out; NPC stands up (NPC visual/animation is outside this kit) | — | Let burst particles finish | Let both one-shots ring out |

### Timer bar and countdown text

No timer image is supplied because the system-window timer is cleaner when built from UI instances:

- **Panel:** `Frame`, navy glass `BackgroundColor3 = Color3.fromRGB(5, 20, 40)`, `BackgroundTransparency = 0.12`, `UICorner` radius `12`, `UIStroke` in cyan `#00d4ff` with thickness `1.4`.
- **Bar track:** a dark navy `Frame` across the lower part of the panel (`#0a1932`), `UICorner` radius `5`.
- **Bar fill:** a child `Frame` with `Size = UDim2.fromScale(fraction, 1)` and a `UIGradient` from cyan `#00d4ff` to blue `#1e90ff`.
- **Countdown:** one `TextLabel` above the bar, `Font = Enum.Font.GothamBold`, `TextScaled = true`, `TextColor3 = Color3.fromRGB(0, 212, 255)`. Set `Text = string.format("%02d", math.ceil(secondsLeft))`; the sample counts `30` to `01`, switches to warning red `#ff335f` at 5 seconds left, and sets `00` on the burst frame. `TextStrokeTransparency = 0.35` keeps it readable over bright particles.
- The sample below places the timer panel above the card in the same `BillboardGui`, so it always faces the player and floats with the plot. If you want the timer fixed to the screen instead, move the same panel into a `ScreenGui`; the bar and text code does not change.

## 5. Roblox usage

### Layout in one `BillboardGui`

`BillboardGui.Size = UDim2.fromScale(8, 11)` means **8 studs wide by 11 studs tall** (scale components of a BillboardGui are studs, not screen fractions). All child labels use normal scale/offset inside that 8 x 11 stud box. Anchor the hidden part 5.2 studs above the clicked ground point. Layer order, back to front:

| ZIndex | Layer | Position (scale) | Size (scale) |
| ---: | --- | --- | --- |
| 1 | `shadow_blob` | 0.5, 0.95 | 0.62, 0.28 |
| 2 | `card_glow_halo` | 0.5, 0.54 | 0.70, 0.51 |
| 3 | `energy_ring` | 0.5, 0.54 | 0.725, 0.527 |
| 4 | rank card | 0.5, 0.56 | 0.45, 0.46 |
| 5 | `crack_overlay` | same as card | same as card |
| 6 | `burst_flash` | 0.5, 0.54 | 0.725, 0.527 at burst |
| 7–9 | timer panel, bar, countdown text | 0.5, 0.085 | 0.42, 0.10 |

The card label is 3.6 x 5.06 studs, which is exactly the 512 : 720 aspect. The halo, ring and flash labels are square in studs so their circles stay circular. Use `ScaleType = Enum.ScaleType.Fit` on every image.

### Particle recipes

**Rising energy motes (during the timer):** parent a `ParticleEmitter` to the 1 x 1 x 1 anchor part. Leave its default Box shape; set `EmissionDirection = Enum.NormalId.Top`, `SpreadAngle = Vector2.new(28, 28)`, `Speed = NumberRange.new(2.2, 4.6)`, `Lifetime = NumberRange.new(0.8, 1.4)`, `Orientation = Enum.ParticleOrientation.VelocityParallel`, `Texture = particle_streak.png`, `LightEmission = 1`, `LightInfluence = 0`. Size starts around 0.45 studs, peaks near 1 stud and ends at 0. Transparency starts at 1, hits 0.15 quickly and returns to 1. Raise `Rate` from 10 to 42 as the timer progresses.

**Burst streaks and shards (at 30 s):** create the emitters disabled with `Rate = 0`, then call `Emit(count)` at burst time:

- `Shape = Enum.ParticleEmitterShape.Sphere`
- `ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface`
- `ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward`
- `SpreadAngle = Vector2.new(180, 180)` so the burst is fully radial
- `Orientation = Enum.ParticleOrientation.VelocityParallel` for `particle_streak.png`; `FacingCamera` with random `Rotation` / `RotSpeed` for the shard sprites
- `Speed = NumberRange.new(16, 32)` for streaks, `NumberRange.new(14, 26)` for shards; `Lifetime` 0.28–0.62 s for streaks and 0.45–0.9 s for shards; `Acceleration = Vector3.new(0, -22, 0)` on shards so they arc down
- `Size` in studs is the world size of the square particle texture: streak peak about 1.6 studs, shards about 1.0–1.25 studs
- `Transparency` goes from 0 to 1; `LightEmission = 1`, `LightInfluence = 0`; use white `Color` so the cyan/blue/violet shard art is not re-tinted

Particle `Size` is a `NumberSequence` and `Lifetime` / `Speed` are `NumberRange`s. Assigning a plain number to `Size` or `Lifetime` is a common scripting error.

### Minimal usage script

This is a complete LocalScript (or a ModuleScript required by one) for the visual + sound timeline. It assumes your existing game code has already checked that the player is in their plot and is holding a card. **The IDs in `HATCH_IDS` are the live Roblox uploads from `asset_ids.json`** (creator group `5809182`, uploaded 2026-12-23). `clickPosition` is the `Vector3` of the clicked ground point.

```lua
--!strict
-- HatchAnim.luau — LocalScript (or a ModuleScript required by one).
-- Asset IDs below are the live Roblox uploads. Source table: hatch/asset_ids.json.

local TweenService = game:GetService("TweenService")

local HATCH_IDS = {
    Halo = "rbxassetid://87327778504195",
    Ring = "rbxassetid://78527503737632",
    Cracks = "rbxassetid://103839879956339",
    BurstFlash = "rbxassetid://76453324998174",
    Streak = "rbxassetid://78064507440982",
    ShardCyan = "rbxassetid://73148762438479",
    ShardBlue = "rbxassetid://77210296845841",
    ShardViolet = "rbxassetid://131900901856584",
    Shadow = "rbxassetid://107549164816701",
    CardCommon = "rbxassetid://70879242605548",
    CardRare = "rbxassetid://116947423440498",
    CardEpic = "rbxassetid://97341459973752",
    CardLegendary = "rbxassetid://103113815367403",
    CardMythic = "rbxassetid://109396267923671",
    Hum = "rbxassetid://121259910712580",
    Tick = "rbxassetid://113345106866124",
    Rattle = "rbxassetid://124586510402416",
    Rip = "rbxassetid://93267106735920",
    Burst = "rbxassetid://106641798770235",
    Appear = "rbxassetid://106074845568691",
}

local HATCH_SECONDS = 30
local RIP_START = 28.4
local CARD_WIDTH, CARD_HEIGHT = 512, 720
local CARD_BOTTOM = 0.79 -- bottom edge of the card, in billboard scale
local RIP_PIXELS = 118
local CENTER = Vector2.new(0.5, 0.5)
local CYAN = Color3.fromRGB(0, 212, 255)
local BLUE = Color3.fromRGB(30, 144, 255)
local RED = Color3.fromRGB(255, 51, 95)
local DEEP_NAVY = Color3.fromRGB(5, 20, 40)

local function solidSequence(color: Color3): ColorSequence
    return ColorSequence.new({
        ColorSequenceKeypoint.new(0, color),
        ColorSequenceKeypoint.new(1, color),
    })
end

local WARN_COLOR = solidSequence(RED)
local COOL_COLOR = ColorSequence.new({
    ColorSequenceKeypoint.new(0, CYAN),
    ColorSequenceKeypoint.new(1, BLUE),
})

local function smoothstep(a: number, b: number, x: number): number
    local t = math.clamp((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)
end

local function makeImage(parent: Instance, image: string, position: UDim2, size: UDim2, zIndex: number): ImageLabel
    local label = Instance.new("ImageLabel")
    label.BackgroundTransparency = 1
    label.BorderSizePixel = 0
    label.ScaleType = Enum.ScaleType.Fit
    label.Image = image
    label.AnchorPoint = CENTER
    label.Position = position
    label.Size = size
    label.ZIndex = zIndex
    label.Visible = false
    label.Parent = parent
    return label
end

local function makeSound(parent: Instance, id: string, volume: number, looped: boolean): Sound
    local sound = Instance.new("Sound")
    sound.SoundId = id
    sound.Volume = volume
    sound.Looped = looped
    sound.RollOffMinDistance = 6
    sound.RollOffMaxDistance = 85
    sound.Parent = parent
    return sound
end

local function makeBurstEmitter(
    parent: Instance,
    texture: string,
    speedMin: number,
    speedMax: number,
    lifeMin: number,
    lifeMax: number,
    peakSize: number,
    gravity: number
): ParticleEmitter
    local emitter = Instance.new("ParticleEmitter")
    emitter.Texture = texture
    emitter.Color = solidSequence(Color3.new(1, 1, 1))
    emitter.Enabled = false
    emitter.Rate = 0
    emitter.Shape = Enum.ParticleEmitterShape.Sphere
    emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
    emitter.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
    emitter.SpreadAngle = Vector2.new(180, 180)
    emitter.Speed = NumberRange.new(speedMin, speedMax)
    emitter.Lifetime = NumberRange.new(lifeMin, lifeMax)
    emitter.Acceleration = Vector3.new(0, gravity, 0)
    emitter.Drag = 2.2
    emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
    emitter.Size = NumberSequence.new({
        NumberSequenceKeypoint.new(0, peakSize * 0.35),
        NumberSequenceKeypoint.new(0.25, peakSize),
        NumberSequenceKeypoint.new(1, 0),
    })
    emitter.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0),
        NumberSequenceKeypoint.new(0.65, 0.15),
        NumberSequenceKeypoint.new(1, 1),
    })
    emitter.LightEmission = 1
    emitter.LightInfluence = 0
    emitter.Parent = parent
    return emitter
end

local function createHatch(groundPosition: Vector3, cardImage: string, tint: Color3)
    local anchor = Instance.new("Part")
    anchor.Name = "HatchAnchor"
    anchor.Anchored = true
    anchor.CanCollide = false
    anchor.CanQuery = false
    anchor.CanTouch = false
    anchor.Transparency = 1
    anchor.Size = Vector3.new(1, 1, 1)
    anchor.Position = groundPosition + Vector3.new(0, 5.2, 0)
    anchor.Parent = workspace

    local billboard = Instance.new("BillboardGui")
    billboard.Name = "HatchBillboard"
    billboard.Adornee = anchor
    billboard.Size = UDim2.fromScale(8, 11) -- 8 studs wide, 11 studs tall
    billboard.AlwaysOnTop = false
    billboard.MaxDistance = 75
    billboard.Parent = anchor

    local shadow = makeImage(billboard, HATCH_IDS.Shadow, UDim2.fromScale(0.5, 0.95), UDim2.fromScale(0.62, 0.28), 1)
    local halo = makeImage(billboard, HATCH_IDS.Halo, UDim2.fromScale(0.5, 0.54), UDim2.fromScale(0.70, 0.51), 2)
    local ring = makeImage(billboard, HATCH_IDS.Ring, UDim2.fromScale(0.5, 0.54), UDim2.fromScale(0.725, 0.527), 3)
    local card = makeImage(billboard, cardImage, UDim2.fromScale(0.5, 0.56), UDim2.fromScale(0.45, 0.46), 4)
    local cracks = makeImage(billboard, HATCH_IDS.Cracks, UDim2.fromScale(0.5, 0.56), UDim2.fromScale(0.45, 0.46), 5)
    local flash = makeImage(billboard, HATCH_IDS.BurstFlash, UDim2.fromScale(0.5, 0.54), UDim2.fromScale(0.725, 0.527), 6)

    -- System-window timer panel.
    local timerPanel = Instance.new("Frame")
    timerPanel.Name = "TimerPanel"
    timerPanel.AnchorPoint = CENTER
    timerPanel.Position = UDim2.fromScale(0.5, 0.085)
    timerPanel.Size = UDim2.fromScale(0.42, 0.10)
    timerPanel.BackgroundColor3 = DEEP_NAVY
    timerPanel.BackgroundTransparency = 0.12
    timerPanel.BorderSizePixel = 0
    timerPanel.ZIndex = 7
    timerPanel.Visible = false
    timerPanel.Parent = billboard

    local panelCorner = Instance.new("UICorner")
    panelCorner.CornerRadius = UDim.new(0, 12)
    panelCorner.Parent = timerPanel

    local timerStroke = Instance.new("UIStroke")
    timerStroke.Color = CYAN
    timerStroke.Thickness = 1.4
    timerStroke.Transparency = 0.1
    timerStroke.Parent = timerPanel

    local barBack = Instance.new("Frame")
    barBack.Name = "BarBack"
    barBack.AnchorPoint = CENTER
    barBack.Position = UDim2.fromScale(0.5, 0.74)
    barBack.Size = UDim2.fromScale(0.84, 0.18)
    barBack.BackgroundColor3 = Color3.fromRGB(10, 25, 50)
    barBack.BorderSizePixel = 0
    barBack.ZIndex = 8
    barBack.Parent = timerPanel

    local barBackCorner = Instance.new("UICorner")
    barBackCorner.CornerRadius = UDim.new(0, 5)
    barBackCorner.Parent = barBack

    local barFill = Instance.new("Frame")
    barFill.Name = "BarFill"
    barFill.Size = UDim2.fromScale(1, 1)
    barFill.BackgroundColor3 = Color3.new(1, 1, 1)
    barFill.BorderSizePixel = 0
    barFill.ZIndex = 9
    barFill.Parent = barBack

    local barFillCorner = Instance.new("UICorner")
    barFillCorner.CornerRadius = UDim.new(0, 5)
    barFillCorner.Parent = barFill

    local barGradient = Instance.new("UIGradient")
    barGradient.Color = COOL_COLOR
    barGradient.Parent = barFill

    local countLabel = Instance.new("TextLabel")
    countLabel.Name = "Countdown"
    countLabel.AnchorPoint = CENTER
    countLabel.Position = UDim2.fromScale(0.5, 0.36)
    countLabel.Size = UDim2.fromScale(0.88, 0.56)
    countLabel.BackgroundTransparency = 1
    countLabel.Font = Enum.Font.GothamBold
    countLabel.TextScaled = true
    countLabel.Text = "30"
    countLabel.TextColor3 = CYAN
    countLabel.TextStrokeColor3 = DEEP_NAVY
    countLabel.TextStrokeTransparency = 0.35
    countLabel.ZIndex = 9
    countLabel.Parent = timerPanel

    -- Rising motes: default Box shape means they leave the top face of the anchor and rise.
    local motes = Instance.new("ParticleEmitter")
    motes.Name = "HatchMotes"
    motes.Texture = HATCH_IDS.Streak
    motes.Color = solidSequence(tint)
    motes.Rate = 10
    motes.Lifetime = NumberRange.new(0.8, 1.4)
    motes.Speed = NumberRange.new(2.2, 4.6)
    motes.SpreadAngle = Vector2.new(28, 28)
    motes.EmissionDirection = Enum.NormalId.Top
    motes.Orientation = Enum.ParticleOrientation.VelocityParallel
    motes.Size = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.45),
        NumberSequenceKeypoint.new(0.35, 1.0),
        NumberSequenceKeypoint.new(1, 0.1),
    })
    motes.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1),
        NumberSequenceKeypoint.new(0.15, 0.15),
        NumberSequenceKeypoint.new(1, 1),
    })
    motes.LightEmission = 1
    motes.LightInfluence = 0
    motes.Enabled = false
    motes.Parent = anchor

    -- One-shot burst emitters.
    local streakBurst = makeBurstEmitter(anchor, HATCH_IDS.Streak, 16, 32, 0.28, 0.62, 1.6, 0)
    local shardBurstCyan = makeBurstEmitter(anchor, HATCH_IDS.ShardCyan, 14, 26, 0.45, 0.90, 1.1, -22)
    local shardBurstBlue = makeBurstEmitter(anchor, HATCH_IDS.ShardBlue, 14, 26, 0.45, 0.90, 1.25, -22)
    local shardBurstViolet = makeBurstEmitter(anchor, HATCH_IDS.ShardViolet, 14, 26, 0.45, 0.90, 1.0, -22)

    for _, shard in ipairs({ shardBurstCyan, shardBurstBlue, shardBurstViolet }) do
        shard.Orientation = Enum.ParticleOrientation.FacingCamera
        shard.Rotation = NumberRange.new(0, 360)
        shard.RotSpeed = NumberRange.new(-240, 240)
    end

    local sounds = {
        hum = makeSound(anchor, HATCH_IDS.Hum, 0.28, true),
        tick = makeSound(anchor, HATCH_IDS.Tick, 0.35, false),
        rattle = makeSound(anchor, HATCH_IDS.Rattle, 0.25, false),
        rip = makeSound(anchor, HATCH_IDS.Rip, 0.65, false),
        burst = makeSound(anchor, HATCH_IDS.Burst, 0.85, false),
        appear = makeSound(anchor, HATCH_IDS.Appear, 0.70, false),
    }

    return {
        anchor = anchor,
        billboard = billboard,
        shadow = shadow,
        halo = halo,
        ring = ring,
        card = card,
        cracks = cracks,
        flash = flash,
        timerPanel = timerPanel,
        timerStroke = timerStroke,
        barFill = barFill,
        barGradient = barGradient,
        countLabel = countLabel,
        motes = motes,
        streakBurst = streakBurst,
        shardBurstCyan = shardBurstCyan,
        shardBurstBlue = shardBurstBlue,
        shardBurstViolet = shardBurstViolet,
        sounds = sounds,
    }
end

local function runHatch(groundPosition: Vector3, cardImage: string, tint: Color3)
    local ui = createHatch(groundPosition, cardImage, tint)
    local cardHome = UDim2.fromScale(0.5, 0.56)

    -- Arrival.
    ui.card.Visible = true
    ui.card.ImageTransparency = 1
    ui.card.Position = cardHome + UDim2.fromOffset(0, 28)
    ui.card.Rotation = -7
    ui.halo.Visible = true
    ui.halo.ImageTransparency = 0.7
    ui.ring.Visible = true
    ui.ring.ImageTransparency = 1
    ui.shadow.Visible = true
    ui.shadow.ImageTransparency = 1
    ui.timerPanel.Visible = true
    ui.countLabel.Text = "30"

    TweenService:Create(
        ui.card,
        TweenInfo.new(0.55, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
        { ImageTransparency = 0, Position = cardHome, Rotation = 0 }
    ):Play()
    TweenService:Create(ui.halo, TweenInfo.new(0.6), { ImageTransparency = 0.42 }):Play()
    TweenService:Create(ui.ring, TweenInfo.new(0.6), { ImageTransparency = 0.15 }):Play()
    TweenService:Create(ui.shadow, TweenInfo.new(0.5), { ImageTransparency = 0.2 }):Play()

    ui.sounds.hum:Play()
    ui.motes.Enabled = true
    task.wait(0.6)

    -- Crop the card and crack overlay from the top; the bottom edge stays put.
    local function setCrop(pixels: number)
        local cut = math.clamp(math.floor(pixels), 0, CARD_HEIGHT)
        local remainingFraction = (CARD_HEIGHT - cut) / CARD_HEIGHT
        for _, layer in ipairs({ ui.card, ui.cracks }) do
            layer.AnchorPoint = Vector2.new(0.5, 1)
            layer.Position = UDim2.fromScale(0.5, CARD_BOTTOM)
            layer.Size = UDim2.fromScale(0.45, 0.46 * remainingFraction)
            layer.ImageRectOffset = Vector2.new(0, cut)
            layer.ImageRectSize = Vector2.new(CARD_WIDTH, CARD_HEIGHT - cut)
        end
    end

    local startTime = os.clock()
    local lastFrame = startTime
    local lastSecond = -1
    local ringAngle = 0
    local warningState = false
    local ripStarted = false

    while true do
        local now = os.clock()
        local elapsed = now - startTime
        if elapsed >= HATCH_SECONDS then
            break
        end
        local dt = now - lastFrame
        lastFrame = now
        local progress = elapsed / HATCH_SECONDS
        local remainingTime = HATCH_SECONDS - elapsed
        local secondsLeft = math.ceil(remainingTime)

        -- Timer bar and countdown text.
        ui.barFill.Size = UDim2.fromScale(remainingTime / HATCH_SECONDS, 1)
        if (secondsLeft <= 5) ~= warningState then
            warningState = secondsLeft <= 5
            local liveColor = if warningState then RED else CYAN
            ui.countLabel.TextColor3 = liveColor
            ui.timerStroke.Color = liveColor
            ui.barGradient.Color = if warningState then WARN_COLOR else COOL_COLOR
        end

        if secondsLeft ~= lastSecond then
            lastSecond = secondsLeft
            ui.countLabel.Text = string.format("%02d", secondsLeft)
            ui.sounds.tick:Play()
            ui.sounds.rattle.Volume = 0.25 + 0.45 * progress
            ui.sounds.rattle:Play()
        end

        -- Glow, ring spin and mote rate rise with progress.
        local intensity = smoothstep(0.08, 1.0, progress)
        ui.halo.ImageTransparency = 0.42 - 0.42 * intensity
        local haloScale = 1 + 0.12 * intensity
        ui.halo.Size = UDim2.fromScale(0.70 * haloScale, 0.51 * haloScale)

        local crackAlpha = smoothstep(0.52, 0.92, progress)
        ui.cracks.Visible = crackAlpha > 0
        if not ripStarted then
            ui.cracks.ImageTransparency = 1 - 0.92 * crackAlpha
        end

        ringAngle = (ringAngle + (55 + 230 * intensity) * dt) % 360
        ui.ring.Rotation = ringAngle
        ui.ring.ImageTransparency = 0.15 - 0.15 * intensity
        local ringScale = 1 + 0.05 * intensity
        ui.ring.Size = UDim2.fromScale(0.725 * ringScale, 0.527 * ringScale)

        ui.motes.Rate = 10 + 32 * intensity

        -- Escalating shake, then the top rip.
        local shake = 1 + 11 * intensity * intensity
        local shakeX = math.sin(now * 47) * shake + math.sin(now * 71) * shake * 0.35
        local shakeY = math.cos(now * 39) * shake * 0.55
        local ripProgress = math.clamp((elapsed - RIP_START) / (HATCH_SECONDS - RIP_START), 0, 1)

        if ripProgress <= 0 then
            ui.card.AnchorPoint = CENTER
            ui.card.Position = cardHome + UDim2.fromOffset(shakeX, shakeY)
            ui.card.Rotation = math.sin(now * 31) * shake * 0.12
            if ui.cracks.Visible then
                ui.cracks.AnchorPoint = CENTER
                ui.cracks.Position = ui.card.Position
                ui.cracks.Rotation = ui.card.Rotation
            end
        else
            if not ripStarted then
                ripStarted = true
                ui.sounds.rip:Play()
                ui.cracks.ImageTransparency = 0.08
            end
            setCrop(ripProgress * RIP_PIXELS)
            ui.card.Rotation = 0
            ui.cracks.Rotation = math.sin(now * 43) * 1.4
        end

        task.wait()
    end

    -- Burst frame.
    ui.countLabel.Text = "00"
    ui.card.Visible = false
    ui.cracks.Visible = false
    ui.halo.Visible = false
    ui.ring.Visible = false
    ui.timerPanel.Visible = false
    ui.motes.Enabled = false
    ui.sounds.hum:Stop()
    ui.sounds.burst:Play()
    task.delay(0.12, function()
        ui.sounds.appear:Play()
    end)

    ui.flash.Visible = true
    ui.flash.ImageTransparency = 0
    ui.flash.Size = UDim2.fromScale(0.52, 0.378)
    TweenService:Create(
        ui.flash,
        TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
        { Size = UDim2.fromScale(0.98, 0.7127), ImageTransparency = 1 }
    ):Play()
    task.delay(0.47, function()
        ui.flash.Visible = false
    end)

    ui.streakBurst:Emit(44)
    ui.shardBurstCyan:Emit(10)
    ui.shardBurstBlue:Emit(8)
    ui.shardBurstViolet:Emit(8)

    TweenService:Create(ui.shadow, TweenInfo.new(0.6), { ImageTransparency = 1 }):Play()

    -- Clean up after the longest one-shot (burst.wav, 2.2 s) has finished.
    task.delay(2.5, function()
        ui.billboard:Destroy()
        ui.anchor:Destroy()
    end)
end

-- In your existing click handler, after the plot and held-card checks pass:
runHatch(clickPosition, HATCH_IDS.CardEpic, Color3.fromRGB(157, 78, 221))
```

What this sample does **not** include: the NPC model, its stand-up animation, and the plot/card ownership checks. Those belong to the existing game code. Trigger the NPC stand-up about 0.25–0.35 s after the burst while `burst.wav` and `character_appear.wav` are playing. The sample is a client-side visual and sound timeline; for a multiplayer server, run the same timeline on the server or broadcast it so every player sees the hatch.

## 6. Uploaded Roblox asset IDs

All 20 files in `vfx/`, `cards/` and `audio/` are uploaded as Roblox assets under creator group `5809182` with the Open Cloud Assets API (`POST https://apis.roblox.com/assets/v1/assets`, then poll the operation until `done`). `preview/` was not uploaded. The machine-readable copy is `asset_ids.json`.

| Script slot | File | Type | Asset ID | `rbxassetid://` |
| --- | --- | --- | ---: | --- |
| `Halo` | `vfx/card_glow_halo.png` | Image | 87327778504195 | `rbxassetid://87327778504195` |
| `Ring` | `vfx/energy_ring.png` | Image | 78527503737632 | `rbxassetid://78527503737632` |
| `Cracks` | `vfx/crack_overlay.png` | Image | 103839879956339 | `rbxassetid://103839879956339` |
| `BurstFlash` | `vfx/burst_flash.png` | Image | 76453324998174 | `rbxassetid://76453324998174` |
| `Streak` | `vfx/particle_streak.png` | Image | 78064507440982 | `rbxassetid://78064507440982` |
| `ShardCyan` | `vfx/shard_cyan.png` | Image | 73148762438479 | `rbxassetid://73148762438479` |
| `ShardBlue` | `vfx/shard_blue.png` | Image | 77210296845841 | `rbxassetid://77210296845841` |
| `ShardViolet` | `vfx/shard_violet.png` | Image | 131900901856584 | `rbxassetid://131900901856584` |
| `Shadow` | `vfx/shadow_blob.png` | Image | 107549164816701 | `rbxassetid://107549164816701` |
| `CardCommon` | `cards/common.png` | Image | 70879242605548 | `rbxassetid://70879242605548` |
| `CardRare` | `cards/rare.png` | Image | 116947423440498 | `rbxassetid://116947423440498` |
| `CardEpic` | `cards/epic.png` | Image | 97341459973752 | `rbxassetid://97341459973752` |
| `CardLegendary` | `cards/legendary.png` | Image | 103113815367403 | `rbxassetid://103113815367403` |
| `CardMythic` | `cards/mythic.png` | Image | 109396267923671 | `rbxassetid://109396267923671` |
| `Hum` | `audio/card_hum_loop.wav` | Audio | 121259910712580 | `rbxassetid://121259910712580` |
| `Tick` | `audio/tick.wav` | Audio | 113345106866124 | `rbxassetid://113345106866124` |
| `Rattle` | `audio/shake_rattle.wav` | Audio | 124586510402416 | `rbxassetid://124586510402416` |
| `Rip` | `audio/rip_tear.wav` | Audio | 93267106735920 | `rbxassetid://93267106735920` |
| `Burst` | `audio/burst.wav` | Audio | 106641798770235 | `rbxassetid://106641798770235` |
| `Appear` | `audio/character_appear.wav` | Audio | 106074845568691 | `rbxassetid://106074845568691` |

Notes:

- Every asset returned `state: Active` and `isPublished: true` from the upload operation. Image and Audio were both accepted; the WAV files did not need conversion.
- Moderation is a separate step. Check the current state in Creator Hub before release. An asset that is still `Reviewing` can be slow to load or fail to load in a live game.
- Two extra early test uploads exist in the group and are **not** used: `75664644684880` ("Hatch Test VFX", a copy of `shard_cyan.png`) and `86721292894018` ("Hatch Tick Test", a copy of `tick.wav`). Ignore or delete them in Creator Hub.
- Roblox re-encodes uploaded audio. The measurements in section 3 describe the source WAVs, not the Roblox copies.

## 7. Upload checklist for Azm

1. The 9 PNGs in `vfx/`, the 5 PNGs in `cards/`, and the 6 WAVs in `audio/` are already uploaded (section 6). `preview/` is not uploaded; upload it only if you want the review sheets in Studio.
2. `HATCH_IDS` in the script above already holds the real IDs. If you re-upload a file, update its slot from `asset_ids.json`.
3. Use the macro position/scale from section 5, then adjust the stud size for your plot scale. The 512 x 720 overlay must stay 1:1 with the card label.
4. Audition the six sounds in Studio. Roblox re-encodes uploads; the WAV measurements here describe the source files.
5. Set `Sound.Looped = true` only on the hum. Leave it false on the five one-shots.
6. Check Creator Hub moderation for all 20 assets before release.

## 8. What was checked

- **Images:** opened all five cards individually, plus the VFX, cards, mock-up and audio review sheets. Confirmed the rank colours, pack/book/crystal motif, wordless cards, transparent sprite edges and the crack-overlay alignment over the card.
- **Alpha:** every VFX PNG has border alpha `0`; the cards have border alpha `0` outside their outer glow.
- **Audio:** measured duration, sample count, peak dBFS, RMS dBFS and the silent-sample share for all 6 WAVs; checked the hum wrap step against its normal sample-to-sample step. No clipping and no silent file.
- **Roblox uploads:** uploaded all 20 files (14 Image, 6 Audio) as group `5809182` assets and polled every operation to `done`. All returned `Active`; no upload failed.
- **Not done:** no Roblox Studio run, so the uploaded copies were not played in-engine. Particle look, final in-game scale, the re-encoded audio, and moderation of assets still under review were not checked. The NPC model/animation is not part of this kit.

## Preview files — `hatch/preview/` (review only)

These review sheets exist only in the local kit folder; they are not committed to the Git repo and are not game assets.

| File | Bytes | Shows |
| --- | ---: | --- |
| `vfx_sheet.png` | 575,799 | All 9 VFX sprites on a checker plate with names and sizes |
| `cards_sheet.png` | 537,449 | All 5 rank cards side by side with rank names and trim hexes |
| `hatch_mockup.png` | 405,934 | Epic card floating with halo + ring, the same card with crack overlay, and the burst flash |
| `audio_sheet.png` | 308,463 | Waveform and 40 Hz–16 kHz spectrogram for each WAV, with peak/RMS |
