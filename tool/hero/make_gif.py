"""Turns the frames from record.py into the README GIF.

    python tool/hero/make_gif.py build/hero doc/hero.gif
"""
import sys
from pathlib import Path

from PIL import Image

CROP_HEIGHT = 640  # the form; the keyboard list below it isn't part of the story

src, dst = Path(sys.argv[1]), Path(sys.argv[2])
files = sorted(src.glob("f*.png"))
frames = []
for f in files:
    im = Image.open(f).convert("RGB")
    frames.append(im.crop((0, 0, im.width, min(CROP_HEIGHT, im.height))))
palette = frames[len(frames) // 2].quantize(colors=64, method=Image.Quantize.MEDIANCUT)
quantized = [f.quantize(palette=palette, dither=Image.Dither.NONE) for f in frames]
out, durations = [], []
for q in quantized:
    if out and q.tobytes() == out[-1].tobytes():
        durations[-1] += 83
    else:
        out.append(q)
        durations.append(83)
durations[-1] += 1500
dst.parent.mkdir(parents=True, exist_ok=True)
out[0].save(dst, save_all=True, append_images=out[1:], duration=durations, loop=0, optimize=True, disposal=1)
print(f"{len(out)} frames, {dst.stat().st_size // 1024} KB -> {dst}")
