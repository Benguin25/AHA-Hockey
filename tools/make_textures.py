"""Draws the textures in assets/textures: ice wear and board ads. Needs numpy and Pillow.

Everything is made here from maths and two open-licence fonts. No outside pictures.
"python tools/make_textures.py ribbons" draws only the teams' ribbons, or those of the teams named after it.
"""
import math
import os
import sys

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


# What each ribbon says, its background and its second colour.
RIBBONS = {
    "nation_canada": ("EH TEAM", "CANUCKIA", (60, 7, 12), (255, 130, 130)),
    "nation_usa": ("CHEESEBURGERS", "UNITED SKATES", (8, 18, 52), (255, 120, 130)),
    "nation_russia": ("BEAR HUGS", "RUSHIN'", (56, 6, 12), (255, 200, 96)),
    "nation_finland": ("SAUNA BOYS", "FINISHLAND", (8, 28, 66), (150, 200, 255)),
    "nation_sweden": ("MEATBALLS", "SWEETEN", (8, 32, 66), (255, 214, 60)),
    "nation_czechia": ("BOUNCY CZECHS", "CZECH REPUBLICK", (12, 22, 56), (255, 130, 140)),
    "nation_switzerland": ("HOLEY CHEESES", "SWISSERLAND", (62, 8, 12), (255, 216, 96)),
    "nation_germany": ("BRATWURSTS", "GERMANNY", (16, 16, 18), (255, 210, 60)),
    "krackers": ("KRACKERS", "SEADDLE", (4, 14, 44), (70, 180, 240)),
    "hotwings": ("HOT WINGS", "DETOOT", (52, 6, 10), (255, 190, 70)),
    "fryers": ("FRYERS", "FILLYDELPHIA", (62, 20, 4), (255, 160, 60)),
    "mild": ("MILD", "MINNESNOWTA", (4, 34, 20), (228, 180, 110)),
    "brewins": ("BREWINS", "BAWSTON", (14, 14, 18), (255, 205, 40)),
    "quacks": ("QUACKS", "ANAHYPE", (28, 10, 52), (196, 160, 245)),
    "shakes": ("SHAKES", "SAN NOSE", (2, 36, 42), (80, 225, 220)),
    "boilers": ("BOILERS", "DEADMONTON", (24, 27, 33), (255, 110, 70)),
    "savers": ("SAVERS", "BUFFALOAF", (7, 22, 45), (131, 159, 255)),
    "flans": ("FLANS", "COWGARY", (61, 13, 13), (255, 133, 94)),
    "candycanes": ("CANDY CANES", "CAROWHINER", (64, 7, 14), (255, 112, 121)),
    "backhoes": ("BACKHOES", "CHICAGOOSE", (57, 9, 13), (255, 144, 102)),
    "avalunch": ("AVALUNCH", "COLORODEO", (39, 13, 22), (207, 140, 178)),
    "jorts": ("BLUE JORTS", "CLUMSYBUS", (9, 21, 39), (140, 169, 255)),
    "stares": ("STARES", "DULLEST", (0, 35, 25), (121, 255, 178)),
    "pancakes": ("PANCAKES", "FLOORIDA", (61, 9, 18), (255, 169, 140)),
    "rings": ("RINGS", "LOUD ANGELES", (12, 12, 13), (226, 232, 255)),
    "canoedians": ("CANOEDIANS", "MOANREAL", (60, 9, 17), (255, 121, 140)),
    "breadators": ("BREADATORS", "GNASHVILLE", (76, 62, 17), (255, 221, 131)),
    "evileggs": ("EVIL EGGS", "NEW JERKY", (63, 7, 11), (255, 106, 102)),
    "eyelanders": ("EYELANDERS", "NEW YUCK", (0, 32, 55), (121, 178, 255)),
    "strangers": ("STRANGERS", "NEW YOLK", (7, 27, 57), (131, 159, 255)),
    "cinnators": ("CINNATORS", "OTTAWAFFLE", (13, 12, 12), (255, 150, 131)),
    "pigeons": ("PIGEONS", "PITSBURGHER", (13, 13, 13), (255, 226, 140)),
    "boos": ("BOOS", "ST. LOUSY", (7, 29, 54), (140, 178, 255)),
    "lightbulbs": ("LIGHTBULBS", "TAMPER BAY", (5, 24, 44), (178, 213, 255)),
    "leaks": ("MAPLE LEAKS", "TORONTOE", (5, 21, 45), (150, 188, 255)),
    "manmoths": ("MAN MOTHS", "UTAAAH", (10, 11, 13), (169, 217, 255)),
    "coconuts": ("COCONUTS", "VANCOUCH", (0, 25, 41), (121, 236, 198)),
    "knits": ("GOLDEN KNITS", "LOST WAGES", (45, 39, 25), (255, 226, 159)),
    "bottlecaps": ("BOTTLECAPS", "WASHINGTUB", (63, 9, 16), (255, 131, 140)),
    "jetlags": ("JET LAGS", "WHINNYPEG", (6, 19, 34), (150, 198, 255)),
}


def ribbons():
    for team, words in RIBBONS.items():
        if len(sys.argv) < 3 or team in sys.argv[2:]:
            ribbon(team, *words)


# The season the rosters are from: AHA Hockey 26 is 2025-26.
YEAR = "26"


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
    words, gap = "HOCKEY " + YEAR, size * 0.055
    x = size - (d.textlength(words, font=g) + (len(words) - 1) * gap) / 2
    for i, letter in enumerate(words):
        d.text((x, size * 0.90), letter, font=g, fill=(70, 185, 245, 255) if i < 6 else (255, 190, 60, 255), anchor="lm")
        x += d.textlength(letter, font=g) + gap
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
    if sys.argv[1:] == ["mark"]:
        ice_ads()
        league_mark().save(os.path.join(OUT, "league.png"))
        sys.exit()
    if sys.argv[1:] == ["ribbons"]:
        ribbons()
        sys.exit()
    ice_wear()
    ads()
    ribbons()
    ice_ads()
    league_mark().save(os.path.join(OUT, "league.png"))
