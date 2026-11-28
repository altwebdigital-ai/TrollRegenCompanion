"""Draws the theme concepts' own ornaments and surfaces into Art/ (our own
shapes, nothing copied). Run from the add-on folder:  python tools/make_concepts.py

  Troll     orn_corner_troll / orn_flourish_troll   bone tusks, tribal marks
  Horde     orn_corner_horde / orn_flourish_horde   iron bracket, spikes, rivets
            tex_iron                                brushed iron plate
  Alliance  orn_corner_alliance / orn_flourish_alliance  gold filigree with a fleur tip
            tex_marble                              pale stone veins
  Pirate    orn_corner_pirate / orn_flourish_pirate rope, brass rivets, an anchor
            tex_planks                              ship planks with dark seams
Surfaces are black with alpha (they darken what is under them) and tile.
"""
import math
import os
import random
import sys

from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_art as A  # noqa: E402

OS = A.OS
BONE = ((255, 250, 228), (232, 220, 186), (160, 140, 100), (40, 30, 15))
IRON = ((236, 236, 240), (160, 160, 168), (78, 78, 86), (12, 12, 14))
BRASS = ((255, 238, 170), (214, 170, 84), (128, 90, 36), (36, 24, 8))
ROPE = ((246, 222, 170), (196, 156, 96), (110, 80, 44), (34, 22, 10))
GOLDP = (A.GOLD_HI, A.GOLD, A.GOLD_LO, A.GOLD_DK)


def paint(mask, pal):
    return A.shade(mask, top=pal[0], mid=pal[1], low=pal[2], outline=pal[3])


def big(w, h):
    m = Image.new("L", (w * OS, h * OS), 0)
    return m, ImageDraw.Draw(m)


def P(*xy):
    return [(x * OS, y * OS) for x, y in zip(xy[0::2], xy[1::2])]


def down(img, w, h):
    return img.resize((w, h), Image.LANCZOS)


def layer(*imgs):
    out = imgs[0]
    for im in imgs[1:]:
        out = Image.alpha_composite(out, im)
    return out


# ------------------------------------------------------------------ Troll
def tusk(d, x0, y0, length, horiz, curl=1):
    """A curved tusk from (x0, y0) along an edge, thick at the root."""
    pts_a, pts_b = [], []
    n = 30
    for i in range(n + 1):
        t = i / n
        w = 5.2 * (1 - t) + 0.4
        bend = curl * 7 * t * t
        if horiz:
            x, y = x0 + length * t, y0 + bend
            pts_a.append((x, y - w / 2))
            pts_b.append((x, y + w / 2))
        else:
            x, y = x0 + bend, y0 + length * t
            pts_a.append((x - w / 2, y))
            pts_b.append((x + w / 2, y))
    poly = pts_a + pts_b[::-1]
    d.polygon([(x * OS, y * OS) for x, y in poly], fill=255)


def troll_corner():
    m, d = big(64, 64)
    tusk(d, 6, 6, 52, True)
    tusk(d, 6, 6, 52, False)
    d.ellipse(P(1, 1, 13, 13), fill=255)                 # a bead at the joint
    body = paint(m, BONE)
    marks, md = big(64, 64)                              # tribal notches on the tusks
    for k in (16, 24, 32):
        md.line(P(k, 3, k + 2, 9), fill=255, width=int(1.6 * OS))
        md.line(P(3, k, 9, k + 2), fill=255, width=int(1.6 * OS))
    md.ellipse(P(4.5, 4.5, 9.5, 9.5), fill=255)
    mk = Image.new("RGBA", m.size, (120, 40, 150, 0))     # voodoo purple
    mk.putalpha(Image.eval(marks, lambda v: int(v * 0.85)))
    return down(layer(body, mk), 64, 64)


