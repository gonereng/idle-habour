#!/usr/bin/env python3
"""Composes and synthesises all music and sounds of the game into audio/.
Needs numpy, scipy and ffmpeg. Any file may be replaced by a recording with the same name."""
import subprocess, sys, os
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from scipy.signal import lfilter, fftconvolve, butter, sosfilt

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "audio")
NOTE = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def hz(n):
    if isinstance(n, str):
        p = NOTE[n[0]] + (1 if "#" in n else -1 if "b" in n else 0)
        n = 12 * (int(n[-1]) + 1) + p
    return 440.0 * 2 ** ((n - 69) / 12)


def t(sec):
    return np.arange(int(sec * SR)) / SR


def band(x, lo, hi, order=2):
    return sosfilt(butter(order, [lo, hi], "band", fs=SR, output="sos"), x)


def low(x, f, order=2):
    return sosfilt(butter(order, f, "low", fs=SR, output="sos"), x)


def add(mix, x, at, gain=1.0, pan=0.0):
    i = int(at * SR)
    x = x[:max(0, mix.shape[1] - i)]
    a = (pan + 1) * np.pi / 4
    mix[0, i:i + len(x)] += x * gain * np.cos(a) * 1.414
    mix[1, i:i + len(x)] += x * gain * np.sin(a) * 1.414


def room(rng, sec=1.8, bright=3500):
    n = int(sec * SR)
    ir = rng.standard_normal((2, n)) * np.exp(-np.arange(n) / SR * 6.9 / sec)
    ir = np.stack([low(c, bright) for c in ir])
    ir[:, :int(.012 * SR)] = 0
    return ir / np.sqrt((ir ** 2).sum(axis=1, keepdims=True))


def reverb(mix, ir, wet):
    return mix + wet * np.stack([fftconvolve(mix[c], ir[c])[:mix.shape[1]] for c in (0, 1)])


# ---------- instruments ----------

