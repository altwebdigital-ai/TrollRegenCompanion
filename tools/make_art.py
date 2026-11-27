"""Draws the Skin's rounded art into Art/ as 32-bit TGA files (power-of-two sides).

White shapes, tinted in game with SetVertexColor:
  card.tga    32x32  a filled rounded box, 8 px corners (a quarter of the side)
  line.tga    32x32  the same box's 1 px outline
  shadow.tga  64x64  a soft blurred box, 24 px corners (3/8 of the side)
  grain.tga   64x64  faint paper grain, tiles seamlessly

Run from the add-on folder:  python tools/make_art.py
"""
import os
import random

from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "Art")
SS = 8  # supersampling for smooth corners


def rounded(size, radius, outline=None):
    big = Image.new("L", (size * SS, size * SS), 0)
    d = ImageDraw.Draw(big)
    box = (0, 0, size * SS - 1, size * SS - 1)
    if outline:
        d.rounded_rectangle(box, radius * SS, outline=255, width=int(outline * SS))
    else:
        d.rounded_rectangle(box, radius * SS, fill=255)
    return big.resize((size, size), Image.LANCZOS)


def white(alpha):
    img = Image.new("RGBA", alpha.size, (255, 255, 255, 0))
    img.putalpha(alpha)
    return img


def save(img, name):
    img.save(os.path.join(OUT, name), format="TGA", compression=None)


def main():
    save(white(rounded(32, 8)), "card.tga")
    save(white(rounded(32, 8, outline=1)), "line.tga")

    # shadow: a box inset in the file, blurred out to its edges
    a = Image.new("L", (64, 64), 0)
    ImageDraw.Draw(a).rounded_rectangle((12, 12, 51, 51), 10, fill=255)
    save(white(a.filter(ImageFilter.GaussianBlur(7))), "shadow.tga")

    # grain: light and dark specks on a clear ground, tileable by construction
    rng = random.Random(20261127)
    g = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    px = g.load()
    for y in range(64):
        for x in range(64):
            v = rng.random()
            if v < 0.18:
                px[x, y] = (60, 40, 20, rng.randint(10, 30))
            elif v > 0.90:
                px[x, y] = (255, 245, 220, rng.randint(8, 22))
    save(g, "grain.tga")


if __name__ == "__main__":
    main()
