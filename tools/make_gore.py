"""Builds the insides of a body, the bits that come out of it, the blood pictures and the taser.

  python tools/make_gore.py          (needs numpy and Pillow)

Writes gore/insides_m.glb, gore/insides_f.glb (placed as in the bodies' rest pose), gore/bits.glb,
gore/*.png and weapon/taser.glb.
"""
import json, math, os, struct
import numpy as np
from PIL import Image, ImageFilter

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "gore")
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(7)

BONE, CARTILAGE, DISC = (.80, .70, .55), (.72, .68, .62), (.60, .48, .42)
LUNG, HEART, LIVER = (.66, .27, .26), (.40, .035, .03), (.26, .05, .035)
STOMACH, GUT, COLON = (.66, .32, .25), (.70, .34, .29), (.55, .24, .20)
BRAIN, SULCUS = (.80, .52, .48), (.42, .07, .07)
MEAT, FAT = (.42, .045, .035), (.80, .58, .26)


# -- noise ------------------------------------------------------------------------------------------
_P = rng.random((32, 32, 32))


def noise(p, f, seed=0.0):
    q = np.asarray(p) * f + seed * 7.31 + 100
    i = np.floor(q).astype(int)
    u = q - i
    u = u * u * (3 - 2 * u)
    out = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (u[:, 0] if dx else 1 - u[:, 0]) * (u[:, 1] if dy else 1 - u[:, 1]) * (u[:, 2] if dz else 1 - u[:, 2])
                out = out + w * _P[(i[:, 0] + dx) % 32, (i[:, 1] + dy) % 32, (i[:, 2] + dz) % 32]
    return out * 2 - 1


def fbm(p, f, seed=0.0, octaves=3):
    return sum(noise(p, f * 2 ** k, seed + k) / 2 ** k for k in range(octaves))


# -- shapes: (vertices, triangles, colours) -----------------------------------------------------------
def merge(parts):
    vs, fs, cs, n = [], [], [], 0
    for v, f, c in parts:
        c = np.broadcast_to(np.asarray(c, float), v.shape)
        vs.append(v); fs.append(f + n); cs.append(c)
        n += len(v)
    return np.concatenate(vs), np.concatenate(fs), np.concatenate(cs)


def sphere(level):
    t = (1 + 5 ** .5) / 2
    v = [(-1, t, 0), (1, t, 0), (-1, -t, 0), (1, -t, 0), (0, -1, t), (0, 1, t), (0, -1, -t), (0, 1, -t),
         (t, 0, -1), (t, 0, 1), (-t, 0, -1), (-t, 0, 1)]
    f = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8),
         (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)]
    v = [np.array(p) / np.linalg.norm(p) for p in v]
    for _ in range(level):
        cache, out = {}, []

        def mid(a, b):
            k = (min(a, b), max(a, b))
            if k not in cache:
                m = v[a] + v[b]
                v.append(m / np.linalg.norm(m))
                cache[k] = len(v) - 1
            return cache[k]
        for a, b, c in f:
            x, y, z = mid(a, b), mid(b, c), mid(c, a)
            out += [(a, x, z), (b, y, x), (c, z, y), (x, y, z)]
        f = out
    return np.array(v), np.array(f)


def blob(center, size, color, level=3, bump=.08, freq=2.0, seed=1.0, shape=None):
    n, f = sphere(level)
    r = 1 + bump * fbm(n, freq, seed)
    v = n * r[:, None] * np.array(size)
    if shape:
        v = shape(v)
    shade = 1 + .25 * noise(n, 5, seed + 3)
    return v + np.array(center), f, np.clip(np.outer(shade, color), 0, 1)


