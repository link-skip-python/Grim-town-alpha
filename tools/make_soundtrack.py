"""Grimtown's own soundtrack, made from nothing but numbers: dark electronic, 140 beats a minute, A minor, no voice.
Intro, build, drop, breakdown, build, a bigger drop, outro. Writes sounds/soundtrack.wav.

  python tools/make_soundtrack.py
"""
import os
import numpy as np
import soundfile as sf
from scipy.signal import butter, sosfilt, fftconvolve

RATE = 44100
BPM = 140
BEAT = 60.0 / BPM
BAR = BEAT * 4
STEP = BEAT / 4                      # a sixteenth
rng = np.random.default_rng(7)
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")

# the song, bar by bar: what plays in each part
PARTS = [("intro", 8), ("build", 8), ("drop", 16), ("break", 8), ("build2", 8), ("drop2", 16), ("outro", 8)]
BARS = sum(n for _, n in PARTS)
LENGTH = int(BARS * BAR * RATE) + RATE * 3

# i - VI - iv - V in A minor, a bar each: Am, F, Dm, E
CHORDS = [[57, 60, 64], [53, 57, 60], [50, 53, 57], [52, 56, 59]]
BASS = [45, 41, 38, 40]
# the riff over four bars: (sixteenth, length in sixteenths, note)
RIFF = [(0, 3, 69), (3, 3, 72), (6, 2, 76), (8, 2, 74), (10, 2, 72), (12, 4, 71),
        (16, 3, 69), (19, 3, 72), (22, 2, 77), (24, 2, 76), (26, 2, 74), (28, 4, 72),
        (32, 3, 74), (35, 3, 77), (38, 2, 81), (40, 2, 79), (42, 2, 77), (44, 4, 76),
        (48, 3, 76), (51, 3, 75), (54, 2, 76), (56, 2, 80), (58, 2, 83), (60, 4, 81)]
# a second voice for the last drop, answering it
ANSWER = [(4, 2, 64), (12, 2, 67), (20, 2, 65), (28, 2, 69), (36, 2, 62), (44, 2, 65), (52, 2, 68), (60, 2, 71)]


def hz(note):
    return 440.0 * 2 ** ((note - 69) / 12)


def at(bar, step=0):
    return int((bar * BAR + step * STEP) * RATE)


def lowpass(x, cut, order=2):
    return sosfilt(butter(order, min(cut, RATE * 0.45), "low", fs=RATE, output="sos"), x)


def highpass(x, cut, order=2):
    return sosfilt(butter(order, cut, "high", fs=RATE, output="sos"), x)


def band(x, lo, hi):
    return sosfilt(butter(2, [lo, hi], "band", fs=RATE, output="sos"), x)


def saw(f, t, phase=0.0):
    return 2.0 * ((f * t + phase) % 1.0) - 1.0


def supersaw(f, n, voices=7, spread=0.18):
    t = np.arange(n) / RATE
    out = np.zeros((n, 2))
    for v in range(voices):
        cents = (v - (voices - 1) / 2) / ((voices - 1) / 2) * spread * 100
        wave = saw(f * 2 ** (cents / 1200), t, rng.random())
        pan = 0.5 + 0.45 * (v - (voices - 1) / 2) / ((voices - 1) / 2)
        out[:, 0] += wave * (1 - pan)
        out[:, 1] += wave * pan
    return out / voices * 1.6


def envelope(n, attack, release, hold=1.0):
    e = np.ones(n) * hold
    a = min(n, int(attack * RATE))
    if a:
        e[:a] = np.linspace(0, hold, a)
    r = min(n, int(release * RATE))
    if r:
        e[-r:] *= np.linspace(1, 0, r)
    return e


def put(track, start, sound):
    end = min(len(track), start + len(sound))
    if end > start:
        track[start:end] += sound[:end - start] if sound.ndim == track.ndim else sound[:end - start, None]


def reverb(x, seconds=2.4, wet=0.25):
    n = int(seconds * RATE)
    tail = rng.standard_normal((n, 2)) * np.exp(-np.linspace(0, 7, n))[:, None]
    tail = np.stack([lowpass(tail[:, 0], 6000), lowpass(tail[:, 1], 6000)], 1)
    tail /= np.sqrt((tail ** 2).sum(0))
    out = np.stack([fftconvolve(x[:, c], tail[:, c])[:len(x)] for c in range(2)], 1)
    return x * (1 - wet) + out * wet * 2.2


