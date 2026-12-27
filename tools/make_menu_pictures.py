"""Cuts the pictures for the boxes and the lists into assets/menu.

They are photographs of our own game, taken for the menu mockups. Those lie in
screenshots/mockups/new, on Ben's PC only. The empty rinks behind the team select
come from menu_photos.tscn.
Needs Pillow.
"""
import os

from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
FROM = os.path.join(ROOT, "screenshots", "mockups", "new", "ph")
TO = os.path.join(ROOT, "assets", "menu")

# Boxes: photo, size of the box, how much of the height to keep, where the middle is.
TILES = {
    "play": ("act_04", (967, 833), 0.95, 0.70, 0.55),
    "online": ("faceoff", (778, 404), 0.72, 0.50, 0.55),
    "practice": ("act_05", (247, 405), 0.80, 0.48, 0.58),
    "tutorial": ("low", (247, 405), 0.72, 0.71, 0.56),
    "settings": ("helmet_1", (247, 405), 0.78, 0.60, 0.56),
    "host": ("act_01", (880, 674), 0.88, 0.53, 0.55),
    "join": ("act_03", (576, 674), 0.88, 0.52, 0.56),
}
# Lists: photo, where the man is, how much of the width to keep, where the middle of the height is.
LISTS = {
    "versus": ("act_05", 0.62, 0.90, 0.55),
    "players": ("lineup_0", 0.5, 0.72, 0.52),
    "level": ("low", 0.68, 0.94, 0.5),
    "periods": ("faceoff", 0.5, 0.72, 0.55),
    "penalties": ("act_02", 0.62, 0.8, 0.45),
    "offside": ("act_01", 0.52, 0.72, 0.5),
    "icing": ("rink_1", 0.6, 0.72, 0.6),
    "sound": ("act_04", 0.8, 0.9, 0.5),
    "crowd": ("rink_0", 0.52, 0.7, 0.45),
    "graphics": ("helmet_0", 0.62, 0.9, 0.5),
    "screen": ("hero_wide", 0.69, 0.8, 0.5),
    "controls": ("lineup_1", 0.5, 0.7, 0.5),
}


def cut(im, left, top, wide, high, size, name):
    left = max(0, min(im.width - wide, left))
    top = max(0, min(im.height - high, top))
    im.crop((round(left), round(top), round(left + wide), round(top + high))).resize(size, Image.LANCZOS).save(os.path.join(TO, name + ".jpg"), quality=90)


os.makedirs(TO, exist_ok=True)
for name, (src, (w, h), keep, x, y) in TILES.items():
    im = Image.open(os.path.join(FROM, src + ".jpg")).convert("RGB")
    high = im.height * keep
    wide = high * w / h
    cut(im, x * im.width - wide / 2, y * im.height - high / 2, wide, high, (round(w * 1.2), round(h * 1.2)), name)
for name, (src, x, keep, y) in LISTS.items():
    im = Image.open(os.path.join(FROM, src + ".jpg")).convert("RGB")
    w, h = im.width * keep, im.height * keep
    cut(im, x * im.width - 0.69 * w, y * im.height - h / 2, w, h, (1920, 1080), name)