def tube(path, radius, color, sides=8, flat=1.0, closed_ends=True, wobble=0.0, seed=0.0):
    """A pipe along a path; radius may change along it. `flat` squashes it across its own side axis."""
    path = np.asarray(path, float)
    n = len(path)
    r = np.broadcast_to(np.asarray(radius, float), n)
    t = np.gradient(path, axis=0)
    t /= np.linalg.norm(t, axis=1)[:, None]
    up = np.array([0, 1., 0]) if abs(t[0][1]) < .9 else np.array([0, 0, 1.])
    v = []
    for i in range(n):
        s = np.cross(t[i], up); s /= np.linalg.norm(s)
        up = np.cross(s, t[i])
        a = np.arange(sides) * 2 * math.pi / sides
        v.append(path[i] + r[i] * (np.outer(np.cos(a), up) + flat * np.outer(np.sin(a), s)))
    v = np.concatenate(v)
    if wobble:
        v = v + wobble * np.stack([noise(v, 60, seed + k) for k in range(3)], 1)
    f = []
    for i in range(n - 1):
        for k in range(sides):
            a, b = i * sides + k, i * sides + (k + 1) % sides
            f += [(a, b, a + sides), (b, b + sides, a + sides)]
    if closed_ends:
        v = np.concatenate([v, path[:1], path[-1:]])
        for k in range(sides):
            f += [(len(v) - 2, (k + 1) % sides, k),
                  (len(v) - 1, (n - 1) * sides + k, (n - 1) * sides + (k + 1) % sides)]
    c = np.asarray(color, float)
    if c.ndim == 2:
        c = np.repeat(c, sides, 0)
        if closed_ends:
            c = np.concatenate([c, c[:1], c[-1:]])
    return v, np.array(f), c


def outward(v, f):
    """Turn triangles so that the closed shape's volume is positive."""
    a, b, c = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]
    return f if np.einsum("ij,ij->i", a, np.cross(b, c)).sum() > 0 else f[:, ::-1]


# -- the torso ----------------------------------------------------------------------------------------
def ribcage():
    parts = []
    for i in range(12):
        t = i / 11
        back = 1.475 - .305 * t
        w = .075 + .068 * math.sin(math.pi * min(1, .18 + .62 * t))        # half width
        front = .052 + .050 * math.sin(math.pi * min(.62, .12 + .55 * t))
        drop = .025 + .065 * t
        end = math.radians(168 if i < 7 else 158 - 9 * (i - 7) if i < 10 else 105 - 18 * (i - 10))
        a = np.linspace(math.radians(6), end, 30)
        x = w * np.sin(a)
        z = np.where(a < math.pi / 2, -.018 - .075 * np.cos(a), -.018 - (front + .018) * np.cos(a))
        y = back - drop * (1 - np.cos(a)) / 2 * 1.5 + .004 * np.sin(a * 3)
        cart = a > math.radians(138)
        y = np.where(cart, y + (a - math.radians(138)) * (.02 + .09 * max(0, t - .1)), y)
        col = np.where(cart[:, None], CARTILAGE, BONE)
        for side in (1, -1):
            p = np.stack([x * side, y, z], 1)
            v, f, c = tube(p, .0078 - .002 * (t > .8), col, 7, .62, wobble=.0012, seed=i)
            parts.append((v, outward(v, f), c))
    y = np.linspace(1.445, 1.255, 9)
    v, f, c = tube(np.stack([0 * y, y, .083 + .022 * np.linspace(0, 1, 9)], 1), .008 + .003 * np.cos(np.linspace(0, 9, 9)), BONE, 8, 2.1, wobble=.001)
    parts.append((v, outward(v, f), c))
    return merge(parts)


def spine(y0, y1):
    parts = []
    n = round((y1 - y0) / .031)
    for i in range(n):
        y = y0 + (i + .5) * (y1 - y0) / n
        z = -.078 + .022 * math.sin((y - .93) * 6.0)
        r = .021 - .006 * (y - .93) / .6
        for col, h, k in ((BONE, .0105, 1.0), (DISC, .0052, .9)):
            yy = y if col is BONE else y + (y1 - y0) / n / 2
            v, f = sphere(2)
            v = np.sign(v) * np.abs(v) ** np.array([.8, .35, .8]) * np.array([r * 1.15 * k, h, r * k]) + (0, yy, z)
            parts.append((v, f, col))
        for p in ([(0, y, z - r * .7), (0, y - .008, z - r - .022)],
                  [(r * .7, y, z - r * .6), (r + .018, y + .002, z - r - .006)], [(-r * .7, y, z - r * .6), (-r - .018, y + .002, z - r - .006)]):
            q = np.linspace(p[0], p[1], 4)
            v, f, c = tube(q, [.006, .005, .0045, .003], BONE, 6, wobble=.001, seed=i)
            parts.append((v, outward(v, f), c))
    return merge(parts)


