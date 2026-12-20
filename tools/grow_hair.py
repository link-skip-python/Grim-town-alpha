"""Grows hair strands on the people: python tools/grow_hair.py [name ...] [--look folder]

Every head has its hair painted on. From that picture come the place of the hair, its colour and the way it is
combed; the strands start on the head and follow it. Writes people/hair/<name>.tfx for the TressFX
add-on (github.com/ismailivanov/TressFX-Godot, MIT). --look also draws a picture of each, to check without the game.
"""
import io, json, os, struct, sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
from scipy.spatial import cKDTree

HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
PEOPLE = os.path.join(HERE, "people")
OUT = os.path.join(PEOPLE, "hair")

# name: (style, length in m, lift in m, curl in m, strands)
SHORT, LOOSE, BACK = "short", "loose", "back"
STYLES = {
    "Business_Female_02": (LOOSE, 0.07, 0.004, 0.0015, 4200),
    "Business_Female_03": (LOOSE, 0.07, 0.004, 0.0, 4200),
    "Business_Male_01": (SHORT, 0.035, 0.006, 0.001, 3600),
    "Business_Male_03": (SHORT, 0.025, 0.005, 0.0, 3600),
    "Business_Male_06": (SHORT, 0.022, 0.005, 0.0, 3600),
    "Female_Adult_01": (BACK, 0.06, 0.002, 0.0, 4200),
    "Female_Adult_02": (BACK, 0.06, 0.002, 0.0, 4200),
    "Female_Adult_03": (LOOSE, 0.07, 0.004, 0.0, 4200),
    "Female_Adult_05": (LOOSE, 0.08, 0.004, 0.0, 4200),
    "Female_Adult_07": (BACK, 0.06, 0.002, 0.0005, 4200),
    "Female_Adult_08": (LOOSE, 0.09, 0.004, 0.0, 4200),
    "Female_Adult_11": (BACK, 0.05, 0.002, 0.001, 4200),
    "Female_Adult_13": (BACK, 0.06, 0.002, 0.0, 4200),
    "Female_Adult_17": (BACK, 0.06, 0.002, 0.0005, 4200),
    "Gardener_Male_01": (SHORT, 0.025, 0.004, 0.0, 3600),
    "Male_Adult_01": (SHORT, 0.04, 0.006, 0.0005, 3600),
    "Male_Adult_02": (SHORT, 0.035, 0.008, 0.003, 3600),
    "Male_Adult_04": (SHORT, 0.02, 0.006, 0.002, 3600),
    "Male_Adult_05": (SHORT, 0.025, 0.004, 0.0, 3600),
    "Male_Adult_06": (SHORT, 0.04, 0.010, 0.0035, 3600),
    "Male_Adult_07": (SHORT, 0.022, 0.005, 0.0, 3600),
    "Male_Adult_12": (SHORT, 0.014, 0.005, 0.0015, 3600),
    "Male_Adult_13": (SHORT, 0.016, 0.003, 0.0, 3000),
    "Male_Adult_14": (SHORT, 0.016, 0.003, 0.0, 3000),
    "Medical_Female_02": (BACK, 0.06, 0.002, 0.0, 4200),
    "Medical_Male_02": (SHORT, 0.04, 0.010, 0.0035, 3600),
    "Sports_Female_02": (BACK, 0.06, 0.002, 0.0, 4200),
    "Sports_Male_03": (SHORT, 0.03, 0.006, 0.002, 3600),
    "Sports_Male_04": (SHORT, 0.03, 0.006, 0.0005, 3600),
}
VERTS = 8


def read(name):
    d = open(os.path.join(PEOPLE, name + ".glb"), "rb").read()
    n = struct.unpack("<I", d[12:16])[0]
    j = json.loads(d[20:20 + n])
    b = d[28 + n:]

    def acc(i):
        a = j["accessors"][i]
        v = j["bufferViews"][a["bufferView"]]
        kind = {5126: "<f4", 5125: "<u4", 5123: "<u2", 5121: "u1"}[a["componentType"]]
        w = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
        size = np.dtype(kind).itemsize * w
        step = v.get("byteStride", size)
        at = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        raw = np.frombuffer(b, np.uint8)[at:at + step * (a["count"] - 1) + size]
        rows = np.lib.stride_tricks.as_strided(raw, (a["count"], size), (step, 1))
        return np.frombuffer(rows.copy().tobytes(), kind).reshape(a["count"], w)

    for p in j["meshes"][0]["primitives"]:
        mat = j["materials"][p["material"]]["name"]
        if mat.endswith("_head"):
            at = p["attributes"]
            picture = Image.open(os.path.join(PEOPLE, "%s_%s.jpg" % (name, mat))).convert("RGB")
            return acc(at["POSITION"]).astype(float), acc(at["NORMAL"]).astype(float), acc(at["TEXCOORD_0"]).astype(float), \
                acc(p["indices"]).reshape(-1, 3).astype(int), np.asarray(picture).astype(float) / 255.0


