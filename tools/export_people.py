"""Builds people/*.glb from Easy3D: textured avatars, skinned to Easy3D's 17-bone rig, with
motion-capture animations retargeted by Easy3D to each person's own body.

  <easy3d>/.venv/Scripts/python.exe tools/export_people.py <easy3d folder> [Avatar_Name ...]
"""
import json, math, os, struct, sys
from array import array

EASY3D = sys.argv[1]
sys.path.insert(0, os.path.join(EASY3D, "src"))
from PySide6.QtCore import QBuffer, QByteArray, QIODevice, Qt
from PySide6.QtGui import QImage
from easy3d.core import hands, humanoid as H, mocap
from easy3d.humans import rocketbox

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "people")
SKIP = {"Military_Male_01", "Female_Party_01", "Sports_Female_01", "Sports_Male_01",   # not dressed for town
        "Chef_Female_01", "Female_Child_01", "Female_Child_02", "Male_Child_01"}   # adults only: there is a gun
WALKS = ["07_01", "07_02", "08_01", "07_06", "39_01", "07_03"]
IDLES = ["77_02", "137_28", "111_28"]
TALKS = ["18_08", "19_08"]
TEX = 1024
N = H.INFLUENCES


def gl(p):  # Z up facing -Y  ->  Y up facing +Z
    return (p[0], p[2], -p[1])


def glq(q):
    return (q[0], q[2], -q[1], q[3])


# -- animation ------------------------------------------------------------------------------------
def dist(c, i, j):
    d = 0.0
    for b, w in LOOPBONES:
        d += w * (1 - abs(sum(x * y for x, y in zip(c.quats[i][b], c.quats[j][b]))))
    return d + 2 * (c.roots[i][2] - c.roots[j][2]) ** 2


LOOPBONES = [(i, 2.0 if n.split(".")[0] in ("thigh", "shin") else 1.0)
             for i, n in enumerate(H.BONES) if n != "pelvis"]


def find_loop(c, lo, hi):
    """(start, end) frames whose poses (and the motion into them) match best."""
    lo, hi = int(lo * c.fps), int(hi * c.fps)
    n, best = c.frames, None
    stride = 1 if hi < 60 else 4
    for i in range(6, max(7, n - lo - 2), stride):
        for j in range(i + lo, min(i + hi, n - 2), stride):
            d = dist(c, i, j) + dist(c, i - 3, j - 3) + dist(c, i + 2, j + 2)
            if best is None or d < best[0]:
                best = (d, i, j)
    if best is None:
        raise ValueError("clip too short to loop")
    return best[1], best[2]


def turn(quats, roots, yaw):
    """Rotate a motion about the vertical axis."""
    Rz = H.euler_matrix(0, 0, math.degrees(yaw))
    quats = [[H.matrix_quat(H.mmul(Rz, H.quat_matrix(q[0])))] + list(q[1:]) for q in quats]
    return quats, [H.mvec(Rz, r) for r in roots]


def facing(quats):
    x = y = 0.0
    for q in quats:
        f = H.mvec(H.quat_matrix(q[0]), (0, -1, 0))
        x, y = x + f[0], y + f[1]
    return math.atan2(y, x)


def make_loop(c, lo, hi, travel):
    """Seamless in-place loop: (fps, quats, roots, ground speed)."""
    i, j = find_loop(c, lo, hi)
    n = j - i
    k = min(6 if travel else 12, i)
    dx, dy = ((c.roots[j][a] - c.roots[i][a]) / n for a in (0, 1))
    speed = math.hypot(dx, dy) * c.fps if travel else 0.0
    quats, roots = [], []

    def root(f):
        r = c.roots[f]
        return (r[0] - dx * (f - i), r[1] - dy * (f - i), r[2])

    for f in range(i, j):
        q, r = c.quats[f], root(f)
        w = (f - (j - k)) / k if k and f > j - k else 0.0
        if w > 0:   # ease into the frames that lead up to the loop's start
            w = w * w * (3 - 2 * w)
            q = [H.slerp(a, b, w) for a, b in zip(q, c.quats[f - n])]
            r = tuple(a + (b - a) * w for a, b in zip(r, root(f - n)))
        quats.append(list(q))
        roots.append(r)
    quats.append(quats[0])
    roots.append(roots[0])
    ang = math.atan2(dy, dx) if travel else facing(quats)
    quats, roots = turn(quats, roots, -math.pi / 2 - ang)
    return c.fps, quats, center(roots), speed


def center(roots):
    mx, my = (sum(r[a] for r in roots) / len(roots) for a in (0, 1))
    return [(r[0] - mx, r[1] - my, r[2]) for r in roots]