def lungs():
    parts = []
    for side in (1, -1):
        def shape(v, side=side):
            h = (v[:, 1] / .12 + 1) / 2
            s = 1.15 - .62 * np.clip(h, 0, 1) ** 1.7
            v = v * np.stack([s, np.ones_like(s), s], 1)
            inner = v[:, 0] * side < 0                        # flatter where the heart sits
            v[:, 0] = np.where(inner, v[:, 0] * .55, v[:, 0])
            return v
        v, f, c = blob((side * .068, 1.335, -.005), (.054, .12, .072), LUNG, 4, .05, 2.2, 4 + side, shape)
        groove = np.abs(v[:, 1] - 1.33 + (v[:, 2]) * .9)      # the fissure between the lobes
        k = np.clip(1 - groove / .006, 0, 1)
        ctr = np.array([side * .068, 1.335, -.005])
        v = v + (ctr - v) * (.12 * k)[:, None]
        c = c * (1 - .45 * k)[:, None] * (1 + .35 * noise(v, 70, side))[:, None]
        parts.append((v, f, np.clip(c, 0, 1)))
    return merge(parts)


def heart():
    def shape(v):
        h = (v[:, 1] / .055 + 1) / 2
        v = v * np.stack([.55 + .6 * h, np.ones_like(h), .55 + .55 * h], 1)
        a = math.radians(32)
        return v @ np.array([[math.cos(a), -math.sin(a), 0], [math.sin(a), math.cos(a), 0], [0, 0, 1]]).T
    at = np.array([.018, 1.305, .045])
    v, f, c = blob(at, (.038, .055, .034), HEART, 4, .07, 2.5, 9, shape)
    fat = np.clip(1.6 * noise(v, 45, 2) - .5, 0, 1)[:, None]
    c = c * (1 - fat) + np.array(FAT) * .8 * fat
    parts = [(v, f, c)]
    aorta = [(.012, 1.34, .03), (.006, 1.375, .032), (-.004, 1.402, .02), (.004, 1.414, -.012), (.014, 1.40, -.04), (.014, 1.34, -.052), (.01, 1.2, -.05), (.006, 1.05, -.045)]
    for pts, r, col in ((aorta, .0105, (.62, .13, .10)),
                        ([(-.016, 1.33, .028), (-.02, 1.38, .02), (-.02, 1.45, .005)], .0085, (.22, .06, .13)),
                        ([(-.02, 1.28, .02), (-.016, 1.2, -.03), (-.014, 1.05, -.042)], .009, (.22, .06, .13)),
                        ([(.02, 1.345, .045), (.028, 1.37, .03), (.05, 1.365, -.005)], .009, (.5, .1, .12)),
                        ([(0, 1.53, .0), (0, 1.44, -.02), (0, 1.40, -.03)], .0095, CARTILAGE)):
        v, f, c = tube(curve(pts, 40), r, col, 9, wobble=.0012, seed=r)
        parts.append((v, outward(v, f), c))
    return merge(parts)


def curve(pts, n):
    """Catmull-Rom through the points."""
    p = np.asarray(pts, float)
    p = np.concatenate([[2 * p[0] - p[1]], p, [2 * p[-1] - p[-2]]])
    out = []
    for s in np.linspace(0, len(pts) - 1 - 1e-6, n):
        i = int(s); t = s - i
        a, b, c, d = p[i:i + 4]
        out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return np.array(out)


