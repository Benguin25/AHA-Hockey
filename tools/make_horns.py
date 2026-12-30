"""Makes the goal horn of every team into assets/audio/horns, from maths alone.

    python tools/make_horns.py [team ...]     (needs numpy, scipy and ffmpeg)

Each one is its own instrument with its own rhythm, after the joke in the team's name.
Nothing is sampled, and none of them follows a real team's horn or song. At the end all are
set to the same loudness, as people hear it (ITU-R BS.1770), and every pair is compared.
"""
import pathlib
import subprocess
import sys

import numpy as np
from scipy.signal import butter, fftconvolve, lfilter, sosfilt

RATE = 44100
OUT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "audio" / "horns"
LOUD = -10.0      # LUFS
PEAK = 0.93
rng = np.random.default_rng(1)


# ---- the workshop ----

def t(s):
    return np.arange(int(s * RATE)) / RATE


def line(s, *points):
    """A curve through (time, value) points."""
    return np.interp(t(s), [p[0] for p in points], [p[1] for p in points])


def phase(f):
    return np.cumsum(f) / RATE


def flat(s, f):
    return np.full(int(s * RATE), float(f))


def env(s, up=0.02, down=0.08):
    x = t(s)
    return np.clip(x / up, 0, 1) * np.clip((s - x) / down, 0, 1)


def die(s, half):
    return 0.5 ** (t(s) / half)


def tone(f, weights):
    """Harmonics 1, 2, 3 ... of a moving pitch, leaving out what is too high to hear."""
    p = phase(f)
    return sum(w * np.sin(2 * np.pi * k * p) * (f * k < 16000) for k, w in enumerate(weights, 1) if w)


def saw(f, n=22, tilt=1.0):
    return tone(f, [k ** -tilt for k in range(1, n + 1)])


def odd(f, n=21, tilt=1.0):
    return tone(f, [k ** -tilt if k % 2 else 0 for k in range(1, n + 1)])


def band(x, low, high, order=2):
    return sosfilt(butter(order, [low, high], "band", fs=RATE, output="sos"), x)


def below(x, f, order=2):
    return sosfilt(butter(order, f, "low", fs=RATE, output="sos"), x)


def above(x, f, order=2):
    return sosfilt(butter(order, f, "high", fs=RATE, output="sos"), x)


def hiss(s, low=300, high=8000):
    return band(rng.standard_normal(int(s * RATE)), low, high) * 1.5


def one(x):
    return x / (np.abs(x).max() + 1e-9)


def hot(x, drive):
    return np.tanh(one(x) * drive) / np.tanh(drive)


def lay(length, *parts):
    """Sounds at their times: (when, sound, loudness)."""
    out = np.zeros(int(length * RATE))
    for when, sound, loud in parts:
        a = int(when * RATE)
        n = min(len(sound), len(out) - a)
        out[a:a + n] += sound[:n] * loud
    return out


def struck(s, parts):
    x = t(s)
    return sum(a * np.sin(2 * np.pi * f * x) * 0.5 ** (x / h) for f, a, h in parts)


def shake(s, f, rate, deep, late=0.0):
    x = t(s)
    return f * (1 + deep * np.sin(2 * np.pi * rate * x) * np.clip((x - late) / 0.3, 0, 1))


def brass(s, f, bright=1.0, up=0.05, down=0.10):
    """Blown metal: brighter the harder it is blown."""
    f = f if np.ndim(f) else shake(s, f, 5.2, 0.006, 0.35)
    f = f * (1 - 0.05 * np.exp(-t(len(f) / RATE + 0.001)[:len(f)] / 0.03))
    e = env(len(f) / RATE, up, down)[:len(f)]
    p = phase(f)
    out = np.zeros(len(f))
    for k in range(1, 20):
        if f.max() * k < 15000:
            out += np.sin(2 * np.pi * k * p) * k ** -0.75 * e ** (1 + k * 0.16 / bright)
    return one(out)


def formant(x, spots):
    return sum(a * band(x, c - w, c + w, 1) for c, w, a in spots)


def room(x, wet=0.35, long=0.35, low=200, high=4500):
    """Two ears in a big building."""
    ears = []
    for _ in range(2):
        s = long * 5
        tail = band(rng.standard_normal(int(s * RATE)), low, high) * die(s, long)
        tail[:int(0.012 * RATE)] = 0
        tail /= np.sqrt((tail ** 2).sum())
        ears.append(np.concatenate([x, np.zeros(len(tail) - 1)]) + wet * fftconvolve(x, tail))
    return np.stack(ears, axis=1)


# ---- the horns ----

def avalunch():
    # A dinner triangle, an alphorn calling, and the mountain coming down.
    ding = lay(1.1, *[(0.085 * i, struck(0.7, [(2150, 1, .14), (3490, .7, .10), (5120, .5, .06), (7040, .3, .03)]), 0.6 + 0.04 * i) for i in range(12)])
    call = np.concatenate([flat(0.5, 174.6), flat(0.5, 261.6), flat(1.7, 233.1)])
    alp = below(brass(2.7, call, 0.6), 1500)
    fall = below(hiss(4.0, 25, 600), 190) * line(4.0, (0, 0), (1.6, .25), (3.0, 1), (4.0, 0)) * (1 + 0.6 * np.sin(2 * np.pi * 9 * t(4.0)) * rng.random())
    return lay(4.6, (0, one(ding), 0.55), (0.9, alp, 1.0), (0.5, one(fall), 0.9)), 0.5, 0.6


