"""Makes assets/fonts/Buttons.ttf: a picture for every button of a controller, as a letter, so
it can stand in any line of text. The letters on them are Barlow Condensed's, so this font
has the same licence (OFL 1.1). Run: python tools/make_button_font.py   (needs fonttools)

The numbers of the letters are the ones Pad.name_of asks for: FIRST, then 32 for each make.
"""
import math
import pathlib

from fontTools.fontBuilder import FontBuilder
from fontTools.pens.reverseContourPen import ReverseContourPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.ttLib import TTFont

HERE = pathlib.Path(__file__).resolve().parent.parent / "assets" / "fonts"
FACE = TTFont(HERE / "BarlowCondensed-ExtraBold.ttf")
LETTERS, NAMES = FACE.getGlyphSet(), FACE.getBestCmap()
FIRST = 0xE100
MIDDLE = 350
SIDE = 45


class Page:
    """One picture. Everything is put on the ink, or cut out of it."""

    def __init__(self, wide):
        self.wide = wide
        self.pen = TTGlyphPen(None)

    def _pen(self, cut):
        return ReverseContourPen(self.pen) if cut else self.pen

    def shape(self, points, cut=False):
        pen = self._pen(cut)
        if sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(points, points[1:] + points[:1])) > 0:
            points = points[::-1]
        pen.moveTo(points[0])
        for p in points[1:]:
            pen.lineTo(p)
        pen.closePath()

    def disc(self, x, y, r, cut=False):
        self.shape([(x + r * math.cos(i * math.tau / 72), y + r * math.sin(i * math.tau / 72)) for i in range(72)], cut)

    def box(self, x, y, w, h, corners, cut=False):
        """Corners: bottom left, bottom right, top right, top left."""
        points = []
        for (cx, cy, start), r in zip([(x, y, 180), (x + w, y, 270), (x + w, y + h, 0), (x, y + h, 90)], corners):
            mx, my = cx + (r if cx == x else -r), cy + (r if cy == y else -r)
            points += [(mx + r * math.cos(math.radians(start + a)), my + r * math.sin(math.radians(start + a))) for a in range(0, 91, 9)] if r else [(cx, cy)]
        self.shape(points, cut)

    def line(self, a, b, thick, cut=False):
        d = math.dist(a, b)
        x, y = (b[0] - a[0]) / d * thick / 2, (b[1] - a[1]) / d * thick / 2
        self.shape([(a[0] - y, a[1] + x), (b[0] - y, b[1] + x), (b[0] + y, b[1] - x), (a[0] + y, a[1] - x)], cut)

    def words(self, words, tall):
        size = tall / 700
        wide = sum(LETTERS[NAMES[ord(c)]].width for c in words) * size
        x = (self.wide - wide) / 2
        for c in words:
            glyph = LETTERS[NAMES[ord(c)]]
            glyph.draw(TransformPen(ReverseContourPen(self.pen), (size, 0, 0, size, x, MIDDLE - tall / 2)))
            x += glyph.width * size


def face(words="", sign=""):
    p = Page(900 + SIDE * 2)
    x, y = p.wide / 2, MIDDLE
    p.disc(x, y, 450)
    if words:
        p.words(words, 560)
    if sign == "cross":
        a, b = 235, 52
        q = [(0, b * 1.414), (a - b, a + b), (a + b, a - b), (b * 1.414, 0), (a + b, b - a), (a - b, -a - b),
             (0, -b * 1.414), (b - a, -a - b), (-a - b, b - a), (-b * 1.414, 0), (-a - b, a - b), (b - a, a + b)]
        p.shape([(x + i, y + j) for i, j in q], True)
    elif sign == "circle":
        p.disc(x, y, 290, True)
        p.disc(x, y, 190)
    elif sign == "square":
        for r, cut in ((255, True), (155, False)):
            p.shape([(x - r, y - r), (x + r, y - r), (x + r, y + r), (x - r, y + r)], cut)
    elif sign == "triangle":
        for r, cut in ((345, True), (175, False)):
            p.shape([(x + r * math.cos(math.radians(a)), y - 55 + r * math.sin(math.radians(a))) for a in (90, 210, 330)], cut)
    return p


def shoulder(words, trigger):
    p = Page(1080 + SIDE * 2)
    right = words[0] == "R"
    near, far = (330, 130) if trigger else (130, 130)
    top = (near, far) if right else (far, near)
    low = 70 if trigger else 130
    tall = 860 if trigger else 700
    p.box(SIDE, MIDDLE - tall / 2, 1080, tall, (low, low, top[0], top[1]))
    p.words(words, 480)
    return p


