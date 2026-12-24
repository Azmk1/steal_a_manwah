# MUSIC_V73 - 0.73.0 (Roblox v65) Zone Music Loop Pass

This is the 0.73.0 zone music pass: six seamless stereo music loops, one per zone, matched to each zone's accent colour and mood. They replace the six short 27-29 s `zone_pN_loop` tracks as the zone music and are wired in `Place1.rbxl` (live build 0.73.0, Roblox v65). No price, income, Speed value, look, save field or other sound changed. No vocals, no paid items, no Robux.

## The six tracks

| Zone | Accent | Slot | Track asset id | Key, BPM, bars | Length | Size | Loudness | Peak (sample / true) | Seam jump | Local max step | Seam ratio | Seam gap |
| --- | --- | --- | --- | --- | ---: | ---: | ---: | --- | ---: | ---: | ---: | ---: |
| p The Sound of Your Heart | `#FF8A2B` | `zone_p1_music` | `rbxassetid://104537834845125` | D major, 100.0 BPM, 28 bars | 67.200 s | 1,160,321 B | -18.00 LUFS | -2.35 / -2.30 dBFS | -46.48 dBFS | -21.63 dBFS | 0.06 | +6.30 dB |
| p Lookism | `#00D4FF` | `zone_p2_music` | `rbxassetid://115508008193717` | E minor, 108.0 BPM, 28 bars | 62.222 s | 688,657 B | -18.00 LUFS | -8.26 / -8.30 dBFS | -52.28 dBFS | -40.69 dBFS | 0.26 | +0.28 dB |
| p Wind Breaker | `#C8F53A` | `zone_p3_music` | `rbxassetid://79910980256158` | G major, 140.0 BPM, 38 bars | 65.143 s | 1,061,282 B | -18.00 LUFS | -3.07 / -2.90 dBFS | -53.59 dBFS | -36.15 dBFS | 0.13 | +6.72 dB |
| p Noblesse | `#5B33D6` | `zone_p4_music` | `rbxassetid://113075457265938` | D minor (harmonic), 90.0 BPM, 28 bars | 74.667 s | 788,793 B | -18.00 LUFS | -4.65 / -4.60 dBFS | -47.99 dBFS | -41.36 dBFS | 0.47 | +3.69 dB |
| p Tower of God | `#14C7B0` | `zone_p5_music` | `rbxassetid://129948968344177` | E dorian, 84.0 BPM, 27 bars | 77.143 s | 868,474 B | -18.00 LUFS | -5.89 / -5.90 dBFS | -45.27 dBFS | -40.84 dBFS | 0.60 | +2.81 dB |
| p Solo Leveling | `#F0384B` | `zone_p6_music` | `rbxassetid://97635287825546` | D minor, 130.0 BPM, 36 bars | 66.462 s | 1,010,144 B | -18.00 LUFS | -1.81 / -1.70 dBFS | -53.51 dBFS | -18.66 dBFS | 0.02 | +5.18 dB |

Zone to track map: `AudioLogic.ZoneLoopTracks` in `ReplicatedStorage.AudioLogic` (`zone_p1_music` .. `zone_p6_music`). Ids are recorded in `audio/asset_ids_v73.json` (the v73 manifest, with duration, loudness, peak and seam numbers for each track), in `audio/asset_ids.json` (key `musicV73Loops`) and in `audio/audio_allow_list_v73.json`. All six are Roblox **Approved**, state **Active**, uploaded as Audio to creator group `5809182`.

Source files: the score and synth are `audio/gen_music_v73.py`; the rendered loops are `audio/v73/zone_p1_music.ogg` .. `zone_p6_music.ogg`; the measured numbers are in `audio/v73/build_report_v73.json`.

## Format and loudness rules