def backhoes():
    # A digger backing up, then its diesel horn, two notes that do not fit.
    beep = odd(flat(0.22, 1180), 7) * env(0.22, .005, .01)
    honk = lambda s: hot(saw(flat(s, 311)) + saw(flat(s, 370)), 4) * env(s, .015, .05)
    engine = hot(below(saw(shake(4.0, 38, 0.4, .1)) + 0.8 * hiss(4.0, 40, 300), 260), 3)
    return lay(4.2, *[(0.40 * i, one(beep), 0.6) for i in range(3)], (1.25, honk(0.42), 1), (1.80, honk(0.42), 1), (2.35, honk(1.5), 1), (0, engine * env(4, .3, .5), 0.4)), 0.3, 0.3


def boilers():
    # A kettle coming to the boil until it screams, then three toots of the steam whistle.
    f = line(2.4, (0, 700), (1.3, 1900), (1.8, 2350), (2.4, 2400)) * (1 + 0.008 * np.sin(2 * np.pi * 23 * t(2.4)))
    kettle = (tone(f, [1, .35, .18]) + 0.7 * hiss(2.4, 1800, 7000)) * line(2.4, (0, 0), (.4, .25), (1.7, 1), (2.35, 1), (2.4, 0))
    def toot(s):
        return (sum(tone(flat(s, h), [1, .25, .3, .1]) for h in (587, 740, 880)) + 1.1 * hiss(s, 500, 5000)) * env(s, .04, .09)
    return lay(4.6, (0, one(kettle), 0.7), (2.5, one(toot(.3)), 1), (2.9, one(toot(.3)), 1), (3.3, one(toot(1.1)), 1)), 0.4, 0.4


def boos():
    # Three ghosts: whooo-OOO-ooo, sliding past each other.
    out = np.zeros(int(4.2 * RATE))
    for i, (low, high, late) in enumerate(((220, 440, 0), (277, 523, .35), (185, 349, .7))):
        f = line(3.4, (0, low), (1.1, high), (1.9, high * .94), (3.4, low * .8)) * (1 + 0.03 * np.sin(2 * np.pi * 6.3 * t(3.4) + i))
        v = formant(saw(f, 18, 0.8) + 0.25 * hiss(3.4, 200, 3000), [(350, 90, 1), (820, 110, .7), (2300, 200, .12)])
        out += lay(4.2, (late, one(v) * line(3.4, (0, 0), (.7, 1), (2.6, .8), (3.4, 0)), 1))
    return out, 0.9, 0.9


def bottlecaps():
    # Pop, pop, pop, fizz, and a row of bottles blown like a pipe organ.
    pop = lambda f: tone(line(.09, (0, f), (.09, f * 2.4)), [1, .3]) * die(.09, .018)
    fizz = above(hiss(1.6, 3000, 14000), 4000) * line(1.6, (0, 0), (.02, 1), (1.6, 0))
    def blow(s, f):
        return tone(flat(s, f) * (1 + .004 * rng.standard_normal()), [1, .06, .12]) * env(s, .07, .12) + 0.35 * band(hiss(s, 100, 6000), f * .9, f * 1.2) * env(s, .02, .1) * 3
    tune = [(1.1, .32, 392), (1.42, .32, 523), (1.74, .32, 659), (2.06, .32, 523), (2.38, 1.6, 784), (2.38, 1.6, 523), (2.38, 1.6, 330), (2.38, 1.6, 196)]
    return lay(4.3, (0, one(pop(420)), 1), (.22, one(pop(520)), 1), (.44, one(pop(700)), 1), (.47, fizz, .22), *[(a, one(blow(s, f)), .65) for a, s, f in tune]), 0.45, 0.4


def breadators():
    # The toaster ticks, dings, and something with teeth jumps out.
    tick = band(rng.standard_normal(int(.02 * RATE)), 1500, 5000) * die(.02, .003)
    ding = struck(1.2, [(1568, 1, .3), (4210, .5, .12), (6300, .2, .05)])
    f = line(2.3, (0, 90), (.25, 165), (1.1, 140), (2.3, 60)) * (1 + .12 * np.sin(2 * np.pi * 31 * t(2.3)))
    growl = formant(hot(saw(f, 30, .7) + .8 * hiss(2.3, 80, 4000), 5), [(520, 180, 1), (1150, 250, .8), (2700, 500, .5)]) * env(2.3, .05, .7)
    clunk = struck(.25, [(140, 1, .03), (310, .6, .02)])
    return lay(3.8, *[(i * .17, one(tick), .55) for i in range(5)], (.88, one(clunk), 1), (.92, one(ding), .75), (1.25, hot(growl, 2), 1)), 0.4, 0.4


def brewins():
    # An oompah band that has had a few: tuba on the beat, the rest behind it.
    parts = []
    for i, root in enumerate((58.3, 43.7, 58.3)):
        parts.append((i * .62, below(brass(.28, root * 2, .7), 900), 1))
        parts += [(i * .62 + .31, brass(.2, f, .9), .33) for f in (233, 293.7, 349)]
    parts += [(1.9, brass(1.9, f, 1, .05, .3), g) for f, g in ((58.3 * 2, .9), (233, .45), (293.7, .45), (349, .4), (466, .35))]
    drum = tone(line(.3, (0, 120), (.3, 50)), [1]) * die(.3, .06)
    clash = above(hiss(1.0, 2500, 13000), 3000) * die(1.0, .15)
    parts += [(i * .62, drum, .8) for i in range(3)] + [(1.9, drum, 1), (1.9, clash, .25)]
    return lay(4.0, *parts), 0.3, 0.35


def candycanes():
    # Sleigh bells under a tin toy trumpet.
    jingle = lambda: sum(struck(.16, [(f * rng.uniform(.97, 1.03), 1, .03)]) for f in (4200, 5300, 6400, 7700, 9000))
    bells = [(i * .125, one(jingle()), .42 if i % 2 == 0 else .24) for i in range(30)]
    def toy(s, f):
        return hot(formant(odd(shake(s, f, 7, .012, .2), 15, .5), [(1400, 500, 1), (2900, 500, .7)]), 2) * env(s, .01, .04)
    tune = [(.25, .11, 784), (.375, .11, 784), (.5, .23, 1047), (.75, .23, 784), (1.0, .23, 1047), (1.25, 1.2, 1319), (2.5, .11, 1047), (2.625, .11, 1175), (2.75, 1.0, 1568)]
    return lay(4.0, *bells, *[(a, toy(s, f), .75) for a, s, f in tune]), 0.4, 0.4