def belly():
    def wedge(v):
        s = np.clip(1 - (v[:, 0] + .09) * 2.9, .3, 1.25)
        return v * np.stack([np.ones_like(s), s, s], 1)
    parts = [blob((-.035, 1.205, .02), (.092, .048, .062), LIVER, 4, .06, 1.8, 11, wedge),
             blob((.062, 1.185, .025), (.045, .058, .038), STOMACH, 4, .08, 2, 12),
             blob((.095, 1.215, -.035), (.02, .038, .026), (.30, .05, .09), 3, .06, 2, 13),
             blob((.058, 1.125, -.052), (.022, .042, .020), (.36, .07, .05), 3, .05, 2, 14),
             blob((-.058, 1.115, -.052), (.022, .042, .020), (.36, .07, .05), 3, .05, 2, 15),
             blob((-.045, 1.165, .062), (.012, .022, .012), (.22, .30, .10), 2, .05, 2, 16)]
    frame = curve([(-.098, .965, .03), (-.102, 1.03, .03), (-.098, 1.105, .035), (-.04, 1.118, .068), (.04, 1.118, .068),
                   (.10, 1.12, .03), (.105, 1.04, .025), (.09, .96, .03), (.03, .935, .0), (0, .90, -.02)], 150)
    k = np.arange(150)
    v, f, c = tube(frame, .0205 + .0035 * np.abs(np.sin(k * .42)), COLON, 12, wobble=.002)
    parts.append((v, outward(v, f), c))
    # the small intestine: a long string pushed apart inside the belly until it fills it
    n = 300
    ctr, half = np.array([0, 1.025, .035]), np.array([.078, .075, .050])
    p = ctr + curve(rng.uniform(-.8, .8, (26, 3)) * half, n)
    rest = .0115
    for it in range(700):
        d = p[:, None] - p[None]
        l = np.linalg.norm(d, axis=2) + 1e-9
        gap = np.abs(np.subtract.outer(np.arange(n), np.arange(n)))
        push = np.clip(.0265 - l, 0, None) * (gap > 2)
        p += .22 * (d / l[..., None] * push[..., None]).sum(1)
        seg = p[1:] - p[:-1]
        sl = np.linalg.norm(seg, axis=1)[:, None]
        fix = .45 * seg * (1 - rest / sl)
        p[:-1] += fix; p[1:] -= fix
        p[1:-1] += .12 * ((p[:-2] + p[2:]) / 2 - p[1:-1])
        q = (p - ctr) / half
        r = np.linalg.norm(q, axis=1)[:, None]
        p = ctr + half * q / np.maximum(r, 1)
    p = curve(p[::2], 420)
    v, f, c = tube(p, .0118 + .0012 * np.sin(np.arange(420) * .9), GUT, 9, wobble=.0012)
    c = np.broadcast_to(c, v.shape) * (1 + .4 * noise(v, 55, 5))[:, None]
    parts.append((v, outward(v, f), np.clip(c, 0, 1)))
    return merge(parts)


def pelvis():
    parts = []
    for side in (1, -1):
        for pts, r, flat in (([(.03, .93, -.07), (.07, .985, -.06), (.105, 1.0, -.015), (.115, .985, .035)], .009, 1.6),
                             ([(.03, .93, -.07), (.075, .93, -.05), (.10, .95, -.005), (.115, .985, .035)], .011, 1.6),
                             ([(.085, .90, .0), (.05, .885, .05), (.0, .875, .06)], .010, 1.0),
                             ([(.085, .90, .0), (.055, .845, -.015), (.0, .865, .055)], .009, 1.0)):
            q = curve(pts, 16) * np.array([side, 1, 1])
            v, f, c = tube(q, r, BONE, 8, flat, wobble=.002)
            parts.append((v, outward(v, f), c))
    return merge(parts)


# -- the head (around the head bone) --------------------------------------------------------------------
HEAD_AT = np.array([0, .128, .016])


def brain():
    n, f = sphere(5)
    warp = n + .18 * np.stack([noise(n, 3.1, k) for k in range(3)], 1)
    g = np.abs(noise(warp, 6.2, 5)) + .45 * np.abs(noise(warp, 12, 6))     # 0 in the folds
    fold = np.clip(1 - g / .20, 0, 1) ** 1.3
    slit = np.clip(1 - np.abs(n[:, 0]) / .06, 0, 1) * np.clip(n[:, 1] + .55, 0, 1)
    r = 1 - .085 * fold - .16 * slit
    low = np.clip(-n[:, 1] - .3, 0, 1)
    v = n * r[:, None] * np.array([.063, .058, .080])
    v[:, 1] += .035 * low * (1 - np.clip(-n[:, 2], 0, 1))
    k = np.clip(fold + slit, 0, 1)[:, None]
    c = np.array(BRAIN) * (1 - k) + np.array(SULCUS) * k
    vein = np.clip(1 - np.abs(noise(n, 4.3, 9)) / .035, 0, 1)[:, None] * (1 - k)
    c = c * (1 - .75 * vein) + np.array([.35, .02, .04]) * .75 * vein
    stem = tube([(0, -.03, -.02), (0, -.06, -.028), (0, -.13, -.035)], [.018, .013, .009], (.78, .62, .5), 10)
    return merge([(v + HEAD_AT, f, c), (stem[0] + HEAD_AT, outward(stem[0], stem[1]), stem[2])])


def skull():
    n, f = sphere(4)
    parts = []
    for k, col in ((1.0, BONE), (.93, (.62, .42, .34))):
        v = n * np.array([.0705, .0655, .089]) * k * (1 + .012 * noise(n, 3, 2))[:, None]
        c = np.outer(1 + .12 * noise(n, 7, 3), col)
        parts.append((v + HEAD_AT, f if k == 1.0 else f[:, ::-1], np.clip(c, 0, 1)))
    return merge(parts)


