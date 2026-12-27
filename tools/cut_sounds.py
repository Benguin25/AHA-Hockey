"""Cuts the game's sounds out of the real recordings listed in ASSETS.md, and turns the
songs into .ogg files that are all equally loud. Run it after make_sounds.py, which
makes the sounds that are not recorded: python tools/cut_sounds.py [sounds] [songs]

The downloads sit in .tools/audio_src, which is not in the repo: sfx/<freesound number>.mp3,
ui/<name>.wav and music/<song>.mp3. Needs Python with numpy, and ffmpeg.
"""
import pathlib
import subprocess
import sys
import wave

import numpy as np

RATE = 44100
ROOT = pathlib.Path(__file__).resolve().parent.parent
SRC = ROOT / ".tools" / "audio_src"
OUT = ROOT / "assets" / "audio"
rng = np.random.default_rng(3)
_read = {}


def rec(name, start=0.0, end=None, stereo=False):
    """A piece of a recording, in seconds."""
    key = (name, stereo)
    if key not in _read:
        file = SRC / "ui" / f"{name}.wav" if isinstance(name, str) else SRC / "sfx" / f"{name}.mp3"
        raw = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", str(file), "-ac", "2" if stereo else "1", "-ar", str(RATE), "-f", "f32le", "-"],
                             capture_output=True, check=True).stdout
        x = np.frombuffer(raw, "<f4").astype(float)
        _read[key] = x.reshape(-1, 2) if stereo else x
    x = _read[key]
    return x[int(start * RATE):None if end is None else int(end * RATE)].copy()