def canoedians():
    # A birch horn calling a moose, and the moose saying yes. Paddles in between.
    def moose(s, a, b):
        f = line(s, (0, a), (s * .3, b), (s * .75, b * .93), (s, a * .7)) * (1 + .02 * rng.standard_normal(int(s * RATE)).cumsum() / 60)
        return hot(formant(saw(f, 26, .6), [(430, 120, 1), (980, 160, .9), (1900, 300, .3)]), 3) * env(s, .09, .3)
    splash = hiss(.4, 500, 5000) * line(.4, (0, 0), (.06, 1), (.4, 0))
    return lay(4.3, (0, moose(1.5, 190, 270), .9), (1.5, splash, .35), (1.75, splash, .3), (2.0, moose(2.0, 105, 150), 1)), 0.7, 0.7


def cinnators():
    # War horns of a legion, low and in step with the drums. Marching feet.
    hit = lay(.5, (0, tone(line(.5, (0, 95), (.5, 48)), [1, .4]) * die(.5, .09), 1), (0, hiss(.5, 100, 900) * die(.5, .03), .5))
    beat = [(a, one(hit), 1) for a in (0, .25, .5, 1.0, 1.25, 1.5, 2.0)]
    def horns(s, *notes):
        return sum(brass(s, n * d, .75, .07, .15) for n in notes for d in (.995, 1.004))
    return lay(4.2, *beat, (0, one(horns(.45, 146.8, 220)), .65), (.5, one(horns(.45, 146.8, 220)), .65), (1.0, one(horns(.9, 174.6, 261.6)), .7), (2.0, one(horns(2.0, 146.8, 220, 293.7, 73.4)), 1)), 0.55, 0.6


def coconuts():
    # Two halves of a coconut galloping, then a conch shell off the beach.
    def clop(f):
        return struck(.12, [(f, 1, .012), (f * 1.72, .6, .008), (f * 2.6, .3, .005)])
    trot = [(i * .11 + (.03 if i % 3 == 1 else 0), one(clop(900 if i % 3 else 640)), .9) for i in range(10)]
    def conch(s, f):
        f = line(s, (0, f * .82), (.18, f), (s - .2, f), (s, f * .9)) * (1 + .006 * np.sin(2 * np.pi * 4.5 * t(s)))
        return one(tone(f, [1, .75, .4, .22, .12, .06]) + .12 * hiss(s, 300, 2500)) * env(s, .13, .2)
    return lay(4.4, *trot, (1.15, conch(.8, 311), .9), (2.0, conch(2.2, 415), 1)), 0.6, 0.55


def evileggs():
    # Bacon fat, and the organ from under the opera house.
    fry = above(rng.standard_normal(int(4 * RATE)), 2500) * (.25 + (rng.random(int(4 * RATE)) > .9994).astype(float) * 6)
    fry = one(np.convolve(fry, np.exp(-np.arange(60) / 14), "same"))
    def organ(s, *notes):
        return hot(sum(tone(flat(s, n), [1, .8, .5, .7, .15, .3, 0, .5]) for n in notes), 1.6) * env(s, .012, .05)
    runs = [(.15 * i, organ(.14, f), .6) for i, f in enumerate((880, 740, 622, 523, 440, 370, 311, 262))]
    return lay(4.2, (0, fry, .28), *runs, (1.25, organ(.32, 110, 131, 156, 185, 220), .9), (1.65, organ(2.2, 55, 110, 131, 156, 185, 220, 311, 440), 1)), 0.6, 0.7


def eyelanders():
    # The ferry in fog: two long, very low blasts, water, and one gull.
    def fog(s):
        x = hot(saw(flat(s, 73.4), 30, .8) + saw(flat(s, 74.0), 30, .8) + .7 * saw(flat(s, 110.3), 20, .9), 2.5)
        return below(x, 1100) * env(s, .12, .15)
    def gull(s):
        f = line(s, (0, 1300), (.08, 2100), (s, 1250))
        return tone(f, [1, .7, .5, .3]) * env(s, .02, .08) * (1 + .5 * np.sin(2 * np.pi * 45 * t(s)))
    sea = below(hiss(4.8, 80, 2500), 900) * (.5 + .5 * np.sin(2 * np.pi * .4 * t(4.8) - 1))
    return lay(4.8, (0, one(sea), .22), (.05, fog(1.3), 1), (1.6, fog(2.3), 1), *[(1.35 + .16 * i, one(gull(.15)), .2) for i in range(2)]), 0.6, 0.8


def flans():
    # Whoomp goes the flame, and the pudding wobbles.
    flame = hiss(1.0, 60, 2600) * line(1.0, (0, 0), (.09, 1), (.35, .45), (1.0, 0))
    def wobble(s, f, rate):
        x = t(s)
        cut = .5 + .5 * np.sin(2 * np.pi * rate * x - 1.5)
        s1 = saw(f * (1 + .05 * np.sin(2 * np.pi * rate * x)) * np.ones(len(x)), 28, .7)
        dull, open_ = below(s1, 260), band(s1, 300, 2600)
        return hot(dull + open_ * cut * 2.2, 3) * env(s, .01, .06)
    return lay(4.0, (0, one(flame), 1), (.5, wobble(.75, 110, 5.3), 1), (1.25, wobble(.75, 130.8, 8), 1), (2.0, wobble(1.8, 98, 10.6), 1)), 0.25, 0.3