def troll_flourish():
    m, d = big(128, 32)
    tusk(d, 6, 15, 46, True, curl=-0.8)
    # mirrored tusk from the right
    m2, d2 = big(128, 32)
    tusk(d2, 6, 15, 46, True, curl=-0.8)
    m.paste(255, mask=m2.transpose(Image.FLIP_LEFT_RIGHT))
    d.polygon(P(64, 5, 73, 16, 64, 27, 55, 16), fill=255)   # a diamond bead
    body = paint(m, BONE)
    z, zd = big(128, 32)                                     # zigzag under it
    pts = []
    for i in range(13):
        pts += [44 + i * 3.3, 24 if i % 2 else 28]
    zd.line(P(*pts), fill=255, width=int(1.4 * OS))
    zl = Image.new("RGBA", m.size, (120, 40, 150, 0))
    zl.putalpha(z)
    gem, gd = big(128, 32)
    gd.polygon(P(64, 10, 68, 16, 64, 22, 60, 16), fill=255)
    gl = Image.new("RGBA", m.size, (90, 220, 170, 0))       # a jade inlay
    gl.putalpha(gem)
    return down(layer(body, zl, gl), 128, 32)


# ------------------------------------------------------------------ Horde
def rivet(d, cx, cy, r):
    d.ellipse(P(cx - r, cy - r, cx + r, cy + r), fill=255)


def horde_corner():
    m, d = big(64, 64)
    d.polygon(P(2, 2, 60, 2, 56, 10, 10, 10, 10, 56, 2, 60), fill=255)   # the bracket
    d.polygon(P(2, 2, 18, 4, 4, 18), fill=255)
    body = paint(m, IRON)
    spikes, sd = big(64, 64)
    for k in (22, 38):                                     # spikes along both arms
        sd.polygon(P(k - 4, 10, k + 4, 10, k, 19), fill=255)
        sd.polygon(P(10, k - 4, 10, k + 4, 19, k), fill=255)
    sd.polygon(P(9, 9, 22, 14, 14, 22), fill=255)          # the corner spike, inward
    sp = paint(spikes, IRON)
    rv, rd = big(64, 64)
    for k in (30, 48):
        rivet(rd, k, 6, 2.2)
        rivet(rd, 6, k, 2.2)
    rivet(rd, 6, 6, 2.6)
    rl = paint(rv, ((255, 220, 170), (200, 120, 60), (110, 50, 20), (20, 8, 4)))   # bronze rivets
    blood, bd = big(64, 64)
    bd.line(P(12, 12, 26, 26), fill=255, width=int(2 * OS))
    bl = Image.new("RGBA", m.size, (170, 20, 14, 0))
    bl.putalpha(Image.eval(blood, lambda v: int(v * 0.7)))
    return down(layer(body, sp, rl, bl), 64, 64)


def horde_flourish():
    m, d = big(128, 32)
    d.polygon(P(4, 14, 124, 14, 118, 19, 10, 19), fill=255)      # the bar
    for k in (30, 46, 82, 98):
        d.polygon(P(k - 5, 14, k + 5, 14, k, 5), fill=255)       # spikes up
    d.polygon(P(52, 16, 64, 2, 76, 16, 64, 30), fill=255)        # a central plate
    body = paint(m, IRON)
    rv, rd = big(128, 32)
    rivet(rd, 64, 16, 3.2)
    for k in (16, 112):
        rivet(rd, k, 16.5, 2)
    rl = paint(rv, ((255, 220, 170), (200, 120, 60), (110, 50, 20), (20, 8, 4)))
    return down(layer(body, rl), 128, 32)


def iron_plate():
    S = 128
    rng = random.Random(4)
    lum = Image.new("L", (S, S))
    px = lum.load()
    streak = [rng.random() for _ in range(S)]
    noise = A.tileable_noise(S, 8, 31).load()
    for y in range(S):
        for x in range(S):
            px[x, y] = int(min(255, streak[y] * 90 + noise[x, y] * 0.35))
    d = ImageDraw.Draw(lum)
    d.line([(0, 0), (S, 0)], fill=230, width=2)                   # plate seams
    d.line([(0, 0), (0, S)], fill=230, width=2)
    for (x, y) in ((8, 8), (S - 8, 8), (8, S - 8), (S - 8, S - 8)):
        d.ellipse((x - 3, y - 3, x + 3, y + 3), fill=210)
    return A.dark_layer(lum, 10, 120)