def part(c, t0, t1):
    a, b = int(t0 * c.fps), int(t1 * c.fps)
    return mocap.Clip(c.fps, c.quats[a:b], c.roots[a:b])


def one_shot(c, t0, t1):
    a, b = int(t0 * c.fps), min(c.frames, int(t1 * c.fps))
    quats, roots = c.quats[a:b], c.roots[a:b]
    quats, roots = turn(quats, roots, -math.pi / 2 - facing(quats))
    return c.fps, quats, center(roots), 0.0


def lowest(r, quats, root):
    """Height of the lowest part of a posed body."""
    rot, pos, low = [], [], 9.0
    for b, name in enumerate(H.BONES):
        p = H.PARENT[b]
        local = H.quat_matrix(quats[b])
        if p < 0:
            rot.append(local)
            pos.append(H._add(r.head[b], root))
        else:
            rot.append(H.mmul(rot[p], local))
            pos.append(H._add(pos[p], H.mvec(rot[p], H._sub(r.head[b], r.head[p]))))
        kind = name.split(".")[0]
        if kind == "foot":          # sole: heel and toes
            for tip in ((0, .05, -r.head[b][2]), (0, -.15, -r.head[b][2])):
                low = min(low, H._add(pos[b], H.mvec(rot[b], tip))[2])
        else:
            low = min(low, pos[b][2] - {"pelvis": .11, "spine": .10, "chest": .11, "neck": .06, "head": .08, "thigh": .09,
                                        "shin": .055, "upper_arm": .05, "forearm": .04, "hand": .025}[kind])
    return low


def get_up(c, t0, t1, r):
    """From lying on the ground to standing: ends at the origin, facing forward."""
    a, b = int(t0 * c.fps), min(c.frames, int(t1 * c.fps))
    quats, roots = turn(c.quats[a:b], c.roots[a:b], -math.pi / 2 - facing(c.quats[b - 8:b]))
    x, y, _ = roots[-1]
    lift = [lowest(r, q, t) for q, t in zip(quats, roots)]       # keep the body on the ground all the way
    n = len(lift)
    lift = [sum(lift[max(0, i - 3):i + 4]) / len(lift[max(0, i - 3):i + 4]) for i in range(n)]
    return c.fps, quats, [(t[0] - x, t[1] - y, t[2] - d) for t, d in zip(roots, lift)], 0.0


# -- glb --------------------------------------------------------------------------------------------
class Glb:
    def __init__(self):
        self.bin, self.views, self.acc = bytearray(), [], []

    def view(self, data, target=None):
        while len(self.bin) % 4:
            self.bin.append(0)
        v = {"buffer": 0, "byteOffset": len(self.bin), "byteLength": len(data)}
        if target:
            v["target"] = target
        self.bin += data
        self.views.append(v)
        return len(self.views) - 1

    def accessor(self, rows, kind, code="f", target=None, bounds=False):
        n = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}[kind]
        flat = array(code, [c for r in rows for c in r] if n > 1 else rows)
        a = {"bufferView": self.view(flat.tobytes(), target), "count": len(flat) // n, "type": kind,
             "componentType": {"f": 5126, "I": 5125, "B": 5121}[code]}
        if bounds:
            cols = [flat[i::n] for i in range(n)]
            a["min"], a["max"] = [min(c) for c in cols], [max(c) for c in cols]
        self.acc.append(a)
        return len(self.acc) - 1


def image_bytes(path, alpha, size=TEX):
    img = QImage(path)
    if img.width() > size:
        img = img.scaled(size, size, Qt.KeepAspectRatio, Qt.SmoothTransformation)
    data = QByteArray()
    buf = QBuffer(data)
    buf.open(QIODevice.WriteOnly)
    img.convertToFormat(QImage.Format_RGBA8888 if alpha else QImage.Format_RGB888).save(
        buf, "PNG" if alpha else "JPG", -1 if alpha else 90)
    return bytes(data)


def normals(verts, faces):
    """Smooth normals shared by every vertex at the same place (no seams between materials)."""
    acc = {}
    key = [tuple(round(c, 5) for c in v) for v in verts]
    for a, b, c in faces:
        n = H._cross(H._sub(verts[b], verts[a]), H._sub(verts[c], verts[a]))
        for i in (a, b, c):
            o = acc.get(key[i], (0, 0, 0))
            acc[key[i]] = H._add(o, n)
    out = [H._norm(acc.get(k, (0, 0, 1))) for k in key]
    return [n if any(n) else (0, 0, 1) for n in out]


