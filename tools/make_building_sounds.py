"""Inside buildings: a murmur of people talking (too many to make out), cups and glasses clinking, and checkout beeps.
Writes sounds/inside/murmur.wav (loops), clink_0..2.wav, beep_0..1.wav."""
import numpy as np, wave, os
from scipy.signal import butter, sosfilt

R = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "sounds", "inside")
os.makedirs(OUT, exist_ok=True)


def save(name, x, peak):
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    with wave.open(os.path.join(OUT, name), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(R)
        w.writeframes((x * 32767).astype(np.int16).tobytes())


def bp(x, lo, hi, o=2):
    return sosfilt(butter(o, [lo, hi], "bandpass", fs=R, output="sos"), x)


def talker(rng, n):
    """One voice: a throat buzz through moving vowels, in phrases with pauses."""
    t = np.arange(n) / R
    f0 = rng.uniform(100, 230) * (1 + 0.1 * np.sin(2 * np.pi * rng.uniform(0.3, 1.0) * t + rng.uniform(0, 6)))
    ph = 2 * np.pi * np.cumsum(f0) / R
    buzz = sum(np.sin(k * ph) / k for k in range(1, 20))
    out = np.zeros(n)
    vowels = [(700, 1200), (400, 2000), (300, 2300), (500, 900), (600, 1700)]
    a = 0
    while a < n:
        b = min(n, a + int(R * rng.uniform(0.08, 0.2)))
        f1, f2 = vowels[rng.integers(0, 5)]
        seg = bp(buzz[a:b], f1 * 0.7, f1 * 1.3) + 0.5 * bp(buzz[a:b], f2 * 0.8, f2 * 1.2)
        out[a:b] = seg * np.sin(np.pi * np.linspace(0, 1, b - a)) ** 0.8
        a = b
        if rng.random() < 0.12:
            a += int(R * rng.uniform(0.4, 1.5))   # a pause: someone else talks
    return out


def murmur():
    rng = np.random.default_rng(1)
    d = 12.0
    n = int(R * d)
    x = sum(talker(rng, n) * rng.uniform(0.4, 1.0) for _ in range(9))
    x = sosfilt(butter(2, 2800, "lowpass", fs=R, output="sos"), x)
    k = int(R * 0.5)                         # crossfade the ends so it loops without a seam
    x[:k] = x[:k] * np.linspace(0, 1, k) + x[-k:] * np.linspace(1, 0, k)
    return x[:-k]


def clink(seed):
    rng = np.random.default_rng(seed)
    n = int(R * 0.5); t = np.arange(n) / R
    x = np.zeros(n)
    for _ in range(rng.integers(1, 3)):
        at = rng.integers(0, int(R * 0.12))
        k = t[: n - at]
        for f in rng.uniform(2800, 7000, 3):
            x[at:] += np.sin(2 * np.pi * f * k) * np.exp(-k / rng.uniform(0.04, 0.12)) * rng.uniform(0.3, 1.0)
    return x


def beep(seed):
    f = [1850, 2350][seed]
    n = int(R * 0.12); t = np.arange(n) / R
    return np.sin(2 * np.pi * f * t) * np.minimum(1, np.minimum(t / 0.004, (0.12 - t) / 0.01))


save("murmur.wav", murmur(), 0.7)
for i in range(3):
    save(f"clink_{i}.wav", clink(i), 0.6)
for i in range(2):
    save(f"beep_{i}.wav", beep(i), 0.5)
print("ok")
