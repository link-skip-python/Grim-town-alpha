"""The wall and floor pictures for the maps came out of the library far too dark (made linear twice), some in the wrong colour.

  python tools/brighten_textures.py      (needs numpy and Pillow; does nothing the second time)
"""
import json, os, struct
import numpy as np
from PIL import Image, ImageFilter
from PIL.PngImagePlugin import PngInfo

HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "textures")
NAMES = ["worn_tile_floor", "dirty_tiles", "concrete_floor_worn_001", "hangar_concrete_floor", "marble_tiles", "square_tiled_wall",
         "rounded_square_tiled_wall", "worn_cracked_plaster", "peeling_painted_wall", "factory_brick", "corrugated_iron_02", "rusty_metal_03",
         "painted_concrete", "ribbed_concrete_wall", "metal_grate_rusty", "blue_metal_plate"]


def blur(a, r):
    big = np.concatenate([a] * 3, 0)
    big = np.concatenate([big] * 3, 1)
    im = Image.fromarray((big * 255).clip(0, 255).astype("uint8")).filter(ImageFilter.GaussianBlur(r))
    h, w = a.shape
    return np.asarray(im, float)[h:2 * h, w:2 * w] / 255


def fix(name, a):
    a = a ** (1 / 2.2)
    grey = a.mean(2)
    if name == "square_tiled_wall":            # no stripes: one kind of white tile, with dirt
        rows = np.median(grey, 1)
        k = len(rows) // 50
        top = np.array([np.roll(rows, i) for i in range(-k // 2, k // 2 + 1)]).max(0)
        rng = np.random.default_rng(3)
        dirt = sum(blur(rng.random(grey.shape), r) * r for r in (6, 18, 50))
        dirt = ((dirt - dirt.min()) / (dirt.max() - dirt.min()))[..., None]
        a = (grey / np.maximum(top, .05)[:, None])[..., None] * .70 * (1 - dirt ** 2 * np.array([.20, .25, .38]))
    elif name == "peeling_painted_wall":       # pale hospital green instead of pink
        red = (a[..., 0] - a[..., 1]).clip(0, 1)[..., None] * 3.2
        a = a * (1 - red.clip(0, 1)) + grey[..., None] * np.array([.98, 1.14, 1.0]) * red.clip(0, 1)
    elif name == "worn_cracked_plaster":       # finer: fewer leopard spots
        soft = blur(grey, 14)
        a = (grey / np.maximum(soft, .1) * .62)[..., None] * np.array([1.0, .98, .88]) * (.75 + .5 * (soft[..., None] - soft.mean()) + .25)
        a = a * .6 + .4 * a.mean()
    elif name == "dirty_tiles":
        a = grey[..., None] * np.array([1.25, 1.1, .95]) * .6 + a * .4
    elif name == "hangar_concrete_floor":
        a = a * 1.8
    return a.clip(0, 1)


def picture(name):
    old = os.path.join(HERE, name + "_0.png")
    im = Image.open(old)
    if im.info.get("bright"):
        return
    note = PngInfo()
    note.add_text("bright", "1")
    Image.fromarray((fix(name, np.asarray(im.convert("RGB"), float) / 255) * 255).astype("uint8")).save(old, pnginfo=note)


def main():
    for name in NAMES:
        picture(name)
        path = os.path.join(HERE, name + ".glb")
        if not os.path.exists(path):           # floors are only pictures
            continue
        b = open(path, "rb").read()
        n = struct.unpack("<I", b[12:16])[0]
        j = json.loads(b[20:20 + n])
        if j["asset"].get("extras", {}).get("bright"):
            continue
        data = bytearray(b[28 + n:])
        slot = j["materials"][0]["pbrMetallicRoughness"]["baseColorTexture"]["index"]
        tex = j["textures"][slot]
        source = tex.get("source", next((x["source"] for x in tex.get("extensions", {}).values()), None))
        image = j["images"][source]
        v = j["bufferViews"][image["bufferView"]]
        new = open(os.path.join(HERE, name + "_0.png"), "rb").read()
        while len(data) % 4:
            data.append(0)
        v["byteOffset"], v["byteLength"] = len(data), len(new)
        data += new
        while len(data) % 4:
            data.append(0)
        image["mimeType"] = "image/png"
        tex.pop("extensions", None)
        tex["source"] = source
        j["buffers"][0]["byteLength"] = len(data)
        j["asset"]["extras"] = {"bright": True}
        text = json.dumps(j, separators=(",", ":")).encode()
        text += b" " * (-len(text) % 4)
        with open(path, "wb") as f:
            f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(text) + len(data)) + struct.pack("<II", len(text), 0x4E4F534A) + text + struct.pack("<II", len(data), 0x004E4942) + data)
        print(name, round(len(data) / 1e6, 1), "MB")


main()
