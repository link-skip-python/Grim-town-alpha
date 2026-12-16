"""Works out how high every point of a ground or wall texture lies, from its normal map (they tile, so a
Fourier transform does it). Writes textures/<name>_map.png: height, roughness and shade, for look/ground.gdshader.

    python tools/make_heights.py
"""
import sys
import numpy as np
from PIL import Image

for name in sys.argv[1:] or ["patterned_paving", "concrete_pavers", "asphalt_02", "grass"]:
    n = np.asarray(Image.open(f"textures/{name}_2.webp").convert("RGB"), float) / 127.5 - 1
    z = np.maximum(n[..., 2], 0.2)
    gx, gy = -n[..., 0] / z, n[..., 1] / z            # slopes to the right and down
    h, w = gx.shape
    kx, ky = np.meshgrid(np.fft.fftfreq(w) * 2 * np.pi, np.fft.fftfreq(h) * 2 * np.pi)
    k2 = kx ** 2 + ky ** 2
    k2[0, 0] = 1
    f = (-1j * kx * np.fft.fft2(gx) - 1j * ky * np.fft.fft2(gy)) / k2
    f *= 1 - np.exp(-k2 * (w / 14) ** 2)              # no hills, only stones and joints
    height = np.real(np.fft.ifft2(f))
    low, high = np.percentile(height, [1.5, 98.5])
    height = np.clip((height - low) / (high - low), 0, 1)
    rough = np.asarray(Image.open(f"textures/{name}_1.png").convert("RGB"), float)[..., 1] / 255
    soft = np.real(np.fft.ifft2(np.fft.fft2(height) * np.exp(-k2 * 60)))
    shade = np.clip(1 - np.maximum(soft - height, 0) * 2.2, 0, 1)
    out = np.stack([height, rough, shade], -1)
    Image.fromarray((out * 255).round().astype(np.uint8)).save(f"textures/{name}_map.png")
    print(name, w, h, "slopes", np.abs(gx).mean().round(3), "range", round(high - low, 2), "px")
