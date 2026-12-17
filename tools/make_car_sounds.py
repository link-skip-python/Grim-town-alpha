"""Sounds of cars, made from nothing: alarm, siren, engine, a door, air out of a tire, bent metal.   python tools/make_car_sounds.py"""
import wave
import numpy as np
R = 32000
rng = np.random.default_rng(5)


def save(name, x, loud=0.8):
    x = x / np.abs(x).max() * loud
    with wave.open("sounds/%s.wav" % name, "wb") as f:
        f.setnchannels(1); f.setsampwidth(2); f.setframerate(R)
        f.writeframes((x * 32767).astype("<i2").tobytes())


def t(s): return np.arange(int(R * s)) / R


def low(x, hz, n=2):
    f = np.fft.rfftfreq(len(x), 1 / R)
    return np.fft.irfft(np.fft.rfft(x) / (1 + (f / hz) ** (2 * n)), len(x))


def high(x, hz, n=2): return x - low(x, hz, n)


def horn(f, time):
    x = sum(np.sin(2 * np.pi * f * k * time + k) / k for k in range(1, 14))
    return np.tanh(x * 1.6)


# alarm: the horn, on and off, 2 loops of 0.9 s
a = t(1.8)
on = ((a % 0.9) < 0.48).astype(float)
on = low(on, 60)
save("alarm", low((horn(415, a) + horn(522, a) * 0.8) * on, 4200), 0.75)

# siren: up and down in 4 s, and round again
a = t(4.0)
f = 560 + 520 * (0.5 - 0.5 * np.cos(2 * np.pi * a / 4.0)) ** 0.8
phase = 2 * np.pi * np.cumsum(f) / R
phase *= round(phase[-1] / (2 * np.pi)) * 2 * np.pi / phase[-1]
x = sum(np.sin(phase * k) / k ** 1.3 for k in range(1, 9))
save("siren", low(high(np.tanh(x), 300), 3800), 0.8)

# engine: 2 s at one speed, loops; the pitch is set in the game
a = t(2.0)
x = np.zeros_like(a)
for k in range(1, 40):
    x += np.sin(2 * np.pi * 27 * k * a + rng.random() * 7) / k ** 0.9 * (1.0 if k % 4 == 0 else 0.45)
n = np.fft.irfft(np.fft.rfft(rng.normal(size=len(a))), len(a))
x = np.tanh(x * 0.6) + low(n, 500) * 0.8
save("engine", low(x, 700, 1), 0.6)

# a car door
a = t(0.45)
x = low(rng.normal(size=len(a)), 260) * np.exp(-a * 26) * 9 + np.sin(2 * np.pi * 72 * a) * np.exp(-a * 18) * 1.2
x += high(rng.normal(size=len(a)), 1500) * np.exp(-a * 90) * 0.35
x += np.roll(high(rng.normal(size=len(a)), 2200) * np.exp(-a * 160) * 0.5, int(0.035 * R))
save("car_door", x)

# air out of a tire
a = t(2.2)
x = high(rng.normal(size=len(a)), 2500) * np.exp(-a * 1.7) * (1 + 0.25 * np.sin(2 * np.pi * 31 * a))
x[:300] += rng.normal(size=300) * 5
save("tire", x, 0.6)

# bent metal, three kinds
for i in range(3):
    a = t(0.5)
    x = np.zeros_like(a)
    for k in range(26):
        x += np.sin(2 * np.pi * rng.uniform(180, 3800) * a + rng.random() * 7) * np.exp(-a * rng.uniform(16, 60)) * rng.uniform(0.2, 1)
    x += rng.normal(size=len(a)) * np.exp(-a * 70) * 2.5
    save("metal_%d" % i, x, 0.7)

# tires on the road when braking
a = t(1.1)
x = sum(np.sin(2 * np.pi * np.cumsum(f0 * (1 + 0.02 * low(rng.normal(size=len(a)), 14) * 8) * np.exp(-a * 0.12)) / R) * w for f0, w in [(880, 1), (1120, .7), (1490, .5), (2210, .25)])
x = (x + high(rng.normal(size=len(a)), 900) * 0.8) * np.minimum(a * 12, 1) * np.clip((1.1 - a) * 3, 0, 1)
save("skid", low(x, 4500), 0.5)