- 60 to 90 seconds each (shortest 62.222 s, longest 77.143 s).
- OGG Vorbis (libvorbis quality 5), 44.1 kHz stereo.
- Every track mastered to **-18.0 LUFS** integrated (ffmpeg `ebur128`, all six measured -18.00 LUFS) and kept under **-1.5 dBFS** peak on the encoded OGG (sample peak -2.35 to -8.26 dBFS; true peak under -1.8 dBFS).
- No vocals; the mixes sit under the existing one-shot effects, and the music plays on the Music SoundGroup (default 0.35, same as before).

## Seam (loop join)

Every loop renders circularly: note tails, echoes and drones that pass the end fold back over the start, so sample N-1 flows into sample 0. The seam is measured on the **decoded uploaded OGG** (ffmpeg `f32le`), not on the pre-encode source:

- **Seam jump** = `max(|x[0] - x[N-1]|)` across both channels, in dBFS.
- **Local max step** = largest natural sample-to-sample step in the first and last 2 ms (the step right after sample 0 is skipped, so a click cannot hide behind it).
- **Seam ratio** = seam jump / local max step. A value of 1.00 or less means the join is no bigger than the waveform's own movement: no click. All six are 0.02 to 0.60.
- **Seam gap** = RMS of the 20 ms window across the seam minus whole-track RMS. A gap would be far quieter than the track (below -3 dB). All six are +0.28 to +6.72 dB (the seam sits on a bar downbeat, so it is louder, not quieter: no gap).

The seam numbers are in the table above and in `audio/asset_ids_v73.json` under `build.<slot>.seam`.

## Rebuild and upload commands

The exact rebuild command (from the repo root):

```sh
cd audio && PYTHONPATH=/tmp/pylib72 python3 gen_music_v73.py
```

- Needs `python3` with `numpy` (`pip install numpy` if missing; `/tmp/pylib72` holds the workspace copy) and `ffmpeg`/`ffprobe` on PATH with `libvorbis` (ffmpeg 7.0.2 was used).
- `--only p1` builds one zone. A full run takes about 50 s. The script rewrites the six OGG files and `audio/v73/build_report_v73.json`, and fails if a track misses the length, loudness, peak or seam rules.

Upload (same Open Cloud path as the other audio: `POST https://apis.roblox.com/assets/v1/assets`, then poll the operation; `ROBLOX_API_KEY` comes from the environment only):

```sh
cd audio && python3 upload_music_v73.py            # upload missing loops
cd audio && python3 upload_music_v73.py --refresh  # re-check moderation
```

Each upload records `rbxassetid`, `assetId`, `operationId`, moderation and measured values in `audio/asset_ids_v73.json`, updates `musicV73Loops` in `audio/asset_ids.json`, and rewrites `audio/audio_allow_list_v73.json`.

## Place wiring (0.73.0)

- **One Sound per zone under SoundService**: `SamMusic_zone_p1_music` .. `SamMusic_zone_p6_music`, each `Looped = true`, `Volume = 0`, `SoundGroup = Music`, `SoundId` = the zone's v73 id. `AudioController` finds and reuses that Sound by name instead of creating a new one, so there is exactly one Sound per zone.
- **Only the current zone's track plays**: `AudioLogic.musicTrackForPosition` returns `zone_pN_music` in lane N; safe areas and plots keep `base_loop`. `AudioController.setMusicTrack` switches only when the track changes.
- **1.5 s crossfade on a zone change**: the existing `AudioLogic` crossfade state machine fades the old track out and the new one in over `CrossfadeSeconds = 1.5`. When the fade ends the old Sound is paused at volume 0. On a zone change the controller also pauses any other music Sound that is still audible (except the track fading out in this crossfade), so a zone change never leaves two tracks playing. Walking back resumes the earlier track from where it paused (no restart).
- **Pause when the game is not focused**: `UserInputService.WindowFocusReleased` pauses every playing music Sound; `UserInputService.WindowFocused` resumes only the current track from its saved position. A zone change while unfocused queues the new track paused until focus returns.
- **Mute and volume setting**: music uses the existing `Music` SoundGroup, so the SETTINGS Mute toggle and the Music volume slider (and master volume) control it exactly as before: mute sets the group to 0; Music slider 0 sets it to 0; a saved value controls it after rejoin. No new remote or saved field.
- **SLOW MODE**: while SLOW MODE is on, `AudioLogic.applySlowMode` plays `base_loop` instead of the zone track (same as the 0.45.0 behaviour); music keeps playing and crossfading with one track, and walk speed, coins and income are unchanged.
- **Fallback**: if a v73 track fails to load, the matching old `zone_pN_loop` plays; if that fails too, `zone_loop`. Preload checks `SoundIds`, `SoundIdsV2` and `SoundIdsV73`.
- Place patch: `devtools/musicv73/apply_musicv73.luau` (dry run by default, `--apply` writes `Place1.rbxl`, a second run reports "no changes"). It writes `AudioLogic`, `AudioController`, `GameConfig` (`Version = "0.73.0"`) and the six Sounds, and sets the `MusicV73` attribute on SoundService.

