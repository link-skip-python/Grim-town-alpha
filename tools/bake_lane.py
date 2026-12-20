"""Works out the light of the new street in Blender's Cycles.
1. Godot writes the boxes:   godot --headless --path . res://tools/lane_test.tscn -- <folder>
2. blender -b --python tools/bake_lane.py -- <folder with lane.json and lane.bin> <samples> <size> [cpu]
Writes lane/rects.json (where every side of every box lies), lane/sky_light.exr (the sky, and what it lights) and
lane/sun_light.exr (only what the sun throws back, for a sun of strength 1)."""
import bpy, json, sys, os, time
import numpy as np

args = sys.argv[sys.argv.index("--") + 1:]
src, samples, SIZE = args[0], int(args[1]), int(args[2])
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
boxes = json.load(open(f"{src}/lane.json"))
tris = np.fromfile(f"{src}/lane.bin", np.float32).reshape(-1, 12)
t0 = time.time()

# -- the sides of the boxes ----------------------------------------------------------------------------------
O = np.array([b["o"] for b in boxes]); AX = np.array([[b["x"], b["y"], b["z"]] for b in boxes])     # axes as long as the box
LEN = np.linalg.norm(AX, axis=2)
UNIT = AX / np.maximum(LEN, 1e-9)[:, :, None]
SIDES = [(0, 1, 2, 1), (0, -1, 2, 1), (1, 1, 0, 2), (1, -1, 0, 2), (2, 1, 0, 1), (2, -1, 0, 1)]     # normal axis, sign, u axis, v axis

def hidden(i, n, s, u, v):
    """Is this side inside other boxes? Tried at 25 places."""
    g = np.array([-0.49, -0.25, 0.0, 0.25, 0.49])
    pts = np.array([O[i] + AX[i, n] * 0.5 * s + UNIT[i, n] * s * 0.004 + AX[i, u] * a + AX[i, v] * b for a in g for b in g])
    d = pts[:, None, :] - O[None, :, :]
    inside = np.ones((25, len(boxes)), bool)
    for k in range(3):
        inside &= np.abs(np.einsum("ijk,jk->ij", d, UNIT[:, k])) < LEN[None, :, k] / 2 - 1e-4
    inside[:, i] = False
    return inside.any(1).all() or pts[:, 1].max() < 0.0 and s * UNIT[i, n, 1] < 0.5

faces = []
for i, b in enumerate(boxes):
    if not b["lit"]:
        continue
    for f, (n, s, u, v) in enumerate(SIDES):
        if not hidden(i, n, s, u, v):
            faces.append((i, f))
# as fine as fits
area = sum(LEN[i, SIDES[f][2]] * LEN[i, SIDES[f][3]] for i, f in faces)
dens = np.sqrt(SIZE * SIZE * 0.80 / area)
while True:
    want = []
    for i, f in faces:
        w, h = LEN[i, SIDES[f][2]], LEN[i, SIDES[f][3]]
        big = 0.6 if w * h > 120 else 1.0          # roads and lawns need less
        want.append((max(2, min(SIZE - 4, int(np.ceil(w * dens * big)))), max(2, min(SIZE - 4, int(np.ceil(h * dens * big))))))
    order = sorted(range(len(faces)), key=lambda k: -want[k][1])
    places = [None] * len(faces)
    x = y = row = 0
    ok = True
    for k in order:
        w, h = want[k]
        if x + w + 4 > SIZE:
            x, y, row = 0, y + row, 0
        if row == 0:
            row = h + 4
        if y + h + 4 > SIZE:
            ok = False
            break
        places[k] = (x + 2, y + 2, w, h)
        x += w + 4
    if ok:
        break
    dens *= 0.97
print(f"{len(boxes)} boxes, {len(faces)} of {len(boxes) * 6} sides seen, {area:.0f} m2, {dens:.1f} pixels a metre, filled {100 * sum(w * h for w, h in want) / SIZE ** 2:.0f}%", flush=True)
rects = [[[0, 0, 0, 0] for _ in range(6)] for _ in boxes]
for (i, f), r in zip(faces, places):
    rects[i][f] = list(r)

# -- the scene in Blender -------------------------------------------------------------------------------------
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
to_b = lambda v: np.stack([v[..., 0], -v[..., 2], v[..., 1]], -1)