def fryers():
    # The fries are done! The fries are done!
    pip = lambda f, s: hot(odd(flat(s, f), 9, .7), 1.5) * env(s, .003, .006)
    three = [(a + b, pip(f, .10), .75) for a in (0, .62, 1.24) for b, f in ((0, 1976), (.13, 1976), (.26, 2637))]
    fat = above(rng.standard_normal(int(2.6 * RATE)), 1500) * line(2.6, (0, 0), (.15, 1), (2.6, .1))
    bell = lay(1.9, *[(i * .055, struck(.4, [(1244, 1, .1), (2960, .8, .07), (4700, .5, .04)]), 1) for i in range(26)])
    return lay(4.0, *three, (1.5, one(fat), .3), (1.9, one(bell), .9)), 0.25, 0.25


def hotwings():
    # The fire engine: an old siren wound up by hand, and its bell.
    f = line(4.2, (0, 160), (1.1, 780), (1.7, 800), (2.2, 560), (2.9, 860), (3.4, 860), (4.2, 330))
    siren = hot(saw(f, 16, .8) + .6 * saw(f * 1.5, 12, .9), 2) * line(4.2, (0, 0), (.5, 1), (3.7, 1), (4.2, 0))
    bell = [(.3 + i * .32, one(struck(.9, [(880, 1, .16), (1890, .8, .12), (2710, .6, .08), (3980, .3, .04)])), .4) for i in range(11)]
    return lay(4.4, (0, siren, .85), *bell), 0.45, 0.5


def jetlags():
    # Bing-bong, this is your captain. Then he flies over the roof.
    chime = lambda f: struck(1.0, [(f, 1, .28), (f * 2, .25, .15), (f * 3, .1, .08)])
    s = 3.4
    near = np.exp(-((t(s) - 1.7) / .75) ** 2)
    turn = line(s, (0, 1.25), (1.3, 1.2), (2.1, .72), (s, .66))
    roar = below(rng.standard_normal(int(s * RATE)), 1500) * 3 + band(rng.standard_normal(int(s * RATE)), 1500, 6000) * near
    jet = one(roar) + .22 * tone(1650 * turn, [1, .5, .3]) + .25 * tone(2210 * turn, [1, .3])
    return lay(4.6, (0, one(chime(659)), .75), (.5, one(chime(523)), .75), (1.0, hot(jet * near, 2.2), 1)), 0.4, 0.5


def jorts():
    # The zip, and a harmonica that bends.
    s = .45
    teeth = phase(line(s, (0, 60), (s, 260)))
    zip_ = band((np.diff(np.floor(teeth), prepend=0) > 0).astype(float), 1500, 8000)
    def harp(s, *notes, bend=0.0):
        out = 0
        for n in notes:
            f = n * (1 - bend * np.exp(-t(s) / .14)) * np.ones(int(s * RATE))
            out = out + odd(f, 17, .55) + .5 * saw(f * 1.004, 14, .8)
        hands = 1 - .45 * (.5 + .5 * np.sin(2 * np.pi * 6 * t(s))) * np.clip((t(s) - .25) / .3, 0, 1)
        return one(band(out, 350, 6000, 1)) * hands * env(s, .025, .05)
    tune = [(.55, .2, (392, 494)), (.78, .2, (440, 523)), (1.0, .42, (494, 587)), (1.45, .2, (392, 494)), (1.67, .3, (330, 392))]
    return lay(4.1, (0, one(zip_), .7), *[(a, harp(s, *n, bend=.05), .85) for a, s, n in tune], (2.0, harp(1.9, 392, 494, 587, bend=.12), 1)), 0.35, 0.3


def knits():
    # Two swords, and the pipes.
    def clang(f):
        return struck(1.2, [(f * r, a, h) for r, a, h in ((1, 1, .16), (1.47, .9, .13), (2.09, .8, .1), (2.56, .7, .08), (3.39, .5, .05), (4.6, .4, .03))])
    s = 3.4
    drone = (saw(flat(s, 116.5), 24, .6) + saw(flat(s, 233.4), 20, .7) + .6 * saw(flat(s, 174.9), 20, .8)) * line(s, (0, 0), (.35, 1), (3.2, 1), (s, 0))
    notes = [(0, .35, 466), (.35, .12, 587), (.47, .23, 523), (.70, .35, 466), (1.05, .12, 698), (1.17, .23, 587), (1.4, .12, 932), (1.52, 1.6, 698)]
    reed = lambda s, f: band(odd(flat(s, f), 19, .25) + .6 * saw(flat(s, f), 18, .4), 700, 6500, 1) * env(s, .006, .008)
    return lay(4.2, (0, one(clang(1130)), .6), (.28, one(clang(1370)), .6), (.55, one(drone), .5), *[(.85 + a, one(reed(s, f)), .7) for a, s, f in notes]), 0.35, 0.35


def krackers():
    # The diving alarm: ah-OO-gah, twice, and something under the boat.
    def dive():
        s = .95
        f = line(s, (0, 210), (.16, 330), (.24, 520), (.6, 540), (.72, 330), (s, 190))
        rasp = (phase(f) % 1 < .22) * 1.0 - .22
        return hot(band(rasp, 280, 4200, 1), 3) * env(s, .02, .09)
    s = 2.0
    f = line(s, (0, 48), (.9, 82), (s, 34)) * (1 + .07 * np.sin(2 * np.pi * 14 * t(s)))
    beast = below(hot(saw(f, 30, .6), 4), 700) * env(s, .2, .6)
    return lay(4.4, (0, dive(), 1), (1.05, dive(), 1), (2.05, beast, 1), (2.3, one(hiss(1.6, 200, 900) * (1 + np.sin(2 * np.pi * 17 * t(1.6)))) * env(1.6, .3, .6), .3)), 0.45, 0.6