## Tests and checks

- `devtools/tests/musicv73_tests.luau` (11 tests, listed in `devtools/verify.mjs`): all six ids in the manifest, audio manifest, allow list, `AudioLogic` and the place; one Sound per zone under SoundService with the right id, Looped and Music group; AudioController reuse, focus pause/resume, single-track guard, SLOW MODE and fallback wiring; only one music track at a time across every zone change, rapid mid-fade switches and SLOW MODE; a zone change crossfades 1.5 s and pauses the old track at 0; mute silences music; Music volume 0 and master volume 0 silence music; a seam-detector fixture proves a click and a gap are caught; and for every one of the six uploaded OGG files: OGG Vorbis 44.1 kHz stereo, 60-90 s, -18.0 LUFS (ebur128), peak under -1.5 dBFS (true and sample peak), seam ratio 1.02 or less and seam gap -3 dB or more, matching the manifest and build report.
- Existing audio tests updated for the new zone track names (`audio_tests`) and version pins moved to 0.73.0.
- Full gate: `cd devtools && ./verify.sh` must end `OVERALL: PASS`.

## What to listen for on a phone

Play on a phone with the sound on and headphones if you have them:

1. **Zone 1 (orange, warm and bouncy)** then walk into **Zone 2 (cyan, cool and sleek)**: the old track fades out over about 1.5 s while the new one fades in. You should never hear two tracks at once after the fade, and no click or gap.
2. **Zone 3 (lime, fast and bright)**: the tempo and arpeggio should feel faster and brighter than Zone 2.
3. **Zone 4 (purple, regal and dark)**: slow organ-like chords and a plucked melody; **Zone 5 (teal, deep and mysterious)**: low drone with far bells; **Zone 6 (red, hard and tense)**: pulsing bass and a hard kick.
4. **Loop seam**: stay in one zone for one full loop (62-77 s). Listen for a smooth pass through the downbeat with no silence and no pop.
5. **Walk back to Zone 1**: the track resumes from where it paused (it does not restart).
6. **Settings**: drag Music to 0 (silence), back up; tap Mute (all sound silent, music included), unmute; leave and rejoin to confirm the saved volume.
7. **Alt-Tab / leave the app**: music pauses; come back and it resumes. On a phone, pull down the notification shade or switch apps and return.
8. **SLOW MODE on**: music still plays (the base loop) and crossfades; walk speed is the same.
9. **Effects still clear**: footsteps, coins, buys, hatch sounds and the guardian alarm should stay audible over the music.

## Limits (not verified headless)

- No Studio or phone playtest was possible in the cloud: focus pause, the crossfade by ear, the real loop seam on the Roblox audio engine and phone loudness are **not tested in Studio**; the checks above are file measurements, code checks and Lune tests.
- The loudness and seam numbers are measured on the source OGG files that were uploaded (ffmpeg decodes the OGG). Roblox re-encodes audio on upload, so the live stream can differ by a small amount; the manual phone listen is the final check.
