"""Cars from downloaded models (Daniel Zhabotinsky, CC BY): same direction and size, parts that can come off, shared pictures.

    python tools/make_cars.py <folder with cop.glb, taxi.glb, ...>

Writes cars/<name>.glb (parts as nodes, materials only as names), cars/tex/*.jpg and cars/cars.json.
In the game a car looks along -Z, stands on y = 0, and the origin is in its middle.
"""
import hashlib, io, json, os, re, struct, sys
import numpy as np
from PIL import Image

LONG = {"cop": 5.25, "ambulance": 5.75, "taxi": 5.3, "sedan": 5.1, "pickup": 5.35, "van": 5.15, "wagon": 5.25}
SRC = sys.argv[1]
KINDS = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
SIZE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


def load(name):
    b = open(os.path.join(SRC, name + ".glb"), "rb").read()
    n = struct.unpack("<I", b[12:16])[0]
    return json.loads(b[20:20 + n]), b[28 + n:]


def read(j, b, i):
    a = j["accessors"][i]
    v = j["bufferViews"][a["bufferView"]]
    k = SIZE[a["type"]]
    t = np.dtype(KINDS[a["componentType"]])
    at = v.get("byteOffset", 0) + a.get("byteOffset", 0)
    step = v.get("byteStride", 0) or t.itemsize * k
    raw = np.frombuffer(b, np.uint8, step * (a["count"] - 1) + t.itemsize * k, at)
    idx = np.arange(a["count"])[:, None] * step + np.arange(t.itemsize * k)
    return raw[idx].copy().view(t).reshape(-1, k)