def leaks():
    # Drip. Drip. Then a trombone with a plunger over it: wah-wah-WAAAH, upwards for once.
    def drip(f):
        return tone(line(.13, (0, f), (.02, f * .8), (.13, f * 2.1)), [1, .15]) * die(.13, .03)
    def wah(s, a, b, opens):
        f = line(s, (0, a), (.07, b), (s, b)) * (1 + .014 * np.sin(2 * np.pi * 5.5 * t(s)) * np.clip((t(s) - .3) / .3, 0, 1))
        raw = saw(f, 26, .55)
        o = .5 - .5 * np.cos(2 * np.pi * opens * t(s))
        return hot(band(raw, 250, 700, 1) * (1.2 - o) + band(raw, 700, 2300, 1) * o * 2.0, 2) * env(s, .03, .08)
    drops = [(a, one(drip(f)), .75) for a, f in ((0, 620), (.42, 880), (.75, 700), (.98, 1050), (1.14, 820))]
    return lay(4.4, *drops, (1.35, wah(.36, 208, 220, 2.6), .9), (1.75, wah(.36, 233, 247, 2.6), .9), (2.15, wah(2.0, 262, 294, 2.5), 1)), 0.35, 0.35


def lightbulbs():
    # Sparks, then a Tesla coil playing a chord with lightning.
    def arc(s, f, duty=.12):
        p = phase(flat(s, f)) % 1
        x = (p < duty) * (1 + .5 * rng.standard_normal(int(s * RATE)))
        return hot(above(x - duty, 200), 3) * env(s, .002, .01)
    crack = lambda s: above(rng.standard_normal(int(s * RATE)) * (rng.random(int(s * RATE)) > .985), 1200) * env(s, .001, .05)
    hum = tone(flat(4.0, 60), [1, .9, .4, .5, .2, .3]) * line(4, (0, 0), (.3, 1), (4, .4))
    steps = [(.6 + i * .085, arc(.08, f), .8) for i, f in enumerate((147, 220, 294, 370, 440, 587, 740, 880, 1175, 880, 740, 587))]
    big = one(arc(2.1, 147) + arc(2.1, 220.6) + arc(2.1, 294.4) + .8 * arc(2.1, 441))
    return lay(4.1, (0, one(hum), .3), (0, one(crack(.5)), .8), *steps, (1.7, big, .9), (1.7, one(crack(2.1)), .5)), 0.25, 0.3


def manmoths():
    # Big wings, then a trunk.
    s = 1.5
    beat = np.clip(np.sin(2 * np.pi * phase(line(s, (0, 7), (s, 15)))), 0, 1) ** 2
    wings = below(hiss(s, 40, 1800), 700) * beat * line(s, (0, .2), (s, 1))
    def trunk(s, a, b, c):
        f = line(s, (0, a), (.12, b), (s * .6, b * 1.06), (s, c)) * (1 + .035 * np.sin(2 * np.pi * 27 * t(s)))
        return hot(formant(saw(f, 18, .3) + .5 * hiss(s, 500, 6000), [(900, 250, .8), (1700, 350, 1), (3200, 600, .8)]), 4) * env(s, .03, .15)
    return lay(4.3, (0, one(wings), 1), (1.4, trunk(.6, 380, 620, 540), .9), (2.1, trunk(1.8, 420, 800, 430), 1)), 0.6, 0.55


def mild():
    # Ding-dong. A polite bicycle bell. One soft chord on the vibraphone. Sorry.
    door = lambda f: struck(1.6, [(f, 1, .4), (f * 2.0, .5, .25), (f * 3.01, .3, .12), (f * 4.2, .1, .05)])
    bike = lay(.5, *[(i * .042, struck(.3, [(2637, 1, .07), (5300, .4, .03)]), 1) for i in range(7)])
    vib = lambda s, f: tone(flat(s, f), [1, 0, 0, .3]) * die(s, .7) * (1 + .35 * np.sin(2 * np.pi * 5 * t(s)))
    chord = [(1.95 + .06 * i, vib(2.4, f), .5) for i, f in enumerate((262, 330, 392, 494, 587))]
    return lay(4.4, (0, one(door(659)), 1), (.55, one(door(523)), 1), (1.3, one(bike), .5), *chord), 0.5, 0.6


def pancakes():
    # Up it goes on a slide whistle, round and round, and splat.
    slide = lambda s, *p: (tone(line(s, *p) * (1 + .012 * np.sin(2 * np.pi * 8 * t(s))), [1, .08, .10]) + .10 * hiss(s, 800, 4000)) * env(s, .04, .03)
    flips = lay(1.0, *[(i * .12, hiss(.09, 400, 2500) * env(.09, .04, .04), 1) for i in range(8)])
    splat = lay(.5, (0, tone(line(.2, (0, 240), (.2, 60)), [1, .4]) * die(.2, .05), 1), (0, hiss(.4, 200, 3500) * die(.4, .045), 1.3))
    return lay(4.1, (0, slide(1.0, (0, 420), (1.0, 1750)), .8), (1.0, one(flips), .4), (1.15, slide(1.0, (0, 1750), (1.0, 330)), .8), (2.2, one(splat), 1),
               (2.5, slide(.25, (0, 500), (.25, 1100)), .8), (2.76, one(splat), 1), (3.0, slide(.45, (0, 520), (.45, 2000)), .8), (3.5, one(splat), 1)), 0.3, 0.3