def hair_mask(img, loose, short):
    """Where the picture shows hair: what looks more like the sides of the head than like cheeks and neck."""
    size = img.shape[0]
    grey = img.mean(2)
    soft = np.stack([gaussian_filter(img[..., k], 3) for k in range(3)], 2)
    rough = np.sqrt(np.maximum(gaussian_filter((grey - gaussian_filter(grey, 4)) ** 2, 5), 0))
    s = soft.sum(2, keepdims=True) + 0.02
    feat = np.concatenate([np.log(s), soft[..., :2] / s * 6.0, np.log(rough[..., None] + 0.004)], 2)

    def box(u0, v0, u1, v1):
        return feat[int(v0 * size):int(v1 * size), int(u0 * size):int(u1 * size)].reshape(-1, 4)

    skin = np.concatenate([box(.38, .36, .46, .42), box(.54, .36, .62, .42), box(.40, .475, .60, .50), box(.47, .25, .53, .27)])
    hair = np.concatenate([box(.10, .10, .22, .20), box(.78, .10, .90, .20)])
    ms, mh = np.median(skin, 0), np.median(hair, 0)
    spread = np.cov((np.concatenate([skin - ms, hair - mh])).T) + np.eye(4) * 1e-4
    w = np.linalg.solve(spread, mh - ms)
    score = (feat - (ms + mh) / 2) @ w
    score = gaussian_filter(score / (np.abs((mh - ms) @ w) / 2), 2)        # -1 skin, 1 hair
    v, u = np.mgrid[0:size, 0:size] / size
    face = ((u - 0.5) / 0.19) ** 2 + ((v - 0.36) / 0.135) ** 2 < 1         # brows, eyes, beard
    beard = (np.abs(u - 0.5) < 0.2) & (v > 0.36) & (v < 0.56)
    ears = (np.abs(np.abs(u - 0.5) - 0.235) < 0.035) & (v > 0.27) & (v < 0.42)
    score[(face | beard | ears) & (v < 0.6)] = -1
    if not loose:
        score[(v > 0.46) & (v < 0.62) & (np.abs(u - 0.5) < 0.38)] = -1        # necklaces and collars
    if short:
        score[(v > 0.55) & (v < 0.70)] = -1
    score[(v > 0.60) & (u < 0.38)] = -1                                     # mouth and eyes
    return score


