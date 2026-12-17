"""Draws the old anatomy sheets that hang in the menu room.

  python tools/make_anatomy.py      (needs Pillow and numpy)
"""
import math, os, random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "look")
W, H = 640, 960
INK = (58, 34, 24)


def paper(seed):
    r = np.random.default_rng(seed)
    a = np.zeros((H, W))
    for k in (6, 24, 90):
        n = Image.fromarray((r.random((H // k + 2, W // k + 2)) * 255).astype("uint8")).resize((W, H), Image.BICUBIC)
        a += np.asarray(n, float) / 255 * k
    a = (a - a.min()) / (a.max() - a.min())
    y, x = np.mgrid[0:H, 0:W]
    edge = np.minimum(np.minimum(x, W - x) / 90, np.minimum(y, H - y) / 90).clip(0, 1)
    base = np.array([206, 184, 138]) * (.62 + .38 * edge[..., None]) * (.80 + .28 * a[..., None])
    return Image.fromarray(base.clip(0, 255).astype("uint8"))


def wobble(points, by=1.6):
    return [(x + random.uniform(-by, by), y + random.uniform(-by, by)) for x, y in points]


def line(d, pts, w=3):
    d.line(wobble(pts, .8), fill=INK, width=w, joint="curve")


def oval(d, x, y, a, b, turn=0.0, w=3, fill=None):
    pts = [(x + a * math.cos(t) * math.cos(turn) - b * math.sin(t) * math.sin(turn), y + a * math.cos(t) * math.sin(turn) + b * math.sin(t) * math.cos(turn)) for t in np.linspace(0, 2 * math.pi, 40)]
    if fill:
        d.polygon(pts, fill=fill)
    line(d, pts, w)


def bone(d, a, b, thick=9):
    (x0, y0), (x1, y1) = a, b
    l = math.hypot(x1 - x0, y1 - y0)
    nx, ny = -(y1 - y0) / l, (x1 - x0) / l
    for s in (-1, 1):
        line(d, [(x0 + nx * s * thick, y0 + ny * s * thick), (x0 + (x1 - x0) * .2 + nx * s * thick * .55, y0 + (y1 - y0) * .2 + ny * s * thick * .55),
                 (x0 + (x1 - x0) * .8 + nx * s * thick * .55, y0 + (y1 - y0) * .8 + ny * s * thick * .55), (x1 + nx * s * thick, y1 + ny * s * thick)])
    for x, y in (a, b):
        oval(d, x, y, thick, thick * .7, math.atan2(ny, nx))


def skeleton(d):
    c = 320
    oval(d, c, 130, 52, 62)
    for s in (-1, 1):
        oval(d, c + s * 21, 132, 14, 12, fill=INK)
        line(d, [(c + s * 44, 165), (c + s * 30, 208), (c, 218)])
    d.polygon([(c, 148), (c - 7, 164), (c + 7, 164)], fill=INK)
    for k in range(-3, 4):
        line(d, [(c + k * 8, 184), (c + k * 8, 200)], 2)
    for k in range(17):
        oval(d, c, 232 + k * 19, 11, 7)
    for k in range(9):
        wide = [58, 78, 90, 96, 98, 96, 90, 78, 60][k]
        for s in (-1, 1):
            line(d, [(c + s * 8, 262 + k * 19), (c + s * wide, 268 + k * 20), (c + s * wide * .92, 288 + k * 20), (c + s * (12 + max(0, k - 5) * 14), 292 + k * 16)], 4)
    for s in (-1, 1):
        bone(d, (c + s * 14, 248), (c + s * 112, 252), 5)
        bone(d, (c + s * 118, 262), (c + s * 146, 408), 10)
        bone(d, (c + s * 148, 422), (c + s * 168, 540), 7)
        bone(d, (c + s * 158, 422), (c + s * 178, 538), 5)
        for k in range(5):
            line(d, [(c + s * 174, 552), (c + s * (152 + k * 12), 592 + (k % 3) * 6), (c + s * (148 + k * 14), 618 + (k % 3) * 8)], 4)
        oval(d, c + s * 42, 566, 44, 34, s * .5)
        bone(d, (c + s * 58, 590), (c + s * 52, 742), 12)
        bone(d, (c + s * 50, 760), (c + s * 46, 888), 10)
        line(d, [(c + s * 46, 896), (c + s * 78, 920), (c + s * 36, 918)], 5)


def heart(d):
    oval(d, 320, 460, 150, 185, .35, 4, (150, 60, 45))
    oval(d, 250, 340, 70, 60, .2, 4, (140, 52, 42))
    oval(d, 390, 350, 62, 52, -.2, 4, (120, 58, 70))
    for x, y, a in ((300, 250, 34), (372, 262, 28)):
        line(d, [(x - a, y + 90), (x - a, y - 70)], 5)
        line(d, [(x + a, y + 90), (x + a, y - 70)], 5)
        oval(d, x, y - 70, a, 12, 0, 4, (90, 30, 25))
    random.seed(4)
    for k in range(7):
        x, y = 330 + random.uniform(-40, 40), 360
        pts = [(x, y)]
        for j in range(9):
            x += random.uniform(-20, 20)
            y += 27
            pts.append((x, y))
        line(d, pts, 4 - k % 3)


def notes(d, words, seed):
    random.seed(seed)
    font = ImageFont.load_default(26)
    for x, y, to, text in words:
        line(d, [(x + (60 if to[0] > x else -6), y + 16), to], 2)
        d.text((x, y), text, font=font, fill=INK)


def sheet(name, draw, words, title, seed):
    random.seed(seed)
    im = paper(seed)
    d = ImageDraw.Draw(im)
    draw(d)
    notes(d, words, seed)
    d.text((W / 2, 46), title, font=ImageFont.load_default(40), fill=INK, anchor="mm")
    a = np.asarray(im.filter(ImageFilter.GaussianBlur(.7)), float)
    # old blood that ran down it
    r = random.Random(seed)
    b = Image.new("L", (W, H), 0)
    q = ImageDraw.Draw(b)
    for k in range(9):
        x, y = r.uniform(380, 640), r.uniform(-20, 120)
        s = r.uniform(5, 26)
        q.ellipse((x - s, y - s, x + s, y + s), fill=255)
        q.line([(x, y), (x + r.uniform(-4, 4), y + r.uniform(90, 560))], fill=235, width=int(r.uniform(3, 8)))
    m = np.asarray(b.filter(ImageFilter.GaussianBlur(1.2)), float)[..., None] / 255 * .86
    a = a * (1 - m) + np.array([70, 6, 4]) * m
    Image.fromarray(a.astype("uint8")).save(os.path.join(HERE, name + ".jpg"), quality=90)


sheet("anatomy_0", skeleton, [(40, 250, (205, 254), "clavicula"), (470, 330, (418, 330), "costae"), (30, 470, (160, 470), "radius"), (470, 660, (385, 660), "femur"), (60, 820, (262, 820), "tibia")], "OSSA", 1)
sheet("anatomy_1", heart, [(40, 180, (262, 220), "aorta"), (470, 300, (440, 350), "atrium"), (40, 560, (190, 520), "ventriculus"), (430, 720, (350, 620), "apex")], "COR", 2)
