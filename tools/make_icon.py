"""The game's picture for Discord and the app icon: GRIMTOWN in cracked, dirty letters with a smear of blood.
python tools/make_icon.py <out.png>   (1024 x 1024)"""
import sys, math, random
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageChops

random.seed(7)
rng = np.random.default_rng(7)
S = 1024


def noise(scale, octaves=5):
    """Cloudy noise 0..1, made from blurred random pictures of different sizes."""
    out = np.zeros((S, S), np.float32)
    amp, total = 1.0, 0.0
    for o in range(octaves):
        n = max(2, int(S / scale * 2 ** o))
        small = Image.fromarray((rng.random((n, n)) * 255).astype(np.uint8))
        big = np.asarray(small.resize((S, S), Image.BICUBIC), np.float32) / 255
        out += big * amp
        total += amp
        amp *= 0.5
    return out / total


# the wall behind: dark grimy concrete
base = noise(300)
grit = rng.random((S, S)).astype(np.float32)
wall = 0.07 + base * 0.10 + grit * 0.035
rgb = np.stack([wall * 1.05, wall * 1.0, wall * 0.95], -1)
# dark at the edges
yy, xx = np.mgrid[0:S, 0:S] / S - 0.5
vign = 1.0 - np.clip((xx ** 2 + yy ** 2) * 1.9, 0, 0.85)
rgb *= vign[..., None]

# the letters, two lines so they fill the square
mask = Image.new("L", (S, S), 0)
d = ImageDraw.Draw(mask)
font = ImageFont.truetype("C:/Windows/Fonts/impact.ttf", 330)
for text, y in [("GRIM", 175), ("TOWN", 520)]:
    w = d.textlength(text, font=font)
    d.text(((S - w) / 2, y), text, font=font, fill=255)

# cracks: random walks cut through the letters
cracks = Image.new("L", (S, S), 0)
c = ImageDraw.Draw(cracks)
for i in range(14):
    x, y = random.uniform(120, 900), random.uniform(180, 880)
    a = random.uniform(0, math.tau)
    for step in range(random.randint(12, 40)):
        a += random.uniform(-0.6, 0.6)
        nx, ny = x + math.cos(a) * 9, y + math.sin(a) * 9
        c.line([(x, y), (nx, ny)], fill=255, width=random.choice([2, 2, 3]))
        x, y = nx, ny
        if random.random() < 0.08:            # a branch
            b = a + random.uniform(-1.4, 1.4)
            bx, by = x, y
            for k in range(random.randint(3, 10)):
                b += random.uniform(-0.5, 0.5)
                c.line([(bx, by), (bx + math.cos(b) * 7, by + math.sin(b) * 7)], fill=255, width=2)
                bx, by = bx + math.cos(b) * 7, by + math.sin(b) * 7
m = np.asarray(mask, np.float32) / 255
cr = np.asarray(cracks, np.float32) / 255
# chipped edges and worn patches
wear = noise(10, 3)
edge = np.asarray(mask.filter(ImageFilter.GaussianBlur(6)), np.float32) / 255   # chips mostly at the edges
m = m * np.clip((wear - 0.42 + edge * 0.26) * 8.0, 0, 1)
m = m * (1 - cr)

# old off-white paint, dirty
paint = noise(120)
dirt = noise(25, 4) ** 2
col = np.stack([0.82 - dirt * 0.35, 0.78 - dirt * 0.36, 0.70 - dirt * 0.38], -1) * (0.85 + paint[..., None] * 0.2)
# a soft shadow under the letters
shadow = np.asarray(Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(10)), np.float32) / 255
sh = np.roll(np.roll(shadow, 10, 0), 8, 1)
rgb = rgb * (1 - sh[..., None] * 0.7)
rgb = rgb * (1 - m[..., None]) + col * m[..., None]
# the cracks show dark
crk = np.asarray(cracks.filter(ImageFilter.GaussianBlur(1)), np.float32) / 255 * shadow.clip(0, 1)   # on the letters only
rgb *= (1 - crk[..., None] * 0.7)

# the blood: one thick smear dragged across, thinning to the right, with drips running down
blood = Image.new("L", (S, S), 0)
b = ImageDraw.Draw(blood)
y0 = 548
pts_top, pts_bot = [], []
for i in range(41):
    t = i / 40
    x = 60 + t * 880
    half = 50 * (1 - t) ** 0.7 + 4
    wob = math.sin(t * 7.0) * 8 - t * 30
    rag = random.uniform(-6, 6)
    pts_top.append((x, y0 - half + wob + rag))
    pts_bot.append((x, y0 + half * 0.8 + wob - rag))
b.polygon(pts_top + pts_bot[::-1], fill=255)
for i in range(8):                         # drips from the thick end
    x = random.uniform(110, 560)
    t = (x - 60) / 880
    top = y0 + 50 * (1 - t) ** 0.7 * 0.6 - t * 30
    long = random.uniform(90, 320) * (1 - t)
    w = random.uniform(7, 14)
    b.rounded_rectangle([x - w / 2, top, x + w / 2, top + long], radius=w / 2, fill=255)
    b.ellipse([x - w * 0.85, top + long - w, x + w * 0.85, top + long + w * 0.6], fill=255)
for i in range(40):                        # spatter
    x, y = random.gauss(250, 120), random.gauss(y0 - 40, 110)
    r = random.uniform(3, 10)
    b.ellipse([x - r, y - r, x + r, y + r], fill=255)
bl = np.asarray(blood.filter(ImageFilter.GaussianBlur(2.5)), np.float32) / 255
streak = np.asarray(Image.fromarray((rng.random((S // 6, 3)) * 255).astype(np.uint8)).resize((S, S), Image.BICUBIC), np.float32) / 255
fade = np.clip(1.15 - (xx + 0.5) * 0.9, 0.25, 1.0)        # drier and thinner to the right
bl *= np.clip(0.7 + streak * 0.5, 0, 1) * fade
dark = np.array([0.46, 0.025, 0.02]) * (0.6 + noise(80)[..., None] * 0.5)
rgb = rgb * (1 - bl[..., None]) + dark * bl[..., None]
shine = np.clip((bl - 0.8) * 5, 0, 1) * np.clip(noise(18, 2) - 0.55, 0, 1) * 3.0
rgb += shine[..., None] * np.array([0.45, 0.14, 0.12])

# film grain
rgb += (rng.random((S, S, 1)).astype(np.float32) - 0.5) * 0.035
img = Image.fromarray((np.clip(rgb, 0, 1) * 255).astype(np.uint8))
img.save(sys.argv[1])
print("saved", sys.argv[1])
