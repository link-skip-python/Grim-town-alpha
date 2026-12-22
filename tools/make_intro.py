"""The intro: HUMAN BRUTALISING SIMULATOR carved into a stone wall, and the way blood runs over it.
python tools/make_intro.py      writes look/intro/*.png and sounds/intro.wav"""
import numpy as np, cv2, math, wave
from PIL import Image, ImageDraw, ImageFont

W, H = 1920, 1080
rng = np.random.default_rng(11)


def noise(scale, octaves=5, stretch=1.0):
    out = np.zeros((H, W), np.float32)
    amp = total = 0.0
    amp = 1.0
    for o in range(octaves):
        w, h = max(2, int(W / scale * 2 ** o)), max(2, int(H / scale * stretch * 2 ** o))
        out += cv2.resize(rng.random((min(h, H), min(w, W))).astype(np.float32), (W, H), interpolation=cv2.INTER_CUBIC) * amp
        total += amp
        amp *= 0.52
    return out / total


# the wall: big lumps, hammered facets, pits and cracks
big = noise(700, 3)
rock = noise(260, 8)
ridge = 1 - np.abs(noise(330, 6) * 2 - 1)
wall = big * 26 + rock * 46 + ridge * 30
pits = noise(16, 3)
wall -= np.clip(pits * 0.75 + noise(120, 3) * 0.5 - 0.74, 0, 1) * 30
crack = np.zeros((H, W), np.uint8)
for i in range(11):
    x, y, a = rng.uniform(0, W), rng.uniform(0, H), rng.uniform(0, math.tau)
    for s in range(rng.integers(30, 110)):
        a += rng.uniform(-0.5, 0.5)
        nx, ny = x + math.cos(a) * 11, y + math.sin(a) * 11
        cv2.line(crack, (int(x), int(y)), (int(nx), int(ny)), 255, int(rng.integers(1, 4)), cv2.LINE_AA)
        x, y = nx, ny
wall -= cv2.GaussianBlur(crack, (0, 0), 1.1).astype(np.float32) / 255 * 7

# the letters, cut in with a chisel: straight into a V, so deeper in the middle of a stroke
lines = ["HUMAN", "BRUTALISING", "SIMULATOR"]
gap = 12
font = ImageFont.truetype("C:/Windows/Fonts/impact.ttf", 400)
widest = max(sum(font.getlength(c) for c in line) + gap * (len(line) - 1) for line in lines)
size = int(400 * min(1640 / widest, 880 / (len(lines) * 400 * 1.02)))
font = ImageFont.truetype("C:/Windows/Fonts/impact.ttf", size)
step = size * 1.02
letters = np.zeros((H, W), np.float32)
which = np.zeros((H, W), np.uint8)
near = np.full((H, W), 1e9, np.float32)
rough = (noise(40, 4) - 0.5) * 11
places = []                  # every letter: where, and with which of the eight blows it is cut
count = sum(len(line) for line in lines)
for row, line in enumerate(lines):
    widths = [font.getlength(c) for c in line]
    x = (W - sum(widths) - gap * (len(line) - 1)) / 2
    y = H * 0.47 + (row - (len(lines) - 1) / 2) * step
    for c, w in zip(line, widths):
        places.append((c, x, y))
        x += w + gap
for k, (c, x, y) in enumerate(places):
    i = k * 8 // count
    im = Image.new("L", (W, H), 0)
    ImageDraw.Draw(im).text((x, y), c, font=font, fill=255, anchor="lm")
    m = np.asarray(im)
    inside = cv2.distanceTransform((m > 127).astype(np.uint8), cv2.DIST_L2, 5)
    outside = cv2.distanceTransform((m <= 127).astype(np.uint8), cv2.DIST_L2, 5)
    d = inside - outside + rough * 0.55
    letters = np.maximum(letters, np.clip(d, 0, 26))
    mine = outside < near
    near = np.where(mine, outside, near)
    which[mine] = i
facets = np.abs(((np.arange(H)[:, None] * 0.8 + np.arange(W)[None] * 0.45 + rough * 4) / 13) % 1 - 0.5)
carved = wall - letters * 2.1 - (letters > 0) * (facets * 7 + noise(9, 2) * 5)
chips = np.clip(1 - near / 22, 0, 1) * (letters <= 0) * np.clip(noise(22, 3) - 0.52, 0, 1) * 70       # broken edges
carved -= chips