def made(name):
    """One of the sounds from make_sounds.py, as it was before this script."""
    raw = subprocess.run(["git", "show", f"e3f4760:assets/audio/{name}.wav"], capture_output=True, check=True, cwd=ROOT).stdout
    at = raw.index(b"data") + 8
    x = np.frombuffer(raw[at:at + (len(raw) - at) // 2 * 2], "<i2") / 32768.0
    return x


def faded(x, begin=0.002, end=0.05):
    n, m = max(int(begin * RATE), 1), int(end * RATE)
    shape = np.ones(len(x))
    shape[:n] *= np.linspace(0, 1, n)
    shape[-m:] *= np.linspace(1, 0, m) ** 1.5
    return x * (shape[:, None] if x.ndim == 2 else shape)


def pitched(x, k):
    """Faster and higher for k over 1."""
    at = np.arange(0, len(x) - 1, k)
    if x.ndim == 2:
        return np.stack([np.interp(at, np.arange(len(x)), x[:, i]) for i in range(2)], axis=1)
    return np.interp(at, np.arange(len(x)), x)


def band(x, low, high):
    f = np.fft.rfftfreq(len(x), 1 / RATE)
    shape = 1 / (1 + (low / np.maximum(f, 1)) ** 4) / (1 + (f / high) ** 4)
    if x.ndim == 2:
        return np.stack([np.fft.irfft(np.fft.rfft(x[:, i]) * shape, len(x)) for i in range(2)], axis=1)
    return np.fft.irfft(np.fft.rfft(x) * shape, len(x))


def unit(x):
    return x / np.abs(x).max()


def mix(*parts):
    """(sound, how loud) and so on, all starting together, each at its own peak first."""
    out = np.zeros(max(len(x) for x, _ in parts))
    for x, loud in parts:
        out[:len(x)] += unit(x) * loud
    return out


def echo(x, wet, seconds=1.2, half=0.16):
    """A big cold building. Two different ears for a stereo sound."""
    def one(y):
        n = int(seconds * RATE)
        tail = band(rng.standard_normal(n), 200, 3200) * 0.5 ** (np.arange(n) / RATE / half)
        tail /= np.sqrt((tail ** 2).sum())
        long = len(y) + n
        out = np.fft.irfft(np.fft.rfft(y, long) * np.fft.rfft(tail, long), long) * wet
        out[:len(y)] += y
        return out
    return one(x) if x.ndim == 1 else np.stack([one(x[:, 0]), one(x[:, 1])], axis=1)


def loop(x, over):
    """The end runs over into the start, so nobody hears where it repeats."""
    n = int(over * RATE)
    ramp = np.linspace(0, 1, n)
    if x.ndim == 2:
        ramp = ramp[:, None]
    out = x[:-n].copy()
    out[:n] = x[:n] * np.sqrt(ramp) + x[-n:] * np.sqrt(1 - ramp)
    return out


def even(x, seconds, how):
    """Pulls quiet and loud stretches together. how is 0 for not at all, 1 for flat."""
    n = int(seconds * RATE)
    power = (x ** 2).mean(axis=1) if x.ndim == 2 else x ** 2
    size = np.sqrt(np.convolve(np.pad(power, n, mode="reflect"), np.ones(n) / n, "same")[n:-n]) + 1e-5
    gain = (size.mean() / size) ** how
    return x * (gain[:, None] if x.ndim == 2 else gain)


def loudest(x, seconds=0.05):
    n = min(int(seconds * RATE), len(x))
    power = (x ** 2).mean(axis=1) if x.ndim == 2 else x ** 2
    return np.sqrt(np.convolve(power, np.ones(n) / n, "valid").max())


def save(name, x, loud, whole=False):
    """loud is how loud the loudest moment is in dB, or the whole of it for a loop."""
    size = np.sqrt((x ** 2).mean()) if whole else loudest(x)
    x = x / size * 10 ** (loud / 20)
    # Rounds off peaks instead of clipping them.
    top = np.abs(x)
    x = np.where(top > 0.7, np.sign(x) * (0.7 + 0.28 * np.tanh((top - 0.7) / 0.28)), x)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as f:
        f.setnchannels(2 if x.ndim == 2 else 1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes((x * 32767).astype("<i2").tobytes())
    print(f"{name:12} {len(x) / RATE:5.2f} s  peak {np.abs(x).max():.2f}  loudest {20 * np.log10(loudest(x)):6.1f} dB")


def sounds():
    # Puck on the boards: four clean ones.
    for i, at in enumerate((3.925, 8.005, 12.795)):
        save(f"boards_{i + 1}", echo(faded(rec(450719, at, at + 0.40), 0.001, 0.2), 0.45), -11)
    # Sticks. Shots are the hardest knocks, with the weight of the made ones under them.
    for i, (shot, slap, tap, soft, small) in enumerate(((7.315, 12.90, 2.065, 5.815, 0.965), (12.90, 15.635, 7.065, 8.0, 15.295), (15.635, 7.315, 18.725, 14.095, 13.125))):
        save(f"shot_{i + 1}", echo(mix((faded(rec(154778, shot, shot + 0.16)), 1.0), (made(f"shot_{i + 1}")[:int(0.3 * RATE)], 0.55)), 0.2), -13)
        save(f"slap_{i + 1}", echo(mix((pitched(faded(rec(154778, slap, slap + 0.18)), 0.78), 1.0), (made(f"slap_{i + 1}")[:int(0.4 * RATE)], 0.8)), 0.35), -8.5)
        save(f"pass_{i + 1}", echo(faded(rec(154778, tap, tap + 0.14)), 0.16), -17)
        save(f"catch_{i + 1}", echo(band(faded(rec(154778, soft, soft + 0.14)), 80, 2200), 0.12), -19)
        save(f"stick_{i + 1}", echo(pitched(faded(rec(154778, small, small + 0.12)), 1.15), 0.16), -19)
    # Bodies. The big one is a real check into the boards, with the crowd that saw it.
    check = rec(161996)
    at = int(np.argmax(np.convolve(check ** 2, np.ones(882) / 882, "same"))) / RATE
    print(f"the check lands at {at:.2f} s")
    for i, k in enumerate((1.0, 0.93, 1.07)):
        hit = pitched(faded(rec(161996, at - 0.05, at + 1.9), 0.004, 1.1), k)
        save(f"hit_big_{i + 1}", mix((hit, 1.0), (made(f"hit_big_{i + 1}"), 0.75)), -6)
        thud = pitched(faded(rec(276600, (0.215, 0.425, 0.215)[i], (0.36, 0.62, 0.36)[i])), (0.72, 0.8, 0.62)[i])
        save(f"hit_{i + 1}", echo(mix((thud, 1.0), (made(f"hit_{i + 1}")[:int(0.45 * RATE)], 0.8)), 0.3), -9)
        fist = pitched(faded(rec(460509, (0.375, 1.675, 0.375)[i], (0.62, 1.92, 0.62)[i])), (0.85, 0.9, 0.76)[i])
        save(f"punch_{i + 1}", echo(mix((fist, 1.0), (made(f"punch_{i + 1}")[:int(0.3 * RATE)], 0.7)), 0.2), -10)
    # Blades, all from one man alone on an empty rink.
    for i, (push, skid) in enumerate(((19.49, 3.98), (19.84, 7.12), (20.49, 36.18))):
        save(f"stride_{i + 1}", band(faded(rec(249833, push, push + 0.26), 0.01, 0.14), 500, 11000), -19)
        save(f"stop_{i + 1}", band(faded(rec(249833, skid, skid + 0.62), 0.02, 0.35), 400, 11000), -14)
    save("glide", even(band(loop(rec(379329, 1.6, 7.6), 1.0), 500, 9000), 0.25, 0.7), -22, True)
    save("whistle", echo(faded(rec(218318, 0.09, 0.75), 0.003, 0.2), 0.25), -12)
    save("post", mix((faded(rec(617148), 0.001, 0.3), 0.7), (made("post"), 1.0)), -10)
    save("shatter", echo(faded(rec(336425, 0.0, 3.6), 0.001, 0.8), 0.25), -9)

    # The stands. The full rink for the hum, a crowd after a win for the noise.
    save("crowd", even(band(loop(rec(148177, 2.0, 23.0, True), 2.0), 90, 9000), 0.8, 0.75), -15, True)
    save("roar", even(loop(rec(397434, 6.0, 18.0, True), 2.0), 0.6, 0.6), -13, True)
    save("cheer", echo(faded(rec(397434, 0.0, 7.5, True), 0.12, 4.0), 0.25), -9)
    # Small crowds, each laid over itself a few times to fill a building.
    save("ooh", echo(faded(many(rec(324898, 0.78, 2.3, True), 5, 0.12), 0.05, 0.7), 0.6, 1.8, 0.26), -12)
    save("groan", echo(faded(many(rec(324893, 0.7, 4.4, True), 4, 0.25), 0.05, 1.4), 0.6, 1.8, 0.26), -13)
    # An air horn off an oil rig. Its steady part is laid end to end for the long blasts,
    # and three of them a chord apart make the one in the rafters.
    steady = loop(rec(131930, 0.55, 1.75), 0.25)
    start = rec(131930, 0.36, 0.55)
    def blast(seconds):
        x = np.concatenate([start] + [steady] * 4)[:int(seconds * 1.6 * RATE)]
        return faded(mix(*[(pitched(x, k)[:int(seconds * RATE)], 1.0) for k in (1.0, 1.26, 0.75)]), 0.03, 0.12)
    gap = np.zeros(int(0.13 * RATE))
    horn = np.concatenate([blast(1.9), gap, blast(0.75), gap, blast(1.5)])
    save("horn", echo(np.stack([horn, np.roll(horn, 90)], axis=1), 0.7, 2.2, 0.3), -8)

    # Menus: a soft tick to move, a puck on the boards to choose, a stick tap to go back.
    save("move", rec("tick_002"), -24)
    save("click", faded(pitched(rec(450719, 0.335, 0.55), 1.12), 0.001, 0.12), -17)
    save("back", faded(rec(154778, 12.90, 13.0), 0.001, 0.05), -20)


def many(x, count, spread):
    n = int(spread * RATE)
    out = np.zeros((len(x) + n * 2, 2))
    for i in range(count):
        one = pitched(x, rng.uniform(0.90, 1.10))[:len(x)]
        at = int(rng.uniform(0, 1) * n) if i else 0
        side = rng.uniform(0.3, 0.7)
        out[at:at + len(one)] += one * np.array([side, 1 - side])
    return out[:len(x)]


# Which songs, where each starts, and how many seconds of it. None is all of it.
MENU = ["exhilarate", "neolith", "hotrock", "raving_energy_faster", "voltaic", "furious_freak", "airplane_mode", "omaha", "swansong", "nincompoop"]
STOPPAGE = ["metalmania", "pump", "rock_hybrid", "blown_away", "cool_rock"]


def songs():
    folder = ROOT / "assets" / "music"
    folder.mkdir(parents=True, exist_ok=True)
    jobs = []
    for name in MENU + STOPPAGE + ["kick_shock"]:
        jobs.append(subprocess.Popen(["ffmpeg", "-loglevel", "error", "-y", "-i", str(SRC / "music" / f"{name}.mp3"), "-vn", "-map_metadata", "-1",
                                      "-af", "silenceremove=start_periods=1:start_threshold=-50dB,loudnorm=I=-16:TP=-1.5:LRA=11", "-ar", str(RATE),
                                      "-c:a", "libvorbis", "-q:a", "4", str(folder / f"{name}.ogg")]))
        if len(jobs) % 5 == 0:
            for job in jobs:
                job.wait()
    for job in jobs:
        if job.wait():
            sys.exit("a song failed")
    print(f"{sum(f.stat().st_size for f in folder.glob('*.ogg')) / 1e6:.0f} MB of songs")


if __name__ == "__main__":
    asked = sys.argv[1:] or ["sounds", "songs"]
    if "sounds" in asked:
        sounds()
    if "songs" in asked:
        songs()