def pigeons():
    # Coo. COO. A pigeon as big as a bus, and the flock leaving.
    def coo(s, *p):
        f = line(s, *p)
        purr = 1 - .5 * (.5 + .5 * np.sin(2 * np.pi * 24 * t(s)))
        return one(tone(f, [1, .45, .12, .05])) * purr * env(s, .08, .12)
    flock = np.zeros(int(1.5 * RATE))
    for _ in range(14):
        s, r = 1.1, rng.uniform(9, 14)
        flap = hiss(s, 300, 3500) * np.clip(np.sin(2 * np.pi * r * t(s) + rng.random() * 6), 0, 1) ** 4 * env(s, .1, .6)
        flock += lay(1.5, (rng.uniform(0, .35), flap, 1))
    return lay(4.2, (0, coo(.45, (0, 230), (.45, 270)), .8), (.5, coo(1.0, (0, 280), (.3, 400), (1.0, 310)), 1), (1.55, coo(.35, (0, 300), (.35, 250)), .8),
               (1.95, coo(1.2, (0, 280), (.35, 430), (1.2, 290)), 1), (2.7, one(flock), .75)), 0.55, 0.5


def quacks():
    # A duck caller, then forty of them.
    def quack(s, f):
        g = line(s, (0, f * 1.25), (.05, f * 1.1), (s, f * .8))
        return one(formant(saw(g, 30, .25), [(1050, 160, 1), (1650, 200, .9), (2900, 300, .5)])) * env(s, .012, .06)
    single = [(a, quack(s, f), 1) for a, s, f in ((0, .32, 260), (.36, .2, 250), (.6, .2, 240), (.84, .16, 230), (1.04, .14, 220))]
    flock = [(1.35 + rng.uniform(0, 1.9) ** 1.0, quack(rng.uniform(.13, .3), rng.uniform(170, 420)), rng.uniform(.25, .6)) for _ in range(46)]
    return lay(3.9, *single, *flock, (3.2, quack(.5, 200), 1)), 0.3, 0.3


def rings():
    # The telephone, the loudest there is, and a bell from ringside.
    def bell(s):
        gongs = []
        for i in range(int(s / .0245)):
            f = 1318 if i % 2 else 1568
            gongs.append((i * .0245, struck(.25, [(f, 1, .05), (f * 2.76, .8, .035), (f * 5.1, .4, .015)]), 1))
        return one(lay(s + .25, *gongs))
    gong = struck(1.8, [(622, 1, .35), (1010, .8, .25), (1690, .7, .16), (2480, .4, .08)])
    return lay(4.4, (0, bell(.85), .95), (1.25, bell(.85), .95), (2.5, one(gong), 1), (2.78, one(gong), 1), (3.06, one(gong), 1)), 0.4, 0.4


def savers():
    # Ka-ching, and the piggy bank gives it all back.
    lever = lay(.3, (0, struck(.1, [(220, 1, .02), (510, .7, .012)]), 1), (.1, hiss(.12, 800, 4000) * env(.12, .02, .05), .5))
    ching = struck(1.0, [(2093, 1, .2), (2637, .9, .2), (5274, .5, .09), (7900, .2, .04)])
    coin = lambda: struck(.22, [(rng.uniform(3300, 6200), 1, .03), (rng.uniform(6500, 9500), .6, .02)])
    coins = [(1.7 + 2.0 * (1 - rng.random() ** 1.4), one(coin()), rng.uniform(.15, .45)) for _ in range(95)]
    slot = [(1.0 + i * .075, one(odd(flat(.07, f), 7) * env(.07, .003, .01)), .45) for i, f in enumerate([523, 659, 784, 1047] * 7)]
    pig = lambda s: one(formant(saw(line(s, (0, 300), (s * .5, 430), (s, 260)) * (1 + .15 * np.sin(2 * np.pi * 37 * t(s))), 24, .3), [(700, 200, 1), (1600, 300, .7)])) * env(s, .02, .05)
    return lay(4.2, (0, one(lever), .9), (.22, one(ching), .9), *slot, *coins, (.72, pig(.16), .8), (3.2, pig(.4), .9)), 0.3, 0.3


def shakes():
    # The blender: pulse, pulse, full speed through the ice, and the last of it up a straw.
    def motor(s, top):
        f = line(s, (0, 60), (min(.16, s * .4), top), (s - .08, top * 1.03), (s, top * .5))
        whine = saw(f, 14, .7) + .5 * tone(f * 7.03, [1, .5])
        crush = band(rng.standard_normal(int(s * RATE)), 700, 5500) * (.3 + (np.sin(2 * np.pi * phase(f / 9)) > .3) * rng.random())
        return hot(one(whine) + 1.0 * one(crush), 2.5) * env(s, .02, .06)
    s = .75
    slurp = band(rng.standard_normal(int(s * RATE)), 500, 2600) * (np.sin(2 * np.pi * phase(line(s, (0, 24), (s, 60)))) > 0) * env(s, .05, .05)
    return lay(4.3, (0, motor(.35, 240), .9), (.45, motor(.35, 240), .9), (.95, motor(2.2, 390), 1), (3.3, one(below(slurp, 3000)), .9)), 0.2, 0.25


def stares():
    # High noon: a rattlesnake, one guitar string with too much spring in it, a whip.
    def pluck(s, f, bend=0.0):
        n = int(RATE / f)
        x = np.zeros(int(s * RATE))
        x[:n] = rng.uniform(-1, 1, n)
        x = lfilter([1], np.concatenate([[1], np.zeros(n - 1), [-.4975, -.4975]]), x)
        w = 1 + .5 * np.sin(2 * np.pi * 6.5 * t(s))
        return one(x) * w * env(s, .001, .1)
    rattle = above(rng.standard_normal(int(.9 * RATE)), 3500) * (np.sin(2 * np.pi * 42 * t(.9)) > 0) * line(.9, (0, 0), (.3, 1), (.9, 0))
    tune = [(.75, .5, 164.8), (1.2, .25, 196), (1.42, .25, 220), (1.65, .9, 246.9), (2.4, .3, 220), (2.65, 1.8, 164.8), (2.65, 1.8, 82.4), (2.67, 1.8, 246.9)]
    whip = above(hiss(.25, 1500, 12000), 2000) * die(.25, .02)
    twang = lay(4.6, *[(a, pluck(s, f), .8) for a, s, f in tune])
    spring = lay(4.6, (0, twang, 1), (.061, twang, .4), (.127, twang, .22), (.19, twang, .13))
    return lay(4.6, (0, one(rattle), .4), (0, hot(spring, 2.2), 1), (2.62, one(whip), .8)), 0.5, 0.6


