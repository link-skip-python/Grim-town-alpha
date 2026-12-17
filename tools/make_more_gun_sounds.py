"""Cuts the sounds of the newer weapons from Freesound recordings (all CC0, see CREDITS.md).

  python tools/make_more_gun_sounds.py <folder with the mp3 files, named by their Freesound number>
"""
import os, subprocess, sys, wave
import numpy as np

IN = sys.argv[1]
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "weapon")
RATE = 44100


def read(number, start=0.0, end=None, speed=1.0, at_peak=False):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", os.path.join(IN, f"{number}.mp3"), "-ac", "1", "-ar", str(RATE), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    x = np.frombuffer(raw, np.float32).astype(float)
    x = x[int(start * RATE):None if end is None else int(end * RATE)]
    if at_peak:
        x = x[max(0, int(np.argmax(np.abs(x) > 0.25 * np.abs(x).max())) - 80):]
    if speed != 1.0:
        x = np.interp(np.arange(0, len(x) - 1, speed), np.arange(len(x)), x)
    return x / np.abs(x).max()


def low(x, hz):
    f = np.fft.rfft(x)
    f *= 1 / (1 + (np.fft.rfftfreq(len(x), 1 / RATE) / hz) ** 4)
    return np.fft.irfft(f, len(x))


def fade(x, seconds, start=0.003):
    x = x.copy()
    n, m = min(len(x), int(seconds * RATE)), int(start * RATE)
    x[-n:] *= np.linspace(1, 0, n) ** 2
    x[:m] *= np.linspace(0, 1, m)
    return x


def mix(*parts):
    out = np.zeros(max(int(at * RATE) + len(x) for at, g, x in parts))
    for at, g, x in parts:
        i = int(at * RATE)
        out[i:i + len(x)] += g * x
    return out


def loop(x, over=0.4):
    k = int(over * RATE)
    n = len(x) - k
    t = np.linspace(0, 1, k)
    x = x.copy()
    x[:k] = x[:k] * np.sqrt(t) + x[n:n + k] * np.sqrt(1 - t)
    return x[:n]


def save(name, x, peak=0.9, drive=1.0):
    x = np.tanh(x / np.abs(x).max() * drive)
    x = x / np.abs(x).max() * peak
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1), w.setsampwidth(2), w.setframerate(RATE)
        w.writeframes((x * 32767).astype("<i2").tobytes())
    print(name, round(len(x) / RATE, 2), "s")


def thump(seconds, hz, drop):
    t = np.arange(int(seconds * RATE)) / RATE
    return np.sin(2 * np.pi * (hz * t + drop * (1 - np.exp(-t * 18)))) * np.exp(-t * 14)


big = read(683175, at_peak=True)
save("revolver", fade(mix((0, 1.0, big), (0, 0.5, thump(0.5, 55, 4))), 0.6), drive=1.8)
rifle = read(421710, 0, 3.2, at_peak=True)
save("sniper", fade(mix((0, 1.0, rifle), (0, 0.7, thump(0.7, 42, 5)), (0.0, 0.5, big)), 1.2), drive=2.2)
save("smg", fade(read(828786, 0, 0.7, 1.06, True), 0.35), drive=1.5)
save("mg", fade(mix((0, 1.0, read(854641, at_peak=True)), (0, 0.45, thump(0.3, 60, 4)), (0, 0.35, low(big, 900)[:int(0.6 * RATE)])), 0.35), drive=1.9)
save("bolt", fade(read(620928, 0.1), 0.1), 0.6)
save("smg_reload", mix((0.3, 0.7, fade(read(628694, 1.3, 1.8), 0.1)), (1.15, 0.8, fade(read(628694, 2.4, 3.2), 0.1)), (1.85, 0.9, fade(read(628694, 3.7, 4.2), 0.1))), 0.6)
save("mg_reload", fade(read(881369, speed=1.45), 0.2), 0.7)
save("revolver_reload", fade(read(177863, speed=1.18), 0.1), 0.6)
save("cock", fade(read(240698, 0.2, 0.8), 0.1), 0.5)
flick = read(408259, 0, 4)
peak = int(np.argmax(np.abs(flick)))
save("flick", fade(flick[max(0, peak - 1500):peak + 9000], 0.08), 0.6)
save("whoosh", fade(read(766542, 0.02, 0.5), 0.15, 0.03), 0.5)
saw = read(345995, 2.0, 7.0)
save("saw", loop(saw), 0.8, 1.2)
save("saw_idle", loop(low(read(345995, 8.0, 11.0, 0.5), 1800)), 0.55)
save("saw_start", fade(read(118971), 0.3), 0.7)
save("pin", fade(read(876008, 0.0, 0.6), 0.1), 0.6)
save("clink", fade(mix((0, 1.0, read(876008, 5.8, 6.2, 0.8)), (0, 0.5, thump(0.15, 140, 2))), 0.1), 0.6)
