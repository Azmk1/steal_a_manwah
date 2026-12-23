# Steal a Manhwa Pack audio pack v2

17 new sounds for Steal a Manhwa Pack: six zone music loops, five stingers, five gameplay
sounds and one soft Mythic victory jingle. All are 44.1 kHz, 16-bit PCM, mono WAV and stay
under the upload caps: under 30 s and under 3 MB each. They are uploaded as Audio assets to
creator group 5809182 with the Roblox Open Cloud Assets API; ids are in `audio/asset_ids_v2.json`.
`Place1.rbxl`, `blender/` and `promo/` are not touched by this pack.

## Notes

- **Loop length.** The brief asked for loops of about 45 s and also for every file to stay under
  30 s and under 3 MB. The caps win, so each zone loop is the longest whole-bar phrase that fits:
  27.4 s to 29.4 s. Loops render circularly (notes, echoes, reverb and the limiter wrap around the
  end), so the last sample flows into the first without a seam.
- **Loudness.** The v1 ids file (`audio/asset_ids.json`) records only peak dBFS for the existing
  sounds (`zone_loop` -5.91 dBFS). All six v2 loops are mastered to peak -5.91 dBFS and to the same
  integrated loudness, -16.0 LUFS (BS.1770-style K-weighted, gated 400 ms blocks, mono), so they
  match each other and the existing zone loop.
- **Rank colours.** Common greyscale, rare blue, epic purple, legendary gold, mythic red. The
  `hatch_rare` (blue), `hatch_epic` (purple), `hatch_legendary` (gold) and `mythic_victory` (red)
  sounds follow those rank moods.

## Zone music loops (seamless, loop = true)

| Slot | Zone | Mood | Key, BPM, bars | Length | Peak | Loudness | Size | Asset id |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `zone_p1_loop` | p1 The Sound of Your Heart | Bright, playful pop | D major, 132 BPM, 16 bars | 29.091 s | -5.91 dBFS | -16.02 LUFS | 2.57 MB | `rbxassetid://73515183282614` |
| `zone_p2_loop` | p2 Lookism | Street, cool beat | E minor, 98 BPM, 12 bars | 29.388 s | -5.91 dBFS | -16.01 LUFS | 2.59 MB | `rbxassetid://120013562110208` |
| `zone_p3_loop` | p3 Wind Breaker | Fast bike courier city energy | G minor, 174 BPM, 21 bars | 28.966 s | -5.91 dBFS | -16.01 LUFS | 2.55 MB | `rbxassetid://72463393497041` |
| `zone_p4_loop` | p4 Noblesse | Dark noble, strings, slow | D minor, 68 BPM, 8 bars | 28.235 s | -5.91 dBFS | -16.02 LUFS | 2.49 MB | `rbxassetid://117632118765371` |
| `zone_p5_loop` | p5 Tower of God | Mystic, climbing tension | E minor, 100 BPM, 12 bars | 28.800 s | -5.91 dBFS | -16.01 LUFS | 2.54 MB | `rbxassetid://139123166328193` |
| `zone_p6_loop` | p6 Solo Leveling | Shadow gate, heavy, epic | D minor, 140 BPM, 16 bars | 27.429 s | -5.91 dBFS | -16.02 LUFS | 2.42 MB | `rbxassetid://85143639472695` |

## Stingers

| Slot | Rank feel | Length | Peak | Loudness | Asset id |
| --- | --- | --- | --- | --- | --- |
| `hatch_rare` | Rare, blue | 2.20 s | -2.00 dBFS | -17.3 LUFS | `rbxassetid://108316443233782` |
| `hatch_epic` | Epic, purple | 3.00 s | -1.80 dBFS | -16.2 LUFS | `rbxassetid://126341345083039` |
| `hatch_legendary` | Legendary, gold | 3.60 s | -1.50 dBFS | -18.2 LUFS | `rbxassetid://73938070713857` |
| `rebirth` | Rebirth, white-gold swell | 3.80 s | -1.60 dBFS | -21.0 LUFS | `rbxassetid://123094375600858` |
| `level_up` | Level up, cyan | 2.10 s | -2.00 dBFS | -15.6 LUFS | `rbxassetid://84177179195001` |

