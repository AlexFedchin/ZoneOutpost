"""Installer artwork from the game's own title screen.

    python dev/release/art.py <out folder>

Writes wizard.bmp (the tall strip on the first and last pages, 410x797) and
small.bmp (the corner badge on the other pages, 138x140), both sized for 250%
screens: Inno Setup scales them down.
"""
import pathlib, sys
from PIL import Image, ImageDraw, ImageFilter, ImageEnhance

ROOT = pathlib.Path(__file__).resolve().parents[2]
title = Image.open(ROOT / "dev/release/title_art.jpg").convert("RGB")   # the rusted title (1600x900, letterboxed)
W, H = 410, 797
BG = (14, 11, 8)

def fade(im: Image.Image, top: int, bottom: int) -> Image.Image:
    """Fade an image's top and bottom edges into the background."""
    mask = Image.new("L", im.size, 255)
    d = ImageDraw.Draw(mask)
    for y in range(top):
        d.line([(0, y), (im.width, y)], fill=int(255 * y / top))
    for y in range(bottom):
        d.line([(0, im.height - 1 - y), (im.width, im.height - 1 - y)], fill=int(255 * y / bottom))
    out = Image.new("RGB", im.size, BG)
    out.paste(im, (0, 0), mask)
    return out

def word(box, width: int):
    """A word of the title with its own haze, and a mask that feathers its edges."""
    im = title.crop(box)
    im = im.resize((width, round(im.height * width / im.width)), Image.LANCZOS)
    mask = Image.new("L", im.size, 0)
    ImageDraw.Draw(mask).rectangle([14, 10, im.width - 15, im.height - 11], fill=255)
    return im, mask.filter(ImageFilter.GaussianBlur(7))

def wizard() -> Image.Image:
    # the sepia haze over the district, stretched to fill the strip
    img = title.crop((380, 120, 800, 340)).resize((W, H), Image.LANCZOS).filter(ImageFilter.GaussianBlur(6))
    # the blocks of flats and the cooling towers, from below the title
    city = title.crop((560, 480, 960, 785))
    city = city.resize((W, round(city.height * W / city.width)), Image.LANCZOS)
    m = Image.new("L", city.size, 255)
    d = ImageDraw.Draw(m)
    for y in range(140):
        d.line([(0, y), (W, y)], fill=int(255 * y / 140))
    img.paste(city, (0, H - city.height), m)
    # the title, ZONE above OUTPOST, with the haze it was drawn on
    zone, zm = word((160, 350, 620, 492), 300)
    outpost, om = word((660, 350, 1444, 492), 390)
    img.paste(zone, ((W - zone.width) // 2, 120), zm)
    img.paste(outpost, ((W - outpost.width) // 2, 120 + zone.height - 18), om)
    # darker towards the edges and the bottom, like the game's vignette
    shade = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(shade)
    for y in range(H):
        t = max(0.0, (y - H * 0.55) / (H * 0.45))
        d.line([(0, y), (W, y)], fill=int(150 * t * t))
    img = Image.composite(Image.new("RGB", (W, H), BG), img, shade)
    return ImageEnhance.Contrast(img).enhance(1.08)

def small() -> Image.Image:
    icon = Image.open(sys.argv[2] if len(sys.argv) > 2 else ROOT / "game/icon.png").convert("RGBA")
    out = Image.new("RGB", (138, 140), (255, 255, 255))
    icon = icon.resize((132, 132), Image.LANCZOS)
    out.paste(icon, (3, 4), icon)
    return out

if __name__ == "__main__":
    out = pathlib.Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    wizard().save(out / "wizard.bmp")
    wizard().save(out / "wizard.png")
    small().save(out / "small.bmp")
    print("wrote", out)