# -- loose bits (around the origin) -----------------------------------------------------------------------
def brain_chunk(seed):
    n, f = sphere(3)
    s = rng.uniform(.75, 1.25, 3) * np.array([1.25, .75, 1.0]) * .0165
    lump = 1 + .38 * fbm(n, 1.4, seed)
    g = np.abs(noise(n * lump[:, None], 3.1, seed + 2)) + .35 * np.abs(noise(n, 7, seed))
    fold = np.clip(1 - g / .24, 0, 1)
    torn = np.clip(-n[:, 1] * 2 + noise(n, 4, seed) - .4, 0, 1)
    v = n * (lump * (1 - .17 * fold * (1 - torn)) + .16 * torn * noise(n, 9, seed))[:, None] * s
    c = np.array(BRAIN) * (1 - fold[:, None]) + np.array(SULCUS) * fold[:, None]
    c = c * (1 - .6 * torn[:, None]) + np.array([.52, .10, .09]) * .6 * torn[:, None]
    return v, f, np.clip(c, 0, 1)


def skull_bit(seed):
    n = 14
    a = np.arange(n) * 2 * math.pi / n
    r = .017 * (1 + .35 * rng.uniform(-1, 1, n))
    ring = lambda k, y, j: np.stack([np.cos(a) * r * k, y - (r * k) ** 2 * 7 + j, np.sin(a) * r * k], 1)
    v = np.concatenate([ring(1, .003, 0), ring(.5, .003, 0), [[0, .003, 0]], ring(.97, -.0015, 0), ring(.5, -.0015, 0), [[0, -.0015, 0]]])
    f, m = [], 2 * n + 1
    for i in range(n):
        j = (i + 1) % n
        f += [(i, n + i, j), (j, n + i, n + j), (n + i, 2 * n, n + j),
              (m + i, m + j, m + n + i), (m + j, m + n + j, m + n + i), (m + n + i, m + n + j, m + 2 * n), (i, j, m + i), (j, m + j, m + i)]
    c = np.concatenate([np.tile(BONE, (m, 1)), np.tile((.5, .16, .12), (m, 1))])
    return v, np.array(f), c


def meat_chunk(seed, size):
    n, f = sphere(3)
    s = rng.uniform(.6, 1.35, 3) * size
    fibre = noise(n * np.array([2.0, 14, 14]), 1.0, seed)
    v = n * (1 + .42 * fbm(n, 1.7, seed) + .07 * fibre)[:, None] * s
    fat = np.clip(2.2 * noise(n, 2.4, seed + 5) - .75, 0, 1)[:, None]
    c = np.outer(1 + .35 * fibre, MEAT) * (1 - fat) + np.array(FAT) * fat
    return v, f, np.clip(c, 0, 1)


def bone_end():
    """A snapped bone along +Y: splintered end, red marrow."""
    sides = 14
    a = np.arange(sides) * 2 * math.pi / sides
    tip = .034 + .016 * rng.uniform(-1, 1, sides)
    rows, cols = [], []
    for y, r, col in ((-.03, .0125, BONE), (.0, .0125, BONE), (None, .0120, BONE), (None, .0078, (.70, .46, .34)), (.012, .0068, (.34, .03, .03))):
        yy = tip if y is None else np.full(sides, y)
        rows.append(np.stack([np.cos(a) * r, yy, np.sin(a) * r], 1))
        cols.append(np.tile(col, (sides, 1)))
    v = np.concatenate(rows + [[[0, .015, 0]]])
    f = []
    for k in range(4):
        for i in range(sides):
            p, q = k * sides + i, k * sides + (i + 1) % sides
            f += [(p, p + sides, q), (q, p + sides, q + sides)]
    f += [(4 * sides + i, len(v) - 1, 4 * sides + (i + 1) % sides) for i in range(sides)]
    return v, np.array(f), np.concatenate(cols + [[(.34, .03, .03)]])


