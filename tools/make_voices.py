"""Makes the twelve British voices of the townspeople with Kokoro (free, Apache licence, runs on this PC).
Every voice becomes one voices/<n>.ogg with everything it can say, and voices/voices.json says where each line is and how
wide the mouth is open, 25 times a second.

  pip install kokoro soundfile scipy numpy ; python tools/make_voices.py [voice numbers]
"""
import json, os, re, sys
import numpy as np, soundfile as sf, torch
from kokoro import KPipeline
from scipy.ndimage import uniform_filter1d
from scipy.signal import butter, sosfilt, sosfiltfilt, stft, istft

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "voices")
RATE = 24000
# sex: the voices it is mixed from, pitch, speed
VOICES = [
    ("f", {"bf_emma": 1.0}, 1.0, 1.0), ("f", {"bf_isabella": 1.0}, 1.0, 1.0), ("f", {"bf_alice": 1.0}, 1.0, 1.0), ("f", {"bf_lily": 1.0}, 1.0, 1.0),
    ("f", {"bf_emma": .55, "bf_alice": .45}, 0.94, 0.96), ("f", {"bf_isabella": .5, "bf_lily": .5}, 1.05, 1.05),
    ("m", {"bm_george": 1.0}, 1.0, 1.0), ("m", {"bm_fable": 1.0}, 1.0, 1.0), ("m", {"bm_daniel": 1.0}, 1.0, 1.0), ("m", {"bm_lewis": 1.0}, 1.0, 1.0),
    ("m", {"bm_george": .5, "bm_lewis": .5}, 0.94, 0.95), ("m", {"bm_fable": .5, "bm_daniel": .5}, 1.06, 1.05),
]
SCARED = {"gun": .5, "panic": 1, "hurt": 1, "hurt_leg": 1, "hurt_arm": 1, "hurt_fire": 1, "beg": .8, "spared": .5, "raided": .6, "help_alone": .9,
          "help_friend": .9, "patching": .5, "mourning": .9, "body": .6, "bloody_you": .4, "found": .9, "police_call": .7, "names": .8,
          "bump_furious": .35, "cop_stop": .35, "cop_fight": .35, "warn": .8, "pray": .7, "gawk": .45, "shout_at": .3, "throw": .3, "fight": .25}
WEAK = {"dying": 1.0, "blood": 0.25}
WHISPER = {"hiding"}
rng = np.random.default_rng(3)


def warp(x, factor):
    """Read the sound at a changing speed: pitch and tremble."""
    at = np.cumsum(factor)
    at = at[at < len(x) - 1]
    return np.interp(at, np.arange(len(x)), x)


def wobble(n, hz, depth):
    noise = rng.standard_normal(n // 200 + 8)
    k = max(1, int(RATE / 200 / hz))
    slow = uniform_filter1d(noise, k)
    slow /= np.abs(slow).max() + 1e-9
    return np.interp(np.arange(n), np.arange(len(slow)) * 200, slow) * depth


def scared(x, how):
    t = np.arange(int(len(x) * 1.3)) / RATE
    f = 1.0 + 0.075 * how + wobble(len(t), 5.0, 0.030 * how) + np.sin(2 * np.pi * (6.0 + how) * t) * 0.011 * how
    y = warp(x, f)
    y = y / (np.abs(y).max() + 1e-9)
    y = np.tanh(y * (1.2 + 1.8 * how))                     # shouted: thicker, all of it loud
    sos = butter(1, 1800, "high", fs=RATE, output="sos")
    return y + sosfilt(sos, y) * 0.35 * how


def breathy(x, how):
    """Mostly breath: the same mouth, less voice."""
    f, t, z = stft(x, RATE, nperseg=512, noverlap=400)
    mag = uniform_filter1d(np.abs(z), 7, axis=0)
    noise = mag * np.exp(2j * np.pi * rng.random(z.shape)) * np.linspace(0.5, 1.5, z.shape[0])[:, None]
    _, y = istft(z * (1 - how) + noise * how, RATE, nperseg=512, noverlap=400)
    return y[:len(x)]


def trim(x):
    level = uniform_filter1d(np.abs(x), 480)
    loud = np.flatnonzero(level > level.max() * 0.02)
    if not len(loud):
        return x
    x = x[max(0, loud[0] - 480):loud[-1] + 2400].copy()
    x[:240] *= np.linspace(0, 1, 240)
    x[-1200:] *= np.linspace(1, 0, 1200)
    return x


def mouth(x):
    """The opening of the mouth, as letters a (shut) to z."""
    sos = butter(2, [250, 3500], "band", fs=RATE, output="sos")
    e = np.sqrt(np.maximum(uniform_filter1d(sosfiltfilt(sos, x) ** 2, 960), 0.0))
    top = np.percentile(e, 95) + 1e-9
    at = np.clip(e[::RATE // 25] / top, 0, 1) ** 0.8
    return "".join(chr(97 + int(v * 25)) for v in at)


def names():
    text = open(os.path.join(ROOT, "npc.gd"), encoding="utf8").read()
    block = text[text.index("const NAMES"):]
    return re.findall(r'"([A-Z][a-z]+)"', block[:block.index("\n}")])


lines = json.load(open(os.path.join(OUT, "lines.json"), encoding="utf8"))
lines["names"] = [n + "!" for n in names()]
index_file = os.path.join(OUT, "voices.json")
index = json.load(open(index_file)) if os.path.exists(index_file) else [None] * len(VOICES)
pipe = KPipeline(lang_code="b", repo_id="hexgrad/Kokoro-82M")
for n in [int(a) for a in sys.argv[1:]] or range(len(VOICES)):
    sex, mix, pitch, speed = VOICES[n]
    style = sum(pipe.load_voice(v) * w for v, w in mix.items())
    all_, at, where = [], 0, {}
    for kind, texts in lines.items():
        where[kind] = []
        for text in texts:
            how = SCARED.get(kind, 0)
            fast = speed * (1 + 0.14 * how - 0.14 * WEAK.get(kind, 0)) / (pitch * (1 + 0.075 * how))
            for _ in range(9):                  # now and then the graphics card returns nonsense
                x = np.concatenate([a.numpy() for _, _, a in pipe(text, voice=style, speed=fast)]).astype(np.float64)
                if np.isfinite(x).all() and np.abs(x).max() < 20:
                    break
            x = trim(x)
            if pitch != 1.0:
                x = warp(x, np.full(int(len(x) * 1.2), pitch))
            if how:
                x = scared(x, how)
            if kind in WHISPER:
                x = breathy(x, 0.88)
            elif kind in WEAK:
                x = breathy(x, 0.45 * WEAK[kind])
            x = x / (np.abs(x).max() + 1e-9) * (0.9 if how else 0.35 if kind in WHISPER else 0.6)
            where[kind].append([round(at / RATE, 3), round(len(x) / RATE, 3), mouth(x)])
            gap = np.zeros(int(RATE * 0.2))
            all_ += [x, gap]
            at += len(x) + len(gap)
    sound = np.concatenate(all_).astype(np.float32)
    with sf.SoundFile(os.path.join(OUT, f"{n}.ogg"), "w", RATE, 1, format="OGG", subtype="VORBIS", compression_level=0.6) as f:
        for i in range(0, len(sound), RATE):
            f.write(sound[i:i + RATE])
    index[n] = {"sex": sex, "lines": where}
    print(n, sex, mix, round(at / RATE), "s", os.path.getsize(os.path.join(OUT, f"{n}.ogg")) // 1024, "KB", flush=True)
    json.dump(index, open(index_file, "w"), separators=(",", ":"))