def local(n):
    if "matrix" in n:
        return np.array(n["matrix"], float).reshape(4, 4).T
    m = np.eye(4)
    if "rotation" in n:
        x, y, z, w = n["rotation"]
        m[:3, :3] = [[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]
    if "scale" in n:
        m[:3, :3] = m[:3, :3] * np.array(n["scale"])
    if "translation" in n:
        m[:3, 3] = n["translation"]
    return m


os.makedirs("cars/tex", exist_ok=True)
pictures = {}


def picture(j, b, index, what):
    """Saves it once, whichever car it is from."""
    v = j["bufferViews"][j["images"][j["textures"][index]["source"]]["bufferView"]]
    d = b[v.get("byteOffset", 0):][:v["byteLength"]]
    key = hashlib.md5(d).hexdigest()[:8]
    if key not in pictures:
        im = Image.open(io.BytesIO(d))
        pictures[key] = "%s_%s" % (what, key)
        im.convert("RGB").save("cars/tex/%s.jpg" % pictures[key], quality=93)
    return pictures[key]


def role(name, material):
    n = name.lower()
    if n.startswith("wheel"):
        return "wheel"
    if "lightbar_glass" in n:
        return "siren"
    if re.match(r"(glass_)?door", n) or n.startswith("sidemirror"):
        return "door_glass" if material == "glass" else "door"
    if re.match(r"trunk_?door|trunk_badges", n):
        return "trunk_glass" if material == "glass" else "trunk"
    if re.match(r"hood", n):
        return "hood"
    if material == "glass":
        return "glass"
    if material == "lights":
        return "lamps"
    return "body"


about = {}
materials = {}
for car, long_ in LONG.items():
    j, b = load(car)
    world = {}

    def walk(i, m):
        m = m @ local(j["nodes"][i])
        world[i] = m
        for c in j["nodes"][i].get("children", []):
            walk(c, m)
    for r in j["scenes"][j.get("scene", 0)]["nodes"]:
        walk(r, np.eye(4))

    names = {}
    for i, m in enumerate(j.get("materials", [])):
        n = m["name"]
        pbr = m.get("pbrMetallicRoughness", {})
        what = "glass" if "GLASS_CLEAN" in n else "lights" if re.search("light", n, re.I) else "trim" if n == "UCB_BOTTOM" else "badges" if "BADGE" in n else "plates" if "plate" in n.lower() \
            else "paint" if re.search("body", n, re.I) else "interior" if "INTERIOR" in n or n.startswith("Material") else "wheel"
        tex = {}
        if what != "glass":
            for key, t in [("colour", pbr.get("baseColorTexture")), ("orm", pbr.get("metallicRoughnessTexture")), ("normal", m.get("normalTexture"))]:
                if t:
                    tex[key] = picture(j, b, t["index"], what + {"colour": "", "orm": "_orm", "normal": "_n"}[key])
        # the same look from different cars is one material
        name = what + "_" + hashlib.md5(json.dumps(tex, sort_keys=True).encode()).hexdigest()[:4] if what != "paint" else "paint_" + car
        if what == "glass":
            name = "glass"
        names[i] = (name, what)
        materials[name] = dict(tex, what=what, tint=[round(x, 3) for x in pbr.get("baseColorFactor", [1, 1, 1, 1])], metal=round(pbr.get("metallicFactor", 1.0), 3), rough=round(pbr.get("roughnessFactor", 1.0), 3))

    # everything in one space
    pieces = []
    for i, n in enumerate(j["nodes"]):
        if "mesh" not in n or i not in world:
            continue
        m = world[i]
        for p in j["meshes"][n["mesh"]]["primitives"]:
            at = p["attributes"]
            v = read(j, b, at["POSITION"]).astype(float) @ m[:3, :3].T + m[:3, 3]
            turn = np.linalg.inv(m[:3, :3])
            nor = read(j, b, at["NORMAL"]).astype(float) @ turn
            uv = read(j, b, at["TEXCOORD_0"]).astype(np.float32)
            f = read(j, b, p["indices"]).reshape(-1, 3).astype(np.int64)
            if np.linalg.det(m[:3, :3]) < 0:
                f = f[:, ::-1]
            name, what = names[p["material"]]
            pieces.append([role(n["name"], what), v, nor, uv, f, name, n["name"]])
    front = np.mean([q[1].mean(0)[0] for q in pieces if q[0] == "wheel" and re.match(r"wheel_f", q[6], re.I)])
    back = np.mean([q[1].mean(0)[0] for q in pieces if q[0] == "wheel" and re.match(r"wheel_r[lr]", q[6], re.I)])
    s = 1.0 if front < back else -1.0
    turn = np.array([[0, 0, -s], [0, 1, 0], [s, 0, 0]])          # the front to -Z
    every = np.concatenate([q[1] for q in pieces]) @ turn.T
    size = long_ / (every[:, 2].max() - every[:, 2].min())
    low = min((q[1] @ turn.T)[:, 1].min() for q in pieces if q[0] == "wheel")
    off = np.array([(every[:, 0].max() + every[:, 0].min()) / 2, low, (every[:, 2].max() + every[:, 2].min()) / 2])
    for q in pieces:
        q[1] = (q[1] @ turn.T - off) * size
        q[2] = q[2] @ turn.T
        q[2] /= np.maximum(np.linalg.norm(q[2], axis=1, keepdims=True), 1e-9)
    doors = [q for q in pieces if q[0] == "door"]
    four = any(re.search(r"_r[lr]", q[6], re.I) for q in doors)
    z_f = np.mean([q[1].mean(0)[2] for q in doors if not re.search(r"_r[lr]", q[6], re.I)])
    z_r = np.mean([q[1].mean(0)[2] for q in doors if re.search(r"_r[lr]", q[6], re.I)]) if four else 99
    parts = {}
    for q in pieces:
        r, c = q[0], q[1].mean(0)
        if r.startswith("door"):
            r = "Door%s%s%s" % ("F" if not four or abs(c[2] - z_f) < abs(c[2] - z_r) else "R", "L" if c[0] < 0 else "R", "_glass" if r.endswith("glass") else "")
        elif r == "wheel":
            r = "Wheel%s%s" % ("F" if c[2] < 0 else "R", "L" if c[0] < 0 else "R")
        elif r == "trunk" and re.search("left|right", q[6], re.I):
            r = "Trunk" + ("L" if c[0] < 0 else "R")
        elif r == "glass":
            r = "GlassF" if c[2] < 0.1 else "GlassR"
        elif r == "lamps":
            r = "LampsF" if c[2] < 0 else "LampsR"
        else:
            r = {"trunk": "Trunk", "trunk_glass": "Trunk_glass", "hood": "Hood", "siren": "Siren", "body": "Body"}[r]
        parts.setdefault(r, []).append(q)

    # where each part turns
    pivot = {}
    for r, qs in parts.items():
        v = np.concatenate([q[1] for q in qs])
        lo, hi = v.min(0), v.max(0)
        mid = (lo + hi) / 2
        if r.startswith("Door"):
            own = np.concatenate([q[1] for q in parts[r.split("_")[0]]])
            side = own[:, 0].min() if r[5] == "L" else own[:, 0].max()
            mid = np.array([side * 0.97, (own[:, 1].min() + own[:, 1].max()) / 2, own[:, 2].min()])
        elif r == "Hood":
            mid = np.array([0, hi[1], hi[2]])
        elif r in ("TrunkL", "TrunkR"):
            mid = np.array([lo[0] if r[5] == "L" else hi[0], mid[1], lo[2]])
        elif r.startswith("Trunk"):
            own = np.concatenate([q[1] for q in parts["Trunk"]])
            tall = own[:, 1].max() - own[:, 1].min() > 0.75                  # a tailgate opens upward, so does a lid; the pickup's folds down
            mid = np.array([0, own[:, 1].min() if car == "pickup" else own[:, 1].max(), own[:, 2].max() if car == "pickup" else own[:, 2].min()])
        elif not r.startswith("Wheel"):
            mid = np.zeros(3)
        pivot[r] = mid

    out = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": []}], "nodes": [], "meshes": [], "accessors": [], "bufferViews": [], "materials": [], "buffers": []}
    data = bytearray()

    def add(a, kind, target, box=False):
        while len(data) % 4:
            data.append(0)
        out["bufferViews"].append({"buffer": 0, "byteOffset": len(data), "byteLength": a.nbytes, "target": target})
        data.extend(a.tobytes())
        d = {"bufferView": len(out["bufferViews"]) - 1, "componentType": 5126 if a.dtype == np.float32 else 5125, "count": len(a) if a.ndim > 1 else a.size, "type": kind}
        if box:
            d["min"], d["max"] = a.min(0).tolist(), a.max(0).tolist()
        out["accessors"].append(d)
        return len(out["accessors"]) - 1
    used = []
    for r, qs in sorted(parts.items()):
        prims = []
        for name in sorted({q[5] for q in qs}):
            same = [q for q in qs if q[5] == name]
            v = np.concatenate([q[1] for q in same]) - pivot[r]
            n = np.concatenate([q[2] for q in same])
            uv = np.concatenate([q[3] for q in same])
            base = np.cumsum([0] + [len(q[1]) for q in same[:-1]])
            f = np.concatenate([q[4] + o for q, o in zip(same, base)])
            if name not in used:
                used.append(name)
                out["materials"].append({"name": name})
            prims.append({"attributes": {"POSITION": add(v.astype(np.float32), "VEC3", 34962, True), "NORMAL": add(n.astype(np.float32), "VEC3", 34962), "TEXCOORD_0": add(uv.astype(np.float32), "VEC2", 34962)},
                          "indices": add(f.astype(np.uint32).ravel(), "SCALAR", 34963), "material": used.index(name)})
        out["meshes"].append({"name": r, "primitives": prims})
        out["nodes"].append({"name": r, "mesh": len(out["meshes"]) - 1, "translation": pivot[r].tolist()})
        out["scenes"][0]["nodes"].append(len(out["nodes"]) - 1)
    out["buffers"].append({"byteLength": len(data)})
    head = json.dumps(out, separators=(",", ":")).encode()
    head += b" " * (-len(head) % 4)
    data += b"\0" * (-len(data) % 4)
    with open("cars/%s.glb" % car, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(head) + len(data)) + struct.pack("<II", len(head), 0x4E4F534A) + head + struct.pack("<II", len(data), 0x004E4942) + data)
    v = (every - off) * size
    cabin = np.concatenate([q[1] for q in parts["GlassF"]])
    about[car] = {"size": [round(float(x), 3) for x in v.max(0) - v.min(0)], "roof": round(float(max(q[1][:, 1].max() for q in parts["Body"])), 3),
                  "cabin": [round(float(cabin[:, 2].min()), 3), round(float(max((q[1][:, 2].max() for r in ("GlassR", "Trunk_glass") for q in parts.get(r, [])), default=cabin[:, 2].max())), 3)], "waist": round(float(cabin[:, 1].min()), 3)}
    print(car, about[car], sorted(parts), "kB", len(data) // 1024)
json.dump({"cars": about, "materials": materials}, open("cars/cars.json", "w"), indent=1)
print(len(pictures), "pictures", {k: v["what"] for k, v in materials.items()})