# -- writing ------------------------------------------------------------------------------------------------
def write(path, nodes, material=None):
    """nodes: {name: (v, f, c) or [(v, f, rgb, metallic, roughness, emission), ...]}"""
    data, views, acc, doc_nodes, meshes, mats = bytearray(), [], [], [], [], []

    def put(a, kind, target):
        a = np.ascontiguousarray(a)
        data.extend(b"\0" * (-len(data) % 4))
        views.append({"buffer": 0, "byteOffset": len(data), "byteLength": a.nbytes, "target": target})
        data.extend(a.tobytes())
        acc.append({"bufferView": len(views) - 1, "count": len(a) if a.ndim > 1 else a.size, "type": kind,
                    "componentType": 5125 if a.dtype == np.uint32 else 5126})
        if target == 34962 and kind == "VEC3":
            acc[-1]["min"], acc[-1]["max"] = a.min(0).tolist(), a.max(0).tolist()
        return len(acc) - 1

    for name, shape in nodes.items():
        prims = []
        for piece in (shape if isinstance(shape, list) else [shape]):
            v, f, c = piece[:3]
            n = np.zeros_like(v)
            fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
            if len(piece) > 3:          # hard edges
                v, n, f = v[f].reshape(-1, 3), np.repeat(fn, 3, 0), np.arange(f.size).reshape(-1, 3)
            else:
                for k in range(3):
                    np.add.at(n, f[:, k], fn)
            n /= np.linalg.norm(n, axis=1)[:, None] + 1e-20
            attr = {"POSITION": put(v.astype(np.float32), "VEC3", 34962), "NORMAL": put(n.astype(np.float32), "VEC3", 34962)}
            if len(piece) > 3:
                mats.append({"pbrMetallicRoughness": {"baseColorFactor": [*c, 1], "metallicFactor": piece[3], "roughnessFactor": piece[4]},
                             "emissiveFactor": list(piece[5])})
            else:
                attr["COLOR_0"] = put(np.broadcast_to(c, v.shape).astype(np.float32), "VEC3", 34962)
                mats.append({"pbrMetallicRoughness": {"metallicFactor": 0, "roughnessFactor": .3}})
            prims.append({"attributes": attr, "indices": put(f.astype(np.uint32).ravel(), "SCALAR", 34963), "material": len(mats) - 1})
        meshes.append({"name": name, "primitives": prims})
        doc_nodes.append({"name": name, "mesh": len(meshes) - 1})
        print(os.path.basename(path), name, sum(acc[p["indices"]]["count"] // 3 for p in prims), "triangles")
    doc = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": list(range(len(doc_nodes)))}], "nodes": doc_nodes, "meshes": meshes,
           "materials": mats, "bufferViews": views, "accessors": acc, "buffers": [{"byteLength": len(data) + (-len(data) % 4)}]}
    js = json.dumps(doc).encode()
    js += b" " * (-len(js) % 4)
    data.extend(b"\0" * (-len(data) % 4))
    with open(path, "wb") as fp:
        fp.write(struct.pack("<4sIII4s", b"glTF", 2, 28 + len(js) + len(data), len(js), b"JSON") + js + struct.pack("<I4s", len(data), b"BIN\0") + data)


# -- the taser: side profiles pushed out to a thickness, with bevelled edges ----------------------------------
def slab(profile, half, bevel=.0025):
    p = np.asarray(profile, float)
    if np.sum(p[:, 0] * np.roll(p[:, 1], -1) - np.roll(p[:, 0], -1) * p[:, 1]) < 0:
        p = p[::-1]
    d0, d1 = p - np.roll(p, 1, 0), np.roll(p, -1, 0) - p
    nrm = lambda d: np.stack([d[:, 1], -d[:, 0]], 1) / np.linalg.norm(d, axis=1)[:, None]
    m = nrm(d0) + nrm(d1)
    inner = p - bevel * m / np.maximum(.35, (m * nrm(d0)).sum(1))[:, None]
    n = len(p)
    ring = lambda q, z: np.concatenate([q, np.full((n, 1), z)], 1)
    v = np.concatenate([ring(inner, -half), ring(p, -half + bevel), ring(p, half - bevel), ring(inner, half)])
    f = []
    for k in range(3):
        for i in range(n):
            a, b = k * n + i, k * n + (i + 1) % n
            f += [(a, b, a + n), (b, b + n, a + n)]
    # ear clipping for the flat sides
    idx = list(range(n))
    cross = lambda a, b, c: (inner[b][0] - inner[a][0]) * (inner[c][1] - inner[a][1]) - (inner[b][1] - inner[a][1]) * (inner[c][0] - inner[a][0])
    while len(idx) > 3:
        for i in range(len(idx)):
            a, b, c = idx[i - 1], idx[i], idx[(i + 1) % len(idx)]
            if cross(a, b, c) > 1e-12 and not any(cross(a, b, q) >= 0 and cross(b, c, q) >= 0 and cross(c, a, q) >= 0 for q in idx if q not in (a, b, c)):
                f += [(3 * n + a, 3 * n + b, 3 * n + c), (c, b, a)]
                idx.pop(i)
                break
        else:
            break
    a, b, c = idx[:3]
    f += [(3 * n + a, 3 * n + b, 3 * n + c), (c, b, a)]
    return v, np.array(f)


def taser():
    """Barrel along +X, up +Y, held at the origin (as the pistol is)."""
    yellow, black, steel, no = (.95, .66, .02), (.025, .025, .03), (.5, .5, .52), (0, 0, 0)
    body = slab([(-.055, .022), (-.050, .060), (-.035, .070), (.085, .070), (.100, .062), (.104, .030), (.030, .022), (.0, .018)], .0165)
    grip = slab([(-.052, .024), (-.005, .022), (-.012, -.02), (-.024, -.072), (-.066, -.066), (-.060, -.04), (-.048, -.01)], .0145)
    guard = slab([(-.004, .022), (.052, .024), (.050, .012), (.040, -.008), (.012, -.014), (-.006, -.010), (-.005, -.005), (.012, -.008), (.036, -.003), (.045, .016), (-.004, .016)], .005, .001)
    trigger = slab([(.012, .02), (.022, .02), (.017, .006), (.019, -.004), (.012, -.003), (.010, .008)], .004, .001)
    cartridge = slab([(.098, .027), (.098, .066), (.132, .064), (.136, .058), (.136, .034), (.132, .028)], .0185)
    stripe = slab([(.112, .036), (.112, .056), (.126, .056), (.126, .036)], .0192, .0005)
    sight = slab([(-.030, .069), (-.028, .078), (-.018, .078), (-.016, .069)], .006, .001)
    front = slab([(.076, .069), (.080, .077), (.086, .077), (.088, .069)], .002, .0005)
    screen = slab([(-.0562, .034), (-.0530, .055), (-.0520, .055), (-.0550, .034)], .010, .0002)
    prongs = []
    for y in (.039, .053):
        prongs.append(slab([(.135, y - .003), (.135, y + .003), (.1375, y + .002), (.1375, y - .002)], .009, .0005))
    out = [(*body, yellow, 0, .42, no), (*grip, black, 0, .75, no), (*guard, black, 0, .6, no), (*trigger, (.5, .05, .02), 0, .5, no),
           (*cartridge, black, 0, .5, no), (*stripe, yellow, 0, .5, no), (*sight, black, 0, .5, no), (*front, black, 0, .5, no),
           (*screen, (.02, .2, .05), 0, .3, (.1, .9, .25))] + [(*p, steel, .9, .3, no) for p in prongs]
    for side in (1, -1):                                       # grip ridges and the side light
        for k in range(5):
            v, f = slab([(.0 + k * .008, .030), (.002 + k * .008, .030), (.006 + k * .008, .046), (.004 + k * .008, .046)], .0005, .0001)
            out.append((v + (0.03, 0, side * .0167), f, black, 0, .6, no))
    return out


# -- pictures ---------------------------------------------------------------------------------------------------
def picture_noise(n, cells, seed):
    g = np.random.default_rng(seed).random((cells, cells))
    return np.asarray(Image.fromarray((g * 255).astype(np.uint8)).resize((n, n), Image.BICUBIC), float) / 255


def splat(name, seed, kind):
    r = np.random.default_rng(seed)
    n = 512
    y, x = np.mgrid[0:n, 0:n] / n * 2 - 1
    f = np.zeros((n, n))
    wx = x + .10 * (picture_noise(n, 9, seed) - .5) + .03 * (picture_noise(n, 40, seed + 1) - .5)
    wy = y + .10 * (picture_noise(n, 9, seed + 2) - .5) + .03 * (picture_noise(n, 40, seed + 3) - .5)
    if kind == "pool":
        d = np.hypot(wx, wy) + .30 * (picture_noise(n, 6, seed + 4) - .5) + .10 * (picture_noise(n, 16, seed + 5) - .5)
        f = np.clip((.72 - d) * 14, 0, 1)
    elif kind == "streak":                      # runs down a wall
        for _ in range(22):
            cx, top = r.normal(0, .28), r.normal(-.5, .16)
            length, w = r.uniform(.1, 1.2), r.uniform(.012, .035)
            t = np.clip((wy - top) / length, 0, 1)
            d = np.hypot((wx - cx) / w, np.where(wy < top, (wy - top) / w, np.where(wy > top + length, (wy - top - length) / w, 0)))
            f = np.maximum(f, np.clip((1.15 - .35 * t - d) * 3, 0, 1))
        f = np.maximum(f, np.clip((.36 - np.hypot(wx, (wy + .52) * 1.2) + .3 * (picture_noise(n, 12, seed) - .5)) * 18, 0, 1))
    else:
        f = np.clip((r.uniform(.2, .34) - np.hypot(wx, wy) + .34 * (picture_noise(n, 10, seed + 7) - .5)) * 16, 0, 1)
        for _ in range(90):                     # drops thrown outwards, longer the further they went
            a, d = r.uniform(0, 2 * math.pi), abs(r.normal(.36, .24))
            if d > .9:
                continue
            s = r.uniform(.008, .035) * (1.25 - d)
            long = 1 + 4.5 * d * r.random()
            u = (wx - d * math.cos(a)) * math.cos(a) + (wy - d * math.sin(a)) * math.sin(a)
            w = -(wx - d * math.cos(a)) * math.sin(a) + (wy - d * math.sin(a)) * math.cos(a)
            f = np.maximum(f, np.clip((1 - np.hypot(u / (s * long), w / s)) * 4, 0, 1))
    thick = np.asarray(Image.fromarray((f * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(9)), float) / 255
    dark = np.clip(thick * 1.1, 0, 1)
    rgb = np.stack([.15 - .10 * dark, .004 - .002 * dark, .003 - .0015 * dark], 2) * (.85 + .3 * picture_noise(n, 60, seed + 9))[..., None]
    rgb = np.clip(rgb, 0, 1) ** (1 / 2.2)
    Image.fromarray((np.dstack([rgb, f * (.82 + .18 * dark)]) * 255).astype(np.uint8)).save(os.path.join(OUT, name + ".png"))
    soft = np.asarray(Image.fromarray((f * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(4)), float) / 255
    gy, gx = np.gradient(soft * 9)
    m = np.dstack([-gx, gy, np.ones_like(gx)])
    m /= np.linalg.norm(m, axis=2)[..., None]
    Image.fromarray(((m * .5 + .5) * 255).astype(np.uint8)).save(os.path.join(OUT, name + "_normal.png"))


if __name__ == "__main__":
    upper = {"ribs": ribcage(), "spine_top": spine(1.18, 1.555), "lungs": lungs(), "heart": heart()}
    lower = {"spine_low": spine(.90, 1.18), "belly": belly(), "pelvis": pelvis()}
    for k, (v, t, c) in upper.items():      # the chest gets flatter towards the collar
        v[:, 2] -= np.clip(v[:, 1] - 1.30, 0, .16) * .22 * np.clip((v[:, 2] + .05) / .1, 0, 1)
    head = {"skull": skull(), "brain": brain()}
    m = {**upper, **lower, **head}
    # the women's bodies are 3 cm shorter at the chest, narrower and sit further back
    thin = lambda k, v: np.stack([v[:, 0], v[:, 1], v[:, 2] - (np.clip(v[:, 1] - 1.27, 0, .16) * .28 * np.clip((v[:, 2] + .06) / .08, 0, 1) if k in upper else 0)], 1)
    f = {k: (thin(k, v) * np.array([.84, 1, .80]) + (0, -.03 if k in upper else -.015, -.028) if k not in head else v * np.array([.97, .97, .97]), t, c) for k, (v, t, c) in m.items()}
    write(os.path.join(OUT, "insides_m.glb"), m)
    write(os.path.join(OUT, "insides_f.glb"), f)
    bits = {f"brain_{i}": brain_chunk(20 + i) for i in range(4)}
    bits |= {f"skull_{i}": skull_bit(i) for i in range(3)}
    bits |= {f"meat_{i}": meat_chunk(40 + i, (.016, .022, .030, .026)[i]) for i in range(4)}
    bits["bone"] = bone_end()
    write(os.path.join(OUT, "bits.glb"), bits)
    write(os.path.join(ROOT, "weapon", "taser.glb"), {"taser": taser()})
    for i in range(4):
        splat(f"splat_{i}", 100 + i * 10, "splat")
    splat("pool", 200, "pool")
    splat("streak", 211, "streak")
    Image.new("RGB", (4, 4), (255, 125, 0)).save(os.path.join(OUT, "wet.png"))      # occlusion, roughness, metallic
