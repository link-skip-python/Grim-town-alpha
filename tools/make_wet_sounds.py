"""Synthesises wet flesh, blood, breaking bones, a mop and flies: several of each, so that no two hits sound alike.

  python tools/make_wet_sounds.py        (needs numpy)
"""
import numpy as np
from make_sounds import SR, save

rng = np.random.default_rng(11)


def band(n, low, high, slope=-.4):
    f = np.fft.rfftfreq(n, 1 / SR)
    s = np.exp(2j * np.pi * rng.random(len(f))) * (f > low) * np.maximum(f, 30.0) ** slope / (1 + (f / high) ** 6)
    x = np.fft.irfft(s, n)
    return x / np.abs(x).max()


def t_of(seconds):
    return np.arange(int(seconds * SR)) / SR


def squelch(x, at, count, low, high, loud):
    """Little bubbles: short falling or rising chirps, that is what makes it wet."""
    for _ in range(count):
        d = rng.uniform(.006, .03)
        t = t_of(d)
        f = rng.uniform(low, high)
        b = np.sin(2 * np.pi * (f * t + rng.uniform(-1, 2.2) * f / d * t * t * .5)) * np.hanning(len(t)) * rng.uniform(.2, 1) * loud
        k = int((at + abs(rng.normal(0, .09)) + rng.uniform(0, .05)) * SR)
        if k + len(b) < len(x):
            x[k:k + len(b)] += b


def thud(x, at, f, fall, loud):
    t = t_of(len(x) / SR - at)
    x[int(at * SR):][:len(t)] += np.sin(2 * np.pi * (f * t - f * .9 * t * t)) * np.exp(-t * fall) * loud


def hit(name, heavy):
    n = int((.45 + .25 * heavy) * SR)
    t = np.arange(n) / SR
    x = band(n, 250, rng.uniform(1600, 3200)) * np.exp(-t * rng.uniform(26, 42)) * .8
    x += band(n, 60, 500) * np.exp(-t * 17) * (.5 + heavy)
    thud(x, 0, rng.uniform(70, 120), 24, .6 + .5 * heavy)
    squelch(x, .02, int(14 + 22 * heavy), 350, 1900, .34)
    save(name, np.tanh(x * 1.6), .85)


def splat(name):
    """A lot of blood lands on something."""
    n = int(.7 * SR)
    t = np.arange(n) / SR
    x = band(n, 500, 5200, -.2) * np.exp(-t * 30) * np.minimum(t * 600, 1)
    for _ in range(26):
        k = int(abs(rng.normal(.03, .16)) * SR)
        d = int(rng.uniform(.004, .014) * SR)
        if k + d < n:
            x[k:k + d] += band(max(d, 64), 900, 6000)[:d] * np.hanning(d) * rng.uniform(.1, .6)
    squelch(x, .03, 18, 500, 2600, .22)
    save(name, x, .7)


def bone(name):
    n = int(.4 * SR)
    t = np.arange(n) / SR
    x = np.zeros(n)
    for k in range(rng.integers(3, 7)):
        at = int((k * rng.uniform(.006, .028)) * SR)
        d = t_of(.07)
        c = sum(np.sin(2 * np.pi * f * d + rng.random() * 7) * np.exp(-d * rng.uniform(90, 160)) for f in rng.uniform(700, 3600, 5))
        c += rng.normal(0, 1, len(d)) * np.exp(-d * 260) * 1.5
        if at + len(d) < n:
            x[at:at + len(d)] += c * rng.uniform(.4, 1)
    x += band(n, 100, 900) * np.exp(-t * 28) * 1.4
    squelch(x, .05, 8, 400, 1500, .5)
    save(name, x, .85)


