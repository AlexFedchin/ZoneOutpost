"""Combine a folder of screenshots into one labelled sheet, so they can be checked in a single look.

    python dev/contact.py <folder> [name-filter]

Writes <folder>/_sheet.jpg (a few thousand tokens to view, instead of that much per image).
"""
import math, pathlib, sys
from PIL import Image, ImageDraw

WIDTH = 1500

def main() -> int:
    folder = pathlib.Path(sys.argv[1])
    want = sys.argv[2] if len(sys.argv) > 2 else ""
    shots = sorted(p for p in folder.iterdir()
                   if p.suffix.lower() in (".jpg", ".png") and p.stem != "_sheet" and want in p.stem)
    if not shots:
        print("no images in", folder)
        return 1
    cols = min(3, math.ceil(math.sqrt(len(shots))))
    cell = WIDTH // cols
    thumbs = []
    for p in shots:
        with Image.open(p) as im:
            im = im.convert("RGB")
            im.thumbnail((cell, cell))
        ImageDraw.Draw(im).text((6, 4), p.stem, fill="white", stroke_width=2, stroke_fill="black", font_size=16)
        thumbs.append(im)
    rows = [thumbs[i:i + cols] for i in range(0, len(thumbs), cols)]
    heights = [max(t.height for t in r) for r in rows]
    sheet = Image.new("RGB", (cell * cols, sum(heights)))
    y = 0
    for row, h in zip(rows, heights):
        for x, t in enumerate(row):
            sheet.paste(t, (x * cell, y))
        y += h
    out = folder / "_sheet.jpg"
    sheet.save(out, quality=85)
    print(out, f"{len(shots)} images, {sheet.width}x{sheet.height}")
    return 0

if __name__ == "__main__":
    sys.exit(main())
