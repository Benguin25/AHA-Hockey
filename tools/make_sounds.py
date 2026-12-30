"""Makes every sound in assets/audio from maths alone, so there is no licence to
worry about. Needs Python with numpy. Run: python tools/make_sounds.py
Then run tools/cut_sounds.py, which puts the real recordings in their place again.
"""
import pathlib
import sys
import wave

import numpy as np

RATE = 44100
OUT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "audio"
rng = np.random.default_rng(7)


def t(seconds):
    return np.arange(int(seconds * RATE)) / RATE


def noise(seconds, low, high):
    """Noise with soft edges at low and high Hz."""
    n = int(seconds * RATE)
    spectrum = np.fft.rfft(rng.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / RATE)
    shape = 1 / (1 + (low / np.maximum(f, 1)) ** 6) / (1 + (f / high) ** 6)
    out = np.fft.irfft(spectrum * shape, n)
    return out / np.abs(out).max()


def decay(seconds, half_life):
    return 0.5 ** (t(seconds) / half_life)


def ring(seconds, partials):
    """Struck object: (Hz, loudness, half life) for each tone."""
    x = t(seconds)
    return sum(a * np.sin(2 * np.pi * f * x) * 0.5 ** (x / h) for f, a, h in partials)


def thump(seconds, high, low, half_life):
    """A drum-like knock that falls in pitch."""
    x = t(seconds)
    f = low + (high - low) * 0.5 ** (x / 0.02)
    return np.sin(2 * np.pi * np.cumsum(f) / RATE) * 0.5 ** (x / half_life)


def arena(sound, wet, seconds=1.1):
    """Echo of a big cold building."""
    tail = noise(seconds, 200, 3500) * decay(seconds, 0.16)
    tail /= np.sqrt((tail ** 2).sum())
    n = len(sound) + len(tail)
    echo = np.fft.irfft(np.fft.rfft(sound, n) * np.fft.rfft(tail, n), n)
    out = echo * wet
    out[:len(sound)] += sound
    return out


def swell(seconds, up, down):
    x = t(seconds)
    return np.clip(x / up, 0, 1) ** 1.5 * np.clip((seconds - x) / down, 0, 1) ** 1.5


def crowd(seconds, bands):
    """Many voices: noise bands that each wobble on their own. Loops cleanly,
    because everything in it repeats exactly once per file."""
    out = np.zeros(int(seconds * RATE))
    x = t(seconds) / seconds
    for low, high, level in bands:
        wobble = 1.0
        for k in rng.integers(2, int(seconds * 5), 6):
            wobble = wobble + 0.13 * np.sin(2 * np.pi * (k * x + rng.random()))
        out += noise(seconds, low, high) * wobble * level
    return out


VOWELS = {
    "ah": [(760, 90, 1.0), (1250, 110, 0.55), (2600, 170, 0.22)],
    "eh": [(560, 80, 1.0), (1800, 120, 0.45), (2550, 160, 0.25)],
    "oh": [(470, 80, 1.0), (850, 90, 0.6), (2500, 170, 0.10)],
    "oo": [(330, 70, 1.0), (780, 90, 0.35), (2300, 170, 0.05)],
}


def voice(seconds, pitch, vowel, rough=0.02):
    """One person holding a vowel. Pitch is an array of Hz, one for each sample."""
    n = len(pitch)
    wander = np.interp(np.arange(n), np.linspace(0, n, 24), rng.normal(0, rough, 24))
    phase = np.cumsum(pitch * (1 + wander)) / RATE
    buzz = 2 * (phase % 1) - 1 + rng.standard_normal(n) * 0.22
    f = np.fft.rfftfreq(n, 1 / RATE)
    size = rng.uniform(0.92, 1.16)
    shape = sum(a / (1 + ((f - c * size) / w) ** 2) for c, w, a in VOWELS[vowel])
    return np.fft.irfft(np.fft.rfft(buzz) * shape, n)