# -- drums ------------------------------------------------------------------------------------------------------

def kick(hard):
    n = int(0.45 * RATE)
    t = np.arange(n) / RATE
    pitch = 45 + 140 * np.exp(-t * 30)
    body = np.sin(2 * np.pi * np.cumsum(pitch) / RATE) * np.exp(-t * (6 if hard else 9))
    click = rng.standard_normal(n) * np.exp(-t * 400) * 0.4
    k = body + click
    if hard:                          # the distorted kind
        k = np.tanh(k * 3.2) * 0.8
    return k


def clap():
    n = int(0.35 * RATE)
    t = np.arange(n) / RATE
    noise = rng.standard_normal(n)
    hits = sum(np.where(t >= d, np.exp(-(t - d) * (60 if i < 2 else 14)), 0) for i, d in enumerate([0, 0.012, 0.024]))
    return band(noise * hits, 900, 3500) * 1.4


def hat(open_):
    n = int((0.25 if open_ else 0.05) * RATE)
    t = np.arange(n) / RATE
    return highpass(rng.standard_normal(n), 7500) * np.exp(-t * (12 if open_ else 80)) * (0.5 if open_ else 0.35)


def riser(bars):
    n = at(bars)
    t = np.arange(n) / RATE
    grow = t / t[-1]
    noise = rng.standard_normal(n)
    out = np.zeros(n)
    blocks = 64
    for b in range(blocks):                      # the filter opens as it goes
        s, e = b * n // blocks, (b + 1) * n // blocks
        cut = 400 + 9000 * (b / blocks) ** 2
        out[s:e] = band(noise[max(0, s - 2000):e], cut * 0.6, min(cut * 1.6, 20000))[-(e - s):]
    tone = np.sin(2 * np.pi * np.cumsum(200 + 1400 * grow ** 2) / RATE) * 0.15
    return (out * 0.4 + tone) * grow ** 2


def impact():
    n = int(2.5 * RATE)
    t = np.arange(n) / RATE
    boom = np.sin(2 * np.pi * np.cumsum(30 + 80 * np.exp(-t * 8)) / RATE) * np.exp(-t * 2)
    crash = highpass(rng.standard_normal(n), 3000) * np.exp(-t * 2.5) * 0.25
    return boom + crash


# -- notes ------------------------------------------------------------------------------------------------------

def pluck(note, seconds, bright):
    n = int(seconds * RATE)
    t = np.arange(n) / RATE
    wave = np.sign(np.sin(2 * np.pi * hz(note) * t)) * 0.5 + saw(hz(note), t) * 0.5
    return lowpass(wave * np.exp(-t * 9), bright) * 0.5


def pad(chord, seconds):
    n = int(seconds * RATE)
    out = np.zeros((n, 2))
    for note in chord:
        out += supersaw(hz(note - 12), n, 5, 0.12)
    out *= envelope(n, 0.4, 0.5)[:, None] * 0.18
    return np.stack([lowpass(out[:, 0], 1800), lowpass(out[:, 1], 1800)], 1)


def lead(note, seconds, cut):
    n = int(seconds * RATE)
    w = supersaw(hz(note), n) + supersaw(hz(note + 12), n, 3, 0.08) * 0.35
    w *= envelope(n, 0.005, 0.04)[:, None]
    return np.stack([lowpass(w[:, 0], cut), lowpass(w[:, 1], cut)], 1) * 0.42


def sub(note, seconds):
    n = int(seconds * RATE)
    t = np.arange(n) / RATE
    wave = np.sin(2 * np.pi * hz(note - 12) * t) + 0.25 * np.tanh(3 * np.sin(2 * np.pi * hz(note) * t))
    return wave * envelope(n, 0.01, 0.03) * 0.55


# -- the song ---------------------------------------------------------------------------------------------------

drums = np.zeros(LENGTH)
bass = np.zeros(LENGTH)
synths = np.zeros((LENGTH, 2))
leads = np.zeros((LENGTH, 2))
fx = np.zeros(LENGTH)
duck = np.ones(LENGTH)               # everything but the kick gets out of its way

