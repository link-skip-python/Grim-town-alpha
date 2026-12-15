"""Thin a photoscan-density tree for realtime use: keeps a fraction of the leaves, each scaled up
so the crown stays full.   python tools/thin_tree.py in.glb out.glb target_leaf_triangles"""
import json, struct, sys
import numpy as np

src, dst, target = sys.argv[1], sys.argv[2], int(sys.argv[3])
d = open(src, "rb").read()
n = struct.unpack_from("<I", d, 12)[0]
doc, blob = json.loads(d[20:20 + n]), d[28 + n:]
DT = {5126: np.float32, 5125: np.uint32, 5123: np.uint16, 5121: np.uint8, 5122: np.int16, 5120: np.int8}
NC = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}
rng = np.random.default_rng(4)


def read(i):
    a = doc["accessors"][i]; v = doc["bufferViews"][a["bufferView"]]
    dt = np.dtype(DT[a["componentType"]]); c = NC[a["type"]]
    off = v.get("byteOffset", 0) + a.get("byteOffset", 0)
    stride = v.get("byteStride", dt.itemsize * c)
    raw = np.frombuffer(blob, np.uint8, stride * (a["count"] - 1) + dt.itemsize * c, off)
    out = np.lib.stride_tricks.as_strided(raw, (a["count"], dt.itemsize * c), (stride, 1)).copy()
    out = out.reshape(-1).view(dt).reshape(a["count"], c)
    if a.get("normalized"):
        out = out.astype(np.float32) / np.iinfo(dt).max
    return out


out, views, accs = bytearray(), [], []


def add(arr, kind, comp, target_=None, bounds=False):
    while len(out) % 4: out.append(0)
    views.append({"buffer": 0, "byteOffset": len(out), "byteLength": arr.nbytes, **({"target": target_} if target_ else {})})
    out.extend(arr.tobytes())
    accs.append({"bufferView": len(views) - 1, "componentType": comp, "count": len(arr), "type": kind})
    if bounds: accs[-1].update(min=arr.min(0).tolist(), max=arr.max(0).tolist())
    return len(accs) - 1


for m in doc["meshes"]:
    for p in m["primitives"]:
        at = {k: read(i).astype(np.float32) for k, i in p["attributes"].items()}
        idx = read(p["indices"]).astype(np.int64).reshape(-1, 3)
        name = doc["materials"][p["material"]]["name"]
        if "leaves" in name:
            pos = at["POSITION"]
            _, weld = np.unique(np.round(pos, 5), axis=0, return_inverse=True)
            lab = np.arange(weld.max() + 1); tri = weld.reshape(-1)[idx]
            while True:   # connected components = single leaves / sprigs
                lo = lab[tri].min(1); new = lab.copy()
                for k in range(3): np.minimum.at(new, tri[:, k], lo)
                new = new[new]
                if (new == lab).all(): break
                lab = new
            _, comp = np.unique(lab[weld.reshape(-1)], return_inverse=True)
            nc = comp.max() + 1; keep_frac = min(1, target / len(idx))
            keep = rng.random(nc) < keep_frac
            s = min(2.6, (1 / keep_frac) ** 0.5 * 0.8) if keep_frac < 1 else 1
            cnt = np.bincount(comp, minlength=nc)
            cen = np.stack([np.bincount(comp, pos[:, a], nc) / cnt for a in range(3)], 1)
            at["POSITION"] = (cen[comp] + (pos - cen[comp]) * s).astype(np.float32)
            idx = idx[keep[comp[idx[:, 0]]]]
            print(name, "leaves", nc, "kept", int(keep.sum()), "scale", round(s, 2))
        used, inv = np.unique(idx.reshape(-1), return_inverse=True)
        p["indices"] = add(inv.reshape(-1, 1).astype(np.uint32), "SCALAR", 5125, 34963)
        p["attributes"] = {k: add(np.ascontiguousarray(v[used]), {2: "VEC2", 3: "VEC3", 4: "VEC4"}[v.shape[1]], 5126, 34962, k == "POSITION")
                           for k, v in at.items()}
        print(name, len(idx), "triangles")
for im in doc.get("images", []):
    v = doc["bufferViews"][im["bufferView"]]; o = v.get("byteOffset", 0)
    while len(out) % 4: out.append(0)
    views.append({"buffer": 0, "byteOffset": len(out), "byteLength": v["byteLength"]})
    out.extend(blob[o:o + v["byteLength"]]); im["bufferView"] = len(views) - 1
while len(out) % 4: out.append(0)
doc.update(bufferViews=views, accessors=accs, buffers=[{"byteLength": len(out)}])
js = json.dumps(doc).encode(); js += b" " * (-len(js) % 4)
open(dst, "wb").write(struct.pack("<4sII", b"glTF", 2, 28 + len(js) + len(out)) + struct.pack("<I4s", len(js), b"JSON") + js
                      + struct.pack("<I4s", len(out), b"BIN\0") + out)
