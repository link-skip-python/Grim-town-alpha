"""Builds the first-person view model from Easy3D: the player's avatar grips and aims a pistol with
both hands (Easy3D solves the arms and fingers), and only the arms are kept.

  <easy3d>/.venv/Scripts/python.exe tools/export_arms.py <easy3d folder>

Writes weapon/arms.glb (origin: between the eyes, looking down -Z) and weapon/gun.json (where the
pistol sits in that space).
"""
import json, math, os, sys

sys.argv = sys.argv[:2]
from export_people import Glb, H, gl, image_bytes, normals, EASY3D  # noqa: E402
import struct
from easy3d.core import operators, ops_builtin  # noqa: E402,F401
from easy3d.core.context import ctx
from easy3d.core.startup import load_startup_scene

AVATAR = "Male_Adult_05"
EYE = (0.0, -0.10, 1.685)          # Easy3D space: Z up, the avatar faces -Y
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "weapon")
ARM = {i for i, n in enumerate(H.BONES) if n.split(".")[0] in ("upper_arm", "forearm", "hand")}


def call(op, **kw):
    return operators.call(op, raise_errors=True, **kw)


def turn(p):
    """Easy3D axes -> camera axes (right +X, up +Y, forward -Z), rolled so the gun is upright."""
    x, y, z = -p[0], p[2], p[1]
    return (COS * x - SIN * y, SIN * x + COS * y, z)


def view(p):
    """Easy3D world -> camera space. Easy3D aims at shoulder height; behind the wrists the arms are
    let down so that they come up from below the eyes instead of covering the view."""
    x, y, z = turn(H._sub(p, GRIP))
    x, y, z = x + HAND[0], y + HAND[1], z + HAND[2]
    return (x, y - 0.5 * max(0.0, z - HAND[2] - 0.07), z)


view_dir = turn


load_startup_scene(ctx)
call("human.avatar_add", name=AVATAR, location=[0, 0, 0])
call("object.add", kind="GUN", name="Gun", location=[0.5, -0.5, 1.2])
call("human.hold", object=AVATAR, item="Gun", side="R")
call("human.pose_preset", object=AVATAR, pose="AIM_PISTOL")
call("human.aim", object=AVATAR, side="R", point=[-0.1, -30, 1.5], support=True)
print(call("human.grip_check", object=AVATAR)["checks"] if isinstance(call("human.grip_check", object=AVATAR), dict) else "")
man = next(o for o in ctx.scene.objects if o.name == AVATAR)
gun = next(o for o in ctx.scene.objects if o.name == "Gun")

m = gun.matrix_world()
GRIP = tuple(m.transform3((-0.019, 0.0, 0.012)))
HAND = (GRIP[0] * -1, GRIP[2] - EYE[2], GRIP[1] - EYE[1])
COS, SIN = 1.0, 0.0
up = turn(tuple(m.transform_dir((0, 0, 1)).normalized()))
roll = math.atan2(up[0], up[1])
COS, SIN = math.cos(roll), math.sin(roll)
rig = H.rig_of(man)
g, meshes, mats, texs, imgs = Glb(), [], [], [], []
for sp, part in zip(rig.parts, H.display_parts(man)):
    if "body" not in sp.name.lower():
        continue
    verts = [tuple(v) for v in part.mesh.verts]
    on_arm = [sum(w for b, w in zip(sp.bones[3 * i:3 * i + 3], sp.weights[3 * i:3 * i + 3]) if b in ARM) > 0.6
              for i in range(sp.count)]
    nrm = normals(verts, sp.faces)
    tex = next(s["texture"] for s in rig.body.slots if s["name"] == sp.name)
    imgs.append({"name": sp.name, "bufferView": g.view(image_bytes(tex, False, 2048)), "mimeType": "image/jpeg"})
    texs.append({"source": len(imgs) - 1})
    mats.append({"name": sp.name, "pbrMetallicRoughness": {"metallicFactor": 0, "roughnessFactor": 0.8,
                                                           "baseColorTexture": {"index": len(texs) - 1}}})
    def side_of(f):
        w = sum(w if H.BONES[b].endswith(".R") else -w for v in f for b, w in zip(sp.bones[3 * v:3 * v + 3], sp.weights[3 * v:3 * v + 3]))
        return "R" if w > 0 else "L"
    for side in "RL":       # one mesh per arm: some weapons only show one
        remap, src, uvs, idx = {}, [], [], []
        for f, fuv in zip(sp.faces, sp.uvs):
            if not all(on_arm[v] for v in f) or side_of(f) != side:
                continue
            for v, uv in zip(f, fuv):
                key = (v, round(uv[0], 6), round(uv[1], 6))
                if key not in remap:
                    remap[key] = len(src)
                    src.append(v)
                    uvs.append((uv[0], 1 - uv[1]))
                idx.append(remap[key])
        meshes.append({"name": "Arm" + side, "primitives": [{"material": len(mats) - 1, "indices": g.accessor(idx, "SCALAR", "I", 34963), "attributes": {
            "POSITION": g.accessor([view(verts[v]) for v in src], "VEC3", target=34962, bounds=True),
            "NORMAL": g.accessor([view_dir(nrm[v]) for v in src], "VEC3", target=34962),
            "TEXCOORD_0": g.accessor(uvs, "VEC2", target=34962)}}]})
        print(sp.name, side, len(idx) // 3, "triangles")

doc = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": list(range(len(meshes)))}],
       "nodes": [{"name": m["name"], "mesh": i} for i, m in enumerate(meshes)], "meshes": meshes, "materials": mats, "textures": texs, "images": imgs,
       "bufferViews": g.views, "accessors": g.acc, "buffers": [{"byteLength": len(g.bin)}]}
os.makedirs(OUT, exist_ok=True)
js = json.dumps(doc).encode()
js += b" " * (-len(js) % 4)
g.bin += b"\0" * (-len(g.bin) % 4)
with open(os.path.join(OUT, "arms.glb"), "wb") as f:
    f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(js) + len(g.bin)) + struct.pack("<I4s", len(js), b"JSON") + js
            + struct.pack("<I4s", len(g.bin), b"BIN\0") + g.bin)

json.dump({"grip": view(GRIP),
           "barrel": view_dir(tuple(m.transform_dir((1, 0, 0)).normalized())),
           "up": view_dir(tuple(m.transform_dir((0, 0, 1)).normalized()))},
          open(os.path.join(OUT, "gun.json"), "w"), indent=1)
print(open(os.path.join(OUT, "gun.json")).read())
