"""Police radio: a squelch, a voice too crackly to make out, and the squelch tail.
Writes sounds/radio_chatter_0..3.wav."""
import numpy as np, wave, os
from scipy.signal import butter, sosfilt

R = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "sounds")


def save(name, x):
    x = x / (np.max(np.abs(x)) + 1e-9) * 0.85
    with wave.open(os.path.join(OUT, name), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(R)
        w.writeframes((x * 32767).astype(np.int16).tobytes())


def bp(x, lo, hi, o=3):
    return sosfilt(butter(o, [lo, hi], "bandpass", fs=R, output="sos"), x)


def squelch(rng, d):
    n = int(R * d)
    return bp(rng.normal(0, 1, n), 800, 3800) * np.linspace(1, 0.2, n) * 0.7


def voice(rng, d):
    """Syllables: a buzzing throat shaped by moving vowels, then clipped and squashed into a thin band."""
    n = int(R * d); t = np.arange(n) / R
    f0 = rng.uniform(95, 150) * (1 + 0.08 * np.sin(2 * np.pi * rng.uniform(0.5, 1.5) * t))
    ph = 2 * np.pi * np.cumsum(f0) / R
    buzz = sum(np.sin(k * ph) / k for k in range(1, 30))
    out = np.zeros(n)
    edges = np.cumsum(rng.uniform(0.07, 0.2, 80)); edges = edges[edges < d]
    vowels = [(700, 1200), (400, 2000), (300, 2300), (500, 900), (600, 1700)]
    start = 0
    for e in edges:
        a, b = int(start * R), int(e * R)
        f1, f2 = vowels[rng.integers(0, len(vowels))]
        seg = bp(buzz[a:b], f1 * 0.7, f1 * 1.3, 2) + 0.6 * bp(buzz[a:b], f2 * 0.8, f2 * 1.2, 2)
        if rng.random() < 0.35:   # a hissy consonant
            seg[: len(seg) // 3] += bp(rng.normal(0, 1, len(seg) // 3), 2500, 4500, 2) * 0.4
        env = np.sin(np.pi * np.linspace(0, 1, b - a)) ** 0.7
        if rng.random() < 0.15:   # a pause between words
            env *= 0.05
        out[a:b] = seg * env
        start = e
    out = np.tanh(out / (np.max(np.abs(out)) + 1e-9) * 4.0)       # clipped
    out = bp(out, 450, 3000, 4) + 0.05 * rng.normal(0, 1, n)
    return out


for i in range(4):
    rng = np.random.default_rng(70 + i)
    parts = [np.zeros(int(R * 0.05)), squelch(rng, 0.09), voice(rng, rng.uniform(1.4, 3.2)), squelch(rng, 0.22), np.zeros(int(R * 0.05))]
    save(f"radio_chatter_{i}.wav", np.concatenate(parts))
print("ok")


def dies(seed):
    """A radio or TV shot to bits: a burst of static that crackles, stutters and pops out."""
    rng = np.random.default_rng(seed)
    n = int(R * 1.1); t = np.arange(n) / R
    hiss = bp(rng.normal(0, 1, n), 600, 6000, 2)
    gate = (rng.random(n // 200 + 1) < np.linspace(0.95, 0.15, n // 200 + 1)).repeat(200)[:n]
    pops = np.zeros(n)
    for _ in range(14):
        a = rng.integers(0, n - 400)
        pops[a:a + 60] += rng.uniform(-1, 1) * np.exp(-np.arange(60) / 10)
    hum = np.sin(2 * np.pi * 50 * t) * 0.3 * np.exp(-t / 0.4)
    return (hiss * gate * np.exp(-t / 0.5) + pops * 1.5 + hum)


for i in range(2):
    save(f"radio_dies_{i}.wav", dies(90 + i))
print("dies ok")