def strangers():
    # Three taxis that do not agree, and a saxophone up an alley.
    def taxi(s, a, b):
        return hot(band(odd(flat(s, a), 21, .4) + odd(flat(s, b), 21, .4), 300, 4500, 1), 3) * env(s, .01, .02)
    cars = [(0, taxi(.16, 420, 497), .85), (.24, taxi(.5, 420, 497), .85), (.62, taxi(.14, 349, 392), .7), (.85, taxi(.6, 349, 392), .75), (1.1, taxi(.35, 466, 587), .7)]
    f = line(2.3, (0, 185), (.22, 277), (.7, 277), (.8, 247), (1.15, 247), (1.3, 208), (2.3, 208)) * (1 + .014 * np.sin(2 * np.pi * 5 * t(2.3)))
    sax = hot(formant(saw(f, 26, .4) + .2 * hiss(2.3, 500, 5000), [(560, 200, 1), (1350, 250, .8), (2500, 400, .5)]), 2) * env(2.3, .05, .35)
    return lay(4.2, *cars, (1.6, sax, 1)), 0.55, 0.55


def tune(notes, make, gap=0.02):
    """One note after the other: (seconds, pitch)."""
    parts, at = [], 0.0
    for s, f in notes:
        if f:
            parts.append((at, one(make(s - gap, f)), 1))
        at += s
    return parts


def nation_canada():
    # A moose on a tuba, and it is sorry about the noise.
    moan = brass(1.5, np.concatenate([flat(0.4, 98), flat(0.5, 131), flat(0.6, 104)]), 0.5)
    return lay(4.4, (0, moan, 1), (1.7, moan, 1), (3.3, brass(0.9, 98.0, 0.9), 1), (0.4, one(below(hiss(3.6, 60, 500), 400)), 0.15)), 0.5, 0.5


def nation_usa():
    # An eighteen wheeler with a brass band on the trailer.
    truck = lambda s: hot(saw(flat(s, 233)) + saw(flat(s, 294)) + saw(flat(s, 349)), 3) * env(s, .03, .08)
    band_ = tune([(.16, 466), (.16, 466), (.16, 466), (.6, 698), (.3, 587), (1.1, 698)], lambda s, f: brass(s, f, 1.4, .015, .05))
    return lay(4.3, (0, one(truck(0.5)), 1), (0.7, one(truck(0.9)), 1), *[(1.75 + a, x, .9) for a, x, _ in band_]), 0.35, 0.4


def nation_russia():
    # An accordion that gets faster, and somebody stamping.
    reed = lambda s, f: (saw(flat(s, f), 14, .8) + saw(flat(s, f * 1.007), 14, .8) + .6 * saw(flat(s, f * 1.5), 10)) * env(s, .015, .03)
    notes, s = [], .42
    for i in range(16):
        notes.append((s, [220, 330, 262, 330][i % 4] * (1 if i < 12 else 1.122)))
        s = max(s * .87, .10)
    parts = tune(notes + [(.8, 440)], reed)
    return lay(4.6, *parts, *[(a, struck(.2, [(70, 1, .05), (140, .5, .03)]), .9) for a, _, _ in parts[::2]]), 0.35, 0.3


def nation_finland():
    # Water on hot stones, then one very long, very calm note.
    fizz = above(hiss(1.6, 2000, 12000), 2500) * die(1.6, .35)
    calm = below(odd(flat(3.0, 146.8), 9, 1.4) + odd(flat(3.0, 220.0), 9, 1.4), 1800) * env(3.0, .4, .5)
    return lay(4.6, (0, one(fizz), .6), (.7, one(fizz), .4), (1.2, one(calm), 1)), 0.6, 0.8


def nation_sweden():
    # A pop song that is over before it starts.
    synth = lambda s, f: hot(saw(flat(s, f), 18) + saw(flat(s, f * 1.01), 18) + .5 * saw(flat(s, f / 2), 12), 1.5) * env(s, .008, .05)
    parts = tune([(.2, 523), (.2, 659), (.2, 784), (.4, 1047), (.2, 880), (.4, 784), (.2, 659), (.2, 698), (.9, 784)], synth)
    kick = lambda: struck(.18, [(58, 1, .05), (116, .4, .03)])
    return lay(3.6, *parts, *[(.4 * i, kick(), 1) for i in range(7)]), 0.3, 0.3


def nation_czechia():
    # Boing, boing, boing. Then the polka.
    boing = lambda s, f: tone(f * (1 + .5 * np.exp(-t(s) / .06)) * (1 + .12 * np.sin(2 * np.pi * 14 * t(s)) * die(s, .15)), [1, .6, .5, .2]) * die(s, .14)
    polka = tune([(.18, 196), (.18, 392), (.18, 147), (.18, 392), (.18, 196), (.18, 494), (.7, 392)], lambda s, f: brass(s, f, 1.0, .01, .04))
    return lay(4.0, *[(a, one(boing(.5, f)), 1) for a, f in ((0, 160), (.5, 200), (.9, 250), (1.2, 310), (1.42, 390))], *[(1.9 + a, x, 1) for a, x, _ in polka]), 0.3, 0.3


