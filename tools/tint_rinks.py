"""Makes the picture of the empty rink for teams that have none, without drawing the arena.

    python tools/tint_rinks.py [--check]

tools/menu_photos.tscn takes the real ones, but needs a graphics card. All of them show the
same rink and differ only in the colour of the team's lamp (glow_colour in the team file).
So how each pixel answers to red, green and blue light is worked out from the photographs
in PHOTOS, and new colours follow from that. --check leaves each photograph out in turn and says how far
off its made-up twin is.
"""
import glob, os, re, sys

import numpy as np
from PIL import Image, ImageFilter

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
PHOTOS = ["krackers", "hotwings", "fryers", "mild", "brewins", "quacks", "shakes", "boilers"]
PULL = 0.02


def glow(team):
    with open(os.path.join(ROOT, "data", "teams", team + ".tres"), encoding="utf8") as f:
        r, g, b = re.search(r"^glow_colour = Color\((.*), 1\)", f.read(), re.M)[1].split(",")
    return np.array([1.0, float(r) ** 2.2, float(g) ** 2.2, float(b) ** 2.2])


def picture(team):
    return os.path.join(ROOT, "assets", "menu", f"rink_{team}.jpg")


def shares(known, wanted):
    """How much of each photograph goes into the new one: least squares, pulled a little to the middle."""
    a = np.stack([glow(t) for t in known])
    return glow(wanted) @ np.linalg.solve(a.T @ a + PULL * np.diag([0, 1, 1, 1]), a.T)


def moving(known, photos):
    """1 where the lit boards ran on between two photographs: no lamp explains those."""
    miss = sum(np.abs(sum(w * photos[k] for w, k in zip(shares(known, t), known)) - photos[t]).max(axis=2) for t in known) / len(known)
    miss[miss.shape[0] // 4:] = 0
    spots = Image.fromarray(((miss > 0.02) * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(25)).filter(ImageFilter.GaussianBlur(8))
    return np.asarray(spots, np.float32)[..., None] / 255


def made(known, photos, wanted):
    light = sum(w * photos[t] for w, t in zip(shares(known, wanted), known))
    boards = moving(known, photos)
    light = light * (1 - boards) + photos[known[-1]] * boards
    return np.clip(light, 0, 1) ** (1 / 2.2) * 255


photos = {t: (np.asarray(Image.open(picture(t)).convert("RGB"), np.float32) / 255) ** 2.2 for t in PHOTOS}
if "--check" in sys.argv:
    for t in PHOTOS:
        real = photos[t] ** (1 / 2.2) * 255
        off = np.abs(made([k for k in PHOTOS if k != t], photos, t) - real)
        nearest = min(np.abs(photos[k] ** (1 / 2.2) * 255 - real).mean() for k in PHOTOS if k != t)
        print("%-10s off by %.1f of 255 on average, worst 1%% %.0f. The most similar photograph is off by %.1f" % (t, off.mean(), np.percentile(off, 99), nearest))
else:
    for file in sorted(glob.glob(os.path.join(ROOT, "data", "teams", "*.tres"))):
        team = os.path.basename(file)[:-5]
        if team not in PHOTOS:
            Image.fromarray(made(PHOTOS, photos, team).round().astype(np.uint8)).save(picture(team), quality=90)
