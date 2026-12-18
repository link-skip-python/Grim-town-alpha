"""The town around you, made from code: birdsong, wind gusts, distant car horns and thunder.
Writes sounds/ambience/birds_0..5.wav, wind_0..2.wav, horn_0..2.wav, thunder_0..2.wav."""
import numpy as np, wave, os
from scipy.signal import butter, sosfilt

R = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "sounds", "ambience")
os.makedirs(OUT, exist_ok=True)


def save(name, x, peak=0.9):
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    fade = min(len(x) // 10, int(R * 0.03))
    x[:fade] *= np.linspace(0, 1, fade); x[-fade:] *= np.linspace(1, 0, fade)
    with wave.open(os.path.join(OUT, name), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(R)
        w.writeframes((x * 32767).astype(np.int16).tobytes())


def band(x, lo, hi, order=2):
    return sosfilt(butter(order, [lo, hi], "bandpass", fs=R, output="sos"), x)


def low(x, f, order=2):
    return sosfilt(butter(order, f, "lowpass", fs=R, output="sos"), x)


def chirp(rng, f0, f1, d, warble=0.0):
    t = np.arange(int(R * d)) / R
    f = f0 + (f1 - f0) * (t / d) ** rng.uniform(0.6, 1.6) + warble * np.sin(2 * np.pi * rng.uniform(25, 60) * t)
    ph = 2 * np.pi * np.cumsum(f) / R
    env = np.sin(np.pi * t / d) ** rng.uniform(0.6, 2.0)
    return (np.sin(ph) + 0.25 * np.sin(2 * ph)) * env


def birds(seed):
    """A small songbird: a phrase of chirps, trills and whistles, sometimes repeated."""
    rng = np.random.default_rng(seed)
    out = np.zeros(int(R * 3.0))
    at = int(R * 0.1)
    phrase = []
    for _ in range(rng.integers(3, 7)):
        kind = rng.integers(0, 3)
        if kind == 0:     # a quick sweep
            phrase.append(chirp(rng, rng.uniform(2500, 5000), rng.uniform(2000, 7000), rng.uniform(0.04, 0.12)))
        elif kind == 1:   # a trill
            one = chirp(rng, rng.uniform(4000, 6000), rng.uniform(3000, 5000), 0.025)
            gap = np.zeros(int(R * 0.012))
            phrase.append(np.concatenate([np.concatenate([one, gap]) for _ in range(rng.integers(4, 10))]))
        else:             # a whistle
            phrase.append(chirp(rng, rng.uniform(2200, 3500), rng.uniform(2200, 3800), rng.uniform(0.15, 0.3), warble=rng.uniform(30, 120)))
    for rep in range(rng.integers(1, 3)):
        for p in phrase:
            if at + len(p) >= len(out):
                break
            out[at:at + len(p)] += p * rng.uniform(0.6, 1.0)
            at += len(p) + int(R * rng.uniform(0.03, 0.12))
        at += int(R * rng.uniform(0.2, 0.5))
    return out[:at + int(R * 0.1)]


def wind(seed):
    """A gust: noise that swells and fades, whistling a little round corners."""
    rng = np.random.default_rng(seed)
    d = rng.uniform(6, 9)
    n = int(R * d); t = np.arange(n) / R
    x = low(rng.normal(0, 1, n), 700, 2)
    env = np.exp(-((t / d - 0.45) ** 2) / (2 * 0.2 ** 2)) * (1 + 0.3 * low(rng.normal(0, 1, n), 1.5, 1) * 40)
    whistle = band(rng.normal(0, 1, n), 380, 520, 4) * 0.6
    return (x + whistle) * np.clip(env, 0, None)


def horn(seed):
    """A car horn a few streets away: two notes, muffled by distance."""
    rng = np.random.default_rng(seed)
    d = rng.uniform(0.25, 0.9) if seed != 1 else 0.18
    n = int(R * d); t = np.arange(n) / R
    f = rng.uniform(380, 470)
    x = np.sign(np.sin(2 * np.pi * f * t)) + np.sign(np.sin(2 * np.pi * f * 1.26 * t))
    x = low(x, 1400, 4)
    x *= np.minimum(1, np.minimum(t / 0.02, (d - t) / 0.03))
    if seed == 1:  # two short taps
        x = np.concatenate([x, np.zeros(int(R * 0.12)), x])
    tail = low(np.concatenate([x, np.zeros(int(R * 0.6))]), 900, 2)
    echo = np.zeros_like(tail); k = int(R * 0.11); echo[k:] = tail[:-k] * 0.35
    return tail + echo


def thunder(seed):
    """Thunder: a crack that rolls on and grumbles away."""
    rng = np.random.default_rng(seed)
    d = rng.uniform(6, 10)
    n = int(R * d); t = np.arange(n) / R
    rumble = low(rng.normal(0, 1, n), 140, 3) * 3.0
    crack = band(rng.normal(0, 1, n), 300, 2500, 2) * np.exp(-t / 0.25) * rng.uniform(0.3, 0.8)
    rolls = np.zeros(n)
    for _ in range(rng.integers(3, 7)):
        c = rng.uniform(0.3, d * 0.7)
        rolls += np.exp(-((t - c) ** 2) / (2 * rng.uniform(0.2, 0.6) ** 2)) * rng.uniform(0.4, 1.0)
    env = np.minimum(1, t / 0.05) * (0.4 + rolls) * np.exp(-t / (d * 0.45))
    return (rumble + crack) * env


for i in range(6):
    save(f"birds_{i}.wav", birds(i), 0.7)
for i in range(3):
    save(f"wind_{i}.wav", wind(20 + i), 0.8)
    save(f"horn_{i}.wav", horn(i), 0.8)
    save(f"thunder_{i}.wav", thunder(40 + i), 0.95)
print("ok")
