"""Tile several preview PNGs into one contact sheet for quick visual review.

  blender/blender --background --factory-startup --python blender/tools/contact_sheet.py -- \
      --out blender/out/sheet_1.png --cols 4 --tile 340x255 a.png b.png c.png ...
"""
import argparse
import sys

import bpy
import numpy as np


def load_resized(path, tw, th):
    img = bpy.data.images.load(path)
    w, h = img.size
    px = np.empty(w * h * 4, dtype=np.float32)
    img.pixels.foreach_get(px)
    arr = px.reshape(h, w, 4)[::-1]  # top row first
    ys = (np.arange(th) * (h / th)).astype(np.int32)
    xs = (np.arange(tw) * (w / tw)).astype(np.int32)
    small = arr[ys][:, xs]
    bpy.data.images.remove(img)
    return small[:, :, :3]


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=True)
    ap.add_argument("--cols", type=int, default=4)
    ap.add_argument("--tile", default="340x255")
    ap.add_argument("--pad", type=int, default=6)
    ap.add_argument("images", nargs="+")
    args = ap.parse_args(argv)
    tw, th = (int(x) for x in args.tile.lower().split("x"))
    cols = args.cols
    rows = (len(args.images) + cols - 1) // cols
    pad = args.pad
    W = cols * tw + (cols + 1) * pad
    H = rows * th + (rows + 1) * pad
    sheet = np.zeros((H, W, 3), dtype=np.float32)
    sheet[:, :] = (0.06, 0.06, 0.08)
    for i, path in enumerate(args.images):
        r, c = divmod(i, cols)
        tile = load_resized(path, tw, th)
        y0 = pad + r * (th + pad)
        x0 = pad + c * (tw + pad)
        sheet[y0:y0 + th, x0:x0 + tw] = tile
    rgba = np.ones((H, W, 4), dtype=np.float32)
    rgba[:, :, :3] = np.clip(sheet[::-1], 0.0, 1.0)  # back to bottom row first
    out = bpy.data.images.new("contact_sheet", width=W, height=H, alpha=False)
    out.pixels.foreach_set(rgba.ravel())
    out.filepath_raw = args.out
    out.file_format = "PNG"
    out.save()
    print("SHEET_OK", args.out, f"{W}x{H}", "tiles", len(args.images))


if __name__ == "__main__":
    main()