# ------------------------------------------------------------------ Alliance
def alliance_corner():
    m, d = big(64, 64)
    w = int(3.2 * OS)
    d.line(P(4, 5, 58, 5), fill=255, width=w)
    d.line(P(5, 4, 5, 58), fill=255, width=w)
    A.spiral(d, 19 * OS, 19 * OS, 11 * OS, 2 * OS, 1.2, int(3 * OS), start=3.9)
    # a fleur tip at each arm's end
    for (x, y, hz) in ((56, 5, True), (5, 56, False)):
        # a trefoil: three small round leaves
        if hz:
            for (dx, dy) in ((3, 0), (-1, -3.5), (-1, 3.5)):
                d.ellipse(P(x + dx - 2.8, y + dy - 2.8, x + dx + 2.8, y + dy + 2.8), fill=255)
        else:
            for (dx, dy) in ((0, 3), (-3.5, -1), (3.5, -1)):
                d.ellipse(P(x + dx - 2.8, y + dy - 2.8, x + dx + 2.8, y + dy + 2.8), fill=255)
    d.polygon(P(1, 1, 13, 4, 4, 13), fill=255)
    gold = paint(m, GOLDP)
    gem, gd = big(64, 64)
    gd.ellipse(P(2.5, 2.5, 8.5, 8.5), fill=255)
    gl = Image.new("RGBA", m.size, (60, 120, 255, 0))      # a sapphire
    gl.putalpha(gem)
    return down(layer(gold, gl), 64, 64)


def alliance_flourish():
    m, d = big(128, 32)
    for sign in (-1, 1):
        cx = 64
        d.line(P(cx + sign * 12, 16, cx + sign * 58, 16), fill=255, width=int(2 * OS))
        A.spiral(d, (cx + sign * 20) * OS, 12 * OS, 7 * OS, 1.5 * OS, 1.0, int(2.4 * OS),
                 start=(0 if sign > 0 else math.pi), sign=-sign)
        A.spiral(d, (cx + sign * 36) * OS, 20 * OS, 5 * OS, 1.5 * OS, 1.0, int(2.2 * OS),
                 start=(math.pi if sign > 0 else 0), sign=sign)
    d.polygon(P(64, 3, 71, 16, 64, 29, 57, 16), fill=255)
    gold = paint(m, GOLDP)
    gem, gd = big(128, 32)
    gd.polygon(P(64, 9, 67.5, 16, 64, 23, 60.5, 16), fill=255)
    gl = Image.new("RGBA", m.size, (60, 120, 255, 0))
    gl.putalpha(gem)
    return down(layer(gold, gl), 128, 32)


def marble():
    S = 128
    a = A.tileable_noise(S, 32, 51)
    b = A.tileable_noise(S, 8, 52)
    lum = Image.new("L", (S, S))
    px, ap, bp = lum.load(), a.load(), b.load()
    for y in range(S):
        for x in range(S):
            v = math.sin((x / S * 3 + y / S * 2 + ap[x, y] / 255 * 2.2) * 2 * math.pi)
            v = (1 - abs(v)) ** 8                                  # thin veins
            px[x, y] = int(min(255, v * 200 + bp[x, y] * 0.15))
    return A.dark_layer(lum, 0, 90)


