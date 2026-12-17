"""Gives the heads in people/*.glb a face that can move: which vertices belong to the jaw, the eyelids, the brows and
the eyes goes into their colours (read by gore/face.gdshaderinc), and where the eyes and the jaw are into
people/faces.json. Run it after export_people.py.

  <easy3d>/.venv/Scripts/python.exe -B tools/add_faces.py <easy3d folder>
"""
import glob, json, os, struct, sys

sys.path.insert(0, os.path.join(sys.argv[1], "src"))
from easy3d.io import fbx
from easy3d.humans import rocketbox

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "people")
JAW = {"MJaw": 1.0, "MBottomLip": 1.0, "RMouthBottom": 1.0, "LMouthBottom": 1.0, "MTongue": 0.9, "RMouthCorner": 0.45, "LMouthCorner": 0.45,
       "RMasseter": 0.2, "LMasseter": 0.2}
LIDS = {"REyeBlinkTop": 1.0, "LEyeBlinkTop": 1.0, "REyeBlinkBottom": -1.0, "LEyeBlinkBottom": -1.0}
BROWS = {"RInnerEyebrow": 1.0, "LInnerEyebrow": 1.0, "MMiddleEyebrow": 0.9, "ROuterEyebrow": 0.5, "LOuterEyebrow": 0.5,
         "RMouthCorner": -1.0, "LMouthCorner": -1.0, "RCaninus": -0.5, "LCaninus": -0.5}
EYES = {"REye": 1.0, "LEye": 1.0}


def gl(p):
    return (p[0], p[2], -p[1])


def weights(mesh, table, count):
    out = [0.0] * count
    for bone, (idx, w) in mesh.skin.items():
        k = table.get(bone.split(" ", 1)[-1])
        if k:
            for i, x in zip(idx, w):
                out[i] += k * x
    return out


def byte(x):
    return max(0, min(255, round(x * 255)))


faces = {}
for path in sorted(glob.glob(os.path.join(OUT, "*.glb"))):
    name = os.path.splitext(os.path.basename(path))[0]
    if rocketbox.find_fbx(name) is None:
        continue
    body = rocketbox.load(name)
    scene = fbx.Scene(rocketbox.find_fbx(name))
    mesh = max((m for m in scene.meshes.values() if m.skin), key=lambda m: len(m.positions))
    n = len(body.verts)
    jaw, lid, brow, eye = (weights(mesh, t, n) for t in (JAW, LIDS, BROWS, EYES))
    colour = [(byte(jaw[i]), byte(0.5 + 0.498 * lid[i]), byte(0.5 + 0.498 * brow[i]), byte(eye[i])) for i in range(n)]
    if not any(eye):
        print("no face:", name)
        continue
    data = open(path, "rb").read()
    size = struct.unpack("<I", data[12:16])[0]
    doc = json.loads(data[20:20 + size])
    blob = bytearray(data[28 + size:])
    by_place = {}
    for i, v in enumerate(body.verts):
        by_place.setdefault(tuple(round(c, 4) for c in gl(v)), []).append(i)
    missed = moved = 0
    for prim in doc["meshes"][0]["primitives"]:
        prim["attributes"].pop("COLOR_0", None)
        if doc["materials"][prim["material"]]["name"].endswith("_body"):
            continue
        at = {}
        for key in ("POSITION", "TEXCOORD_0"):
            a = doc["accessors"][prim["attributes"][key]]
            k = 3 if key == "POSITION" else 2
            start = doc["bufferViews"][a["bufferView"]]["byteOffset"] + a.get("byteOffset", 0)
            flat = struct.unpack_from(f"<{a['count'] * k}f", blob, start)
            at[key] = [flat[i * k:i * k + k] for i in range(a["count"])]
        rows = bytearray()
        for p in at["POSITION"]:
            found = by_place.get(tuple(round(c, 4) for c in p))
            if not found:
                best = min(range(n), key=lambda i: sum((a - b) ** 2 for a, b in zip(gl(body.verts[i]), p)))
                if sum((a - b) ** 2 for a, b in zip(gl(body.verts[best]), p)) > 1e-6:
                    missed += 1
                found = [best]
            c = colour[found[0]]
            moved += c != (0, 128, 128, 0)
            rows += bytes(c)
        while len(blob) % 4:
            blob.append(0)
        doc["bufferViews"].append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(rows), "target": 34962})
        blob += rows
        doc["accessors"].append({"bufferView": len(doc["bufferViews"]) - 1, "count": len(rows) // 4, "type": "VEC4", "componentType": 5121, "normalized": True})
        prim["attributes"]["COLOR_0"] = len(doc["accessors"]) - 1
    doc["buffers"][0]["byteLength"] = len(blob)
    js = json.dumps(doc, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    blob += b"\0" * (-len(blob) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(js) + len(blob)))
        f.write(struct.pack("<I4s", len(js), b"JSON") + js + struct.pack("<I4s", len(blob), b"BIN\0") + bytes(blob))

    def middle(t):
        ids = [i for i in range(n) if t[i] > 0.9 and body.verts[i][0] > 0]
        box = [[f(gl(body.verts[i])[k] for i in ids) for f in (min, max)] for k in range(3)]
        return [round((a + b) / 2, 4) for a, b in box]
    joint = next(m for b, m in mesh.bind.items() if b.endswith("MJaw"))
    lips = [i for i in range(n) if jaw[i] > 0.4]
    front = max(gl(body.verts[i])[2] for i in lips)
    corner = [i for i in range(n) if brow[i] < -0.6]
    faces[name] = {"eye": middle(eye), "mouth": [0.0, round(sum(gl(body.verts[i])[1] for i in corner) / len(corner), 4) if corner else 1.615 if middle(eye)[1] > 1.65 else 1.55, round(front, 4)]}
    print(name, "moved", moved, "missed", missed, faces[name], flush=True)
json.dump(faces, open(os.path.join(OUT, "faces.json"), "w"), indent=1)