def relax_hands(body):
    """Bake softly curled fingers into the rest mesh."""
    r = H.rig(body.height, 1.0, body)
    vals = hands.PRESETS["RELAXED"]
    data = {}
    for i, c in enumerate(body.finger_code or []):
        if c >= 0:
            data.setdefault(c, []).append((i, body.finger_depth[i], body.verts[i]))
    for side in hands.SIDES:
        for i, d in hands.offsets(r, side, vals, data):
            body.verts[i] = H._add(body.verts[i], d)


def limbs(body, v):
    """How much of a vertex belongs to the head, left arm, right arm, left leg and right leg."""
    out = [0.0] * 5
    for b, w in zip(body.bones[N * v:N * v + N], body.weights[N * v:N * v + N]):
        n = H.BONES[b].split(".")
        k = 0 if n[0] in ("head", "neck") else 1 if n[0] in ("upper_arm", "forearm", "hand") else \
            3 if n[0] in ("thigh", "shin", "foot") else None
        if k is not None:
            out[k + (k > 0 and n[1] == "R")] += w
    return out


def gore_coords(g, body, src):
    """Godot reads TEXCOORD_2.. as CUSTOM0 and CUSTOM1. Wounds are placed on the body at rest, so each vertex
    remembers where it is then (CUSTOM0.xyz), and which limb it is on (CUSTOM0.w, CUSTOM1)."""
    rows = [gl(body.verts[v]) + tuple(limbs(body, v)) for v in src]
    pair = lambda i: g.accessor([r[i:i + 2] for r in rows], "VEC2", target=34962)
    return {"TEXCOORD_1": pair(0), "TEXCOORD_2": pair(0), "TEXCOORD_3": pair(2), "TEXCOORD_4": pair(4), "TEXCOORD_5": pair(6)}


