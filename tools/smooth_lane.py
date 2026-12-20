"""Takes the grain out of the light from bake_lane.py, inside each side of a box only, and saves it for Godot.
python tools/smooth_lane.py <folder>       (then Blender writes the .exr files: OpenCV cannot)"""
import sys, json, numpy as np, torch, shutil, os, subprocess, math
src = sys.argv[1]
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
blender = r"C:\Program Files\Blender Foundation\Blender 4.5\blender.exe"
r = json.load(open(f"{src}/rects.json")); size = r["size"]
ids = np.zeros((size, size), np.int32)
k = 0
for box in r["rects"]:
    for x, y, w, h in box:
        if w:
            k += 1; ids[y:y + h, x:x + w] = k
dev = "cuda" if torch.cuda.is_available() else "cpu"
# indoors a little brighter than real: the eye gets used to it, a screen does not
rooms = np.array(json.load(open(f"{src}/rooms.json"))); boxes = json.load(open(f"{src}/lane.json"))
inside = np.zeros((size, size), bool)
for b, sides in zip(boxes, r["rects"]):
    for f, (x, y, w, h) in enumerate(sides):
        if w:
            axis = np.array(b["xyz"[f // 2]]); at = np.array(b["o"]) + axis * (0.5 - f % 2) * (1 + 0.1 / np.linalg.norm(axis))
            if ((at > rooms[:, :3]) & (at < rooms[:, 3:])).all(1).any():
                inside[y:y + h, x:x + w] = True
inside = torch.from_numpy(inside).to(dev)
lift = None
ids_t = torch.from_numpy(ids).to(dev)

def around(t, dy, dx):
    return torch.roll(t, (dy, dx), (-2, -1))

for name in ["sky_light", "sun_light"]:
    a = torch.from_numpy(np.load(f"{src}/{name}.npy").copy()).permute(2, 0, 1).to(dev)
    for sigma in (0.30, 0.12):          # neighbours on the same side that are about as bright
        lum = a.mean(0); soft = torch.zeros_like(lum); n = torch.zeros_like(lum)
        for dy in range(-2, 3):
            for dx in range(-2, 3):
                same = (around(ids_t, dy, dx) == ids_t).float(); soft += around(lum, dy, dx) * same; n += same
        soft /= n
        top = torch.zeros_like(a); whole = torch.zeros_like(lum)
        for dy in range(-5, 6):
            for dx in range(-5, 6):
                w = (around(ids_t, dy, dx) == ids_t) * math.exp(-(dx * dx + dy * dy) / 12.0) * torch.exp(-(((around(soft, dy, dx) - soft) / (soft + 0.02)) ** 2) / (2 * sigma ** 2))
                top += around(a, dy, dx) * w; whole += w
        a = top / whole.clamp(min=1e-6)
    for far_ in (2, 4, 7):              # rooms: what is left of the grain is wide and faint
        lum = a.mean(0); top = torch.zeros_like(a); whole = torch.zeros_like(lum)
        for dy in range(-2, 3):
            for dx in range(-2, 3):
                y, x = dy * far_, dx * far_
                w = (around(ids_t, y, x) == ids_t) * math.exp(-(dx * dx + dy * dy) / 4.0) * torch.exp(-(((around(lum, y, x) - lum) / (lum + 0.002)) ** 2) / (2 * 0.22 ** 2))
                top += around(a, y, x) * w; whole += w
        a = torch.where(inside, top / whole.clamp(min=1e-6), a)
    if lift is None:                    # both lights the same, as much as the sky's needs
        lum = a.mean(0).clamp(min=1e-4); lift = torch.where(inside, (0.8 * lum.sqrt() / lum).clamp(1.0, 16.0), torch.ones_like(lum))
    a = a * lift
    if name == "sky_light":             # and not as blue as the sky itself
        a = torch.where(inside, a * 0.55 + a.mean(0, keepdim=True) * 0.45, a)
    has = (ids_t > 0).float(); a *= has
    for _ in range(4):                  # colour into the gaps, so nothing dark leaks in at the edges
        top = torch.zeros_like(a); n = torch.zeros_like(has)
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            top += around(a, dy, dx); n += around(has, dy, dx)
        new = (has == 0) & (n > 0)
        a = torch.where(new, top / n.clamp(min=1), a); has = torch.where(new, torch.ones_like(has), has)
    out = a.permute(1, 2, 0).cpu().numpy()
    print(name, "mean", out[ids > 0].mean(0), "p99", np.percentile(out[ids > 0], 99))
    rough = (np.maximum(out, 0).astype(np.float16).view(np.uint16) + 8) & 0xFFF0         # finer steps than the card keeps only make the file big
    np.save(f"{src}/{name}_smooth.npy", rough.astype(np.uint16).view(np.float16).astype(np.float32))
write = f"""
import bpy, numpy as np
s = bpy.context.scene.render.image_settings; s.file_format = 'OPEN_EXR'; s.color_mode = 'RGB'; s.color_depth = '16'; s.exr_codec = 'ZIP'
for n in ('sky_light', 'sun_light'):
    a = np.load(r'{src}/' + n + '_smooth.npy')[::-1]
    i = bpy.data.images.new(n, {size}, {size}, float_buffer=True, alpha=False); i.colorspace_settings.name = 'Linear Rec.709'
    i.pixels.foreach_set(np.concatenate([a, np.ones_like(a[..., :1])], 2).ravel()); i.save_render(r'{root}/lane/' + n + '.exr')
"""
open(f"{src}/write.py", "w").write(write)
subprocess.run([blender, "-b", "--python", f"{src}/write.py"], stdout=subprocess.DEVNULL, check=True)
shutil.copy(f"{src}/rects.json", f"{root}/lane/rects.json")