def combed(img):
    """The way the painted hair runs, in the picture: an angle without a sign, as (cos 2a, sin 2a)."""
    grey = gaussian_filter(img.mean(2), 1.0)
    gy, gx = np.gradient(grey)
    xx, yy, xy = (gaussian_filter(q, 6) for q in (gx * gx, gy * gy, gx * gy))
    a = 0.5 * np.arctan2(2 * xy, xx - yy) + np.pi / 2                       # along, not across
    sure = np.sqrt((xx - yy) ** 2 + 4 * xy ** 2) / (xx + yy + 1e-9)
    return a, sure


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def grow(name):
    style, length, lift, curl, count = STYLES[name]
    rng = np.random.default_rng(abs(hash(name)) % 1 + sum(map(ord, name)))
    P, N, UV, T, img = read(name)
    size = img.shape[0]
    score = hair_mask(img, style == LOOSE, style == SHORT)
    angle, sure = combed(img)
    a, b, c = P[T[:, 0]], P[T[:, 1]], P[T[:, 2]]
    cross = np.cross(b - a, c - a)
    area = np.linalg.norm(cross, axis=1)
    pick = rng.choice(len(T), 260000, p=area / area.sum())
    r = rng.random((len(pick), 2))
    flip = r.sum(1) > 1
    r[flip] = 1 - r[flip]
    w = np.stack([1 - r.sum(1), r[:, 0], r[:, 1]], 1)[..., None]
    pos = (P[T[pick]] * w).sum(1)
    nor = unit((N[T[pick]] * w).sum(1))
    uv = (UV[T[pick]] * w).sum(1)
    px = np.clip((uv % 1.0 * size).astype(int), 0, size - 1)
    ok = score[px[:, 1], px[:, 0]] > 0.25
    top = P[:, 1].max()
    ok &= pos[:, 1] > top - 0.42
    # picture -> head: how a step in the picture moves over the skin
    e1, e2 = b - a, c - a
    d1, d2 = UV[T[:, 1]] - UV[T[:, 0]], UV[T[:, 2]] - UV[T[:, 0]]
    det = d1[:, 0] * d2[:, 1] - d2[:, 0] * d1[:, 1]
    det = np.where(np.abs(det) < 1e-12, 1e-12, det)[:, None]
    du = (e1 * d2[:, 1:2] - e2 * d1[:, 1:2]) / det
    dv = (e2 * d1[:, 0:1] - e1 * d2[:, 0:1]) / det
    pos, nor, uv, px, pick = pos[ok], nor[ok], uv[ok], px[ok], pick[ok]
    an = angle[px[:, 1], px[:, 0]]
    trust = sure[px[:, 1], px[:, 0]][:, None]
    way = unit(du[pick] * np.cos(an)[:, None] + dv[pick] * np.sin(an)[:, None])
    # which end of the line is the tip
    whorl = np.array([0.0, top - 0.012, np.percentile(pos[:, 2], 30)])
    mid = np.array([0.0, top - 0.11, (P[:, 2].min() + P[:, 2].max()) / 2 - 0.01])
    out = unit(pos - whorl)
    down = np.array([0, -1.0, 0])
    if style == SHORT:
        flow = out + down * 0.25
    elif style == LOOSE:
        side = pos * np.array([1.0, 0, 0])
        flow = unit(side) * 0.6 + down * 1.2 + out * 0.5
    else:
        flow = np.array([0, -0.25, -1.0]) + down * 0.0 + (pos - whorl) * np.array([0, 0, 0.0])
        flow = np.broadcast_to(flow, pos.shape).copy()
        low = pos[:, 2] < np.percentile(pos[:, 2], 22)                       # the bun or the tail hangs
        flow[low] = flow[low] * 0.2 + down
    flow = unit(flow - nor * (flow * nor).sum(1, keepdims=True))
    sign = np.sign((way * flow).sum(1, keepdims=True))
    sign[sign == 0] = 1
    trust = np.clip(trust * 1.6, 0, 1) * (np.abs((way * flow).sum(1, keepdims=True)) > 0.25)
    way = unit(way * sign * trust + flow * (1.05 - trust))
    tree = cKDTree(pos)
    near = tree.query(pos, 24, workers=1)[1]
    for _ in range(2):
        way = way[near].mean(1)
        way = unit(way - nor * (way * nor).sum(1, keepdims=True))
    # roots, spread evenly: the best spaced of many
    start = rng.permutation(len(pos))[:count * 6]
    keep, gap = [], np.sqrt(len(pos) / 260000 * area.sum() / 2 / count) * 0.62
    grid = {}
    for i in start:
        k = tuple((pos[i] // gap).astype(int))
        if all(np.sum((pos[o] - pos[i]) ** 2) > gap * gap for dx in (-1, 0, 1) for dy in (-1, 0, 1) for dz in (-1, 0, 1)
               for o in grid.get((k[0] + dx, k[1] + dy, k[2] + dz), ())):
            grid.setdefault(k, []).append(i)
            keep.append(i)
        if len(keep) >= count:
            break
    keep = np.array(keep)
    n = len(keep)
    long = length * rng.uniform(0.65, 1.1, n)
    # thin out towards the hairline, where real hair is shorter
    edge = score[px[keep, 1], px[keep, 0]]
    long *= 0.45 + 0.55 * np.clip(edge / 0.7, 0, 1)
    step = long / (VERTS - 1)
    p = pos[keep] - nor[keep] * 0.001
    line = [p]
    at = pos[keep].copy()
    go = way[keep].copy()
    up = nor[keep].copy()
    my_lift = lift * rng.uniform(0.4, 1.4, n)
    phase = rng.uniform(0, 6.28, n)
    free = np.zeros(n, bool)
    for i in range(1, VERTS):
        t = i / (VERTS - 1)
        at = at + go * step[:, None]
        far, q = tree.query(at, 1, workers=1)
        free |= far > 0.012
        on = ~free
        at[on] -= up[on] * ((at[on] - pos[q[on]]) * nor[q[on]]).sum(1, keepdims=True)
        go[on] = unit(go[on] * 0.35 + way[q[on]] * 0.65)
        up[on] = unit(up[on] * 0.4 + nor[q[on]] * 0.6)
        go[free] = unit(go[free] + down * 0.25)
        tip = my_lift * (0.25 + 0.75 * np.sin(min(t * 1.3, 1.0) * np.pi / 2))
        if style != SHORT:
            tip = my_lift * np.sin(t * np.pi * 0.85)
        tip = tip + 0.0035 * min(t * 4, 1)                     # clear of the painted hair, also when it sags a little
        wave = np.cross(go, up)
        turn = phase + t * (9.0 if curl > 0.002 else 5.0)
        line.append(at + up * tip[:, None] + (wave * np.cos(turn)[:, None] + up * np.abs(np.sin(turn))[:, None]) * (curl * min(1, t * 2)))
    strands = np.stack(line, 1)
    return strands.astype(np.float32), uv[keep].astype(np.float32), (P, N, UV, T, img, score)


def write(name, strands, uv):
    os.makedirs(OUT, exist_ok=True)
    n = len(strands)
    body = np.ones((n, VERTS, 4), np.float32)
    body[..., :3] = strands
    body[:, :2, 3] = 0
    head = struct.pack("<f4I", 4.0, n, VERTS, 160, 160 + body.nbytes) + b"\0" * 140
    with open(os.path.join(OUT, name + ".tfx"), "wb") as f:
        f.write(head + body.tobytes() + uv.tobytes())


def look(name, strands, uv, rest, size=420):
    """Front, side and back, bare and with the strands."""
    P, N, UV, T, img, score = rest
    mid = np.array([0, P[:, 1].max() - 0.13, P[:, 2].mean()])
    sheet = Image.new("RGB", (size * 4, size), (90, 95, 100))
    follow = [np.zeros(3)] + [np.random.default_rng(k).normal(0, 0.0016, 3) for k in range(3)]
    for col, (yaw, hair) in enumerate([(0.5, False), (0.5, True), (1.57, True), (2.7, True)]):
        turn = np.array([[np.cos(yaw), 0, -np.sin(yaw)], [0, 1, 0], [np.sin(yaw), 0, np.cos(yaw)]])
        zoom = size / 0.34

        def view(p):
            q = (p - mid) @ turn.T
            return np.stack([size / 2 + q[..., 0] * zoom, size / 2 - q[..., 1] * zoom, q[..., 2]], -1)

        frame = np.full((size, size, 3), 0.38)
        depth = np.full((size, size), -9.0)
        light = unit(np.array([0.4, 0.8, 0.6]))
        rng = np.random.default_rng(1)
        area = np.linalg.norm(np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]), axis=1)
        pick = rng.choice(len(T), 900000, p=area / area.sum())
        r = rng.random((len(pick), 2)); f = r.sum(1) > 1; r[f] = 1 - r[f]
        w = np.stack([1 - r.sum(1), r[:, 0], r[:, 1]], 1)[..., None]
        uvs = (UV[T[pick]] * w).sum(1) % 1.0
        colour = img[(uvs[:, 1] * 1023).astype(int), (uvs[:, 0] * 1023).astype(int)]
        shade = 0.45 + 0.75 * np.clip(unit((N[T[pick]] * w).sum(1)) @ turn.T @ light, 0, 1)

        def put(s, colour):
            x, y = s[:, 0].astype(int), s[:, 1].astype(int)
            ok = (x >= 0) & (y >= 0) & (x < size) & (y < size)
            x, y, z, colour = x[ok], y[ok], s[ok, 2], colour[ok]
            order = np.argsort(z)
            x, y, z, colour = x[order], y[order], z[order], colour[order]
            won = z >= depth[y, x]
            frame[y[won], x[won]] = colour[won]
            depth[y[won], x[won]] = z[won]

        put(view((P[T[pick]] * w).sum(1)), colour * shade[:, None])
        if hair:
            base = img[(uv[:, 1] % 1 * 1023).astype(int), (uv[:, 0] % 1 * 1023).astype(int)]
            for o in follow:
                q = strands + o
                for i in range(VERTS - 1):
                    tan = unit(q[:, i + 1] - q[:, i]) @ turn.T
                    lit = np.sqrt(np.clip(1 - (tan @ light) ** 2, 0, 1))
                    half = unit(light + np.array([0, 0, 1.0]))
                    shine = np.clip(1 - (tan @ half) ** 2, 0, 1) ** 12
                    col_ = np.clip(base * (0.35 + 0.8 * lit)[:, None] * (0.8 + 0.4 * i / VERTS) + shine[:, None] * 0.07, 0, 1)
                    for k in np.linspace(0, 1, 9):
                        put(view(q[:, i] * (1 - k) + q[:, i + 1] * k), col_)
        sheet.paste(Image.fromarray((np.clip(frame, 0, 1) * 255).astype(np.uint8)), (col * size, 0))
    return sheet


def one(job):
    name, folder = job
    strands, uv, rest = grow(name)
    write(name, strands, uv)
    if folder:
        look(name, strands, uv, rest).save(os.path.join(folder, name + ".png"))
    return name, len(strands)


if __name__ == "__main__":
    args = sys.argv[1:]
    folder = ""
    if "--look" in args:
        i = args.index("--look")
        folder = args[i + 1]
        del args[i:i + 2]
        os.makedirs(folder, exist_ok=True)
    with ProcessPoolExecutor(4) as pool:
        for name, n in pool.map(one, [(k, folder) for k in (args or STYLES)]):
            print(name, n, "strands")
