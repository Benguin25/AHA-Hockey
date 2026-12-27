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


def ribbon(team, name, city, back, accent):
    """The message that runs round the LED boards, 26 x 0.9 m."""
    w, h = 4096, 144
    strip = Image.new("RGB", (w, h), back)
    d = ImageDraw.Draw(strip)
    crest = Image.open(os.path.join(OUT, f"crest_{team}.png")).resize((124, 124), Image.LANCZOS)
    x = 60
    for text, ink in ((f"LET'S GO {name}", (240, 246, 255)), ("MAKE SOME NOISE", accent), (f"{city} HOCKEY", (240, 246, 255))):
        strip.paste(crest, (int(x), 10), crest)
        f = font("BarlowCondensed-ExtraBold", 118)
        d.text((x + 170, h / 2 + 2), text, font=f, fill=ink, anchor="lm")
        x += w / 3
    strip.save(os.path.join(OUT, f"ribbon_{team}.png"))


def league_mark(size=1024):
    """AHA in heavy slanted letters over a blade of ice. White, for any background."""
    big = Image.new("RGBA", (size * 2, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(big)
    f = font("SairaCondensed-ExtraBold", int(size * 0.86))
    d.text((size, size * 0.43), "AHA", font=f, fill=(255, 255, 255, 255), anchor="mm")
    # Cut through all three letters, like a skate went over them.
    for i in range(3):
        y = size * (0.52 + 0.045 * i)
        d.line((0, y + size * 0.10, size * 2, y - size * 0.10), fill=(0, 0, 0, 0), width=int(size * (0.030 - 0.008 * i)))
    big = big.transform(big.size, Image.AFFINE, (1, 0.17, -size * 0.07, 0, 1, 0), Image.BICUBIC)
    g = font("BarlowCondensed-ExtraBold", int(size * 0.17))
    d = ImageDraw.Draw(big)
    x = size - (d.textlength("HOCKEY", font=g) + 5 * size * 0.10) / 2
    for letter in "HOCKEY":
        d.text((x, size * 0.90), letter, font=g, fill=(70, 185, 245, 255), anchor="lm")
        x += d.textlength(letter, font=g) + size * 0.10
    box = big.getbbox()
    return big.crop(box)


def ice_ads():
    """Four logos in one picture, for the ice between the blue lines. Each is 3 to 1."""
    w, h = 1536, 512
    sheet = Image.new("RGBA", (w * 2, h * 2), (0, 0, 0, 0))
    d = ImageDraw.Draw(sheet)

    def words(cx, cy, big, small, ink, face):
        a, b = font(face, 330 if len(big) < 8 else 250), font("BarlowCondensed-Bold", 110)
        d.text((cx, cy - 40), big, font=a, fill=ink, anchor="mm")
        d.text((cx, cy + 165), small, font=b, fill=ink, anchor="mm")

    words(w * 0.5, h * 0.5, "GLACIO", "ICE COLD COLA", (168, 22, 34, 255), "SairaCondensed-ExtraBold")
    words(w * 1.5, h * 1.5, "TUNDRATECH", "BUILT FOR THE COLD", (22, 30, 44, 255), "SairaCondensed-ExtraBold")
    mark = league_mark()
    ink = np.asarray(mark).copy()
    white = ink[..., 0] > 200
    ink[white, :3] = (18, 40, 92)
    mark = Image.fromarray(ink)
    mark.thumbnail((w - 120, h - 60), Image.LANCZOS)
    for cx, cy in ((w * 1.5, h * 0.5), (w * 0.5, h * 1.5)):
        sheet.paste(mark, (int(cx - mark.width / 2), int(cy - mark.height / 2)), mark)
    sheet.save(os.path.join(OUT, "ice_ads.png"))


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    ice_wear()
    ads()
    ribbon("krackers", "KRACKERS", "SEADDLE", (4, 14, 44), (70, 180, 240))
    ribbon("hotwings", "HOT WINGS", "DETOOT", (52, 6, 10), (255, 190, 70))
    ribbon("fryers", "FRYERS", "FILLYDELPHIA", (62, 20, 4), (255, 160, 60))
    ribbon("mild", "MILD", "MINNESNOWTA", (4, 34, 20), (228, 180, 110))
    ribbon("brewins", "BREWINS", "BAWSTON", (14, 14, 18), (255, 205, 40))
    ribbon("quacks", "QUACKS", "ANAHYPE", (28, 10, 52), (196, 160, 245))
    ribbon("shakes", "SHAKES", "SAN NOSE", (2, 36, 42), (80, 225, 220))
    ribbon("boilers", "BOILERS", "DEADMONTON", (24, 27, 33), (255, 110, 70))
    ice_ads()
    league_mark().save(os.path.join(OUT, "league.png"))
