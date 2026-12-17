"""Synthesises what the maps sound like: humming tubes, trains, machines, fountains, rain.

  python tools/make_map_sounds.py        (needs numpy)
"""
import numpy as np
from make_sounds import SR, save

rng = np.random.default_rng(5)


def noise(seconds, low, high, slope=0.0):
    """Noise between two frequencies that can be played in a loop."""
    n = int(seconds * SR)
    f = np.fft.rfftfreq(n, 1 / SR)
    s = np.exp(2j * np.pi * rng.random(len(f)))
    s *= (f > low) * np.maximum(f, 20.0) ** slope / (1 + (f / high) ** 6)
    x = np.fft.irfft(s, n)
    return x / np.abs(x).max()


def tones(seconds, list_):
    t = np.arange(int(seconds * SR)) / SR
    return sum(a * np.sin(2 * np.pi * round(f * seconds) / seconds * t + rng.random() * 7) for f, a in list_)


def wave(seconds, per_loop, depth, phase=0.0):
    t = np.arange(int(seconds * SR)) / SR
    return 1 - depth / 2 + depth / 2 * np.sin(2 * np.pi * per_loop * t / seconds + phase)


def hits(seconds, times, make):
    x = np.zeros(int(seconds * SR))
    for at, loud in times:
        h = make() * loud
        i = (np.arange(len(h)) + int(at * SR)) % len(x)
        np.add.at(x, i, h)
    return x


def clank(length, parts, fall):
    t = np.arange(int(length * SR)) / SR
    return sum(a * np.sin(2 * np.pi * f * t + rng.random() * 7) * np.exp(-t * fall * (1 + f / 2500)) for f, a in parts) * np.minimum(t * 800, 1)


def main():
    save("buzz", tones(4, [(100, 1), (200, .7), (300, .5), (400, .35), (600, .3), (800, .2), (1200, .16), (2400, .06)]) * wave(4, 7, .2) + noise(4, 2000, 7000) * .12, .5)
    # an empty building: air in shafts, far away knocks
    d = noise(16, 30, 160, -.6) * wave(16, 2, .6) + noise(16, 200, 600, -.5) * .25 * wave(16, 3, .8, 1)
    far = lambda: np.convolve(clank(1.6, [(87, 1), (131, .7), (212, .4), (340, .2)], 3), np.exp(-np.arange(4000) / 900) * rng.normal(0, 1, 4000), "same") * .012
    save("drone", d + hits(16, [(3.1, .5), (9.4, .8), (10.2, .35)], far), .7)
    # drops falling into a puddle in a big empty room
    def plop():
        t = np.arange(int(.9 * SR)) / SR
        f = rng.uniform(900, 1700)
        x = np.sin(2 * np.pi * (f * t + 260 * t * t)) * np.exp(-t * 38)
        for echo in (.09, .17, .29):
            k = int(echo * SR)
            x[k:] += x[:-k] * .22
        return x
    save("drops", hits(8, [(k * .97 + rng.uniform(0, .3), rng.uniform(.4, 1)) for k in range(8)], plop), .6)
    save("boiler", noise(6, 40, 300, -.4) * wave(6, 12, .5) + tones(6, [(49, .4), (98, .25)]) + noise(6, 1500, 6000) * .10, .6)
    # a train that comes, brakes a little and goes: 11 s
    n = int(11 * SR)
    t = np.arange(n) / SR
    near = np.exp(-((t - 5.2) / 2.0) ** 2)
    x = noise(11, 35, 240, -.5) * (near ** .55) * 1.1 + noise(11, 400, 2600, -.3) * near * .55
    gaps = []
    for k in range(34):
        at = 1.6 + k * .24
        gaps += [(at, near[int(at * SR)]), (at + .07, near[int(at * SR)] * .8)]
    x += hits(11, gaps, lambda: clank(.12, [(95, 1), (160, .8), (410, .3), (900, .12)], 34)) * .45
    x += np.sin(2 * np.pi * (2300 + 60 * np.sin(t * 3)) * t) * near ** 3 * .035 * (1 + noise(11, 5, 40))
    save("train", x, .9)
    # presses and belts
    beat = [(k * 1.5, 1) for k in range(4)]
    m = tones(6, [(48, .25), (96, .18), (144, .1)]) + noise(6, 80, 900, -.5) * .25
    m += hits(6, beat, lambda: clank(.8, [(62, 1.4), (118, .9), (275, .5), (640, .3), (1130, .2)], 9)) * .5
    m += hits(6, [(a + .55, 1) for a, _ in beat], lambda: rng.normal(0, 1, int(.4 * SR)) * np.exp(-np.arange(int(.4 * SR)) / SR * 11) * .12)
    save("press", m, .85)
    save("belt", noise(4, 60, 700, -.4) * .5 + hits(4, [(k * .25, rng.uniform(.6, 1)) for k in range(16)], lambda: clank(.1, [(420, .5), (760, .3), (1500, .15)], 45)) * .3, .5)
    save("fountain", noise(6, 300, 5200, -.25) * wave(6, 5, .12) + noise(6, 100, 400) * .2, .5)
    save("rain", noise(8, 500, 9000, -.2) * wave(8, 3, .15) + hits(8, [(rng.uniform(0, 8), rng.uniform(.1, .5)) for _ in range(500)], lambda: clank(.03, [(rng.uniform(1500, 5000), 1)], 160)) * .16, .5)
    save("crickets", noise(6, 60, 400, -.6) * .5 + noise(6, 900, 1500) * .06, .4)
    save("steam", noise(3, 1800, 9000) * wave(3, 4, .15), .45)
    # arcade machines, and the music nobody listens to in a mall: all made up here
    def blip(f, long=.11, soft=False):
        t = np.arange(int(long * SR)) / SR
        s = np.sin(2 * np.pi * f * t)
        return (s if soft else np.sign(s) * .5) * np.minimum(1, (long - t) * 60) * np.exp(-t * (2 if soft else 6))
    x = np.zeros(int(6 * SR))
    scale = [262, 294, 330, 392, 440, 523, 587, 659, 784]
    for k in range(48):
        for who in range(2):
            if rng.random() < .62:
                b = blip(scale[int(rng.integers(0, 9))] * (1 + who)) * .5
                i = int((k * .125 + who * .03) * SR)
                x[i:i + len(b)] += b[:len(x) - i]
    save("arcade", x, .35)
    x = np.zeros(int(16 * SR) + SR * 2)
    chords = [(220, 277, 330, 415), (185, 233, 277, 349), (247, 294, 370, 440), (165, 208, 247, 294)] * 2
    for k, chord in enumerate(chords):
        for f in chord:
            b = blip(f, 2.0, True) * .22
            i = int(k * 2 * SR)
            x[i:i + len(b)] += b
        for j in range(4):
            if rng.random() < .75:
                b = blip(chord[int(rng.integers(0, 4))] * 2, .7, True) * .3
                i = int((k * 2 + j * .5) * SR)
                x[i:i + len(b)] += b
    f = np.fft.rfftfreq(len(x), 1 / SR)
    x = np.fft.irfft(np.fft.rfft(x) / (1 + (f / 1500) ** 4), len(x))[:16 * SR]
    save("mall_music", x, .5)


if __name__ == "__main__":
    main()
