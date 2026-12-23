# Tarmac

- URL: https://github.com/Roblox/tarmac
- Licence: MIT
- What it does: Roblox's asset manager that syncs local image, audio and model files into a Rojo project and uploads changed assets through Open Cloud, with content hashes so unchanged files are skipped.
- Verdict: keep
- Tested: 2026-12-23 - downloaded v0.8.2 Linux binary; `tarmac --version` printed `tarmac 0.8.2`; `tarmac --help` listed subcommands and the `--api-key` / `--auth` options. No upload run (needs an API key).
- Use: `tarmac --api-key "$ROBLOX_API_KEY" sync` (with a `tarmac.toml` in the project root)
- Reach for it when: A Rojo project needs local model or texture files uploaded and kept in sync without hand-copying asset ids.
