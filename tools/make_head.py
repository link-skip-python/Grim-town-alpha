"""Builds what is inside a head: skull, jaw, teeth, gums, tongue, eyes, muscle and brain.

  python tools/make_head.py          (needs numpy and Pillow)

Everything is fitted to the avatars in people/, so that no bone sticks out of any face, and is
written to gore/head_m.glb and gore/head_f.glb, placed around the head bone.
"""
import glob, json, math, os, struct
import numpy as np
import make_gore as g

ROOT = g.ROOT
MID = np.array([0, .10, .0])            # rays to the skin start here
NT, NP = 64, 128
BONE, GUM, MUSCLE, FAT = np.array([.84, .75, .60]), np.array([.66, .25, .25]), np.array([.46, .055, .045]), np.array([.80, .56, .27])


# -- how much room there is under the skin ---------------------------------------------------------------
def head_of(path):
    b = open(path, "rb").read()
    n = struct.unpack("<I", b[12:16])[0]
    j, d = json.loads(b[20:20 + n]), b[28 + n:]

    def acc(i):
        a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]
        k = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}[a["type"]]
        t = {5126: "f4", 5123: "u2", 5125: "u4", 5121: "u1"}[a["componentType"]]
        return np.frombuffer(d, t, a["count"] * k, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, k)
    skin = j["skins"][0]
    bind = acc(skin["inverseBindMatrices"]).reshape(-1, 4, 4)
    at = [np.linalg.inv(bind[q].T)[:3, 3] for q, x in enumerate(skin["joints"]) if j["nodes"][x].get("name") == "head"][0]
    for m in j["meshes"]:
        for p in m["primitives"]:
            if j["materials"][p["material"]].get("name", "").endswith("_head"):
                return acc(p["attributes"]["POSITION"]).astype(float) - at, acc(p["indices"]).reshape(-1, 3).astype(int)


def directions():
    t = (np.arange(NT) + .5) / NT * math.pi
    p = np.arange(NP) / NP * 2 * math.pi
    t, p = np.meshgrid(t, p, indexing="ij")
    return np.stack([np.sin(t) * np.sin(p), np.cos(t), np.sin(t) * np.cos(p)], -1).reshape(-1, 3)


def room(female):
    """For every direction from MID, how far it is to the skin of the slimmest head."""
    seen = []
    dirs = directions()
    for path in sorted(glob.glob(os.path.join(ROOT, "people", "*.glb"))):
        if ("Female" in path) != female:
            continue
        found = head_of(path)
        if found is None:
            continue
        v, f = found
        a = v[f[:, 0]] - MID; e1 = v[f[:, 1]] - MID - a; e2 = v[f[:, 2]] - MID - a
        far = np.zeros(len(dirs))
        s = -a; q = np.cross(s, e1); tq = (e2 * q).sum(1)
        for i in range(0, len(dirs), 512):
            d = dirs[i:i + 512, None]
            h = np.cross(d, e2[None])
            det = (e1 * h).sum(-1)
            with np.errstate(divide="ignore", invalid="ignore"):
                u = (s * h).sum(-1) / det
                w = (d * q).sum(-1) / det
                t = tq / det
            ok = (np.abs(det) > 1e-14) & (u >= -1e-4) & (w >= -1e-4) & (u + w <= 1.0002) & (t > 0)
            far[i:i + 512] = np.where(ok, t, 0).max(1)
        far[far < .05] = np.inf            # looks out of the neck, or the avatar has no skin under its hat
        seen.append(far)
    seen = np.sort(np.array(seen), 0)          # not the very slimmest: one odd collar would squash every jaw
    r = seen[len(seen) // 6].reshape(NT, NP)
    r[~np.isfinite(r)] = .5
    return r


def reach(r, d):
    t = np.arccos(np.clip(d[..., 1], -1, 1)) / math.pi * NT - .5
    p = (np.arctan2(d[..., 0], d[..., 2]) / (2 * math.pi) % 1) * NP
    t = np.clip(t, 0, NT - 1.001)
    i, k = t.astype(int), p.astype(int) % NP
    u, w = t - i, p - np.floor(p)
    k2 = (k + 1) % NP
    return (r[i, k] * (1 - w) + r[i, k2] * w) * (1 - u) + (r[i + 1, k] * (1 - w) + r[i + 1, k2] * w) * u


# -- solids: distance to the surface, negative inside ------------------------------------------------------
def ball(p, c, r):
    q = (p - np.array(c)) / np.array(r)
    n = np.linalg.norm(q, axis=-1)
    return (n - 1) * np.min(r)


def rod(p, pts, rs, squash=(1, 1, 1)):
    """A chain of rounded rods; `squash` < 1 makes it thicker along that axis."""
    s = np.array(squash)
    out = np.full(p.shape[:-1], np.inf)
    q = p * s
    pts = np.array(pts) * s
    for a, b, ra, rb in zip(pts[:-1], pts[1:], rs[:-1], rs[1:]):
        ab = b - a
        t = np.clip(((q - a) @ ab) / (ab @ ab), 0, 1)
        out = np.minimum(out, np.linalg.norm(q - a - t[..., None] * ab, axis=-1) - (ra + (rb - ra) * t))
    return out


def box(p, c, half, r):
    q = np.abs(p - np.array(c)) - (np.array(half) - r)
    return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) - r


