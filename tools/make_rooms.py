"""Sounds and product labels for the rooms:  python tools/make_rooms.py   (all made here, nothing copied)"""
import math, os, random, wave
import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
R = 44100
rng = np.random.default_rng(3)
random.seed(3)


def save(name, x, peak=0.8):
    x = np.asarray(x, float)
    x = x / max(1e-9, np.abs(x).max()) * peak
    with wave.open(os.path.join(HERE, "sounds", name + ".wav"), "wb") as f:
        f.setnchannels(1); f.setsampwidth(2); f.setframerate(R)
        f.writeframes((x * 32767).astype("<i2").tobytes())


def t(s): return np.arange(int(s * R)) / R


def band(x, lo, hi):
    f = np.fft.rfft(x); k = np.fft.rfftfreq(len(x), 1 / R)
    f *= 1 / (1 + (lo / np.maximum(k, 1)) ** 4) / (1 + (k / hi) ** 4)
    return np.fft.irfft(f, len(x))


def ring(s, freqs, decay):
    x = t(s); out = np.zeros_like(x)
    for f in freqs: out += np.sin(2 * math.pi * f * x + rng.random() * 6) * np.exp(-x * decay * rng.uniform(.6, 1.6)) * rng.uniform(.3, 1)
    return out


def add(a, b, at):
    i = int(at * R); n = min(len(b), len(a) - i)
    if n > 0: a[i:i + n] += b[:n]


# a window that bursts, and the pieces that land
g = np.zeros(int(1.9 * R)); x = t(.25)
add(g, band(rng.normal(size=len(x)), 1800, 14000) * np.exp(-x * 22) * 2.2, 0)
for i in range(110):
    at = abs(rng.normal(0, .16)) if i < 45 else .45 + rng.gamma(2, .17)
    add(g, ring(.22, rng.uniform(2200, 11000, 4), 30) * rng.uniform(.05, .5), at)
save("glass", g)
x = t(.5); d = band(rng.normal(size=len(x)), 60, 700) * np.exp(-x * 9) * .6
add(d, ring(.2, [95, 140, 210], 28), .02); add(d, ring(.1, [900, 1500, 2300], 60) * .35, .0)
save("door", d, .6)
c = np.zeros(int(.09 * R)); add(c, ring(.04, [2100, 3400, 5200], 160), 0); add(c, ring(.04, [1500, 2800], 180) * .6, .022)
save("switch", c, .5)
bell = ring(1.4, [2093, 2637, 5274, 6272], 4); add(bell, ring(1.1, [2093, 2637, 5274], 5) * .6, .16)
save("shop_bell", bell, .35)


def loop(x, fade=.25):           # the end runs over into the start
    n = int(fade * R); k = np.linspace(0, 1, n); x = x.copy()
    x[:n] = x[:n] * k + x[-n:] * (1 - k)
    return x[:-n]


x = t(2.6); w = band(rng.normal(size=len(x)), 500, 5200)
save("tap", loop(w * (1 + .25 * band(rng.normal(size=len(x)), 1, 14) / .02 * .02)), .35)
x = t(3.4); h = sum(np.sin(2 * math.pi * 50 * k * x) / k ** 1.4 for k in (1, 2, 3, 4, 6, 8)) + band(rng.normal(size=len(x)), 60, 500) * 2
save("fridge", loop(h), .3)
x = t(2.8); f = band(rng.normal(size=len(x)), 120, 1600) * np.minimum(1, x * 5) * np.exp(-np.maximum(0, x - 1.2) * 2.4)
save("flush", f, .5)
x = t(3); s = band(rng.normal(size=len(x)), 1500, 9000) * .5 + sum((rng.random(len(x)) > .9994) * 1.0 for _ in range(2))
save("sizzle", loop(s), .25)

# a slow tune of our own for the radio, as a small speaker plays it
beat = .5; notes = np.zeros(int(32 * beat * R) + R)
def pluck(m, s, v):
    f = 440 * 2 ** ((m - 69) / 12); x = t(s)
    return v * sum(np.sin(2 * math.pi * f * k * x) / k ** 1.6 for k in range(1, 6)) * np.exp(-x * 2.6) * np.minimum(1, x * 200)
chords = [(45, 60, 64, 67), (50, 60, 65, 69), (43, 59, 65, 67), (48, 59, 64, 67), (41, 57, 60, 64), (50, 60, 65, 69), (44, 59, 62, 68), (45, 60, 64, 69)]
for b, ch in enumerate(chords):
    at = b * 4 * beat
    add(notes, pluck(ch[0], 1.9, 1.0), at); add(notes, pluck(ch[0] + 7, 1.2, .6), at + 2 * beat)
    for k in (1, 3):
        for m in ch[1:]: add(notes, pluck(m, .8, .28), at + k * beat + .03)
    for k in range(8):
        if random.random() < .62: add(notes, pluck(random.choice(ch[1:]) + 12, .9, .5), at + k * beat / 2 + (.06 if k % 2 else 0))
