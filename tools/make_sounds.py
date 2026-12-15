"""Synthesises the screams, the taser and the rocket motor.

  python tools/make_sounds.py        (needs numpy)
"""
import os, wave
import numpy as np

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "sounds")
os.makedirs(OUT, exist_ok=True)
SR = 44100


def save(name, x, peak=.89):
    x = x / np.abs(x).max() * peak
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())
    print(name, round(len(x) / SR, 2), "s")


def smooth_noise(n, rate, rng):
    k = max(4, int(n / SR * rate) + 3)
    return np.interp(np.linspace(0, k - 1, n), np.arange(k), rng.normal(0, 1, k))


def shape_spectrum(x, gain):
    """Multiply the spectrum block by block; gain(f, t) -> array."""
    size, hop = 2048, 512
    win = np.hanning(size)
    pad = np.concatenate([np.zeros(size), x, np.zeros(size)])
    out, f = np.zeros_like(pad), np.fft.rfftfreq(size, 1 / SR)
    for i in range(0, len(pad) - size, hop):
        out[i:i + size] += np.fft.irfft(np.fft.rfft(pad[i:i + size] * win) * gain(f, (i - size / 2) / SR)) * win
    return out[size:size + len(x)] / 1.5


def formants(open_, scale):
    """Resonances of a wide open mouth ('aaah') moving towards 'uh' as it closes."""
    f = np.array([980, 1500, 2850, 3900, 4950]) * open_ + np.array([620, 1150, 2500, 3500, 4500]) * (1 - open_)
    return f * scale, np.array([130, 150, 210, 300, 380])


