"""Draws the bloody footprint and synthesises dripping, bones and bodies hitting the ground.

  python tools/make_blood.py        (needs numpy and Pillow; run it in the project folder)
"""
import wave
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

rng = np.random.default_rng(3)
im = Image.new("L", (128, 256), 0)
d = ImageDraw.Draw(im)
d.ellipse((26, 14, 104, 140), fill=255)
d.polygon([(34, 90), (98, 90), (86, 165), (48, 165)], fill=255)
d.ellipse((38, 168, 92, 242), fill=255)
for y in range(22, 160, 11):
    d.line((10, y, 118, y + 5), fill=40, width=3)
for y in range(176, 240, 10):
    d.line((10, y, 118, y), fill=40, width=3)
d.line((20, 166, 110, 166), fill=0, width=7)
n = np.asarray(Image.fromarray((rng.random((32, 16)) * 255).astype("u1")).resize((128, 256), Image.BICUBIC)).astype(float) / 255
a = np.clip(np.asarray(im.filter(ImageFilter.GaussianBlur(1.6))).astype(float) / 255 * (.55 + .9 * n), 0, 1)
out = np.zeros((256, 256))
out[:, 64:192] = a
rgba = np.zeros((256, 256, 4), "u1")
rgba[..., 0], rgba[..., 3] = 110, out * 255
Image.fromarray(rgba).save("gore/step.png")
gy, gx = np.gradient(out * 3)
nn = np.dstack([-gx, -gy, np.ones_like(out)])
nn /= np.linalg.norm(nn, axis=2, keepdims=True)
Image.fromarray(((nn * .5 + .5) * 255).astype("u1")).save("gore/step_normal.png")

SR = 44100


def save(name, x, peak=.8):
    with wave.open(f"sounds/{name}.wav", "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x / np.abs(x).max() * peak * 32767).astype("<i2").tobytes())


def low(x, f):
    return np.fft.irfft(np.fft.rfft(x) / (1 + (np.fft.rfftfreq(len(x), 1 / SR) / f) ** 4), len(x))


def time(s):
    return np.arange(int(s * SR)) / SR


def noise(t):
    return rng.normal(0, 1, len(t))


for i in range(3):
    t = time(.16)
    f = 700 + 180 * i + 900 * np.exp(-t * 38)
    save(f"drip_{i}", np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 45) * (1 - np.exp(-t * 900)) + low(noise(t), 3000) * .25 * np.exp(-t * 160), .5)
t = time(.5)
thud = np.sin(2 * np.pi * (52 + 40 * np.exp(-t * 30)) * t) * np.exp(-t * 16)
save("fall_grass", thud + low(noise(t), 900) * .7 * np.exp(-t * 20) * (1 - np.exp(-t * 120)))
save("fall_road", thud * .9 + low(noise(t), 3800) * .5 * np.exp(-t * 42) + np.sin(2 * np.pi * 180 * t) * np.exp(-t * 60) * .6, .85)
t = time(.35)
save("step_wet", low(noise(t), 2400) * (np.exp(-t * 26) * (1 - np.exp(-t * 80)) + .5 * np.exp(-((t - .12) / .02) ** 2)), .4)
save("bone", sum(np.sign(noise(t)) * np.exp(-((t - at) / .0025) ** 2) * b for at, b in ((.012, 1), (.03, .6), (.041, .8), (.07, .4))) + low(noise(t), 1200) * np.exp(-t * 30) * .25, .7)