def export(name, index):
    body = rocketbox.load(name)
    r = H.rig(body.height, 1.0, body)
    clip = lambda cid: mocap.clip_for(cid, r)
    anims = {"walk": make_loop(clip(WALKS[index % len(WALKS)]), 0.8, 1.45, True),
             "run": make_loop(clip("09_01"), 0.5, 0.95, True),
             "idle": make_loop(clip(IDLES[index % len(IDLES)]), 3.0, 8.0, False),
             "talk": make_loop(clip(TALKS[index % len(TALKS)]), 5.0, 12.0, False),
             "wave": one_shot(clip("143_25"), 0.6, 4.9),
             "cower": make_loop(part(clip("77_09"), 5.2, 7.0), 0.7, 1.5, False),
             "getup_back": get_up(clip("140_09"), 1.2, 5.3, r),
             "getup_front": get_up(clip("140_01"), 1.4, 5.0, r)}
    relax_hands(body)
    g = Glb()
    nodes = [{"name": name, "children": [1, 1 + len(H.BONES)]}]
    for b, bn in enumerate(H.BONES):
        p = H.PARENT[b]
        t = r.head[b] if p < 0 else H._sub(r.head[b], r.head[p])
        node = {"name": bn.replace(".", "_"), "translation": gl(t)}
        if H.CHILDREN[b]:
            node["children"] = [1 + c for c in H.CHILDREN[b]]
        nodes.append(node)
    nodes.append({"name": "Body", "mesh": 0, "skin": 0})
    ibm = [(1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, *[-c for c in gl(h)], 1) for h in r.head]
    skin = {"joints": [1 + b for b in range(len(H.BONES))], "inverseBindMatrices": g.accessor(ibm, "MAT4"),
            "skeleton": 1}

    cards = {i for i, s in enumerate(body.slots) if s["alpha"]}
    nrm = normals(body.verts, [f for f, s in zip(body.faces, body.face_slot) if s not in cards])
    skull = H._add(r.head[H.INDEX["head"]], (0, 0, 0.08))
    hair_nrm = lambda v: H._norm(H._sub(body.verts[v], skull))   # hair is lit like a ball: no blotches
    prims, mats, texs, imgs = [], [], [], []
    for si, slot in enumerate(body.slots):
        remap, src, uvs, idx, seen = {}, [], [], [], set()
        for fi, f in enumerate(body.faces):
            if body.face_slot[fi] != si:
                continue
            order = (0, 1, 2)
            if si in cards:   # cards come with or without a back: give each one exactly one
                spot = frozenset(tuple(round(c, 4) for c in body.verts[v]) for v in f)
                if spot in seen:
                    continue
                seen.add(spot)
                order = (0, 1, 2, 2, 1, 0)
            for k in order:
                v = f[k]
                uv = body.uvs[fi][k] if body.uvs else (0, 0)
                key = (v, round(uv[0], 6), round(uv[1], 6))
                if key not in remap:
                    remap[key] = len(src)
                    src.append(v)
                    uvs.append((uv[0], 1 - uv[1]))
                idx.append(remap[key])
        tex, alpha = slot["texture"], slot["alpha"]
        if not idx or (alpha and not tex):
            continue
        mat = {"name": slot["name"], "pbrMetallicRoughness": {"metallicFactor": 0, "roughnessFactor": 0.75}}
        if tex:
            data = image_bytes(tex, alpha)
            imgs.append({"name": slot["name"], "bufferView": g.view(data), "mimeType": "image/png" if alpha else "image/jpeg"})
            texs.append({"source": len(imgs) - 1})
            mat["pbrMetallicRoughness"]["baseColorTexture"] = {"index": len(texs) - 1}
        else:
            mat["pbrMetallicRoughness"].update(baseColorFactor=[.03, .03, .035, 1], roughnessFactor=0.15)
        if alpha:
            mat.update(alphaMode="MASK", alphaCutoff=0.4)
        mats.append(mat)
        weights = [tuple(body.weights[N * v:N * v + N]) + (0.0,) for v in src]
        bones = [tuple(b if w > 0 else 0 for b, w in zip(body.bones[N * v:N * v + N], ws)) + (0,)
                 for v, ws in zip(src, weights)]
        prims.append({"material": len(mats) - 1, "indices": g.accessor(idx, "SCALAR", "I", 34963), "attributes": {
            "POSITION": g.accessor([gl(body.verts[v]) for v in src], "VEC3", target=34962, bounds=True),
            "NORMAL": g.accessor([gl(hair_nrm(v) if alpha else nrm[v]) for v in src], "VEC3", target=34962),
            "TEXCOORD_0": g.accessor(uvs, "VEC2", target=34962),
            **gore_coords(g, body, src),
            "JOINTS_0": g.accessor(bones, "VEC4", "B", 34962),
            "WEIGHTS_0": g.accessor(weights, "VEC4", target=34962)}})

    out_anims = []
    for an, (fps, quats, roots, _) in anims.items():
        time = g.accessor([f / fps for f in range(len(quats))], "SCALAR", bounds=True)
        samplers, channels = [], []

        def track(node, path, rows, kind):
            samplers.append({"input": time, "output": g.accessor(rows, kind)})
            channels.append({"sampler": len(samplers) - 1, "target": {"node": node, "path": path}})

        track(1, "translation", [gl(H._add(r.head[0], rt)) for rt in roots], "VEC3")
        for b in range(len(H.BONES)):
            rows, prev = [], None
            for q in quats:
                q = glq(q[b])
                if prev and sum(x * y for x, y in zip(q, prev)) < 0:
                    q = tuple(-c for c in q)
                rows.append(q)
                prev = q
            track(1 + b, "rotation", rows, "VEC4")
        out_anims.append({"name": an, "samplers": samplers, "channels": channels})

    doc = {"asset": {"version": "2.0", "generator": "Easy3D people exporter"}, "scene": 0, "scenes": [{"nodes": [0]}],
           "nodes": nodes, "skins": [skin], "meshes": [{"name": name, "primitives": prims}], "materials": mats,
           "textures": texs, "images": imgs, "animations": out_anims,
           "bufferViews": g.views, "accessors": g.acc, "buffers": [{"byteLength": len(g.bin)}]}
    js = json.dumps(doc, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    g.bin += b"\0" * (-len(g.bin) % 4)
    with open(os.path.join(OUT, name + ".glb"), "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(js) + len(g.bin)))
        f.write(struct.pack("<I4s", len(js), b"JSON") + js + struct.pack("<I4s", len(g.bin), b"BIN\0") + g.bin)
    info = {"name": name, "height": round(body.height, 3), "child": body.age == "child", "sex": body.sex,
            "walk_speed": round(anims["walk"][3], 3), "run_speed": round(anims["run"][3], 3)}
    print(info, {k: round(len(v[1]) / v[0], 2) for k, v in anims.items()}, flush=True)
    return info


if __name__ == "__main__":
    names = sys.argv[2:] or [n for n in rocketbox.NAMES if rocketbox.textures(n) and n not in SKIP]
    infos = [export(n, i) for i, n in enumerate(names)]
    if not sys.argv[2:]:
        json.dump(infos, open(os.path.join(OUT, "people.json"), "w"), indent=1)
