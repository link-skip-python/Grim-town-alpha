"""Your own body: breathing in and out (heavier when winded), and cloth and gear moving with a running step.
Writes sounds/body/breath_in_0..2.wav, breath_out_0..2.wav, gear_0..3.wav."""
import numpy as np, wave, os
from scipy.signal import butter, sosfilt

R = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "sounds", "body")
os.makedirs(OUT, exist_ok=True)


def save(name, x, peak):
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    with wave.open(os.path.join(OUT, name), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(R)
        w.writeframes((x * 32767).astype(np.int16).tobytes())


def bp(x, lo, hi, o=2):
    return sosfilt(butter(o, [lo, hi], "bandpass", fs=R, output="sos"), x)


def breath(rng, inward):
    d = rng.uniform(0.45, 0.6) if inward else rng.uniform(0.5, 0.75)
    n = int(R * d); t = np.arange(n) / R
    noise = rng.normal(0, 1, n)
    mouth = bp(noise, 500, 1500) * 0.8 + bp(noise, 1700, 3200) * (0.5 if inward else 0.3) + bp(noise, 180, 450) * 0.4
    shape = np.sin(np.pi * t / d) ** (0.8 if inward else 0.6)
    if inward:
        shape *= (t / d) ** 0.3
    else:
        shape *= np.exp(-t / (d * 0.9))
    return mouth * shape


def gear(rng):
    d = 0.22
    n = int(R * d); t = np.arange(n) / R
    rustle = bp(rng.normal(0, 1, n), 1500, 7000) * np.exp(-t / 0.06) * 0.6
    clicks = np.zeros(n)
    for _ in range(rng.integers(2, 5)):     # buckles and the gun's sling knocking
        a = rng.integers(0, n // 2)
        f = rng.uniform(2500, 5500)
        k = np.arange(n - a) / R
        clicks[a:] += np.sin(2 * np.pi * f * k) * np.exp(-k / 0.012) * rng.uniform(0.2, 0.6)
    return rustle + clicks


rng = np.random.default_rng(5)
for i in range(3):
    save(f"breath_in_{i}.wav", breath(rng, True), 0.6)
    save(f"breath_out_{i}.wav", breath(rng, False), 0.6)
for i in range(4):
    save(f"gear_{i}.wav", gear(rng), 0.5)
print("ok")