def mesh_of(name, verts, colours, uvs=None, per=3):
    m = bpy.data.meshes.new(name)
    n = len(verts)
    m.vertices.add(n); m.vertices.foreach_set("co", verts.astype(np.float32).ravel())
    m.loops.add(n); m.loops.foreach_set("vertex_index", np.arange(n, dtype=np.int32))
    m.polygons.add(n // per); m.polygons.foreach_set("loop_start", np.arange(0, n, per, dtype=np.int32))
    if uvs is not None:
        m.uv_layers.new(name="light").data.foreach_set("uv", uvs.astype(np.float32).ravel())
    c = m.attributes.new("tone", "FLOAT_COLOR", "POINT")
    c.data.foreach_set("color", np.concatenate([np.clip(colours, 0, 0.85), np.ones((n, 1))], 1).astype(np.float32).ravel())
    m.update(); m.validate()
    o = bpy.data.objects.new(name, m)
    scene.collection.objects.link(o)
    return o

quads, uvs, tones = [], [], []
ring = [(-0.5, -0.5), (0.5, -0.5), (0.5, 0.5), (-0.5, 0.5)]
lit = {(i, f): r for (i, f), r in zip(faces, places)}
other_q, other_c = [], []
for i, b in enumerate(boxes):
    for f, (n, s, u, v) in enumerate(SIDES):
        r = lit.get((i, f))
        pts = [O[i] + AX[i, n] * 0.5 * s + AX[i, u] * a + AX[i, v] * c for a, c in ring]
        uv = None if r is None else [((r[0] + (a + 0.5) * r[2]) / SIZE, 1.0 - (r[1] + (c + 0.5) * r[3]) / SIZE) for a, c in ring]
        out = np.dot(np.cross(pts[1] - pts[0], pts[2] - pts[0]), AX[i, n] * s)
        if out < 0:
            pts.reverse()
            if uv: uv.reverse()
        if r is None:
            if not b["lit"]:
                other_q += pts; other_c += [b["c"]] * 4
            continue
        quads += pts; uvs += uv; tones += [b["c"]] * 4
walls = mesh_of("walls", to_b(np.array(quads)), np.array(tones), np.array(uvs), 4)
if other_q:
    mesh_of("other", to_b(np.array(other_q)), np.array(other_c), None, 4)
v = tris[:, :9].reshape(-1, 3)
things = mesh_of("things", to_b(v), np.repeat(tris[:, 9:12], 3, 0)) if len(tris) else None

mat = bpy.data.materials.new("all"); mat.use_nodes = True
nt = mat.node_tree; nt.nodes.clear()
tone = nt.nodes.new("ShaderNodeAttribute"); tone.attribute_name = "tone"
dif = nt.nodes.new("ShaderNodeBsdfDiffuse"); outn = nt.nodes.new("ShaderNodeOutputMaterial")
nt.links.new(tone.outputs["Color"], dif.inputs["Color"]); nt.links.new(dif.outputs[0], outn.inputs["Surface"])
picture = nt.nodes.new("ShaderNodeTexImage"); nt.nodes.active = picture
for o in scene.objects:
    o.data.materials.append(mat)

world = bpy.data.worlds.new("w"); scene.world = world; world.use_nodes = True
wt = world.node_tree
bg = wt.nodes["Background"]
# the town's own sky; the sun in it is left out, that one is a lamp
env = bpy.data.images.load(f"{root}/textures/sky.hdr"); px = np.empty(len(env.pixels), np.float32); env.pixels.foreach_get(px)
px = px.reshape(-1, 4); print("sky mean", px[:, :3].mean(0), "max", px.max()); px[:, :3] = np.minimum(px[:, :3], 4.0)
w, h = env.size
sky = bpy.data.images.new("sky", w, h, float_buffer=True); sky.colorspace_settings.name = "Linear Rec.709"; sky.pixels.foreach_set(px.ravel())
tex = wt.nodes.new("ShaderNodeTexEnvironment"); tex.image = sky
coord = wt.nodes.new("ShaderNodeTexCoord"); turn = wt.nodes.new("ShaderNodeMapping")
wt.links.new(coord.outputs["Generated"], turn.inputs[0]); wt.links.new(turn.outputs[0], tex.inputs[0]); wt.links.new(tex.outputs[0], bg.inputs[0])
# Godot's panorama: u = atan2(x, -z) / tau + 0.5; Blender's: u = -atan2(y, x) / tau + 0.5
turn.inputs["Rotation"].default_value[2] = float(os.environ.get("SKY_TURN", -np.pi / 2))

from mathutils import Vector
sun_d = bpy.data.lights.new("sun", "SUN"); sun_d.energy = np.pi; sun_d.angle = 0.01
sun = bpy.data.objects.new("sun", sun_d); scene.collection.objects.link(sun)
s = (-0.374, 0.745, 0.552); sun.rotation_euler = Vector((s[0], -s[2], s[1])).to_track_quat("Z", "Y").to_euler()

scene.render.engine = "CYCLES"
c = scene.cycles; c.samples = samples; c.max_bounces = 6; c.diffuse_bounces = 6; c.use_adaptive_sampling = False; c.sample_clamp_indirect = 10
if "cpu" not in args:
    pr = bpy.context.preferences.addons["cycles"].preferences
    pr.compute_device_type = "OPTIX"; pr.get_devices()
    for d in pr.devices: d.use = d.type == "OPTIX"
    c.device = "GPU"
else:
    scene.render.threads_mode = "FIXED"; scene.render.threads = 6
scene.render.bake.margin = 2
bpy.context.view_layer.objects.active = walls; walls.select_set(True)

def bake(name, what, strength, sunny):
    img = bpy.data.images.new(name, SIZE, SIZE, float_buffer=True, alpha=False); img.colorspace_settings.name = "Linear Rec.709"
    picture.image = img
    bg.inputs[1].default_value = strength; sun.hide_render = not sunny
    t = time.time()
    bpy.ops.object.bake(type="DIFFUSE", pass_filter=what, margin=2, use_clear=True)
    a = np.empty(SIZE * SIZE * 4, np.float32); img.pixels.foreach_get(a); a = a.reshape(SIZE, SIZE, 4)
    np.save(f"{src}/{name}.npy", a[::-1, :, :3])
    print(name, f"{time.time() - t:.0f} s, mean {a[..., :3].mean():.3f} max {a[..., :3].max():.2f}", flush=True)

if os.environ.get("TRY"):
    bake("t1", {"DIRECT"}, 0.0, True); bake("t2", {"DIRECT", "INDIRECT"}, 0.0, True); bake("t3", {"INDIRECT"}, 0.0, True); sys.exit()
bake("sky_light", {"DIRECT", "INDIRECT"}, 1.0, False)
bake("sun_light", {"INDIRECT"}, 0.0, True)
json.dump({"keys": [b["key"] for b in boxes], "rects": rects, "size": SIZE}, open(f"{src}/rects.json", "w"), separators=(",", ":"))
print(f"all {time.time() - t0:.0f} s", flush=True)