K_SOFT, K_HARD, CLAP = kick(False), kick(True), clap()
HAT, OPEN = hat(False), hat(True)
bar = 0
for part, bars in PARTS:
    for b in range(bars):
        i = bar + b
        chord = CHORDS[i % 4]
        last = b == bars - 1
        # pads everywhere but the drops; the arp in all of it, brighter as it goes on
        if part in ("intro", "break", "outro", "build", "build2"):
            fade = (b + 1) / bars if part == "intro" else 1 - b / bars if part == "outro" else 1.0
            put(synths, at(i), pad(chord, BAR + 0.3) * fade)
        bright = {"intro": 500 + 2500 * b / bars, "build": 1500 + 6000 * b / bars, "break": 1200, "build2": 1500 + 7000 * b / bars,
                  "drop": 5000, "drop2": 7000, "outro": 3000 * (1 - b / bars) + 400}[part]
        pattern = [0, 1, 2, 1, 2, 0, 1, 2, 0, 1, 2, 1, 2, 0, 2, 1]
        for s in range(16):
            note = chord[pattern[s]] + (12 if s % 8 >= 6 else 0)
            put(synths, at(i, s), np.repeat(pluck(note, STEP * 1.6, bright)[:, None], 2, 1) * (0.5 if part.startswith("drop") else 0.8))
        # drums
        if part in ("build", "build2"):
            for beat in range(4):
                put(drums, at(i, beat * 4), K_SOFT * 0.9)
                put(duck, at(i, beat * 4), -0.5 * np.exp(-np.arange(int(0.2 * RATE)) / RATE * 18))
            for s in range(2, 16, 4):
                put(drums, at(i, s), HAT)
            if b >= bars - 2:                    # the roll before the drop
                step = 2 if b == bars - 2 else 1
                for s in range(0, 16, step):
                    put(drums, at(i, s), CLAP * (0.3 + 0.7 * s / 16))
        if part in ("drop", "drop2"):
            for beat in range(4):
                put(drums, at(i, beat * 4), K_HARD)
                put(duck, at(i, beat * 4), -0.75 * np.exp(-np.arange(int(0.25 * RATE)) / RATE * 12))
            for beat in (1, 3):
                put(drums, at(i, beat * 4), CLAP)
            for s in range(16):
                put(drums, at(i, s), OPEN if s % 4 == 2 else HAT * (0.6 if s % 2 else 0.9))
            # the bass under every sixteenth but the kick
            for s in range(16):
                if s % 4:
                    put(bass, at(i, s), sub(BASS[i % 4], STEP * 0.9))
            # the riff over four bars
            for start, long_, note in RIFF:
                if start // 16 == i % 4:
                    put(leads, at(i, start % 16), lead(note + (12 if part == "drop2" and b >= 8 else 0), long_ * STEP, 7000 if part == "drop2" else 5000))
            if part == "drop2":
                for start, long_, note in ANSWER:
                    if start // 16 == i % 4:
                        put(leads, at(i, start % 16), lead(note, long_ * STEP, 3500) * 0.6)
        if part == "break":
            put(bass, at(i), sub(BASS[i % 4], BAR) * 0.6)
            if b >= 4:                           # the riff comes back, soft, filtered
                for start, long_, note in RIFF:
                    if start // 16 == i % 4:
                        put(leads, at(i, start % 16), lead(note, long_ * STEP, 900 + 300 * (b - 4)) * 0.6)
    if part in ("build", "build2"):
        put(fx, at(bar), riser(bars))
    if part in ("drop", "drop2", "break"):
        put(fx, at(bar), impact() * 0.8)
    bar += bars

# mixing: the kick on its own, the rest ducks under it, a little room on the synths
duck = np.clip(duck, 0.15, 1.0)
synths = reverb(synths, 2.6, 0.3) * duck[:, None]
leads = reverb(leads, 1.8, 0.22) * duck[:, None]
bass = lowpass(bass, 300) * duck
fx = reverb(np.repeat(fx[:, None], 2, 1), 3.0, 0.35)
mix = synths * 0.9 + leads + np.repeat((drums + bass)[:, None], 2, 1) + fx * 0.5
mix = highpass(mix.T, 28).T
mix = np.tanh(mix * 1.4) / np.tanh(1.4)                 # glued and loud, but not broken
mix /= np.abs(mix).max() / 0.89
tail = int(1.5 * RATE)
mix[-tail:] *= np.linspace(1, 0, tail)[:, None]
out = os.path.join(ROOT, "sounds", "soundtrack.wav")
sf.write(out, mix.astype(np.float32), RATE, subtype="PCM_16")
print("wrote", out, round(len(mix) / RATE, 1), "s")