def stick(words):
    p = Page(960 + SIDE * 2)
    p.disc(p.wide / 2, MIDDLE, 480)
    p.disc(p.wide / 2, MIDDLE, 420, True)
    p.disc(p.wide / 2, MIDDLE, 370)
    p.words(words, 370)
    return p


def pad(way):
    p = Page(900 + SIDE * 2)
    x, y, a, b = p.wide / 2, MIDDLE, 450, 155
    p.shape([(x + i, y + j) for i, j in [(-b, a), (b, a), (b, b), (a, b), (a, -b), (b, -b), (b, -a), (-b, -a), (-b, -b), (-a, -b), (-a, b), (-b, b)]])
    for i, j in ((0, 1), (0, -1), (-1, 0), (1, 0)):
        if (i, j) != way:
            c = 102
            mid, long = 282, 113
            w, h = (long, c) if i else (c, long)
            p.shape([(x + i * mid - w, y + j * mid - h), (x + i * mid + w, y + j * mid - h), (x + i * mid + w, y + j * mid + h), (x + i * mid - w, y + j * mid + h)], True)
    return p


def small(what):
    p = Page(900 + SIDE * 2)
    x, y = p.wide / 2, MIDDLE
    if what in ("view", "menu"):
        p.disc(x, y, 450)
    else:
        p.box(x - 240, y - 420, 480, 840, (240,) * 4)
    if what in ("menu", "options"):
        w = 230 if what == "menu" else 140
        for j in (-140, 0, 140):
            p.box(x - w, y + j - 38, w * 2, 76, (0,) * 4, True)
    elif what == "view":
        p.box(x - 60, y - 210, 280, 260, (0,) * 4, True)
        p.box(x + 5, y - 145, 150, 130, (0,) * 4)
        p.shape([(x - 220, y + 210), (x - 220, y - 50), (x - 110, y - 50), (x - 110, y + 105), (x + 60, y + 105), (x + 60, y + 210)], True)
    else:
        for a, b in (((-130, 60), (-75, -110)), ((0, 130), (0, -110)), ((130, 60), (75, -110))):
            p.line((x + a[0], y + a[1]), (x + b[0], y + b[1]), 72, True)
    return p


WAYS = [pad((0, 1)), pad((0, -1)), pad((-1, 0)), pad((1, 0))]
# In the order of Pad.NAMES.
XBOX = [face("A"), face("B"), face("X"), face("Y"), small("view"), small("menu"), stick("LS"), stick("RS"), shoulder("LB", False), shoulder("RB", False),
        *WAYS, shoulder("LT", True), shoulder("RT", True)]
SONY = [face(sign="cross"), face(sign="circle"), face(sign="square"), face(sign="triangle"), small("create"), small("options"), stick("L3"), stick("R3"),
        shoulder("L1", False), shoulder("R1", False), *WAYS, shoulder("L2", True), shoulder("R2", True)]

glyphs, widths, letters = {".notdef": TTGlyphPen(None).glyph()}, {".notdef": 500}, {}
for make, pages in enumerate((XBOX, SONY)):
    for i, page in enumerate(pages):
        name = f"button{make}_{i}"
        letters[FIRST + make * 32 + i] = name
        if not hasattr(page, "glyph"):
            page.glyph = page.pen.glyph()  # The arrows are the same on both.
        glyphs[name] = page.glyph
        widths[name] = round(page.wide)
for g in glyphs.values():
    if g.numberOfContours > 0:
        g.coordinates.toInt()
font = FontBuilder(1000, isTTF=True)
font.setupGlyphOrder(list(glyphs))
font.setupCharacterMap(letters)
font.setupGlyf(glyphs)
font.setupHorizontalMetrics({n: (w, getattr(font.font["glyf"][n], "xMin", 0) or 0) for n, w in widths.items()})
font.setupHorizontalHeader(ascent=1000, descent=-200)
font.setupNameTable({"familyName": "AHA Buttons", "styleName": "Regular", "licenseDescription": "SIL Open Font License 1.1. Letters from Barlow Condensed."})
font.setupOS2(sTypoAscender=1000, sTypoDescender=-200, usWinAscent=1000, usWinDescent=200)
font.setupPost()
font.save(HERE / "Buttons.ttf")
print(len(letters), "buttons")
