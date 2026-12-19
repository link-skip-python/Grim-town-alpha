"""Sharper pictures for the weapons, 2048 x 2048: real ones for the Poly Haven models, and for the others the old
1K ones enlarged, with grain in the metal and plastic, hairline scratches and bright worn edges.
Writes weapon/fine/<material>_0.jpg (colour), _orm.jpg and _n.jpg for Weapon._sharpen().

    python tools/make_guns.py <folder with the Poly Haven 2K pictures: name_d/_n/_orm.jpg> <output folder>"""
import os
import sys
import numpy as np
from PIL import Image, ImageDraw

N = 2048
W = "weapon/"
OLD = {          # material: colour, occlusion-roughness-metal, normal, how worn
    "AK_mat": ("ak_0.jpg", "ak_AK_mat_orm.jpg", "ak_AK_mat_normal.jpg", 1.0),
    "07_-_Default": ("shotgun_4.jpg", "shotgun_07_-_Default_orm.jpg", "shotgun_07_-_Default_normal.jpg", 0.9),
    "Grip": ("smg_0.jpg", "smg_Grip_orm.jpg", "smg_Grip_normal.jpg", 0.7),
    "Body": ("smg_3.jpg", "smg_Body_orm.jpg", "smg_Body_normal.jpg", 0.9),
    "Mag__Barrel": ("smg_6.jpg", "smg_Mag__Barrel_orm.jpg", "smg_Mag__Barrel_normal.jpg", 0.9),
    "lambert1": ("sniper_0.jpg", "sniper_lambert1_orm.jpg", "sniper_lambert1_normal.jpg", 0.7),
    "m249_diy_2_1": ("mg_0.jpg", "mg_m249_diy_2_1_orm.jpg", "mg_m249_diy_2_1_normal.jpg", 0.9),
    "M_WP_Revolver": ("revolver_0.jpg", "revolver_M_WP_Revolver_orm.jpg", "revolver_M_WP_Revolver_normal.jpg", 0.6),
    "VR_DefaultMaterial": ("rpg_0.png", "rpg_1.png", "rpg_2.png", 0.9),
    "Chainsaw": ("chainsaw_0.jpg", "chainsaw_Chainsaw_orm.jpg", "chainsaw_Chainsaw_normal.jpg", 0.9),
}
HAVEN = {"service_pistol": ("service_pistol", "pistol_service_pistol_diff.png"), "axe_03": ("wooden_axe_03", "axe_wooden_axe_03_diff.jpg"),
    "baseball_bat": ("baseball_bat", "bat_baseball_bat_diff.jpg"), "stick_grenade": ("stick_grenade", "grenade_stick_grenade_diff.jpg")}

rng = np.random.default_rng(7)
fx, fy = np.meshgrid(np.fft.rfftfreq(N), np.fft.fftfreq(N))


def soft(a, x, y):           # blurred, and it tiles
    return np.fft.irfft2(np.fft.rfft2(a) * np.exp(-2 * np.pi ** 2 * ((fx * x) ** 2 + (fy * y) ** 2)), s=(N, N))


def noise(x, y):
    a = soft(rng.standard_normal((N, N)), x, y)
    return a / a.std()


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def scratches():
    im = Image.new("L", (N, N))
    d = ImageDraw.Draw(im)
    for _ in range(420):
        x, y = rng.random(2) * N
        a = rng.normal(0.35, 0.5)
        l = rng.exponential(38) + 8
        d.line([x, y, x + np.cos(a) * l, y + np.sin(a) * l], fill=int(rng.uniform(60, 220)), width=1)
    return soft(np.asarray(im, float) / 255, 0.6, 0.6)


def load(f):
    return np.asarray(Image.open(f).convert("RGB").resize((N, N), Image.LANCZOS), np.float32) / 255


def save(a, name, q):
    Image.fromarray((np.clip(a, 0, 1) * 255).round().astype(np.uint8)).save(f"{out}/{name}.jpg", quality=q, subsampling=0)


src, out = sys.argv[1:3]
only = sys.argv[3:]
os.makedirs(out, exist_ok=True)
fine, brushed, pores, cloud, big, lines = noise(0.7, 0.7), noise(5, 0.6), noise(1.5, 1.5), noise(14, 14), noise(70, 70), scratches()
for name, (c_, o_, n_, worn) in OLD.items():
    if only and name not in only:
        continue
    c, o, n = load(W + c_), load(W + o_), load(W + n_) * 2 - 1
    metal = o[..., 2]
    high = metal * (0.6 * fine + 0.6 * brushed) + (1 - metal) * pores        # the grain
    # edges that stand out: there the normals point away from each other
    nx, ny = soft(n[..., 0], 1.5, 1.5), soft(n[..., 1], 1.5, 1.5)
    out_ = np.gradient(nx, axis=1) - np.gradient(ny, axis=0)
    edge = step(0.02, 0.10, out_) * step(-0.2, 1.4, cloud + 0.35 * brushed) * worn * step(0.3, 0.7, metal)
    scratch = lines * metal * worn * step(-0.3, 0.8, big)
    c = c ** 2.2
    c = c * (1 + 0.07 * high + 0.05 * cloud)[..., None]
    steel = np.array([0.27, 0.265, 0.25])
    bare = np.clip(edge * 0.42 + scratch * 0.30, 0, 0.5)[..., None]
    c = c * (1 - bare) + np.maximum(steel, c) * bare
    o[..., 1] = o[..., 1] + 0.035 * high + 0.05 * cloud * metal - 0.12 * bare[..., 0]
    o[..., 1] = np.clip(o[..., 1], 0.12, 1)
    h = high * (0.10 * metal + 0.16 * (1 - metal)) - scratch * 0.9
    n[..., 0] -= np.gradient(h, axis=1) * 0.30
    n[..., 1] += np.gradient(h, axis=0) * 0.30
    n /= np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-4)
    save(np.clip(c, 0, 1) ** (1 / 2.2), name + "_0", 93)
    save(o, name + "_orm", 92)
    save(n * 0.5 + 0.5, name + "_n", 94)
    print(name, "metal %.2f" % metal.mean(), "bare %.3f" % bare.mean())
for name, (a, old) in HAVEN.items():
    if only and name not in only:
        continue
    c = load(f"{src}/{a}_d.jpg")
    was = load(W + old)
    print(name, "colour now", c.mean((0, 1)).round(3), "before", was.mean((0, 1)).round(3), "differs by %.3f" % np.abs(c - was).mean())
    for s, t in (("d", "0"), ("orm", "orm"), ("n", "n")):
        Image.open(f"{src}/{a}_{s}.jpg").convert("RGB").save(f"{out}/{name}_{t}.jpg", quality=93, subsampling=0)