tail = notes[int(32 * beat * R):]; notes = notes[:int(32 * beat * R)]; notes[:len(tail)] += tail
save("radio", band(np.tanh(notes * .8), 260, 4200) + rng.normal(size=len(notes)) * .004, .5)
# somebody talking on television, behind a wall: the melody of speech without words
x = t(9); v = np.zeros_like(x); at = .1
while at < 8.4:
    s = rng.uniform(.09, .26); y = t(s); f = 118 * 2 ** (rng.normal(0, .16) - .3 * y)
    form = rng.uniform(350, 800), rng.uniform(900, 2200)
    buzz = sum(np.sin(2 * math.pi * np.cumsum(f) / R * k) * (1 / k) * sum(math.exp(-((118 * k - q) / 170) ** 2) for q in form) for k in range(1, 26))
    add(v, buzz * np.sin(math.pi * y / s) ** .6 * rng.uniform(.5, 1), at)
    if rng.random() < .3: add(v, band(rng.normal(size=int(.07 * R)), 2500, 8000) * .15, at + s * .8)
    at += s * rng.uniform(.9, 1.2) + (.45 if rng.random() < .12 else 0)
save("television", loop(band(v, 200, 3800), .2), .4)

# -- labels: 8 boxes and 8 tins or bottles, 4 x 4 of them -------------------------------------------------
S = 256
atlas = Image.new("RGB", (S * 4, S * 4))
font = lambda n: ImageFont.truetype("arialbd.ttf", n)
goods = [("OATIES", "honey oats", "#d89b2b", "#7a2d10"), ("RICE", "long grain", "#e9e6da", "#1f5c8a"), ("TEA 80", "breakfast", "#8c1c1c", "#f3dfa8"), ("PASTA", "penne", "#1c4f9c", "#f6d84c"),
         ("SUGAR", "1 kg", "#f4f4f2", "#c22f4e"), ("CRACKERS", "sea salt", "#e7692b", "#fff3d6"), ("COCOA", "dark", "#4a2a1a", "#e8c48a"), ("FLAKES", "corn", "#f2c521", "#b8231c"),
         ("BEANS", "in tomato", "#1a7f8c", "#ffd34f"), ("SOUP", "tomato", "#b92020", "#ffffff"), ("PEAS", "garden", "#2d7a35", "#f7f3c5"), ("TUNA", "in oil", "#1d3f75", "#f5f5f5"),
         ("COLA", "cold", "#a01018", "#ffffff"), ("LEMON", "fizzy", "#e8d83a", "#1f7a3a"), ("PILLS", "500 mg", "#f5f7f8", "#1b8a5a"), ("SYRUP", "cough", "#5a2c7a", "#ffe9b0")]
for i, (name, small, back, ink) in enumerate(goods):
    im = Image.new("RGB", (S, S), back); dr = ImageDraw.Draw(im)
    style = i % 4
    if style == 0: dr.ellipse((36, 120, 220, 300), fill=ink); dr.rectangle((0, 0, S, 14), fill=ink)
    if style == 1: [dr.rectangle((0, 150 + k * 22, S, 160 + k * 22), fill=ink) for k in range(5)]
    if style == 2: dr.polygon([(0, 170), (S, 110), (S, 200), (0, 250)], fill=ink)
    if style == 3: [dr.ellipse((20 + k * 44, 170 - (k % 2) * 18, 62 + k * 44, 212 - (k % 2) * 18), fill=ink) for k in range(5)]
    size = 60
    while dr.textlength(name, font(size)) > 226: size -= 2
    dr.rectangle((8, 34, S - 8, 46 + size), fill=back)
    dr.text((S / 2, 40 + size / 2), name, ink, font(size), anchor="mm")
    dr.text((S / 2, 62 + size), small, ink, font(22), anchor="mm")
    dr.text((S / 2, 238), ["250 g", "400 g", "1 kg", "330 ml"][i % 4], back if style in (0,) else ink, font(16), anchor="mm")
    atlas.paste(im, ((i % 4) * S, (i // 4) * S))
atlas.save(os.path.join(HERE, "textures", "labels.png"))


# a boot against a locked door, and the frame that splits
x = t(.6); k = band(rng.normal(size=len(x)), 40, 420) * np.exp(-x * 14) * 2; add(k, ring(.35, [62, 88, 131], 16) * 1.2, 0); add(k, ring(.12, [420, 690, 1150], 50) * .5, 0)
save("kick", k, .85)
x = t(1.1); c = np.zeros(len(x)); add(c, k, 0)
for i in range(26):
    at = .01 + abs(rng.normal(0, .07)); n = t(.09)
    add(c, band(rng.normal(size=len(n)), 700, 7000) * np.exp(-n * rng.uniform(40, 110)) * rng.uniform(.3, 1.4), at)
add(c, ring(.4, [74, 118, 190], 13) * .9, .23); save("door_breaks", c, .95)