def join(a, b, k):
    h = np.clip(.5 + .5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def cut(a, b, k=.002):
    return -join(-a, b, k)


# the row of teeth: an arch in the xz plane
ARCH = (.0265, .052, .052)               # half the width, its length, and where it starts


def arch(a):
    return np.array([ARCH[0] * math.sin(a), 0, ARCH[2] + ARCH[1] * math.cos(a)])


def arch_rod(p, y, r, tall):
    pts = [arch(a) + (0, y, 0) for a in np.linspace(-1.62, 1.62, 15)]
    return rod(p, pts, [r] * 15, (1, r / tall, 1))


CRANIUM = (0, .128, .008), (.074, .074, .094)


def bones(p, wall=-1.0, slim=0.0):
    """Skull and jaw. `wall` > 0 is where the skull has to stay solid; `slim` draws in the back of the jaw."""
    q = p.copy(); q[..., 0] = np.abs(q[..., 0])         # both sides are alike
    c, r = CRANIUM
    d = ball(q, c, r)
    d = join(d, rod(q, [(0, .110, .090), (.022, .115, .091), (.047, .108, .074)], [.007, .009, .007]), .012)     # brow
    d = join(d, box(q, (0, .064, .080), (.029, .026, .024), .012), .012)                                  # upper jaw
    d = join(d, rod(q, [(.030, .072, .088), (.050, .077, .074), (.063, .082, .045)], [.008, .0085, .005]), .008)
    d = np.minimum(d, rod(q, [(.063, .082, .045), (.069, .085, .020), (.068, .087, -.004)], [.0045, .0035, .0045], (1, .7, 1)))
    d = join(d, rod(q, [(.056, .072, -.022), (.052, .050, -.016)], [.011, .006]), .010)                    # behind the ear
    d = join(d, arch_rod(q, .046, .0052, .010), .004)
    d = np.minimum(d, np.maximum(ball(q, (0, .051, .056), (.027, .006, .050)), .046 - q[..., 1]))            # palate
    inner = np.maximum(ball(q, c, np.array(r) - .0062), wall)
    d = cut(d, inner)
    d = cut(d, ball(q, (.033, .098, .098), (.0195, .0165, .040)), .004)                                     # eye sockets
    nose = np.maximum(ball(q, (0, .066, .104), (.0125, .0195, .034)), .0012 - q[..., 0])                   # leaves the septum
    d = cut(d, nose, .002)
    d = cut(d, rod(q, [(0, .02, -.022), (0, .075, -.014)], [.016, .015]), .004)                             # for the spinal cord
    q[..., 0] *= 1 + slim * np.clip((.07 - q[..., 2]) / .04, 0, 1)
    jaw = rod(q, [(0, -.004, .103), (.018, -.004, .096), (.036, -.003, .072), (.050, .002, .034)], [.0062, .0060, .0056, .0054], (1, .52, 1))
    jaw = join(jaw, rod(q, [(.050, .002, .034), (.054, .030, .022), (.058, .058, .012), (.060, .071, .008)], [.0052, .0046, .0042, .006], (1, 1, .42)), .006)
    jaw = join(jaw, rod(q, [(.053, .030, .030), (.055, .064, .036)], [.0045, .0025]), .006)                 # where the chewing muscle holds on
    jaw = join(jaw, arch_rod(q, .006, .0048, .009), .004)
    return d, jaw


MOUTH = (0, .024, .066), (.029, .019, .052)


def surface(field, lo, hi, step):
    """Surface nets: one vertex in every cell the surface goes through."""
    n = np.ceil((np.array(hi) - lo) / step).astype(int) + 1
    ax = [lo[k] + np.arange(n[k]) * step for k in range(3)]
    d = np.concatenate([field(np.stack(np.meshgrid(ax[0][i:i + 16], ax[1], ax[2], indexing="ij"), -1)) for i in range(0, n[0], 16)])
    inside = d < 0
    total = np.zeros(tuple(n - 1)); count = np.zeros(tuple(n - 1)); pos = np.zeros((*(n - 1), 3))
    full = [slice(0, -1)] * 3
    corners = [(i, j, k) for i in (0, 1) for j in (0, 1) for k in (0, 1)]
    at = lambda a, c: a[tuple(slice(o, n[q] - 1 + o) for q, o in enumerate(c))]
    for a in corners:
        for k in range(3):
            if a[k]:
                continue
            b = tuple(1 if q == k else a[q] for q in range(3))
            da, db = at(d, a), at(d, b)
            hit = (da < 0) != (db < 0)
            t = np.where(hit, da / np.where(hit, da - db, 1), 0)
            for q in range(3):
                pos[..., q] += hit * (a[q] + (t if q == k else 0))
            count += hit
    used = count > 0
    number = np.full(used.shape, -1); number[used] = np.arange(used.sum())
    cell = np.stack(np.nonzero(used), 1)
    v = np.array(lo) + (cell + pos[used] / count[used][:, None]) * step
    faces = []
    for k in range(3):
        i, j = (k + 1) % 3, (k + 2) % 3
        s = [slice(1, -1)] * 3; s[k] = slice(0, -1)
        e = [slice(1, -1)] * 3; e[k] = slice(1, None)
        A, Bx = inside[tuple(s)], inside[tuple(e)]
        for flip, mask in ((False, A & ~Bx), (True, ~A & Bx)):
            c = np.stack(np.nonzero(mask), 1)
            off = np.ones(3, int); off[k] = 0
            c = c + off
            def num(di, dj):
                m = c.copy(); m[:, i] -= di; m[:, j] -= dj
                return number[m[:, 0], m[:, 1], m[:, 2]]
            quad = [num(1, 1), num(0, 1), num(0, 0), num(1, 0)]
            if flip:
                quad.reverse()
            faces += [np.stack([quad[0], quad[1], quad[2]], 1), np.stack([quad[0], quad[2], quad[3]], 1)]
    return v, np.concatenate(faces)


# -- the parts ----------------------------------------------------------------------------------------------
def build(female):
    r = room(female)
    size = .965 if female else 1.0
    move = np.array([0, -.004, -.003]) if female else np.zeros(3)

    def under_skin(p, depth):              # p as in the men's head; > 0 is too close to the skin
        w = p * size + move - MID
        n = np.linalg.norm(w, axis=-1) + 1e-9
        return (n - reach(r, w / n[..., None]) + depth) * .8

    # Where there is too little room things are squeezed, more and more towards the skin, rather than cut off.
    SOFT, DEPTH = .016, .0062

    def limits(p):
        w = p * size + move - MID
        n = np.linalg.norm(w, axis=-1) + 1e-9
        return w, n, reach(r, w / n[..., None]) - DEPTH - SOFT

    def back(w, n, m):
        return (w * (m / n)[..., None] + MID - move) / size

    def squeezed(p):
        w, n, l = limits(p)
        return back(w, n, np.where(n > l, l + SOFT * (1 - np.exp(-np.maximum(n - l, 0) / SOFT)), n))

    def relaxed(p):                        # the other way round
        w, n, l = limits(p)
        return back(w, n, np.where(n > l, l - SOFT * np.log(np.maximum(1 - (n - l) / SOFT, 1e-3)), n))

    lo, hi = (-.10, -.036, -.125), (.10, .222, .135)
    out = {}

    def both(p):
        return bones(relaxed(p), under_skin(p, DEPTH + .0052), .12 if female else .04)

    def skull_field(p):
        return both(p)[0]

    def jaw_field(p):
        return both(p)[1]

    for name, field in (("skull", skull_field), ("jaw", jaw_field)):
        v, f = surface(field, lo, hi, .0024)
        real, v = v, relaxed(v)
        c = np.outer(1 + .10 * g.noise(v, 90, 3) + .06 * g.noise(v, 260, 4), BONE)
        a = np.clip(np.arctan2(v[:, 0] / ARCH[0], (v[:, 2] - ARCH[2]) / ARCH[1]), -1.62, 1.62)
        near = np.hypot(v[:, 0] - ARCH[0] * np.sin(a), v[:, 2] - ARCH[2] - ARCH[1] * np.cos(a))
        gum = np.clip((.0105 - near) / .003, 0, 1) * np.clip((.0175 - np.abs(v[:, 1] - .0245)) / .003, 0, 1)
        if name == "skull":                # the roof of the mouth
            gum = np.maximum(gum, np.clip((.0515 - v[:, 1]) / .002, 0, 1) * (np.abs(v[:, 0]) < .026) * (v[:, 2] > .012))
            low = np.linalg.norm((v - CRANIUM[0]) / (np.array(CRANIUM[1]) - .003), axis=1) < 1
            c = np.where(low[:, None], c * np.array([.80, .50, .44]), c)       # the lining inside the skull
        c = c * (1 - gum[:, None]) + np.outer(1 + .12 * g.noise(v, 150, 8), GUM) * gum[:, None]
        out[name] = (real, f, np.clip(c, 0, 1))

    def flesh_field(p):
        d = under_skin(p, .0042)
        # below the skull at the back there is only the neck
        neck = np.hypot(p[..., 0], p[..., 2] + .010) - .046 - .5 * np.maximum(p[..., 1] - .030, 0) - np.maximum(p[..., 2] - .015, 0) * 2
        d = np.maximum(d, np.where(p[..., 1] < .060, neck, -1))
        t = relaxed(p)
        skull, jaw = both(p)
        d = np.maximum(d, -.0004 - np.minimum(skull, jaw))
        d = np.maximum(d, -.0015 - ball(t, CRANIUM[0], CRANIUM[1]))
        d = np.maximum(d, -np.maximum(ball(p, *MOUTH), under_skin(p, .0095)))
        q = p.copy(); q[..., 0] = np.abs(q[..., 0])
        d = np.maximum(d, -ball(q, (.033, .098, .100), (.0165, .0150, .036)))
        return np.maximum(d, -.030 - p[..., 1])

    v, f = surface(flesh_field, (-.11, -.036, -.125), (.11, .226, .145), .0027)
    fibre = g.noise(v * np.array([1, .22, .5]), 420, 2)
    fat = np.clip(2.4 * g.fbm(v, 45, 5) - .65, 0, 1)[:, None]
    c = np.outer(1 + .40 * fibre, MUSCLE) * (1 - fat) + np.outer(1 + .15 * fibre, FAT) * fat
    out["flesh"] = (v, f, np.clip(c, 0, 1))

    # teeth: from the middle to the back, (width, length, thickness)
    teeth = []
    upper = [(.0082, .0118, .0055), (.0066, .0108, .0055), (.0074, .0124, .0068), (.0068, .0100, .0080), (.0068, .0098, .0085), (.0096, .0094, .0100), (.0092, .0090, .0098)]
    lower = [(.0056, .0108, .0052), (.0060, .0108, .0054), (.0068, .0118, .0066), (.0068, .0102, .0074), (.0070, .0098, .0080), (.0100, .0092, .0096), (.0096, .0090, .0094)]
    n, t = g.sphere(2)
    for row, kinds in enumerate((upper, lower)):
        a = np.linspace(0, 1.6, 400)
        path = np.array([arch(x) for x in a])
        along = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
        fit = along[-1] / (sum(k[0] for k in kinds) + .001)
        gone = 0.0
        for k, (w, h, th) in enumerate(kinds):
            w *= min(fit, 1.0)
            x = np.interp(gone + w / 2, along, a); gone += w
            for side in (-1, 1):
                q = np.sign(n) * np.abs(n) ** .62                       # nearly a box
                tip = np.clip(-q[:, 1] if row == 0 else q[:, 1], -1, 1)
                q = q * np.array([w * .49, h / 2, th / 2])
                front = np.clip(1 - k / 3, 0, 1)
                q[:, 2] *= 1 - .55 * front * np.clip(tip, 0, 1)          # the front ones are chisels
                q[:, 0] *= 1 - .16 * np.clip(-tip, 0, 1) - (.35 * np.clip(tip, 0, 1) ** 3 if k == 2 else 0)
                if k > 2:
                    q[:, 1] += (1 if row == 0 else -1) * np.clip(tip - .5, 0, 1) * .0022 * np.cos(q[:, 0] / w * 9)
                ang = math.atan2(ARCH[1] * math.sin(x), ARCH[0] * math.cos(x)) * side      # faces outwards
                nx = np.array([math.sin(x) / ARCH[0], math.cos(x) / ARCH[1]]); nx /= np.linalg.norm(nx)
                s_, c_ = nx[0] * side, nx[1]
                turned = np.stack([q[:, 0] * c_ + q[:, 2] * s_, q[:, 1], -q[:, 0] * s_ + q[:, 2] * c_], 1)
                at = arch(x * side) + np.array([0, .0248 + h / 2 if row == 0 else .0240 - h / 2, 0])
                if row == 1:
                    at[2] -= .0022
                root = np.clip(-tip * 1.4, 0, 1)[:, None]
                col = np.array([.93, .89, .78]) * (1 - root) + np.array([.80, .58, .42]) * root
                teeth.append((turned + at, t, col))
    tv, tf, tc = g.merge(teeth)
    out["teeth"] = (squeezed(tv), tf, tc)

    n, t = g.sphere(4)
    v = n * np.array([.0215, .0100, .0400])
    v[:, 1] -= .0035 * np.exp(-(v[:, 0] / .0028) ** 2) * (n[:, 1] > 0) + 14 * np.clip(-.01 - v[:, 2], 0, 1) ** 2
    v += n * (.0007 * g.noise(n, 22, 4))[:, None]
    c = np.outer(1 + .22 * g.noise(n, 24, 6), (.70, .30, .29))
    out["tongue"] = (v + (0, .0175, .062), t, np.clip(c, 0, 1))

    eyes = []
    n, t = g.sphere(3)
    for side in (-1, 1):
        vein = np.clip(1 - np.abs(g.noise(n, 4.5, 3 + side)) / .06, 0, 1)[:, None] * np.clip(.7 - n[:, 2:3], 0, 1)
        eyes.append((n * .0118 + (side * .0325, .098, .0835), t, np.array([.88, .84, .78]) * (1 - .8 * vein) + np.array([.6, .04, .04]) * .8 * vein))
        nerve = g.tube(g.curve([(side * .0325, .098, .073), (side * .027, .096, .058), (side * .018, .097, .046)], 8), .0026, (.80, .62, .46), 8)
        eyes.append((nerve[0], g.outward(nerve[0] - nerve[0].mean(0), nerve[1]), nerve[2]))
        for k, (x, y) in enumerate(((0, .011), (0, -.011), (.011, 0), (-.011, 0))):      # the muscles that turn it
            m = g.tube(g.curve([(side * .0325 + x, .098 + y, .084), (side * .031 + x * .8, .098 + y * .8, .068), (side * .020, .097, .047)], 8), [.0012, .0022, .0028, .003, .003, .0026, .002, .0015], tuple(MUSCLE * 1.2), 6, .5)
            eyes.append((m[0], g.outward(m[0] - m[0].mean(0), m[1]), m[2]))
    out["eyes"] = g.merge(eyes)

    # the brain fills the skull
    n, t = g.sphere(6)
    half = np.array(CRANIUM[1]) - .0085
    warp = n + .22 * np.stack([g.noise(n, 2.3, k) for k in range(3)], 1)
    winding = np.abs(np.sin(15 * g.noise(warp, 2.1, 5) + 5 * g.noise(warp, 4.4, 6)))      # 0 along the folds
    fold = np.clip(1 - winding / .42, 0, 1) ** 1.4
    slit = np.clip(1 - np.abs(n[:, 0]) / .045, 0, 1) * np.clip(n[:, 1] * 2 + 1.2, 0, 1)
    b = n * (1 - .075 * fold - .13 * slit)[:, None] * half
    low = np.clip(-n[:, 1] - .3, 0, 1)
    b[:, 1] += .045 * low * (1 - np.clip(-n[:, 2], 0, 1))
    b += CRANIUM[0]
    k = np.clip(fold * .9 + slit, 0, 1)[:, None]
    c = np.array([.83, .57, .52]) * (1 - k) + np.array([.40, .07, .07]) * k
    vein = np.clip(1 - np.abs(g.noise(n, 3.9, 9)) / .022, 0, 1)[:, None]
    c = c * (1 - .7 * vein) + np.array([.36, .03, .06]) * .7 * vein
    stem = g.tube([(0, .095, -.004), (0, .068, -.013), (0, .0, -.024)], [.016, .013, .009], (.80, .66, .54), 12)
    b, t, c = g.merge([(b, t, c), (stem[0], g.outward(stem[0] - stem[0].mean(0), stem[1]), stem[2])])
    little, t2 = g.sphere(4)
    lines = np.abs(np.sin(little[:, 1] * 34 + 1.5 * g.noise(little, 3, 2)))
    w = little * np.array([.040, .019, .024]) * (1 - .07 * (1 - lines))[:, None]
    shade = (np.array([.74, .44, .40])[None] * (.55 + .45 * lines[:, None]))
    b, t, c = g.merge([(b, t, c), (w + (0, .077, -.036), t2, shade)])
    b = squeezed(b)
    out["brain"] = (b, t, c)
    return {k: (v * size + move, f, c) for k, (v, f, c) in out.items()}


if __name__ == "__main__":
    for female in (False, True):
        g.write(os.path.join(g.OUT, "head_f.glb" if female else "head_m.glb"), build(female))