def pluck(rng, note, sec, bright=.5, body=True):
    """Plucked string (Karplus-Strong). Built at a whole period length, then stretched to the exact pitch."""
    f = hz(note)
    n = int(SR / f - .5)
    actual = SR / (n + .5)
    m = int(sec * SR * f / actual) + 8
    x = np.zeros(m)
    burst = low(rng.uniform(-1, 1, n * 3), 1200 + 6000 * bright)[n:2 * n]
    burst -= np.roll(burst, n // 5)          # plucked near the bridge
    x[:n] = burst - burst.mean()
    loss = .5 * 10 ** (-3 / (f * (1.6 + 220 / f * 1.6)))   # low strings ring longer
    a = np.zeros(n + 2); a[0] = 1; a[n] = -loss; a[n + 1] = -loss
    y = lfilter([1], a, x)
    y = np.interp(np.arange(int(sec * SR)) * f / actual, np.arange(m), y)
    if body:
        y = y + .5 * band(y, 90, 260) + .25 * band(y, 380, 620)
    y *= np.minimum(1, np.arange(len(y))[::-1] / (.06 * SR))
    return y / (np.abs(y).max() + 1e-9)


def recorder(rng, note, sec, soft=1.0):
    f = hz(note)
    x = t(sec + .12)
    vib = np.clip((x - .35) / .5, 0, 1) * .0035 * np.sin(2 * np.pi * 4.8 * x)
    ph = 2 * np.pi * np.cumsum(f * (1 + vib - .012 * np.exp(-x / .025))) / SR
    y = np.sin(ph) + .10 * np.sin(2 * ph) + .16 * np.sin(3 * ph) + .03 * np.sin(5 * ph)
    y += .05 * band(rng.standard_normal(len(x)), f * .9, min(f * 3.2, 9000)) * (1 + 3 * np.exp(-x / .03))
    env = np.minimum(1, x / .055) * np.clip((sec + .1 - x) / .11, 0, 1) * (.85 + .15 * np.sin(np.pi * np.clip(x / sec, 0, 1)))
    return y * env * soft


def viol(rng, note, sec):
    f = hz(note)
    x = t(sec + .25)
    vib = np.clip((x - .4) / .6, 0, 1) * .004 * np.sin(2 * np.pi * 5.1 * x + rng.uniform(0, 6))
    ph = 2 * np.pi * np.cumsum(f * (1 + vib)) / SR
    y = sum(np.sin(k * ph + rng.uniform(0, 6)) / k ** 1.25 for k in range(1, 14) if k * f < 9000)
    y = low(y, 1900) + .35 * band(y, 350, 700)
    return y * np.minimum(1, x / .16) ** 1.5 * np.clip((sec + .22 - x) / .28, 0, 1) * .5


def pad(rng, notes, sec):
    x = t(sec + .9)
    y = 0
    for n in notes:
        for d in (-.0022, .0019):
            ph = 2 * np.pi * hz(n) * (1 + d) * x + rng.uniform(0, 6)
            y = y + sum(np.sin(k * ph) / k ** 1.8 for k in range(1, 7))
    return low(y, 1100) / len(notes) * np.minimum(1, x / .9) * np.clip((sec + .85 - x) / .9, 0, 1) * .3


def bell(note, sec, parts=((1, 1, 1), (2.0, .5, .7), (2.76, .35, .5), (5.4, .18, .25))):
    x = t(sec)
    y = sum(g * np.sin(2 * np.pi * hz(note) * r * x) * np.exp(-x * 5 / (sec * d)) for r, g, d in parts)
    return y * np.minimum(1, x / .002)


def drum(rng, sec=.35, f=95):
    x = t(sec)
    y = np.sin(2 * np.pi * (f * x + 14 * (1 - np.exp(-x / .03)) * .1)) * np.exp(-x / .09)
    return y + .12 * band(rng.standard_normal(len(x)), 300, 1500) * np.exp(-x / .02)


def knock(rng, f, sec=.16, hard=1.0):
    x = t(sec)
    y = np.sin(2 * np.pi * f * x) * np.exp(-x / .03) + .5 * np.sin(2 * np.pi * f * 2.4 * x) * np.exp(-x / .015)
    return y + hard * .5 * band(rng.standard_normal(len(x)), 800, 4000) * np.exp(-x / .008)


# ---------- music ----------

CH = {"G": ["G2", "D3", "G3", "B3", "D4"], "D/F#": ["F#2", "D3", "A3", "D4", "F#4"], "D": ["D3", "A3", "D4", "F#4", "A4"],
      "Em": ["E2", "B2", "G3", "B3", "E4"], "C": ["C3", "G3", "C4", "E4", "G4"], "Bm": ["B2", "F#3", "B3", "D4", "F#4"],
      "Am": ["A2", "E3", "A3", "C4", "E4"], "Dm": ["D2", "A2", "D3", "F3", "A3"], "F": ["F2", "C3", "F3", "A3", "C4"],
      "G/B": ["B2", "D3", "G3", "B3", "D4"], "C2": ["C3", "E3", "G3", "C4", "E4"], "Am2": ["A2", "E3", "A3", "C4", "E4"]}


def melody(s):
    """'D5:2 B4:1 -:3' -> [(note, beats)]"""
    return [(n if n != "-" else None, float(b)) for n, b in (q.split(":") for q in s.split())]


def play(mix, mel, at, beat, make, gain, pan, swing=0.0, rng=None):
    for n, b in mel:
        if n:
            add(mix, make(n, b * beat), at + (rng.uniform(0, swing) if rng else 0), gain * (rng.uniform(.88, 1) if rng else 1), pan)
        at += b * beat


def music_morning():
    """Waltz in G: lute and recorder."""
    rng = np.random.default_rng(3)
    beat = 60 / 84
    bar = 3 * beat
    A = "G D/F# Em C G D C D G D/F# Em C G D G G".split()
    B = "Em Bm C G Am Em C D Em Bm C G Am D G G".split()
    ma = melody("D5:2 B4:1 A4:2 D5:1 G4:1 B4:1 E5:1 E5:2 D5:1 B4:2 G4:1 A4:3 C5:1 B4:1 A4:1 A4:2 D5:1 "
                "D5:2 B4:1 A4:2 F#4:1 G4:1 B4:1 E5:1 G5:2 E5:1 D5:2 B4:1 A4:1 B4:1 A4:1 G4:3 -:3")
    mb = melody("E5:2 F#5:1 F#5:1 D5:2 E5:2 C5:1 D5:3 C5:1 D5:1 E5:1 B4:2 G4:1 C5:1 B4:1 A4:1 A4:3 "
                "E5:2 G5:1 F#5:2 D5:1 E5:1 F#5:1 G5:1 D5:3 C5:1 B4:1 A4:1 A4:1 F#4:2 G4:3 -:3")
    assert sum(b for _, b in ma) == sum(b for _, b in mb) == 48
    form = [("i", ["G", "C", "G", "D"]), ("lute", A), ("rec", A), ("recb", B), ("both", A), ("o", ["C", "D", "G", "G"])]
    bars = sum(len(c) for _, c in form)
    mix = np.zeros((2, int((bars * bar + 5) * SR)))
    lute = lambda n, s: pluck(rng, n, min(s * 1.9, 4), .55)
    at = 0.3
    for part, chords in form:
        for i, ch in enumerate(chords):
            v = CH[ch]
            b0 = at + i * bar
            last = part == "o" and i == len(chords) - 1
            order = [0, 2, 3, 4, 3, 2] if i % 2 == 0 else [0, 3, 2, 4, 2, 3]
            if last:
                for k, n in enumerate(v):
                    add(mix, pluck(rng, n, 4.5, .4), b0 + k * .07, .26, -.2)
                continue
            for k, q in enumerate(order):
                add(mix, pluck(rng, v[q], 2.6, .32), b0 + k * beat / 2 + rng.uniform(0, .012), (.34 if k == 0 else .19) * rng.uniform(.85, 1), -.28)
            if part in ("rec", "recb", "both"):
                add(mix, drum(rng), b0, .16, .1)
                add(mix, drum(rng, .2, 150), b0 + 2 * beat, .06, .1)
        if part == "lute":
            play(mix, ma, at, beat, lute, .42, .2, .012, rng)
        if part in ("rec", "both"):
            play(mix, ma, at, beat, lambda n, s: recorder(rng, n, s), .17, .22, .01, rng)
        if part == "recb":
            play(mix, mb, at, beat, lambda n, s: recorder(rng, n, s), .17, .22, .01, rng)
        if part == "both":   # lute answers a sixth or third below
            low3 = [(n, b) for n, b in melody("B4:2 G4:1 F#4:2 A4:1 E4:1 G4:1 B4:1 C5:2 B4:1 G4:2 D4:1 F#4:3 E4:1 G4:1 F#4:1 F#4:2 A4:1 "
                                               "B4:2 G4:1 F#4:2 D4:1 E4:1 G4:1 B4:1 E5:2 C5:1 B4:2 G4:1 F#4:1 G4:1 F#4:1 D4:3 -:3")]
            play(mix, low3, at, beat, lute, .24, -.05, .012, rng)
        at += len(chords) * bar
    return finish(reverb(mix, room(rng, 1.7), .30), -19)


def music_evening():
    """Slow piece in D dorian: harp, viol and quiet strings."""
    rng = np.random.default_rng(8)
    beat = 60 / 66
    bar = 4 * beat
    A = "Dm C2 G/B Dm F C2 G/B Dm".split()
    B = "F C2 Dm Am2 F G/B Dm Dm".split()
    ma = melody("D4:3 E4:1 E4:2 G4:2 D4:2 B3:2 D4:4 F4:2 A4:2 G4:3 E4:1 D4:2 E4:1 G4:1 D4:4")
    mb = melody("A4:2 C5:2 G4:3 E4:1 F4:2 D4:2 E4:4 F4:1 G4:1 A4:2 B4:2 G4:2 A4:4 D4:4")
    up = lambda m: [(n[:-1] + str(int(n[-1]) + 1) if n else None, b) for n, b in m]
    assert sum(b for _, b in ma) == sum(b for _, b in mb) == 32
    form = [("i", ["Dm", "C2", "G/B", "Dm"]), ("viol", A), ("violb", B), ("harp", A), ("recb", B), ("viol", A), ("o", ["F", "Dm"])]
    bars = sum(len(c) for _, c in form)
    mix = np.zeros((2, int((bars * bar + 5) * SR)))
    at = 0.3
    for part, chords in form:
        for i, ch in enumerate(chords):
            v = CH[ch]
            b0 = at + i * bar
            add(mix, pad(rng, v[1:4], bar), b0, .16, 0)
            for k, q in enumerate([0, 1, 2, 3, 4, 3, 2, 1]):
                if part == "o" and i == len(chords) - 1 and k > 4:
                    break
                add(mix, pluck(rng, v[q], 3.4, .22, False), b0 + k * beat / 2 + rng.uniform(0, .015), (.27 if k == 0 else .16) * rng.uniform(.82, 1), .25)
        if part == "viol":
            play(mix, ma, at, beat, lambda n, s: viol(rng, n, s), .20, -.25)
        if part == "violb":
            play(mix, mb, at, beat, lambda n, s: viol(rng, n, s), .20, -.25)
        if part == "harp":
            play(mix, up(ma), at, beat, lambda n, s: pluck(rng, n, min(4, s * 2), .4, False), .34, .1, .01, rng)
        if part == "recb":
            play(mix, mb, at, beat, lambda n, s: recorder(rng, n, s), .15, -.15)
            play(mix, melody("F3:4 E3:4 D3:4 C3:4 F3:4 G3:4 F3:4 D3:4"), at, beat, lambda n, s: viol(rng, n, s), .11, -.3)
        at += len(chords) * bar
    return finish(reverb(mix, room(rng, 2.6, 2800), .42), -19)


def finish(mix, db):
    """Same loudness for every track, soft limit, clean ends."""
    mix = mix - mix.mean(axis=1, keepdims=True)
    mix *= 10 ** (db / 20) / np.sqrt((mix ** 2).mean())
    mix = np.tanh(mix * 1.05) / 1.05
    n = int(2.5 * SR)
    mix[:, -n:] *= np.linspace(1, 0, n) ** 1.5
    return mix


# ---------- ambience: periodic noise, so the loops have no seam ----------

def loop_noise(rng, sec, lo, hi, slope):
    n = int(sec * SR)
    f = np.fft.rfftfreq(n, 1 / SR)
    g = np.where((f > lo) & (f < hi), 1 / np.maximum(f, 1) ** slope, 0)
    g *= np.clip((hi - f) / (hi * .4), 0, 1)
    y = np.fft.irfft(g * np.exp(2j * np.pi * rng.uniform(0, 1, len(f))), n)
    return y / y.std()


def wrap(mix, x, at, gain, pan):
    n = mix.shape[1]
    i = (int(at * SR) + np.arange(len(x))) % n
    a = (pan + 1) * np.pi / 4
    mix[0, i] += x * gain * np.cos(a)
    mix[1, i] += x * gain * np.sin(a)


def loop_reverb(mix, ir, wet):
    n = mix.shape[1]
    return mix + wet * np.stack([np.fft.irfft(np.fft.rfft(mix[c]) * np.fft.rfft(ir[c], n), n) for c in (0, 1)])


def gull(rng):
    out = []
    for i in range(rng.integers(2, 5)):
        d = rng.uniform(.22, .38)
        x = t(d)
        u = x / d
        f = (1150 + 500 * np.sin(np.pi * u ** .6)) * rng.uniform(.95, 1.05)
        ph = 2 * np.pi * np.cumsum(f) / SR
        out += [(np.sin(ph) + .5 * np.sin(2 * ph) + .25 * np.sin(3 * ph)) * np.sin(np.pi * u) ** .8, np.zeros(int(rng.uniform(.05, .16) * SR))]
    return low(np.concatenate(out), 3200)


def bird(rng):
    kind = rng.integers(0, 3)
    out = []
    base = rng.uniform(2300, 3600)
    for i in range(rng.integers(3, 7)):
        d = [.09, .16, .05][kind]
        x = t(d)
        u = x / d
        f = base * [1 + .25 * u, 1.2 - .3 * u + .05 * np.sin(2 * np.pi * 28 * x), 1 + .12 * (i % 2)][kind]
        out += [np.sin(2 * np.pi * np.cumsum(f * np.ones(len(x))) / SR) * np.sin(np.pi * u) ** 1.2, np.zeros(int([.07, .11, .04][kind] * SR))]
    return np.concatenate(out)


def amb_sea():
    rng = np.random.default_rng(21)
    sec = 32
    n = int(sec * SR)
    x = np.arange(n) / SR
    mix = np.zeros((2, n))
    for c in (0, 1):
        mix[c] += .25 * loop_noise(rng, sec, 40, 500, .9)
    for k, (cycles, ph, pan) in enumerate([(5, 0, -.5), (4, 2, .5), (7, 4, 0)]):   # waves of different length
        s = np.sin(2 * np.pi * cycles * x / sec + ph)
        env = np.clip(.5 + .5 * s, 0, 1) ** 3
        w = loop_noise(rng, sec, 250, 4200, .75) * env
        a = (pan + 1) * np.pi / 4
        mix += np.stack([w * np.cos(a), w * np.sin(a)]) * .55
    for i in range(14):   # lapping at the pier
        d = t(rng.uniform(.25, .5))
        lap = band(rng.standard_normal(len(d)), 250, 1100) * np.sin(np.pi * d / d[-1]) ** 2
        wrap(mix, lap / lap.std(), rng.uniform(0, sec), .16, rng.uniform(-.6, .6))
    gulls = np.zeros((2, n))
    for at in (4.0, 15.5, 24.8):
        wrap(gulls, gull(rng), at, .30, rng.uniform(-.8, .8))
    mix += loop_reverb(gulls, room(rng, 2.2, 2500), 1.0) * .8
    return level(mix, -27)


def amb_forest():
    rng = np.random.default_rng(34)
    sec = 36
    n = int(sec * SR)
    x = np.arange(n) / SR
    mix = np.zeros((2, n))
    for c in (0, 1):
        gust = .6 + .4 * np.sin(2 * np.pi * 3 * x / sec + c) * np.sin(2 * np.pi * 2 * x / sec)
        mix[c] += .6 * loop_noise(rng, sec, 150, 2600, .8) * gust
    birds = np.zeros((2, n))
    for i in range(13):
        wrap(birds, bird(rng), i * sec / 13 + rng.uniform(0, 1.8), rng.uniform(.12, .42), rng.uniform(-.9, .9))
    mix += loop_reverb(birds, room(rng, 1.6, 5000), .8)
    return level(mix, -29)


def level(mix, db):
    return np.tanh(mix * 10 ** (db / 20) / np.sqrt((mix ** 2).mean()))


# ---------- short sounds ----------

def coins(rng, n, spread):
    out = np.zeros(int((spread + .6) * SR))
    for i in range(n):
        f = rng.uniform(2600, 4300)
        x = t(rng.uniform(.18, .4))
        y = sum(g * np.sin(2 * np.pi * f * r * x + rng.uniform(0, 6)) for r, g in ((1, 1), (1.52, .6), (2.33, .3))) * np.exp(-x / rng.uniform(.03, .07))
        a = int(spread * (i / max(1, n)) * SR + rng.uniform(0, .02) * SR)
        out[a:a + len(y)] += y[:len(out) - a] * rng.uniform(.5, 1)
    return out


def seq(items, sec):
    mix = np.zeros((2, int(sec * SR)))
    for x, at, g, pan in items:
        add(mix, x, at, g, pan)
    return mix


def effects():
    r = np.random.default_rng(55)
    p = lambda n, s=1.4, b=.6: pluck(r, n, s, b)
    slosh = lambda sec: (lambda x: band(r.standard_normal(len(x)), 300, 1600) * np.sin(np.pi * x / x[-1]) ** 2)(t(sec))
    fx = {
        "tap": (seq([(knock(r, 620, .08, .5), 0, .5, 0)], .12), 0),
        "no": (seq([(knock(r, 210, .14, .3), 0, .7, 0), (knock(r, 175, .16, .3), .1, .7, 0)], .32), 0),
        "buy": (seq([(knock(r, 420), 0, .5, 0), (p("D5", .7), .03, .5, -.1), (p("G5", .9), .10, .5, .1)], 1.0), .15),
        "double": (seq([(p(n, 1.3), i * .08, .5, i * .15 - .3) for i, n in enumerate(["G4", "B4", "D5", "G5", "B5"])] + [(bell("G6", 1.4), .36, .12, 0)], 1.9), .25),
        "build": (seq([(knock(r, f, .2), a, .8, q) for f, a, q in ((300, 0, -.2), (330, .19, .2), (290, .38, -.1), (380, .60, .1))]
                      + [(p("G4", 1.4), .78, .45, -.2), (p("D5", 1.4), .84, .45, 0), (p("G5", 1.6), .90, .5, .2)], 2.4), .2),
        "coins": (seq([(coins(r, 9, .32), 0, .32, 0)], 1.0), .12),
        "ship_in": (seq([(bell("E5", 1.7), 0, .4, -.1), (bell("E5", 1.9), .42, .32, .1), (slosh(1.6), .2, .15, 0)], 2.4), .35),
        "ship_out": (seq([(coins(r, 12, .45), .1, .26, .1), (p("D5"), 0, .4, -.2), (p("G5"), .1, .4, 0), (p("B5"), .2, .4, .2), (slosh(1.4), .3, .2, 0)], 2.0), .22),
        "book": (seq([(band(r.standard_normal(int(.16 * SR)), 1500, 6000) * np.hanning(int(.16 * SR)), 0, .5, -.1),
                      (band(r.standard_normal(int(.2 * SR)), 1200, 5000) * np.hanning(int(.2 * SR)), .14, .45, .1), (knock(r, 190, .12, .3), .34, .5, 0)], .55), .08),
        "research": (seq([(bell(n, 1.8), i * .13, .24, i * .2 - .3) for i, n in enumerate(["D5", "F#5", "A5", "D6"])] + [(p("D4", 2.2, .4), 0, .4, 0), (p("A4", 2.0, .4), .13, .35, 0)], 2.7), .35),
        "chest": (seq([(low(np.sin(2 * np.pi * np.cumsum(260 + 130 * np.sin(np.linspace(0, 3, int(.45 * SR)))) / SR) * (r.random(int(.45 * SR)) * .5 + .5), 1500) * np.hanning(int(.45 * SR)), 0, .16, 0),
                       (knock(r, 160, .2), .42, .6, 0), (coins(r, 7, .3), .5, .2, 0)]
                      + [(bell(n, 1.3), .55 + i * .07, .16, i * .2 - .4) for i, n in enumerate(["G5", "B5", "D6", "G6", "B6"])], 2.4), .3),
        "stage": (seq([(recorder(r, n, d), a, .22, -.2) for n, a, d in (("G4", 0, .28), ("G4", .32, .14), ("B4", .48, .28), ("D5", .8, .28), ("G5", 1.12, 1.1))]
                      + [(recorder(r, n, d), a, .15, .25) for n, a, d in (("D4", 0, .28), ("D4", .32, .14), ("G4", .48, .28), ("B4", .8, .28), ("D5", 1.12, 1.1))]
                      + [(drum(r), a, .5, 0) for a in (0, .48, .8, 1.12)] + [(p(n, 2.2), 1.12 + i * .03, .35, 0) for i, n in enumerate(["G3", "D4", "G4", "B4"])]
                      + [(bell("C5", 2.2), 1.15, .1, .3)], 3.4), .35),
    }
    peak = {"tap": .22, "no": .3, "buy": .42, "coins": .38, "book": .35, "ship_in": .4, "ship_out": .5}
    for name, (mix, wet) in fx.items():
        if wet:
            mix = reverb(mix, room(r, 1.1, 5000), wet)
        n = min(mix.shape[1], int(.08 * SR))
        mix[:, -n:] *= np.linspace(1, 0, n)
        write(name, mix / np.abs(mix).max() * peak.get(name, .6))


def write(name, mix):
    assert np.isfinite(mix).all() and np.abs(mix).max() <= 1.0, name
    raw = (np.clip(mix, -1, 1).T * 32767).astype("<i2").tobytes()
    music = name.startswith("music")
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "s16le", "-ar", str(SR), "-ac", "2", "-i", "-", "-c:a", "libvorbis",
                    "-q:a", "4" if music else "3", os.path.join(OUT, name + ".ogg")], input=raw, check=True)
    rms = 20 * np.log10(np.sqrt((mix ** 2).mean()) + 1e-9)
    print(f"{name:14} {mix.shape[1] / SR:6.1f} s  peak {np.abs(mix).max():.2f}  rms {rms:6.1f} dB", flush=True)


def job(name):
    if name == "effects":
        effects()
    else:
        write(name, globals()[name]())


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    with ProcessPoolExecutor(4) as ex:
        list(ex.map(job, sys.argv[1:] or ["music_morning", "music_evening", "amb_sea", "amb_forest", "effects"]))