# ------------------------------------------------------------------ Pirate
def rope_line(d, x0, y0, x1, y1, w):
    """A twisted rope: short slanted strokes along the line."""
    L = math.hypot(x1 - x0, y1 - y0)
    n = int(L / 3.2)
    ux, uy = (x1 - x0) / L, (y1 - y0) / L
    px, py = -uy, ux
    for i in range(n + 1):
        cx, cy = x0 + ux * i * 3.2, y0 + uy * i * 3.2
        a = (cx + px * w / 2 - ux * 1.6, cy + py * w / 2 - uy * 1.6)
        b = (cx - px * w / 2 + ux * 1.6, cy - py * w / 2 + uy * 1.6)
        d.line([(a[0] * OS, a[1] * OS), (b[0] * OS, b[1] * OS)], fill=255, width=int(2.2 * OS))


def pirate_corner():
    m, d = big(64, 64)
    rope_line(d, 6, 6, 60, 6, 5)
    rope_line(d, 6, 6, 6, 60, 5)
    rope = paint(m, ROPE)
    br, bd = big(64, 64)
    bd.ellipse(P(0.5, 0.5, 13.5, 13.5), fill=255)
    bd.ellipse(P(3.5, 3.5, 10.5, 10.5), fill=0)
    bd.ellipse(P(5, 5, 9, 9), fill=255)
    for k in (34, 52):
        rivet(bd, k, 6, 2.4)
        rivet(bd, 6, k, 2.4)
    brass = paint(br, BRASS)
    return down(layer(rope, brass), 64, 64)


def pirate_flourish():
    m, d = big(128, 32)
    rope_line(d, 4, 16, 50, 16, 4)
    rope_line(d, 78, 16, 124, 16, 4)
    rope = paint(m, ROPE)
    an, ad = big(128, 32)                                   # an anchor in brass
    ad.ellipse(P(60, 1, 68, 9), fill=255)
    ad.ellipse(P(62, 3, 66, 7), fill=0)
    ad.line(P(64, 8, 64, 27), fill=255, width=int(2.6 * OS))
    ad.line(P(57, 12, 71, 12), fill=255, width=int(2.2 * OS))
    ad.arc(P(53, 12, 75, 30), 20, 160, fill=255, width=int(2.6 * OS))
    ad.polygon(P(51, 20, 56, 18, 55, 24), fill=255)
    ad.polygon(P(77, 20, 72, 18, 73, 24), fill=255)
    anchor = paint(an, BRASS)
    return down(layer(rope, anchor), 128, 32)


def planks():
    S = 128
    rng = random.Random(77)
    grain = A.tileable_noise(S, 16, 61)
    fine = A.tileable_noise(S, 4, 62)
    lum = Image.new("L", (S, S))
    px, gp, fp = lum.load(), grain.load(), fine.load()
    for y in range(S):
        for x in range(S):
            v = math.sin((y / S * 20 + gp[x, y] / 255 * 1.2) * 2 * math.pi)
            px[x, y] = int(min(255, ((v * 0.5 + 0.5) ** 4) * 90 + fp[x, y] * 0.35))
    d = ImageDraw.Draw(lum)
    for y in (0, 32, 64, 96):                                     # plank seams
        d.line([(0, y), (S, y)], fill=255, width=2)
        off = rng.randint(10, 100)
        d.line([(off, y), (off, y + 32)], fill=230, width=2)      # a butt joint
        d.ellipse((off + 4, y + 13, off + 8, y + 17), fill=200)  # a nail
    return A.dark_layer(lum, 10, 130)


def main():
    out = {
        "orn_corner_troll": troll_corner(), "orn_flourish_troll": troll_flourish(),
        "orn_corner_horde": horde_corner(), "orn_flourish_horde": horde_flourish(), "tex_iron": iron_plate(),
        "orn_corner_alliance": alliance_corner(), "orn_flourish_alliance": alliance_flourish(), "tex_marble": marble(),
        "orn_corner_pirate": pirate_corner(), "orn_flourish_pirate": pirate_flourish(), "tex_planks": planks(),
    }
    for name, img in out.items():
        A.save(img, name + ".tga")
    return out


if __name__ == "__main__":
    main()
