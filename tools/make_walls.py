"""Packs brick walls from Poly Haven (CC0, 2K) for look/wall.gdshader: colour, bumps, and a map with height,
roughness and shade.   python tools/make_walls.py <folder with name_d/_n/_r/_h/_a.jpg> <names>"""
import sys
import numpy as np
from PIL import Image

for name in sys.argv[2:]:
    grey = lambda s: np.asarray(Image.open(f"{sys.argv[1]}/{name}_{s}.jpg").convert("L"), float) / 255
    h = grey("h")
    low, high = np.percentile(h, [1, 99])
    out = np.stack([np.clip((h - low) / (high - low), 0, 1), grey("r"), grey("a")], -1)
    Image.fromarray((out * 255).round().astype(np.uint8)).save(f"textures/{name}_map.jpg", quality=92)
    colour = Image.open(f"{sys.argv[1]}/{name}_d.jpg").convert("RGB")
    colour.save(f"textures/{name}_0.jpg", quality=92)
    Image.open(f"{sys.argv[1]}/{name}_n.jpg").convert("RGB").save(f"textures/{name}_2.jpg", quality=93)
    print(name, out.shape, "height", low.round(2), high.round(2), "mean colour", np.asarray(colour, float).mean((0, 1)).round(), "rough", out[..., 1].mean().round(2))
