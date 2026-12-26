"""Makes every sound in assets/audio from maths alone, so there is no licence to
worry about. Needs Python with numpy. Run: python tools/make_sounds.py
"""
import pathlib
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


def save(name, sound, peak, fade=0.01):
    sound = np.array(sound, dtype=float)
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

    # Sticks and puck.
    wood = [(860, 1.0, 0.012), (1720, 0.6, 0.008), (2650, 0.35, 0.005)]
    save("pass", arena(ring(0.15, wood) + noise(0.15, 1500, 6000) * decay(0.15, 0.004) * 0.6, 0.12), 0.7)
    soft = [(520, 1.0, 0.014), (1130, 0.5, 0.009), (1900, 0.2, 0.005)]
    save("catch", arena(ring(0.15, soft) + noise(0.15, 800, 3000) * decay(0.15, 0.005) * 0.3, 0.1), 0.6)
    save("shot", arena(ring(0.25, [(980, 1, 0.014), (2150, 0.7, 0.009), (3300, 0.4, 0.006)])
                       + thump(0.25, 260, 150, 0.03) * 0.7
                       + noise(0.25, 1200, 7000) * decay(0.25, 0.012) * 0.9, 0.18), 0.85)
    save("slap", arena(ring(0.35, [(740, 1, 0.02), (1580, 0.8, 0.012), (2900, 0.5, 0.008)])
                       + thump(0.35, 240, 85, 0.05) * 1.3
                       + noise(0.35, 700, 9000) * decay(0.35, 0.018) * 1.5, 0.28), 0.95)
    save("stick", arena(ring(0.15, [(1250, 1, 0.010), (2480, 0.8, 0.007), (3900, 0.4, 0.004)])
                        + noise(0.15, 2000, 8000) * decay(0.15, 0.005) * 0.5, 0.12), 0.6)

    # Boards, glass, iron, netting.
    save("boards", arena(thump(0.4, 170, 72, 0.06) * 1.4 + ring(0.4, [(235, 0.6, 0.04), (410, 0.4, 0.03)])
                         + noise(0.4, 150, 1400) * decay(0.4, 0.02), 0.25), 0.9)
    save("glass", arena(ring(0.6, [(310, 0.8, 0.07), (790, 0.7, 0.06), (1270, 0.5, 0.05), (2140, 0.35, 0.04)])
                        + thump(0.6, 160, 90, 0.05) * 0.8
                        + noise(0.6, 900, 5000) * decay(0.6, 0.03) * 0.7, 0.25), 0.85)
    save("post", arena(ring(1.6, [(1865, 1, 0.22), (1878, 0.6, 0.25), (3120, 0.6, 0.14), (4630, 0.4, 0.09),
                                  (6240, 0.25, 0.05)])
                       + noise(1.6, 2000, 9000) * decay(1.6, 0.004) * 0.8, 0.2), 0.8)
    save("net", noise(0.3, 700, 4500) * swell(0.3, 0.02, 0.26), 0.5)

    # Goalie.
    save("pad", arena(thump(0.3, 190, 105, 0.04) * 1.3 + noise(0.3, 150, 900) * decay(0.3, 0.025), 0.2), 0.9)
    save("glove", arena(thump(0.25, 260, 170, 0.025) + noise(0.25, 700, 3200) * decay(0.25, 0.016) * 1.4, 0.2), 0.85)

    # Bodies.
    save("hit", arena(thump(0.35, 150, 62, 0.06) * 1.5 + noise(0.35, 120, 1100) * decay(0.35, 0.03)
                      + ring(0.35, [(620, 0.3, 0.015), (1340, 0.2, 0.01)]), 0.22), 0.9)
    big = thump(0.7, 170, 46, 0.12) * 1.8 + noise(0.7, 90, 1500) * decay(0.7, 0.045) * 1.2
    rattle = noise(0.7, 500, 2600) * decay(0.7, 0.09) * (0.5 + 0.5 * np.sign(np.sin(2 * np.pi * 27 * t(0.7)))) * 0.35
    save("hit_big", arena(big + rattle, 0.35), 0.97)

    # Skates.
    crunch = 0.75 + 0.25 * noise(0.45, 20, 90)
    save("stop", noise(0.45, 1800, 8500) * swell(0.45, 0.04, 0.38) * crunch, 0.6)
    save("stride", noise(0.2, 2600, 7500) * swell(0.2, 0.05, 0.14), 0.4)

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

    save("horn", arena(horn(2.6, [174.6, 220.0, 261.6, 349.2], 2.6), 0.5, 1.8), 0.85, 0.2)
    save("buzzer", arena(horn(1.1, [146.8, 155.6], 4.0), 0.35), 0.6, 0.1)

    # Crowd.
    talk = [(180, 420, 0.8), (380, 800, 1.0), (700, 1300, 0.6), (1200, 2400, 0.3), (2200, 4200, 0.1)]
    save("crowd", crowd(9.0, talk), 0.5, 0)
    roar = [(300, 700, 0.8), (600, 1300, 1.0), (1100, 2400, 0.8), (2200, 5000, 0.35)]
    cheer = crowd(5.0, roar) * swell(5.0, 0.35, 4.0)
    for _ in range(9):
        # A few people whistling.
        at, long = rng.uniform(0.3, 3.0), rng.uniform(0.25, 0.6)
        y = t(long)
        f = rng.uniform(1900, 2600) + rng.uniform(300, 900) * np.sin(np.pi * y / long)
        i = int(at * RATE)
        cheer[i:i + len(y)] += np.sin(2 * np.pi * np.cumsum(f) / RATE) * np.sin(np.pi * y / long) * 0.12
    save("cheer", arena(cheer, 0.3), 0.85, 0.2)
    ooh = [(280, 520, 1.0), (650, 1000, 0.6), (1900, 2600, 0.08)]
    save("ooh", arena(crowd(1.5, ooh) * swell(1.5, 0.18, 1.2), 0.3), 0.7, 0.2)
    groan = [(170, 340, 1.0), (380, 650, 0.6)]
    save("groan", arena(crowd(2.4, groan) * swell(2.4, 0.3, 2.0), 0.3), 0.7, 0.2)

    save("click", ring(0.06, [(1400, 1, 0.006), (2100, 0.4, 0.004)]), 0.35)


main()