def people(seconds, count, kind):
    """A crowd made of single voices, in stereo. Loops cleanly: anyone still
    going at the end carries on at the start."""
    n = int(seconds * RATE)
    out = np.zeros((n, 2))
    for _ in range(count):
        high = rng.random() < 0.42
        base = rng.uniform(190, 290) if high else rng.uniform(100, 170)
        far = rng.uniform(0.15, 1.0)
        side = rng.uniform(0.1, 0.9)
        if kind == "talk":
            long = rng.uniform(1.0, 3.2)
            x = t(long)
            pitch = base * (1 + 0.12 * np.sin(2 * np.pi * rng.uniform(0.5, 1.2) * x + rng.random() * 6))
            word = rng.uniform(3.2, 5.2)
            beat = np.clip(np.sin(2 * np.pi * word * x + rng.random() * 6) + rng.uniform(0.1, 0.5), 0, 1) ** 1.3
            sound = voice(long, pitch, rng.choice(list(VOWELS))) * beat
        elif kind == "roar":
            long = rng.uniform(1.0, 2.6)
            x = t(long)
            pitch = base * rng.uniform(1.4, 2.1) * (1 + 0.16 * np.sin(np.pi * x / long) - 0.12 * x / long)
            sound = voice(long, pitch, rng.choice(["ah", "ah", "eh", "oh"]), 0.05)
        elif kind == "ooh":
            long = rng.uniform(0.9, 1.5)
            x = t(long)
            pitch = base * 1.35 * (1.12 - 0.30 * x / long)
            sound = voice(long, pitch, rng.choice(["oh", "oo", "oo"]))
        elif kind == "boo":
            long = rng.uniform(1.8, 3.0)
            x = t(long)
            pitch = base * (0.92 - 0.10 * (x / long) ** 2)
            sound = voice(long, pitch, "oo", 0.012)
        else:
            long = rng.uniform(1.2, 2.2)
            x = t(long)
            pitch = base * (1.08 - 0.30 * x / long)
            sound = voice(long, pitch, rng.choice(["oh", "ah", "oh"]))
        sound = sound / np.sqrt((sound ** 2).mean()) * np.sin(np.pi * x / long) ** 0.6 * far
        spread = 0.25 if kind in ("ooh", "groan", "boo") else 1.0
        start = int(rng.uniform(0, seconds if kind in ("talk", "roar") else spread) * RATE)
        at = (start + np.arange(len(sound))) % n
        out[at, 0] += sound * side
        out[at, 1] += sound * (1 - side)
    return out


def claps(seconds, count, times=None):
    """Hands. Loose, or together on the given beats."""
    n = int(seconds * RATE)
    out = np.zeros((n, 2))
    hits = [noise(0.09, rng.uniform(700, 1000), rng.uniform(1800, 3600)) * decay(0.09, rng.uniform(0.006, 0.013)) for _ in range(24)]
    for _ in range(count):
        side, far = rng.uniform(0.1, 0.9), rng.uniform(0.1, 1.0)
        own = np.arange(rng.uniform(0, 0.25), seconds, rng.uniform(0.17, 0.27)) if times is None else np.array(times) + rng.normal(0.02, 0.022)
        for when in own:
            hit = hits[rng.integers(len(hits))] * far * rng.uniform(0.6, 1.0)
            at = (int(max(when + rng.normal(0, 0.008), 0) * RATE) + np.arange(len(hit))) % n
            out[at, 0] += hit * side
            out[at, 1] += hit * (1 - side)
    return out


def level(sound, loudness):
    return sound / np.sqrt((sound ** 2).mean()) * loudness


def hall(sound, wet, loop=False, seconds=1.6):
    """Two different echoes, one for each ear."""
    out = []
    for ear in range(2):
        tail = noise(seconds, 180, 3000) * decay(seconds, 0.24)
        tail /= np.sqrt((tail ** 2).sum())
        n = len(sound) if loop else len(sound) + len(tail)
        echo = np.fft.irfft(np.fft.rfft(sound[:, ear], n) * np.fft.rfft(tail, n), n) * wet
        echo[:len(sound)] += sound[:, ear]
        out.append(echo)
    return np.stack(out, axis=1)


def shaped(sound, envelope):
    return sound * envelope[:, None]


