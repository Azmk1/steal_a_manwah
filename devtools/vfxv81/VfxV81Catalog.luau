--!strict
-- VfxV81Catalog: pure data loader for the VFX V81 stage 1, stage 2 and stage 3 effects.
-- No Roblox APIs. Each effect is one ModuleScript in the sibling `effects` folder.
-- Version label stays 0.0.0: this is design and tooling, not a release.

export type Range = { min: number, max: number }
export type NumStep = { t: number, v: number }
export type ColorStep = { t: number, rgb = { number } }