def normal(h, strength):
    h = h.astype(np.float32)
    gx = cv2.Sobel(h, cv2.CV_32F, 1, 0, ksize=3) / 8 * strength
    gy = cv2.Sobel(h, cv2.CV_32F, 0, 1, ksize=3) / 8 * strength
    z = 1 / np.sqrt(gx * gx + gy * gy + 1)
    return -gx * z, -gy * z


def shade(h):
    h = h.astype(np.float32)
    low = cv2.GaussianBlur(h, (0, 0), 9)
    lower = cv2.GaussianBlur(h, (0, 0), 40)
    return np.clip(1 + (h - low) / 26 + (h - lower) / 70, 0.12, 1.25)


def save(name, *ch):
    Image.fromarray((np.clip(np.stack(ch, -1), 0, 1) * 255 + 0.5).astype(np.uint8)).save(f"look/intro/{name}.png")


grain = 0.62 + 0.5 * (noise(300, 7) - 0.5) + 0.35 * (noise(5, 2) - 0.5)
for name, h in [("wall", wall), ("carved", carved)]:
    nx, ny = normal(h, 0.9)
    save(name, nx * 0.5 + 0.5, ny * 0.5 + 0.5, np.clip(grain * shade(h), 0, 1))

# blood: streams that start in the letters and look for the way down over the real shape of the stone
smooth = cv2.GaussianBlur(carved.astype(np.float32), (0, 0), 3.0)
when = np.full((H, W), 1.0, np.float32)
thick = np.zeros((H, W), np.float32)
tops = []
solid = letters > 4
for cx in range(W):
    rows = np.nonzero(solid[:, cx])[0]
    if len(rows):
        tops.append((cx, rows[0]))
tops = np.array(tops)
tone = noise(130, 3)[0] - 0.5
starts = []
for k in range(150):
    cx, cy = tops[rng.integers(len(tops))]
    main = k < 34
    below = np.nonzero(solid[:, cx])[0]
    cy = below[rng.integers(len(below))] if not main else cy + 4
    starts.append((float(cx), float(cy), main))
for sx, sy, main in starts:
    t = rng.uniform(0.0, 0.34) if main else rng.uniform(0.05, 0.6)
    speed = rng.uniform(1.4, 4.2) if main else rng.uniform(0.5, 2.0)
    wide = rng.uniform(5.0, 11.0) if main else rng.uniform(2.2, 5.5)
    px, py, side = sx, sy, 0.0
    left = rng.uniform(260, 900) if main else rng.uniform(40, 420)
    path = []
    while left > 0 and py < H - 2 and t < 0.985:
        ix, iy = int(px), int(py)
        look = 9
        l = smooth[min(iy + 3, H - 1), max(ix - look, 0)]
        r = smooth[min(iy + 3, H - 1), min(ix + look, W - 1)]
        side = side * 0.82 + np.clip((l - r) * 0.05, -0.5, 0.5) * 0.25 + rng.normal(0, 0.035)
        px = float(np.clip(px + side, 2, W - 3))
        py += 1.0
        slow = 1.0 + 1.6 * max(0.0, smooth[min(iy + 6, H - 1), ix] - smooth[iy, ix]) * 0.25      # piles up before a ledge
        pulse = 0.55 + 0.9 * (0.5 + 0.5 * math.sin(py * 0.021 * speed + sx))                       # it stops and goes
        t += slow / (speed * 720 * pulse)
        left -= 1
        path.append((px, py, t, wide * (0.75 + 0.3 * math.sin(py * 0.05 + sx) ** 2)))
    for n, (qx, qy, qt, qw) in enumerate(path):
        tail = (len(path) - n) / 16
        if tail < 1.6:
            qw *= 1.35 - 0.22 * tail               # a heavy drop at the end
        R = int(qw * 1.6 + 2)
        x0, x1, y0, y1 = max(int(qx) - R, 0), min(int(qx) + R + 1, W), max(int(qy) - R, 0), min(int(qy) + R + 1, H)
        yy, xx = np.mgrid[y0:y1, x0:x1]
        d = np.sqrt((xx - qx) ** 2 + (yy - qy) ** 2) / qw
        dome = np.sqrt(np.clip(1 - (d / 1.25) ** 2, 0, 1))
        thick[y0:y1, x0:x1] = np.maximum(thick[y0:y1, x0:x1], dome * min(1.0, 0.45 + qw / 14))
        hit = dome > 0.02
        when[y0:y1, x0:x1] = np.where(hit, np.minimum(when[y0:y1, x0:x1], qt + d * 0.012), when[y0:y1, x0:x1])