def save(name, sound, peak, fade=0.01):
    sound = np.array(sound, dtype=float)
    if sound.ndim == 2:
        if fade > 0:
            n = int(fade * RATE)
            sound[-n:] *= np.linspace(1, 0, n)[:, None]
        sound = np.tanh(sound / np.abs(sound).max() * 1.6)
        sound = sound / np.abs(sound).max() * peak
        with wave.open(str(OUT / f"{name}.wav"), "wb") as f:
            f.setnchannels(2)
            f.setsampwidth(2)
            f.setframerate(RATE)
            f.writeframes((sound * 32767).astype("<i2").tobytes())
        print(f"{name:12} {len(sound) / RATE:5.2f} s  loudness {np.sqrt((sound ** 2).mean()):.3f}  stereo")
        return
    if fade > 0:
        n = int(fade * RATE)
        sound[-n:] *= np.linspace(1, 0, n)
    sound = sound / np.abs(sound).max() * peak
    with wave.open(str(OUT / f"{name}.wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes((sound * 32767).astype("<i2").tobytes())
    print(f"{name:12} {len(sound) / RATE:5.2f} s  loudness {np.sqrt((sound ** 2).mean()):.3f}")


def main():
    OUT.mkdir(parents=True, exist_ok=True)

    # Three takes of everything you hear often, so it never sounds like a machine.
    for take in range(3):
        k = [1.0, 0.94, 1.07][take]
        n = f"_{take + 1}"

        def tones(parts):
            return [(f * k * rng.uniform(0.985, 1.015), a * rng.uniform(0.8, 1.2), h * rng.uniform(0.85, 1.2)) for f, a, h in parts]

        # Sticks and puck: a hollow composite knock, a click of rubber, a scrape of ice.
        wood = [(410, 0.5, 0.016), (860, 1.0, 0.012), (1720, 0.6, 0.008), (2650, 0.35, 0.005)]
        save("pass" + n, arena(ring(0.2, tones(wood)) + thump(0.2, 210, 130, 0.018) * 0.5
                               + noise(0.2, 1500, 6000) * decay(0.2, 0.004) * 0.6
                               + noise(0.2, 2500, 7000) * swell(0.2, 0.03, 0.16) * 0.10, 0.14), 0.75)
        soft = [(300, 0.5, 0.018), (520, 1.0, 0.014), (1130, 0.5, 0.009), (1900, 0.2, 0.005)]
        save("catch" + n, arena(ring(0.15, tones(soft)) + noise(0.15, 800, 3000) * decay(0.15, 0.005) * 0.35, 0.1), 0.65)
        save("shot" + n, arena(ring(0.3, tones([(520, 0.6, 0.02), (980, 1, 0.014), (2150, 0.7, 0.009), (3300, 0.4, 0.006)]))
                               + thump(0.3, 280, 120, 0.035) * 1.0
                               + noise(0.3, 1200, 8000) * decay(0.3, 0.014) * 1.0
                               + noise(0.3, 2500, 9000) * swell(0.3, 0.02, 0.26) * 0.12, 0.2), 0.88)
        crack = noise(0.4, 900, 11000) * decay(0.4, 0.010) * 2.2
        save("slap" + n, arena(ring(0.4, tones([(370, 0.8, 0.03), (740, 1, 0.02), (1580, 0.8, 0.012), (2900, 0.5, 0.008)]))
                               + thump(0.4, 230, 62, 0.075) * 1.9 + crack
                               + noise(0.4, 2000, 9000) * swell(0.4, 0.03, 0.35) * 0.18, 0.34), 0.97)
        save("stick" + n, arena(ring(0.18, tones([(640, 0.5, 0.012), (1250, 1, 0.010), (2480, 0.8, 0.007), (3900, 0.4, 0.004)]))
                                + noise(0.18, 2000, 8000) * decay(0.18, 0.005) * 0.5, 0.14), 0.65)

        # Boards boom because they are hollow. Glass rattles in its frame.
        save("boards" + n, arena(thump(0.6, 150, 58, 0.085) * 1.7 + ring(0.6, tones([(118, 0.9, 0.09), (235, 0.6, 0.05), (410, 0.4, 0.03)]))
                                 + noise(0.6, 150, 1800) * decay(0.6, 0.022) * 1.1, 0.34), 0.92)
        shake = 0.5 + 0.5 * np.sin(2 * np.pi * (31 * k) * t(0.8))
        save("glass" + n, arena(ring(0.8, tones([(196, 0.9, 0.10), (310, 0.8, 0.08), (790, 0.6, 0.06), (1270, 0.4, 0.05), (2140, 0.3, 0.04)]))
                                + thump(0.8, 150, 70, 0.07) * 1.1
                                + noise(0.8, 500, 3500) * decay(0.8, 0.09) * shake * 0.55
                                + noise(0.8, 900, 6000) * decay(0.8, 0.02) * 0.8, 0.3), 0.9)
        # Bodies: a deep thud, pads crunching, and the air going out of him.
        save("hit" + n, arena(thump(0.45, 140, 50, 0.085) * 1.9 + noise(0.45, 120, 1300) * decay(0.45, 0.035) * 1.1
                              + noise(0.45, 900, 3200) * swell(0.45, 0.01, 0.2) * 0.25
                              + ring(0.45, tones([(620, 0.3, 0.015), (1340, 0.2, 0.01)])), 0.26), 0.94)
        big = thump(0.95, 165, 38, 0.17) * 2.4 + noise(0.95, 80, 1700) * decay(0.95, 0.055) * 1.4
        rattle = noise(0.95, 400, 2800) * decay(0.95, 0.12) * (0.5 + 0.5 * np.sign(np.sin(2 * np.pi * 26 * k * t(0.95)))) * 0.42
        save("hit_big" + n, arena(big + rattle, 0.4), 0.98)

        # Skates: a push is a short scrape that starts sharp and opens out.
        grain = 0.6 + 0.4 * noise(0.30, 60, 260)
        push = noise(0.30, 1500 * k, 5200 * k) * swell(0.30, 0.03, 0.26) * grain + noise(0.30, 4200, 10500) * swell(0.30, 0.07, 0.2) * 0.45
        save("stride" + n, push, 0.5)
        crunch = 0.65 + 0.35 * noise(0.62, 25, 120)
        spray = noise(0.62, 1100 * k, 6000) * swell(0.62, 0.05, 0.52) + noise(0.62, 4000, 11500) * swell(0.62, 0.12, 0.46) * 0.6
        save("stop" + n, spray * crunch, 0.7)

    # Blades running: loops, and the game sets how loud and how high.
    wobble = 1 + 0.25 * np.sin(2 * np.pi * 3 * t(2.0)) * np.sin(2 * np.pi * 1 * t(2.0))
    save("glide", (noise(2.0, 900, 3800) + noise(2.0, 3500, 8000) * 0.4) * wobble, 0.4, 0)

    save("post", arena(ring(2.2, [(1865, 1, 0.30), (1878, 0.7, 0.34), (932, 0.35, 0.12), (3120, 0.6, 0.20), (4630, 0.4, 0.12),
                                  (6240, 0.25, 0.06)])
                       + noise(2.2, 2000, 10000) * decay(2.2, 0.004) * 1.1, 0.3), 0.85)
    save("net", noise(0.4, 500, 4500) * swell(0.4, 0.015, 0.36) + thump(0.4, 120, 70, 0.04) * 0.5, 0.6)
    save("pad", arena(thump(0.35, 180, 85, 0.05) * 1.6 + noise(0.35, 150, 1000) * decay(0.35, 0.028), 0.24), 0.92)
    save("glove", arena(thump(0.3, 250, 140, 0.03) * 1.2 + noise(0.3, 700, 4200) * decay(0.3, 0.014) * 1.7, 0.26), 0.9)

    # Officials and the building.
    x = t(0.75)
    pea = 0.6 + 0.4 * np.sin(2 * np.pi * 38 * x)
    whistle = (np.sin(2 * np.pi * 2870 * x + 1.2 * np.sin(2 * np.pi * 38 * x)) + 0.5 * np.sin(2 * np.pi * 3130 * x)) * pea
    save("whistle", arena((whistle + noise(0.75, 2300, 4200) * 0.35) * np.clip(x / 0.015, 0, 1)
                          * np.clip((0.75 - x) / 0.05, 0, 1), 0.35), 0.55)
    save("drop", arena(ring(0.2, [(430, 1, 0.02), (930, 0.6, 0.012)]) + noise(0.2, 400, 2500) * decay(0.2, 0.006) * 0.5,
                       0.15), 0.6)

    def horn(seconds, notes, drive):
        y = t(seconds)
        out = np.zeros(len(y))
        for f in notes:
            for detune in (-0.35, 0.3):
                phase = (f + detune) * y + 0.002 * np.sin(2 * np.pi * 5 * y)
                for k in range(1, 15):
                    out += np.sin(2 * np.pi * k * phase) / k ** 1.15
        out = np.tanh(out / np.abs(out).max() * drive)
        return out * np.clip(y / 0.07, 0, 1) * np.clip((seconds - y) / 0.15, 0, 1)

    # The goal horns are in tools/make_horns.py.
    save("buzzer", arena(horn(1.3, [146.8, 155.6], 4.0), 0.4, 1.6), 0.65, 0.1)

    # The crowd, one voice at a time.
    seconds = 12.0
    air = np.stack([crowd(seconds, [(180, 420, 0.8), (380, 800, 1.0), (700, 1300, 0.6), (1200, 2400, 0.3), (2200, 4200, 0.08)]) for _ in range(2)], axis=1)
    save("crowd", hall(level(people(seconds, 230, "talk"), 1.0) + level(air, 0.8), 0.5, True), 0.6, 0)
    wild = np.stack([crowd(seconds, [(300, 700, 0.8), (600, 1300, 1.0), (1100, 2400, 0.7), (2200, 5000, 0.25)]) for _ in range(2)], axis=1)
    save("roar", hall(level(people(seconds, 260, "roar"), 1.0) + level(wild, 0.75) + level(claps(seconds, 60), 0.45), 0.5, True), 0.7, 0)
    long = 6.5
    burst = level(people(long, 240, "roar"), 1.0) + level(np.stack([noise(long, 400, 3500), noise(long, 400, 3500)], axis=1), 0.6) + level(claps(long, 70), 0.55)
    for _ in range(10):
        # A few people whistling.
        at, last = rng.uniform(0.4, 4.5), rng.uniform(0.25, 0.6)
        y = t(last)
        f = rng.uniform(1900, 2600) + rng.uniform(300, 900) * np.sin(np.pi * y / last)
        i, side = int(at * RATE), rng.uniform(0.2, 0.8)
        tone = np.sin(2 * np.pi * np.cumsum(f) / RATE) * np.sin(np.pi * y / last) * 0.7
        burst[i:i + len(y), 0] += tone * side
        burst[i:i + len(y), 1] += tone * (1 - side)
    save("cheer", hall(shaped(burst, swell(long, 0.22, 5.0)), 0.4), 0.92, 0.3)
    save("ooh", hall(shaped(people(1.9, 200, "ooh"), swell(1.9, 0.12, 1.5)), 0.5), 0.75, 0.2)
    save("groan", hall(shaped(people(2.6, 200, "groan"), swell(2.6, 0.2, 2.2)), 0.5), 0.75, 0.2)
    b = 0.36
    save("claps", hall(claps(b * 8, 130, [0, b, b * 2, b * 2.5, b * 3, b * 4, b * 4.5, b * 5, b * 5.5, b * 6]), 0.5), 0.7, 0.2)

    save("click", ring(0.06, [(1400, 1, 0.006), (2100, 0.4, 0.004)]), 0.35)

    # New sounds go below here, so the ones above come out the same as before.
    # A pane going: the bang, then hundreds of pieces ringing as they land.
    long = 2.4
    bang = thump(long, 190, 45, 0.12) * 1.6 + noise(long, 900, 12000) * decay(long, 0.030) * 2.0
    for i in range(420):
        at = min(rng.exponential(0.32), long - 0.2)
        f = rng.uniform(2200, 9500)
        piece = ring(0.16, [(f, 1, rng.uniform(0.006, 0.03)), (f * 1.52, 0.5, 0.012)])
        j = int(at * RATE)
        bang[j:j + len(piece)] += piece * rng.uniform(0.05, 0.42) * (1 - at / long)
    save("shatter", arena(bang, 0.35), 0.98, 0.2)
    # A stick left behind, rattling on the ice.
    fall = np.zeros(int(1.0 * RATE))
    for at, loud in [(0.0, 1.0), (0.17, 0.7), (0.29, 0.5), (0.37, 0.35), (0.43, 0.25), (0.47, 0.15)]:
        knock = ring(0.2, [(430 * rng.uniform(0.95, 1.05), 0.7, 0.02), (980, 1, 0.014), (2300, 0.5, 0.008)])
        fall[int(at * RATE):int(at * RATE) + len(knock)] += knock * loud
    save("clatter", arena(fall, 0.2), 0.7)
    # Bare knuckles on a face or a shoulder.
    for take in range(3):
        k = [1.0, 0.92, 1.09][take]
        save(f"punch_{take + 1}", arena(thump(0.3, 240 * k, 80, 0.04) * 1.8 + noise(0.3, 300, 3600 * k) * decay(0.3, 0.012) * 1.6, 0.2), 0.9)
    # The picture sweeping over to a replay and back.
    x = t(0.55)
    save("sweep", (noise(0.55, 300, 2200) * swell(0.55, 0.30, 0.25) + noise(0.55, 2500, 9000) * swell(0.55, 0.42, 0.12) * 0.6), 0.45)
    # One of the last seconds of a period, and the horn when they are gone.
    save("second", arena(ring(0.22, [(880, 1, 0.050), (1760, 0.45, 0.030), (2640, 0.2, 0.015)]), 0.3), 0.6)
    save("end_horn", arena(horn(2.3, [110.0, 138.6, 164.8], 5.0), 0.5, 2.0), 0.85, 0.1)
    # The bell at the ringside, struck three times: a knockout.
    long = 2.6
    bell = np.zeros(int(long * RATE))
    for at in [0.0, 0.34, 0.68]:
        one = ring(long - at, [(1046, 1, 0.42), (1053, 0.5, 0.36), (2110, 0.75, 0.26), (3190, 0.55, 0.16), (4420, 0.4, 0.09), (5980, 0.3, 0.05)])
        one += thump(long - at, 900, 400, 0.006) * 0.8
        j = int(at * RATE)
        bell[j:j + len(one)] += one[:len(bell) - j]
    save("bell", arena(bell, 0.3), 0.8, 0.2)
    # A whole rink that does not like the referee: a long, low "boo" that sinks at the end.
    save("boo", hall(shaped(people(3.4, 260, "boo"), swell(3.4, 0.25, 2.6)), 0.5), 0.85, 0.3)


def slide(seconds, f):
    """A tone that follows f, one frequency a sample, with a few overtones."""
    turn = 2 * np.pi * np.cumsum(f) / RATE
    return np.sin(turn) + 0.4 * np.sin(2 * turn) + 0.2 * np.sin(3 * turn)


def goofy():
    """Powerups, and what drives onto the ice. python tools/make_sounds.py goofy makes only these."""
    # A full meter: three quick notes up. Using it: a rush up. A mega shot: a cannon.
    notes = np.zeros(int(0.7 * RATE))
    for at, f in [(0.0, 660), (0.09, 880), (0.18, 1320)]:
        one = ring(0.45, [(f, 1, 0.09), (f * 2, 0.4, 0.05), (f * 3, 0.15, 0.03)])
        j = int(at * RATE)
        notes[j:j + len(one)] += one
    save("power_ready", arena(notes, 0.2), 0.6)
    x = t(0.8)
    rush = slide(0.8, 160 * 2 ** (x / 0.8 * 3.2)) * swell(0.8, 0.5, 0.25) + noise(0.8, 600, 7000) * swell(0.8, 0.6, 0.18) * 0.8
    save("power", arena(rush, 0.3), 0.8)
    save("mega", arena(thump(1.4, 160, 32, 0.22) * 2.2 + noise(1.4, 80, 2600) * decay(1.4, 0.10) * 1.6, 0.5, 1.8), 0.98, 0.2)
    # The siren of the ambulance and the fire truck, eight seconds that can go round again.
    x = t(8.0)
    save("siren", slide(8.0, 820 + 340 * np.sin(2 * np.pi * x / 2.0)) * 0.6, 0.5)
    # Backing up, a big diesel, and water out of a hose.
    beep = np.zeros(int(3.0 * RATE))
    for i in range(3):
        one = ring(0.5, [(1050, 1, 9.0), (2100, 0.2, 9.0)]) * swell(0.5, 0.01, 0.01)
        beep[i * RATE:i * RATE + len(one)] += one
    save("reverse", beep, 0.4)
    x = t(4.0)
    chug = sum(np.sin(2 * np.pi * 31 * k * x + k) / k for k in range(1, 9)) * (0.75 + 0.25 * np.sin(2 * np.pi * 15.5 * x))
    save("engine", chug + noise(4.0, 60, 500) * 0.5, 0.55)
    save("hose", noise(4.0, 700, 7000) * swell(4.0, 0.25, 0.5) + noise(4.0, 150, 700) * swell(4.0, 0.25, 0.5) * 0.4, 0.5)
    # A T-shirt cannon, and something soft that lands.
    save("cannon", arena(thump(0.5, 260, 60, 0.05) * 1.6 + noise(0.5, 200, 5000) * decay(0.5, 0.05), 0.35), 0.85)
    for take in range(3):
        k = [1.0, 0.9, 1.12][take]
        save(f"splat_{take + 1}", thump(0.2, 190 * k, 70, 0.02) + noise(0.2, 300, 2600 * k) * decay(0.2, 0.02) * 0.8, 0.5)


if "goofy" not in sys.argv:
    main()
goofy()