## Gameplay sounds

| Slot | Use | Length | Peak | Asset id |
| --- | --- | --- | --- | --- |
| `zone_gate_open` | zone gate unlocks and slides open (rumble, clunk, slide, chime) | 1.60 s | -2.20 dBFS | `rbxassetid://105854041508846` |
| `pack_land` | card pack tossed onto your plot ground (whoosh, paper slap, flutter) | 0.52 s | -2.40 dBFS | `rbxassetid://80925751424332` |
| `struggle_tick` | short creak and paper tick looped while pulling a card | 0.17 s | -3.20 dBFS | `rbxassetid://138965277715231` |
| `guardian_growl` | 3 s layered growl played under `guardian_alarm` when a guardian wakes | 3.00 s | -2.60 dBFS | `rbxassetid://115947976559526` |
| `ui_toggle` | soft two-tone tick for toggles and switches | 0.11 s | -4.00 dBFS | `rbxassetid://83617196210951` |

## Mythic victory jingle

| Slot | Rank feel | Length | Peak | Loudness | Asset id |
| --- | --- | --- | --- | --- | --- |
| `mythic_victory` | Mythic, red: soft harp and bell melody in D major with warm pad and choir, no drums | 6.00 s | -4.50 dBFS | -16.80 LUFS | `rbxassetid://96998423263907` |

## Files

| File | Purpose |
| --- | --- |
| `audio/gen_audio_v2.py` | Builds all 17 WAVs into `audio/v2/` (or `--out`), checks the caps and loudness targets, writes `build_report_v2.json`. `--only <slot>` builds a subset, `--report` re-measures existing WAVs. |
| `audio/synth_v2.py` | Pure standard-library synth: wavetable voices, additive bells, noise, drums, filters, reverb, echo, limiter, BS.1770 loudness meter, WAV I/O. |
| `audio/gen_v2_common.py` | Shared mastering targets (-5.91 dBFS, -16.0 LUFS), swing, pump, growl roughness and band profile. |
| `audio/gen_v2_music_a.py` | Builders for `zone_p1_loop` and `zone_p2_loop`. |
| `audio/gen_v2_music_b.py` | Builders for `zone_p3_loop` and `zone_p4_loop`. |
| `audio/gen_v2_music_c.py` | Builders for `zone_p5_loop` and `zone_p6_loop`. |
| `audio/gen_v2_stingers.py` | Builders for `hatch_rare`, `hatch_epic`, `hatch_legendary`, `rebirth`, `level_up`. |
| `audio/gen_v2_gameplay.py` | Builders for `zone_gate_open`, `pack_land`, `struggle_tick`, `guardian_growl`, `ui_toggle`, `mythic_victory`. |
| `audio/upload_audio_v2.py` | Uploads WAVs to group 5809182 as Audio with `ROBLOX_API_KEY` (env secret only), polls the operation, saves ids to `audio/asset_ids_v2.json`. `--refresh` re-checks moderation, `--dry-run` prints the plan, `--only <slot>` picks slots. |
| `audio/asset_ids_v2.json` | Uploaded ids and per-slot metadata (length, size, peak, LUFS, moderation, state, operation id). |

The WAV files (`audio/v2/`) are build output and are not committed.

## Run

```sh
cd audio
python gen_audio_v2.py          # builds audio/v2/**/*.wav and audio/v2/build_report_v2.json
python upload_audio_v2.py       # needs ROBLOX_API_KEY with asset:write for group 5809182
python upload_audio_v2.py --refresh
```

Python 3.10+ with the standard library only (no pip packages). On Windows use
`devtools\.venv\Scripts\python.exe` or any Python 3.10+.

## Results

Uploaded: 17 of 17. Moderation: Approved 17. States: Active.
