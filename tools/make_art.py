"""Draws the Skin's rounded art into Art/ as 32-bit TGA files (power-of-two sides).

White shapes, tinted in game with SetVertexColor:
  card.tga    32x32  a filled rounded box, 8 px corners (a quarter of the side)
  line.tga    32x32  the same box's 1 px outline
  shadow.tga  64x64  a soft blurred box, 24 px corners (3/8 of the side)
  grain.tga   64x64  faint paper grain, tiles seamlessly

Gold & Wine ornaments (drawn in colour, our own shapes - nothing copied):
  orn_corner.tga  64x64   a gilded corner bracket with a curl (top-left; flip it with SetTexCoord)
  orn_flourish.tga 128x32 two mirrored scrolls around a bead, for the middle of an edge
  orn_ring.tga    64x64   a round metal ring for icons (hole radius 23 of 32)
  orn_mask.tga    64x64   a white disc that cuts icons round inside the ring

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
    ornaments()


# ---------------------------------------------------------------- ornaments
GOLD_HI, GOLD, GOLD_LO, GOLD_DK = (255, 236, 160), (226, 182, 86), (150, 108, 40), (40, 26, 10)
OS = 4  # supersampling


def shade(mask, top=GOLD_HI, mid=GOLD, low=GOLD_LO, outline=GOLD_DK):
    """Paint a mask as gilded metal: light from the top-left, a dark outline."""
    w, h = mask.size
    grad = Image.new("RGB", (w, h))
    gp = grad.load()
    for y in range(h):
        for x in range(w):
            t = (x * 0.35 + y) / (w * 0.35 + h)
            if t < 0.45:
                k = t / 0.45
                c = tuple(int(top[i] + (mid[i] - top[i]) * k) for i in range(3))
            else:
                k = (t - 0.45) / 0.55
                c = tuple(int(mid[i] + (low[i] - mid[i]) * k) for i in range(3))
            gp[x, y] = c
    # an inner bevel: the shape's lower right edge darker
    sh = mask.filter(ImageFilter.GaussianBlur(OS * 0.8))
    edge = Image.composite(Image.eval(sh, lambda v: 255 - v), Image.new("L", mask.size, 0), mask)
    out = Image.new("RGBA", (w, h), outline + (0,))
    body = grad.convert("RGBA")
    body.putalpha(mask)
    halo = mask.filter(ImageFilter.MaxFilter(OS * 2 + 1)).filter(ImageFilter.GaussianBlur(OS * 0.6))
    ol = Image.new("RGBA", (w, h), outline + (0,))
    ol.putalpha(Image.eval(halo, lambda v: int(v * 0.85)))
    out = Image.alpha_composite(out, ol)
    out = Image.alpha_composite(out, body)
    dark = Image.new("RGBA", (w, h), (60, 35, 10, 0))
    dark.putalpha(Image.eval(edge, lambda v: int(v * 0.5)))
    return Image.alpha_composite(out, dark)


def spiral(d, cx, cy, r0, r1, turns, width, start=0.0, sign=1):
    import math
    pts = []
    n = 120
    for i in range(n + 1):
        t = i / n
        a = start + sign * t * turns * 2 * math.pi
        r = r0 + (r1 - r0) * t
        pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    d.line(pts, fill=255, width=width, joint="curve")
    return pts


def corner():
    S = 64 * OS
    m = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(m)
    w = int(3.6 * OS)
    # two arms along the top and the left edge, thinning out
    d.line([(4 * OS, 5 * OS), (58 * OS, 5 * OS)], fill=255, width=w)
    d.line([(5 * OS, 4 * OS), (5 * OS, 58 * OS)], fill=255, width=w)
    d.polygon([(40 * OS, 3 * OS), (62 * OS, 5 * OS), (40 * OS, 7 * OS)], fill=255)
    d.polygon([(3 * OS, 40 * OS), (5 * OS, 62 * OS), (7 * OS, 40 * OS)], fill=255)
    # a curl in the elbow and two small leaves
    spiral(d, 18 * OS, 18 * OS, 11 * OS, 2 * OS, 1.2, int(3.2 * OS), start=3.9)
    d.ellipse((15 * OS, 15 * OS, 20 * OS, 20 * OS), fill=255)
    d.ellipse((26 * OS, 8 * OS, 36 * OS, 13 * OS), fill=255)
    d.ellipse((8 * OS, 26 * OS, 13 * OS, 36 * OS), fill=255)
    d.ellipse((1 * OS, 1 * OS, 10 * OS, 10 * OS), fill=255)
    img = shade(m).resize((64, 64), Image.LANCZOS)
    return img


def flourish():
    W, H = 128 * OS, 32 * OS
    m = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(m)
    cx, cy = W // 2, H // 2
    import math
    for sign in (-1, 1):
        # a tail running out to the side, then a scroll curling back
        tail = [(cx + sign * (14 + k) * OS, cy + 3 * OS * math.sin(k / 18.0 * math.pi)) for k in range(0, 50)]
        d.line([(int(x), int(y)) for x, y in tail], fill=255, width=int(2.4 * OS), joint="curve")
        spiral(d, cx + sign * 14 * OS, cy - 1 * OS, 9 * OS, 2 * OS, 1.0, int(2.8 * OS),
               start=(0 if sign > 0 else math.pi), sign=-sign)
        d.polygon([(cx + sign * 60 * OS, cy + 1 * OS), (cx + sign * 64 * OS, cy), (cx + sign * 60 * OS, cy - 1 * OS)], fill=255)
    d.ellipse((cx - 5 * OS, cy - 5 * OS, cx + 5 * OS, cy + 5 * OS), fill=255)
    return shade(m).resize((128, 32), Image.LANCZOS)


def ring():
    S = 64 * OS
    m = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(m)
    d.ellipse((1 * OS, 1 * OS, 63 * OS, 63 * OS), fill=255)
    d.ellipse((9 * OS, 9 * OS, 55 * OS, 55 * OS), fill=0)
    img = shade(m, top=(255, 240, 190), mid=(205, 170, 100), low=(110, 80, 35))
    # a thin dark lip where the ring meets the icon
    lip = Image.new("L", (S, S), 0)
    ImageDraw.Draw(lip).ellipse((8 * OS, 8 * OS, 56 * OS, 56 * OS), outline=255, width=int(1.5 * OS))
    dk = Image.new("RGBA", (S, S), (25, 15, 5, 0))
    dk.putalpha(Image.eval(lip, lambda v: int(v * 0.9)))
    img = Image.alpha_composite(img, dk)
    return img.resize((64, 64), Image.LANCZOS)


def mask():
    S = 64 * OS
    m = Image.new("L", (S, S), 0)
    ImageDraw.Draw(m).ellipse((9 * OS, 9 * OS, 55 * OS, 55 * OS), fill=255)
    return white(m.resize((64, 64), Image.LANCZOS))


def ornaments():
    save(corner(), "orn_corner.tga")
    save(flourish(), "orn_flourish.tga")
    save(ring(), "orn_ring.tga")
    save(mask(), "orn_mask.tga")


if __name__ == "__main__":
    main()
