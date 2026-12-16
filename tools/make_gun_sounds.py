"""Cuts and mixes the weapon and fire sounds from Easy3D's sound library (all CC0, see CREDITS.md).

  python tools/make_gun_sounds.py <easy3d folder>        (needs numpy and ffmpeg)
"""
import os, subprocess, sys, wave
import numpy as np

LIB = os.path.join(sys.argv[1], "assets", "sounds")
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
RATE = 44100
rng = np.random.default_rng(5)


def read(name, speed=1.0):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", os.path.join(LIB, name + ".mp3"), "-ac", "1", "-ar", str(int(RATE / speed)), "-f", "f32le", "-"],
                         capture_output=True, check=True).stdout
    x = np.frombuffer(raw, np.float32).astype(float)
    loud = np.abs(x) > 0.04 * np.abs(x).max()
    return x[max(0, int(np.argmax(loud)) - 60):]


def low(x, hz):
    f = np.fft.rfft(x)
    f *= 1 / (1 + (np.fft.rfftfreq(len(x), 1 / RATE) / hz) ** 4)
    return np.fft.irfft(f, len(x))


def fade(x, seconds):
    n = min(len(x), int(seconds * RATE))
    x = x.copy()
    x[-n:] *= np.linspace(1, 0, n) ** 2
    return x


def mix(*parts):
    out = np.zeros(max(int(at * RATE) + len(x) for at, g, x in parts))
    for at, g, x in parts:
        i = int(at * RATE)
        out[i:i + len(x)] += g * x / (np.abs(x).max() + 1e-9)
    return out


def loop(x, seconds):
    """A piece that can go round and round."""
    n, over = int(seconds * RATE), int(0.5 * RATE)
    x = x[:n + over].copy()
    n = len(x) - over
    t = np.linspace(0, 1, over)
    x[:over] = x[:over] * np.sqrt(t) + x[n:n + over] * np.sqrt(1 - t)
    return x[:n]


def save(path, x, peak=0.9, drive=1.0):
    x = np.tanh(x / np.abs(x).max() * drive)
    x = x / np.abs(x).max() * peak
    with wave.open(os.path.join(OUT, path), "wb") as w:
        w.setnchannels(1), w.setsampwidth(2), w.setframerate(RATE)
        w.writeframes((x * 32767).astype("<i2").tobytes())
    print(path, round(len(x) / RATE, 2), "s")


t = np.arange(int(RATE * 1.6)) / RATE
thump = np.sin(2 * np.pi * (48 * t + 10 * (1 - np.exp(-t * 30)))) * np.exp(-t * 9)
tail = low(rng.normal(size=len(t)), 900) * np.exp(-t * 3.2)
blast = read("guns/kalashnikov_2_indoor_812211", 0.72)[:int(1.6 * RATE)]
crack = read("guns/gunshot_632821", 0.85)[:int(1.4 * RATE)]
save("weapon/shotgun.wav", fade(mix((0, 1.0, blast), (0, 0.8, crack), (0, 0.9, thump), (0.01, 0.25, tail)), 0.6), 0.95, 2.2)
save("weapon/rifle.wav", fade(read("guns/an_automatic_rifle_being_shot_once_metallic_and__855655")[:int(1.3 * RATE)], 0.5), 0.92, 1.6)
save("weapon/silenced.wav", fade(read("guns/a_silenced_suppressed_handgun_being_shot_once_w__855656"), 0.15), 0.6)
save("weapon/pump.wav", fade(read("guns/gunrack1_679876"), 0.1), 0.6)
rack = read("guns/generic_rifle_cock_561471")
save("weapon/shell_in.wav", fade(rack[:int(0.26 * RATE)], 0.08), 0.45)
save("weapon/rifle_reload.wav", fade(read("guns/uzi_reloading_628693")[:int(2.3 * RATE)], 0.2), 0.6)
save("weapon/shell_drop.wav", fade(read("guns/12_guage_shotgun_shell_drop_773860"), 0.2), 0.35)
save("weapon/casing.wav", fade(read("guns/shell_casing_7_347603")[:int(0.9 * RATE)], 0.3), 0.3)
turn = np.zeros(int(1.0 * RATE))
for k in range(4):                     # screwing on: four turns of metal on metal
    n = int(0.17 * RATE)
    s = rng.normal(size=n) * np.sin(np.linspace(0, np.pi, n)) ** 2
    s = s - low(s, 2600)
    i = int((0.03 + k * 0.24) * RATE)
    turn[i:i + n] += s[:len(turn) - i]
save("weapon/screw.wav", mix((0, 0.5, turn), (0.93, 1.0, fade(rack[:int(0.12 * RATE)], 0.08))), 0.35)
fire = read("explosions/magic_fire_fire_starter_flame_705539")
print("starter", len(fire) / RATE, [round(float(np.sqrt(np.mean(c ** 2))), 3) for c in np.array_split(fire, 12)])
roar = low(rng.normal(size=int(3 * RATE)), 480) + 0.35 * low(rng.normal(size=int(3 * RATE)), 2400)
slow = low(rng.normal(size=len(roar)), 7)
roar *= 1 + 0.5 * slow / np.abs(slow).max()
a, b = int(0.8 * RATE), int(3.6 * RATE)
save("sounds/flames.wav", loop(mix((0, 0.7, roar), (0, 0.8, fire[a:b])), 2.3), 0.75)
save("sounds/burning.wav", loop(read("nature/fire_chimney_stove_770108")[RATE:], 7.0), 0.7)