# and the letters themselves fill up from the top
fill = np.clip(letters / 14, 0, 1)
ys = np.arange(H)[:, None] / H
f_when = 0.10 + np.clip((ys - 0.30) * 1.35, 0, 1) + (noise(60, 4) - 0.5) * 0.5 + (1 - fill) * 0.22
use = (fill > 0.15)
when = np.where(use, np.minimum(when, np.clip(f_when, 0.02, 1)), when)
thick = np.where(use, np.maximum(thick, fill * 0.75), thick)
when = np.where(thick > 0.02, cv2.GaussianBlur(when.astype(np.float32), (0, 0), 1.2), 1.0)
thick = cv2.GaussianBlur(thick.astype(np.float32), (0, 0), 1.0)
save("blood", which / 8.0, np.clip(when, 0, 1), np.clip(thick, 0, 1))

# the sound: eight blows with hammer and chisel, a deep hum underneath, then drops
R = 44100
T = 10.6
n = int(R * T)
tt = np.arange(n) / R
out = np.zeros((n, 2), np.float64)
hum = np.sin(tt * math.tau * 41) * 0.5 + np.sin(tt * math.tau * 41.6) * 0.5 + np.sin(tt * math.tau * 61.5) * 0.25
hum *= np.clip(tt / 3, 0, 1) * np.clip((T - tt) / 1.6, 0, 1) * 0.20
out += hum[:, None]


def add(at, wave_, gain, pan=0.0):
    i = int(at * R)
    w = wave_[:max(0, n - i)]
    out[i:i + len(w), 0] += w * gain * (1 - max(0, pan))
    out[i:i + len(w), 1] += w * gain * (1 + min(0, pan))


def blow(power):
    m = int(R * 1.1)
    t = np.arange(m) / R
    w = np.zeros(m)
    for f, d, a in [(2310, 22, 0.35), (3870, 34, 0.22), (5440, 48, 0.12), (1270, 40, 0.3), (6900, 70, 0.08)]:
        w += np.sin(t * math.tau * f * rng.uniform(0.985, 1.015)) * np.exp(-t * d) * a
    hiss = rng.normal(0, 1, m)
    hiss = hiss - np.convolve(hiss, np.ones(6) / 6, "same") * 0.6
    w += hiss * np.exp(-t * 95) * 0.8
    w += np.sin(t * math.tau * (70 + 60 * np.exp(-t * 40))) * np.exp(-t * 13) * 1.1 * power
    crumbs = np.zeros(m)
    for i in range(26):
        j = int(R * (0.06 + rng.exponential(0.16)))
        if j < m - 400:
            g = rng.normal(0, 1, 400) * np.exp(-np.arange(400) / rng.uniform(20, 80)) * rng.uniform(0.02, 0.12)
            crumbs[j:j + 400] += g
    return (w + crumbs) * power


HITS = [0.70, 1.08, 1.46, 1.84, 2.22, 2.60, 2.98, 3.42]
for i, at in enumerate(HITS):
    add(at, blow(1.0 if i < 7 else 1.45), 0.34, (i - 3.5) / 7)
for i in range(26):                       # drops on stone
    at = 5.2 + rng.uniform(0, 4.9)
    m = int(R * 0.22)
    t = np.arange(m) / R
    f = rng.uniform(620, 1500)
    w = np.sin(math.tau * (f * t + f * 1.6 * t * t)) * np.exp(-t * rng.uniform(26, 50)) * (1 - np.exp(-t * 900))
    add(at, w, rng.uniform(0.02, 0.075), rng.uniform(-0.8, 0.8))
last = np.sin(math.tau * 36 * tt) * np.clip((tt - 4.2) / 2.0, 0, 1) * np.clip((9.2 - tt) / 2.4, 0, 1) * 0.22       # a low swell while it runs
out += last[:, None]
wet = out.copy()                          # a big stone room around it
for d, g in [(0.031, 0.35), (0.047, 0.3), (0.071, 0.27), (0.113, 0.22), (0.167, 0.18), (0.241, 0.15), (0.353, 0.11), (0.52, 0.08), (0.74, 0.05)]:
    k = int(d * R)
    wet[k:] += out[:-k][:, ::-1 if int(d * 1000) % 2 else 1] * g
wet = np.tanh(wet * 1.15)
wet *= 0.85 / np.abs(wet).max()
with wave.open("sounds/intro.wav", "wb") as f:
    f.setnchannels(2)
    f.setsampwidth(2)
    f.setframerate(R)
    f.writeframes((wet * 32767).astype("<i2").tobytes())
print("made", [c.shape for c in (wall, when)])
