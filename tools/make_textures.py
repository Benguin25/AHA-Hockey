"""Draws the textures in assets/textures: ice wear and board ads. Needs numpy and Pillow.

Everything is made here from maths and two open-licence fonts. No outside pictures.
"""
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.join(os.path.dirname(__file__), "..", "assets")
OUT = os.path.join(ROOT, "textures")


def font(name, size):
    return ImageFont.truetype(os.path.join(ROOT, "fonts", name + ".ttf"), size)


def wrapped(size, draw_one):
    """Runs a drawing on a picture that tiles."""
    big = Image.new("L", (size * 3, size * 3), 0)
    draw_one(ImageDraw.Draw(big))
    a = np.asarray(big, dtype=np.float32)
    out = np.zeros((size, size), np.float32)
    for i in range(3):
        for j in range(3):
            out = np.maximum(out, a[i * size:(i + 1) * size, j * size:(j + 1) * size])
    return out


def ice_wear():
    """R: skate scratches. G: snow and scuffed patches. B: fine grain. Tiles every 14 m."""
    size, rng = 2048, np.random.default_rng(7)

    def scratches(count, width, strength, reach):
        def go(d):
            for _ in range(count):
                x, y = rng.uniform(size, size * 2, 2)
                radius = rng.uniform(150, 2200)
                start = rng.uniform(0, 360)
                sweep = min(math.degrees(rng.uniform(*reach) / radius), 200)
                shade = int(255 * strength * rng.uniform(0.25, 1.0))
                cx, cy = x + radius * math.cos(math.radians(start + 180)), y + radius * math.sin(math.radians(start + 180))
                d.arc((cx - radius, cy - radius, cx + radius, cy + radius), start, start + sweep, fill=shade, width=width)
        return wrapped(size, go)

    fine = scratches(2600, 1, 0.55, (60, 420))
    deep = scratches(170, 2, 1.0, (120, 700))
    red = np.maximum(fine, deep)

    def cloud(blur, seed):
        noise = np.random.default_rng(seed).normal(size=(size, size))
        f = np.fft.fft2(noise)
        k = np.hypot(np.fft.fftfreq(size)[:, None], np.fft.fftfreq(size)[None, :])
        n = np.fft.ifft2(f * np.exp(-(k * blur) ** 2)).real
        return (n - n.min()) / (n.max() - n.min())

    snow = np.clip(cloud(160, 1) * 0.65 + cloud(28, 2) * 0.35, 0, 1)
    snow = np.clip((snow - 0.35) / 0.35, 0, 1) * 255
    grain = cloud(2.0, 3) * 255
    Image.fromarray(np.stack([red, snow, grain], axis=-1).astype(np.uint8)).save(os.path.join(OUT, "ice_wear.png"))


ADS = [
    ("GLACIO", "COLA", (178, 22, 34), (250, 248, 244), "SairaCondensed-ExtraBold"),
    ("PLONK'S", "HARDWARE", (246, 246, 244), (20, 58, 112), "BarlowCondensed-ExtraBold"),
    ("TUNDRATECH", "", (246, 246, 244), (18, 20, 24), "SairaCondensed-ExtraBold"),
    ("ICEBOX", "PIZZA", (246, 246, 244), (196, 58, 20), "BarlowCondensed-ExtraBold"),
    ("QUILLFORD", "BANK", (16, 74, 62), (240, 242, 236), "BarlowCondensed-Bold"),
    ("BIG MOOSE", "DONUTS", (246, 246, 244), (112, 52, 20), "SairaCondensed-ExtraBold"),
    ("HARBOUR", "AIR", (22, 48, 104), (240, 244, 250), "BarlowCondensed-Bold"),
    ("SNOWPLOW", "RADIO 98.3", (246, 246, 244), (24, 26, 30), "BarlowCondensed-ExtraBold"),
]


def ads():
    """One strip, eight made-up sponsors. Each is 512 x 96, for a 4.6 x 0.86 m board."""
    w, h = 512 * 2, 96 * 2
    strip = Image.new("RGB", (w * len(ADS), h), (246, 246, 244))
    d = ImageDraw.Draw(strip)
    for i, (big, small, back, ink, face) in enumerate(ADS):
        x = i * w
        if back[0] < 240 or back[1] < 240:
            d.rectangle((x + 60, 14, x + w - 60, h - 14), fill=back)
        a = font(face, 132)
        b = font(face, 62)
        wide = d.textlength(big, font=a)
        extra = d.textlength(small, font=b) + 22 if small else 0
        at = x + (w - wide - extra) / 2
        d.text((at, h / 2), big, font=a, fill=ink, anchor="lm")
        if small:
            d.text((at + wide + 22, h / 2 + 41), small, font=b, fill=ink, anchor="ls")
    strip.save(os.path.join(OUT, "board_ads.png"))


def ribbon():
    """The message that runs round the LED boards, 26 x 0.9 m."""
    w, h = 4096, 144
    strip = Image.new("RGB", (w, h), (4, 14, 44))
    d = ImageDraw.Draw(strip)
    crest = Image.open(os.path.join(OUT, "crest_breakers.png")).resize((124, 124), Image.LANCZOS)
    x = 60
    for text, ink in (("LET'S GO BREAKERS", (240, 246, 255)), ("MAKE SOME NOISE", (70, 180, 240)), ("IRONPORT HOCKEY", (240, 246, 255))):
        strip.paste(crest, (int(x), 10), crest)
        f = font("BarlowCondensed-ExtraBold", 118)
        d.text((x + 170, h / 2 + 2), text, font=f, fill=ink, anchor="lm")
        x += w / 3
    strip.save(os.path.join(OUT, "ribbon.png"))


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    ice_wear()
    ads()
    ribbon()