def nation_switzerland():
    # A cuckoo clock strikes, in front of cow bells.
    cuckoo = lambda: lay(.7, (0, tone(flat(.26, 784), [1, .15]) * env(.26, .03, .06), 1), (.32, tone(flat(.34, 622), [1, .15]) * env(.34, .03, .08), 1))
    bell = lambda f: struck(1.2, [(f, 1, .12), (f * 1.52, .8, .10), (f * 2.7, .5, .06), (f * 4.1, .3, .03)])
    return lay(4.4, *[(i * .95, one(cuckoo()), 1) for i in range(4)], *[(a, bell(f), .4) for a, f in ((0, 520), (.4, 610), (.8, 560), (1.3, 520), (1.9, 640), (2.4, 560), (2.9, 520), (3.3, 610))]), 0.5, 0.5


def nation_germany():
    # Oompah, oompah, one long oom.
    oom = lambda s, f: brass(s, f, .7, .02, .05)
    pah = lambda s: one(brass(s, 349.0, 1, .01, .03) + brass(s, 440.0, 1, .01, .03) + brass(s, 523.0, 1, .01, .03))
    parts = []
    for i in range(5):
        parts += [(.56 * i, oom(.26, 87.3 if i % 2 == 0 else 65.4), 1), (.56 * i + .28, pah(.18), .7)]
    return lay(4.4, *parts, (2.8, oom(1.5, 87.3), 1), (2.8, pah(1.5), .8)), 0.3, 0.35


HORNS = [avalunch, backhoes, boilers, boos, bottlecaps, breadators, brewins, candycanes, canoedians, cinnators, coconuts, evileggs, eyelanders, flans, fryers, hotwings,
         jetlags, jorts, knits, krackers, leaks, lightbulbs, manmoths, mild, pancakes, pigeons, quacks, rings, savers, shakes, stares, strangers,
         nation_canada, nation_usa, nation_russia, nation_finland, nation_sweden, nation_czechia, nation_switzerland, nation_germany]


# ---- loudness, and are they different ----

def loudness(x):
    """LUFS of a stereo sound."""
    x = lfilter([1.53512485958697, -2.69169618940638, 1.19839281085285], [1, -1.69065929318241, 0.73248077421585], x, axis=0)
    x = lfilter([1, -2, 1], [1, -1.99004745483398, 0.99007225036621], x, axis=0)
    wide, step = int(.4 * RATE), int(.1 * RATE)
    power = np.array([(x[i:i + wide] ** 2).mean(axis=0).sum() for i in range(0, len(x) - wide, step)])
    heard = power[power > 10 ** ((-70 + .691) / 10)]
    heard = heard[heard > heard.mean() / 10]
    return -.691 + 10 * np.log10(heard.mean())


def levelled(x):
    """Every horn at LOUD. What sticks out too far is bent back, not cut."""
    # First a slow hand on the volume, so bells and drips need less bending.
    loud = np.sqrt(np.maximum(lfilter([.0006], [1, -.9994], (x ** 2).mean(axis=1)), 1e-9))
    x = x / np.maximum(loud / loud.max(), .12)[:, None] ** .5
    x = x / np.abs(x).max()
    gain = 1.0
    for _ in range(25):
        y = PEAK * np.tanh(x * gain / PEAK)
        gain *= 10 ** ((LOUD - loudness(y)) / 20)
    return PEAK * np.tanh(x * gain / PEAK)


def picture(x):
    """What an ear gets of it: 40 bands of pitch by 40 pieces of time, loudness taken out."""
    x = x.mean(axis=1)[:int(4.5 * RATE)]
    x = np.pad(x, (0, int(4.5 * RATE) - len(x)))
    n = len(x) // 40
    f = np.fft.rfftfreq(n, 1 / RATE)
    edges = np.geomspace(60, 12000, 41)
    out = np.zeros((40, 40))
    for i in range(40):
        p = np.abs(np.fft.rfft(x[i * n:(i + 1) * n] * np.hanning(n))) ** 2
        out[:, i] = [p[(f >= a) & (f < b)].sum() for a, b in zip(edges, edges[1:])]
    db = 10 * np.log10(out + out.max() * 1e-5)
    return db - db.mean()


def alike(a, b):
    """1 is the same sound, also when one is just the other at a different pitch."""
    best = -1.0
    for move in range(-10, 11):
        p, q = a[max(move, 0):40 + min(move, 0)], b[max(-move, 0):40 - max(move, 0)]
        p, q = p - p.mean(), q - q.mean()
        best = max(best, (p * q).sum() / np.sqrt((p ** 2).sum() * (q ** 2).sum()))
    return best


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    asked = sys.argv[1:]
    seen = {}
    for i, make in enumerate(HORNS):
        name = make.__name__
        if asked and name not in asked:
            continue
        global rng
        rng = np.random.default_rng(100 + i)
        dry, wet, long = make()
        x = levelled(above(room(one(dry), wet, long).T, 30).T)
        # The end of the echo is of no use once nobody hears it.
        heard = np.nonzero(np.abs(x).max(axis=1) > .012)[0][-1]
        x = x[:min(heard + 1, int(5.2 * RATE))]
        n = int(.5 * RATE)
        x[-n:] *= np.linspace(1, 0, n)[:, None]
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(RATE), "-ac", "2", "-i", "-", "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", "5", str(OUT / f"{name}.ogg")],
                       input=(x * 32767).astype("<i2").tobytes(), check=True)
        seen[name] = picture(x)
        print("%-12s %.1f s  %.1f LUFS  peak %.2f" % (name, len(x) / RATE, loudness(x), np.abs(x).max()))
    names = list(seen)
    pairs = sorted(((alike(seen[a], seen[b]), a, b) for i, a in enumerate(names) for b in names[i + 1:]), reverse=True)
    for much, a, b in pairs[:8]:
        print("most alike: %.2f %s and %s" % (much, a, b))


if __name__ == "__main__":
    main()
