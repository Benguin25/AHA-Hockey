"""Cuts the pictures for the main screen and the settings lists into assets/menu.

They are photographs of our own game, taken for the menu mockups. Those lie in
screenshots/mockups, on Ben's PC only. The team pictures come from menu_photos.tscn.
Needs Pillow.
"""
import os

from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
FROM = os.path.join(ROOT, "screenshots", "mockups")
TO = os.path.join(ROOT, "assets", "menu")

# Main screen: size of the box, height of the whole picture in it, where the man is.
TILES = {
    "play": (967, 833, 967, 0.61),
    "online": (778, 404, 702, 0.46),
    "practice": (247, 405, 648, 0.50),
    "tutorial": (247, 405, 581, 0.47),
    "settings": (247, 405, 526, 0.46),
}
# Settings: picture, where the man is, how much of the width to keep, where the middle of the height is.
LISTS = {
    "players": ("source/ph/lineup_0", 0.5, 0.72, 0.52),
    "level": ("round3/ph/low", 0.68, 0.94, 0.5),
    "periods": ("source/ph/faceoff", 0.5, 0.72, 0.55),
    "penalties": ("source/ph/act_02", 0.6, 0.8, 0.45),
    "offside": ("source/ph/news_23", 0.47, 0.66, 0.52),
    "icing": ("source/ph/news_04", 0.5, 0.7, 0.5),
    "sound": ("source/ph/act_04", 0.46, 0.75, 0.45),
    "crowd": ("source/ph/news_02", 0.52, 0.75, 0.4),
    "graphics": ("source/ph/helmet_1", 0.6, 0.9, 0.5),
    "screen": ("source/ph/hero_wide", 0.69, 0.8, 0.5),
    "controls": ("source/ph/news_16", 0.52, 0.7, 0.5),
}


def cut(im, left, top, wide, high, size, name):
    left = max(0, min(im.width - wide, left))
    top = max(0, min(im.height - high, top))
    im.crop((round(left), round(top), round(left + wide), round(top + high))).resize(size, Image.LANCZOS).save(os.path.join(TO, name + ".jpg"), quality=90)


os.makedirs(TO, exist_ok=True)
for name, (w, h, whole, x) in TILES.items():
    im = Image.open(os.path.join(FROM, "final", name + ".jpg")).convert("RGB")
    k = im.height / whole
    cut(im, x * im.width - w * k / 2, (im.height - h * k) / 2, w * k, h * k, (round(w * 1.2), round(h * 1.2)), name)
for name, (src, x, keep, y) in LISTS.items():
    im = Image.open(os.path.join(FROM, src + ".jpg")).convert("RGB")
    w, h = im.width * keep, im.height * keep
    cut(im, x * im.width - 0.69 * w, y * im.height - h / 2, w, h, (1920, 1080), name)
