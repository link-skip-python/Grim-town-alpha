"""Pigeons that fly up: sounds/wings.wav.    python tools/make_wings.py"""
import wave
import numpy as np

SR = 44100
rng = np.random.default_rng(4)
t = np.arange(int(SR * 1.7)) / SR
out = np.zeros_like(t)
for bird in range(4):
    at, rate = rng.uniform(0, .18), rng.uniform(8.5, 11)
    while at < 1.55:
        clap = np.exp(-((t - at) / .011) ** 2) + .45 * np.exp(-((t - at - .035) / .018) ** 2)
        out += clap * rng.normal(0, 1, len(t)) * np.exp(-at * 1.7) * rng.uniform(.6, 1)
        at += 1 / rate * rng.uniform(.93, 1.07)
f = np.fft.rfftfreq(len(t), 1 / SR)
out = np.fft.irfft(np.fft.rfft(out) * (f / 260) ** 2 / (1 + (f / 260) ** 2) / (1 + (f / 1900) ** 3), len(t))
with wave.open("sounds/wings.wav", "wb") as w:
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
    w.writeframes((out / np.abs(out).max() * .8 * 32767).astype("<i2").tobytes())
