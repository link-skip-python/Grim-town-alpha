"""Bullets that only just miss: the supersonic crack (a sharp N-wave with a bright, short tail) and the whizz
(air torn past your ear, sweeping down as it goes). Writes weapon/crack_0..2.wav and whizz_0..2.wav."""
import numpy as np, wave, os
from scipy.signal import butter, sosfilt

R = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "weapon")


def save(name, x):
    x = x / (np.max(np.abs(x)) + 1e-9) * 0.9
    with wave.open(os.path.join(OUT, name), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(R)
        w.writeframes((x * 32767).astype(np.int16).tobytes())


def crack(seed):
    rng = np.random.default_rng(seed)
    n = int(R * 0.16)
    t = np.arange(n) / R
    x = np.zeros(n)
    w = int(R * rng.uniform(0.0006, 0.0011))       # the N-wave: up at once, straight down, snap back
    x[:w] = np.linspace(1.0, -1.0, w)
    noise = sosfilt(butter(4, [1800, 9000], "bandpass", fs=R, output="sos"), rng.normal(0, 1, n))
    x += noise * 0.55 * np.exp(-t / 0.012)
    x += sosfilt(butter(2, 900, "lowpass", fs=R, output="sos"), rng.normal(0, 1, n)) * 0.25 * np.exp(-t / 0.05)
    return x


def whizz(seed):
    rng = np.random.default_rng(seed)
    d = rng.uniform(0.28, 0.42)
    n = int(R * d)
    t = np.arange(n) / R
    out = np.zeros(n)
    hi, lo = rng.uniform(3200, 4200), rng.uniform(900, 1300)
    blocks = 64
    for i in range(blocks):                           # band-passed noise, the band sliding down (doppler)
        a, b = i * n // blocks, (i + 1) * n // blocks
        f = hi * (lo / hi) ** (i / blocks)
        sos = butter(2, [f * 0.7, f * 1.4], "bandpass", fs=R, output="sos")
        out[a:b] = sosfilt(sos, rng.normal(0, 1, b - a + 400))[400:]
    peak = rng.uniform(0.3, 0.45)
    env = np.exp(-((t / d - peak) ** 2) / (2 * 0.12 ** 2))
    flutter = 1 + 0.25 * np.sin(2 * np.pi * rng.uniform(40, 70) * t)
    return out * env * flutter


for i in range(3):
    save(f"crack_{i}.wav", crack(i))
    save(f"whizz_{i}.wav", whizz(10 + i))
print("ok")