def scream(name, female, seed, length, hold, voice=1.0, rough=.5, wobble=0.0):
    """wobble > 0: the shaking cry of somebody being electrocuted."""
    rng = np.random.default_rng(seed)
    n = int(length * SR)
    t = np.arange(n) / SR
    top = (880 if female else 480) * voice
    rise = 1 - np.exp(-t / .055)
    fall = np.clip((t - hold) / max(.05, length - hold), 0, 1)
    f0 = top * (.62 + .38 * rise) * (1 - .42 * fall ** 1.4)
    f0 *= 1 + .022 * smooth_noise(n, 9, rng) + .012 * np.sin(2 * np.pi * 6.1 * t + rng.random() * 6) + .006 * smooth_noise(n, 70, rng)
    if wobble:
        f0 *= 1 + .09 * wobble * np.sign(np.sin(2 * np.pi * 14 * t)) * (1 - fall)
    phase = np.cumsum(f0 / SR)
    u = phase % 1.0
    src = np.where(u < .62, np.sin(np.pi * u / .62) ** 2, 0)                     # the opening of the vocal cords
    src = np.diff(src, prepend=0) * SR / 2500
    crack = np.clip(smooth_noise(n, 5, rng) * .5 + rough, 0, 1)                   # voice breaking up
    src *= 1 + .75 * crack * np.sin(2 * np.pi * (62 + 18 * rng.random()) * t + 2 * smooth_noise(n, 30, rng))
    sub = np.sin(np.pi * phase) * crack * .35
    breath = rng.normal(0, 1, n) * (.16 + .30 * fall + .2 * np.exp(-t / .05))
    src = src + sub + breath * .55
    scale = (1.16 if female else 1.0) * (1 + .04 * (rng.random() - .5))

    def mouth(f, at):
        o = np.clip(1 - np.clip((at - hold) / max(.05, length - hold), 0, 1) * .9, 0, 1) * np.clip(at / .06 + .25, 0, 1)
        centre, width = formants(o, scale)
        h = np.zeros_like(f)
        for c, w, a in zip(centre, width, (1, .85, .62, .42, .25)):
            h += a / np.sqrt(1 + ((f - c) / w) ** 2)
        return h * np.clip(f / 180, 0, 1) * (1 + f / 2600)
    x = shape_spectrum(src, mouth)
    env = np.clip(t / .025, 0, 1) * np.where(t < hold, 1, np.exp(-3.2 * fall) * (1 - fall) ** .5)
    env *= 1 + .16 * smooth_noise(n, 8, rng)
    if wobble:
        env *= .62 + .38 * np.sign(np.sin(2 * np.pi * 14 * t + 1))
    x *= env
    x = np.tanh(x / np.abs(x).max() * 2.6)
    tail = np.zeros(n + SR // 3)
    tail[:n] = x
    for ms, g in ((23, .16), (41, .12), (67, .09), (103, .06), (170, .04)):       # off the buildings
        d = int(ms / 1000 * SR)
        tail[d:] += g * np.concatenate([x, np.zeros(SR // 3)])[:len(tail) - d]
    save(name, tail)


def taser():
    rng = np.random.default_rng(5)
    n = int(4.6 * SR)
    x = np.zeros(n)
    for k in range(int(4.5 * 21)):
        i = int((k / 21 + rng.normal(0, .0012)) * SR)
        if i < 0: continue
        m = min(n - i, int(.016 * SR))
        s = np.arange(m) / SR
        snap = rng.normal(0, 1, m) * np.exp(-s / .0016) + .5 * np.sin(2 * np.pi * rng.uniform(2300, 3400) * s) * np.exp(-s / .0035)
        x[i:i + m] += snap * rng.uniform(.75, 1.1)
    t = np.arange(n) / SR
    x += .05 * np.sign(np.sin(2 * np.pi * 120 * t)) * (.6 + .4 * np.sin(2 * np.pi * 21 * t))
    x[:800] += rng.normal(0, 2.0, 800) * np.exp(-np.arange(800) / 180)            # the cartridge going off
    x = shape_spectrum(x, lambda f, at: np.clip(f / 1500, .12, 1.3))
    save("taser", x * np.clip((4.6 - t) / .05, 0, 1), .7)


def rocket():
    rng = np.random.default_rng(6)
    t = np.arange(int(1.6 * SR)) / SR
    blast = rng.normal(0, 1, len(t))
    x = shape_spectrum(blast, lambda f, at: 1 / (1 + (f / (2600 * np.exp(-max(at, 0) * 1.4) + 250)) ** 2) * np.clip(f / 40, 0, 1))
    x *= np.exp(-t / .5) * (1 + .3 * smooth_noise(len(t), 40, rng))
    x /= np.abs(x).max()
    x += 1.1 * np.sin(2 * np.pi * np.cumsum(95 * np.exp(-t / .09) + 36) / SR) * np.exp(-t / .16)
    save("rocket", np.tanh(1.8 * x))
    t = np.arange(SR * 2) / SR                                                    # the motor in flight, loops
    y = shape_spectrum(rng.normal(0, 1, len(t)), lambda f, at: np.clip(f / 120, 0, 1) / (1 + (f / 1500) ** 2))
    k = SR // 4
    w = np.linspace(0, 1, k)
    y[:k] = y[:k] * w + y[-k:] * (1 - w)
    save("motor", y[:-k], .6)


if __name__ == "__main__":
    scream("scream_m0", False, 11, 1.5, .85)
    scream("scream_m1", False, 12, 1.0, .45, 1.12, .7)
    scream("scream_m2", False, 13, 2.1, 1.3, .9, .6)
    scream("scream_m3", False, 14, .7, .25, .8, .4)
    scream("scream_f0", True, 21, 1.6, 1.0)
    scream("scream_f1", True, 22, 1.0, .5, 1.15, .4)
    scream("scream_f2", True, 23, 2.2, 1.45, .92, .55)
    scream("scream_f3", True, 24, .7, .28, .8, .4)
    scream("shock_m", False, 31, 2.6, 2.1, .85, .7, 1.0)
    scream("shock_f", True, 32, 2.6, 2.1, .8, .6, 1.0)
    taser()
    rocket()
