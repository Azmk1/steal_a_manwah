# imageio-ffmpeg (bundled ffmpeg)

- URL: https://github.com/imageio/imageio-ffmpeg
- Licence: BSD-2-Clause (package); bundled ffmpeg binaries follow their own LGPL/GPL terms.
- What it does: Python package that bundles a static ffmpeg binary, so the trailer and shorts scripts can encode H.264/AAC MP4s without a system ffmpeg install.
- Verdict: keep
- Tested: 2026-12-23 - installed imageio-ffmpeg 0.8.2 from PyPI; `get_ffmpeg_exe()` returned the bundled path and `ffmpeg -version` printed `ffmpeg version n9.0.2`. No MP4 encode run here.
- Use: `pip install imageio-ffmpeg`; scripts call `imageio_ffmpeg.get_ffmpeg_exe()` and pipe raw frames into it.
- Reach for it when: A script must encode or mux video on a headless machine where ffmpeg is not installed.