def gurgle(name, seconds, female):
    """Breathing through blood."""
    n = int(seconds * SR)
    t = np.arange(n) / SR
    breath = np.clip(np.sin(2 * np.pi * t / 1.15), 0, 1) ** .7 + .5 * np.clip(-np.sin(2 * np.pi * t / 1.15), 0, 1)
    x = band(n, 250, 1500) * breath * .5
    x += band(n, 90, 340) * breath * .4 * (1 + np.sin(2 * np.pi * (23 + 3 * np.sin(t * 5)) * t))
    for k in range(int(seconds * 34)):
        at = rng.uniform(0, seconds - .06)
        if rng.random() < breath[int(at * SR)]:
            squelch(x, at, 1, 300 if not female else 420, 1100, .7)
    save(name, x * np.minimum(1, (seconds - t) * 3), .6)


def step(name):
    n = int(.34 * SR)
    t = np.arange(n) / SR
    x = band(n, 120, 900) * np.exp(-t * 38) * .8
    late = np.clip(t - .07, 0, None)
    x += band(n, 900, 5200, -.1) * np.exp(-late * 34) * (t > .07) * np.minimum(late * 300, 1) * .5      # it lets go again
    squelch(x, .07, 12, 500, 2400, .4)
    save(name, x, .6)


def drag():
    n = int(3 * SR)
    x = band(n, 200, 1500, -.3) * (1 + .5 * np.sin(2 * np.pi * np.arange(n) / SR * 4 / 3))
    for k in range(60):
        squelch(x, rng.uniform(0, 2.8), 1, 350, 1500, .25)
    save("drag", x, .5)


def mop():
    n = int(2.4 * SR)
    t = np.arange(n) / SR
    x = band(n, 500, 4200, -.3) * np.abs(np.sin(2 * np.pi * t / 1.2)) ** 1.5
    for k in range(30):
        squelch(x, rng.uniform(0, 2.2), 1, 500, 1800, .3)
    save("mop", x, .5)


def flies():
    n = int(5 * SR)
    t = np.arange(n) / SR
    x = np.zeros(n)
    for k in range(5):
        f = rng.integers(165, 235)
        turn = np.cumsum(f + 14 * np.sin(2 * np.pi * rng.integers(2, 6) * t / 5 + k) + 5 * np.sin(2 * np.pi * rng.integers(8, 16) * t / 5)) / SR
        turn *= round(turn[-1]) / turn[-1]
        near = .25 + .75 * np.clip(np.sin(2 * np.pi * rng.integers(1, 4) * t / 5 + rng.random() * 7), 0, 1) ** 2
        x += (np.sin(2 * np.pi * turn) + .7 * np.sin(4 * np.pi * turn) + .5 * np.sin(6 * np.pi * turn) + .3 * np.sin(10 * np.pi * turn)) * near
    save("flies", x, .5)


def crack(name):
    """Glass that cracks but stays in its frame."""
    n = int(.5 * SR)
    x = np.zeros(n)
    for k in range(9):
        at = int(abs(rng.normal(0, .05)) * SR)
        d = t_of(.12)
        c = sum(np.sin(2 * np.pi * f * d + rng.random() * 7) * np.exp(-d * rng.uniform(40, 120)) for f in rng.uniform(2500, 9000, 6)) + rng.normal(0, 2, len(d)) * np.exp(-d * 400)
        if at + len(d) < n:
            x[at:at + len(d)] += c * rng.uniform(.2, 1)
    save(name, x, .8)


def heart():
    n = int(.9 * SR)
    x = np.zeros(n)
    thud(x, 0.0, 58, 22, 1.0)
    thud(x, .27, 70, 26, .7)
    save("heart", x, .9)


if __name__ == "__main__":
    for i in range(5):
        hit(f"flesh_{i}", .15 + .1 * i)
    for i in range(3):
        hit(f"gore_hit_{i}", 1.0)
        splat(f"splat_{i}")
        bone(f"crack_{i}")
        step(f"step_wet_{i}")
        crack(f"glass_crack_{i}")
    gurgle("gurgle_m", 3.4, False)
    gurgle("gurgle_f", 3.1, True)
    drag(); mop(); flies(); heart()
