"""Draws the pattern of every team's rink into assets/textures/patterns: the joke in its name,
white on black, repeating without a seam. Ice, boards and banners take their colours
from the team file (data/rink_look.gd). Our own drawings. Needs Pillow.

    python tools/make_patterns.py [team ...]
"""
import math
import os
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFont

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets")
OUT = os.path.join(ROOT, "textures", "patterns")
BIG, SIZE = 1024, 256
FONT = os.path.join(ROOT, "fonts", "SairaCondensed-ExtraBold.ttf")


class Tile:
    """A picture whose edges meet: everything is drawn nine times, one tile apart."""

    def __init__(self, ground=0):
        self.ground = Image.new("L", (BIG, BIG), ground)

    def put(self, draw_one, fill=255):
        """Lays down what draw_one paints. Dark paint cuts holes in what is there."""
        big = Image.new("L", (BIG * 3, BIG * 3), 0)
        draw_one(ImageDraw.Draw(big))
        mask = Image.new("L", (BIG, BIG), 0)
        for i in range(3):
            for j in range(3):
                mask = ImageChops.lighter(mask, big.crop((i * BIG, j * BIG, (i + 1) * BIG, (j + 1) * BIG)))
        self.ground.paste(fill, (0, 0), mask)

    def shape(self, points, at=(.5, .5), size=1.0, turn=0.0, fill=255):
        c, s = math.cos(turn), math.sin(turn)
        spots = [((1 + at[0] + (x * c - y * s) * size) * BIG, (1 + at[1] + (x * s + y * c) * size) * BIG) for x, y in points]
        self.put(lambda d: d.polygon(spots, fill=255), fill)

    def round(self, at, rx, ry=None, fill=255):
        ry = rx if ry is None else ry
        x, y = (1 + at[0]) * BIG, (1 + at[1]) * BIG
        self.put(lambda d: d.ellipse((x - rx * BIG, y - ry * BIG, x + rx * BIG, y + ry * BIG), fill=255), fill)

    def line(self, points, width, fill=255):
        spots = [((1 + x) * BIG, (1 + y) * BIG) for x, y in points]
        def one(d):
            d.line(spots, fill=255, width=int(width * BIG), joint="curve")
            r = width * BIG / 2
            for x, y in (spots[0], spots[-1]):
                d.ellipse((x - r, y - r, x + r, y + r), fill=255)
        self.put(one, fill)

    def word(self, text, at, size, fill=255):
        f = ImageFont.truetype(FONT, int(size * BIG))
        self.put(lambda d: d.text(((1 + at[0]) * BIG, (1 + at[1]) * BIG), text, font=f, fill=255, anchor="mm"), fill)


def curve(fn, a, b, n=80):
    return [fn(a + (b - a) * i / n) for i in range(n + 1)]


def ring(tile, at, r, width, fill=255):
    tile.line(curve(lambda a: (at[0] + r * math.cos(a), at[1] + r * math.sin(a)), 0, 2 * math.pi), width, fill)


def star(points, r=1.0, inner=.42):
    return [((r if i % 2 == 0 else r * inner) * math.sin(math.pi * i / points), -(r if i % 2 == 0 else r * inner) * math.cos(math.pi * i / points)) for i in range(points * 2)]


BRICK = ((.25, .25), (.75, .75))


def avalunch(p):  # Peaks with snow on them.
    for x, y in ((.25, .5), (.75, 1.0)):
        p.shape([(-.25, 0), (0, -.40), (.25, 0)], (x, y))
        p.shape([(-.115, -.18), (-.06, -.22), (-.02, -.17), (.03, -.23), (.07, -.18), (.115, -.18), (.25, 0), (-.25, 0)], (x, y), fill=90)


def backhoes(p):  # The tape round a building site.
    for i in (0, 1):
        p.shape([(i, 0), (i + .5, 0), (i - .5, 1), (i - 1, 1)], (0, 0))


def boilers(p):  # Riveted plates.
    p.line([(0, 0), (1, 0)], .02)
    p.line([(0, .5), (1, .5)], .02)
    p.line([(.0, 0), (.0, .5)], .02)
    p.line([(.5, .5), (.5, 1)], .02)
    for i in range(8):
        for y in (.06, .44, .56, .94):
            p.round(((i + .5) / 8, y), .022)


def ghost(p, at, s):
    body = curve(lambda a: (-.5 * math.cos(a), -.1 - .5 * math.sin(a)), 0, math.pi) + [(.5, .6), (.33, .45), (.17, .6), (0, .45), (-.17, .6), (-.33, .45), (-.5, .6)]
    p.shape(body, at, s)
    for x in (-.17, .17):
        p.round((at[0] + x * s, at[1] - .12 * s), .075 * s, .11 * s, 0)
    p.round((at[0], at[1] + .14 * s), .08 * s, .11 * s, 0)


def boos(p):
    ghost(p, (.25, .25), .36)
    ghost(p, (.75, .75), .36)


def bottlecaps(p):
    for at in BRICK:
        p.shape([(r * math.cos(a), r * math.sin(a)) for i in range(42) for a, r in [(math.pi * i / 21, .21 if i % 2 else .18)]], at)
        ring(p, at, .125, .018, 0)
        p.shape(star(5, .07), at, fill=0)


def toast(p, at, s, fill=255):
    p.shape([(-.42, .5), (-.42, -.08), (-.52, -.22), (-.42, -.42), (-.2, -.5), (.2, -.5), (.42, -.42), (.52, -.22), (.42, -.08), (.42, .5)], at, s, fill=fill)


def breadators(p):  # Toast with a bite out of it.
    for at in BRICK:
        toast(p, at, .40)
        toast(p, at, .30, 110)
        for i in range(3):
            p.round((at[0] + .20 - .02 * (i == 1), at[1] - .10 + .075 * i), .05, fill=0)


def brewins(p):  # Bubbles going up.
    for x, y, r in ((.2, .2, .13), (.62, .08, .07), (.8, .38, .15), (.42, .52, .09), (.14, .72, .11), (.6, .8, .13), (.9, .88, .05), (.34, .9, .05), (.5, .3, .045)):
        ring(p, (x, y), r, .024)
        p.round((x - r * .35, y - r * .35), r * .18)


def candycanes(p):
    for i in (-1, 0, 1, 2):
        for off, wide in ((0, .30), (.42, .07), (.60, .07)):
            p.shape([(off, 1), (off + wide, 1), (off + wide - 1, 0), (off - 1, 0)], (i, 0))


def canoedians(p):  # The water, and a paddle now and then.
    for k in range(4):
        y = (k + .5) / 4
        p.line(curve(lambda x: (x, y + .045 * math.sin(4 * math.pi * x + k * math.pi)), 0, 1), .04)


def cinnators(p):  # Swirls.
    for at in BRICK:
        p.line(curve(lambda a: (at[0] + .0105 * a * math.cos(a), at[1] + .0105 * a * math.sin(a)), 0, 6.4 * math.pi, 160), .034)


def coconuts(p):  # Palm leaves.
    for (x, y), turn in zip(BRICK, (.6, -.6)):
        c, s = math.cos(turn), math.sin(turn)
        at = lambda u, v: (x + u * c - v * s, y + u * s + v * c)
        p.line([at(-.27, 0), at(.27, 0)], .018)
        for i in range(9):
            u = -.22 + i * .055
            r = .17 * math.cos((i - 3.4) / 6.5 * 1.4)
            for way in (-1, 1):
                p.shape([at(u, 0), at(u + .03, way * r * .55), at(u + .10, way * r), at(u + .05, way * r * .4)], (0, 0))


def evileggs(p):  # Horned.
    for at in BRICK:
        egg = curve(lambda a: (.135 * math.sin(a) * (1 + .16 * math.cos(a) * -1 * -1), -.18 * math.cos(a) * (1 if math.cos(a) < 0 else 1.08)), 0, 2 * math.pi)
        p.shape(egg, at)
        for way in (-1, 1):
            p.shape([(.05 * way, -.17), (.12 * way, -.12), (.17 * way, -.25)], at)
            p.shape([(.02 * way, -.02), (.09 * way, -.065), (.08 * way, .01)], at, fill=0)
        p.shape([(-.07, .05), (.07, .05), (.035, .10), (0, .06), (-.035, .10)], at, fill=0)


def eyelanders(p):
    for at in BRICK:
        lens = curve(lambda x: (x, -.12 * math.cos(x / .23 * math.pi / 2)), -.23, .23) + curve(lambda x: (x, .12 * math.cos(x / .23 * math.pi / 2)), .23, -.23)
        p.shape(lens, at)
        p.round(at, .085, fill=0)
        p.round(at, .055, fill=170)
        p.round(at, .026, fill=0)


def flans(p):  # Flames from below.
    for i, (h, y) in enumerate(((.40, .5), (.30, .5), (.40, 1), (.30, 1))):
        x = (.25, .75, .0, .5)[i]
        p.shape([(-.25, 0), (-.19, -h * .45), (-.10, -h * .30), (-.02, -h), (.07, -h * .5), (.12, -h * .62), (.25, 0)], (x, y))
        p.shape([(-.12, 0), (-.05, -h * .32), (.0, -h * .5), (.05, -h * .25), (.12, 0)], (x, y), fill=70)


def fryers(p):  # Fries standing up, none as long as the next.
    for i, (top, end) in enumerate(((.05, .62), (.22, .78), (.0, .5), (.35, .92), (.12, .7), (.42, 1.0))):
        x = (i + .5) / 6
        p.shape([(-.052, top), (.052, top), (.052, end), (-.052, end)], (x, 0))
        p.shape([(.018, top + .02), (.052, top), (.052, end), (.018, end)], (x, 0), fill=150)


def hotwings(p):  # A chicken's wings, spread. Drumsticks looked like something else.
    size = 1.25
    for at, side in zip(BRICK, (1, -1)):
        q = lambda x, y: (at[0] + x * side * size, at[1] + y * size)

        def feather(root, turn, long, wide, fill):
            c, s = math.cos(turn), math.sin(turn)
            bulge = lambda t: wide * math.sin(math.pi * (t ** .8 * .93 + .07))
            edge = curve(lambda t: (t, bulge(t)), 0, 1, 20) + curve(lambda t: (t, -bulge(t)), 1, 0, 20)
            p.shape([q(root[0] + c * long * t - s * w, root[1] + s * long * t + c * w) for t, w in edge], (0, 0), fill=fill)

        for i in range(6):
            root, turn, long = (-.12 + .04 * i, -.09 - .006 * i), math.radians(100 - 17 * i), .17 + .02 * i
            feather(root, turn, long, .047, 0)
            feather(root, turn, long - .012, .034, 255)
        p.line([q(-.15, -.08), q(-.05, -.125), q(.10, -.125)], .075 * size)


def jetlags(p):
    plane = [(0, -.22), (.03, -.15), (.03, -.05), (.21, .06), (.21, .10), (.03, .05), (.025, .15), (.08, .19), (.08, .22), (0, .20)]
    plane += [(-x, y) for x, y in reversed(plane)]
    p.shape(plane, (.28, .28), 1, .785)
    p.shape(plane, (.78, .78), 1, .785)
    for x, y, s in ((.70, .30, .20), (.84, .16, .13), (.20, .80, .20), (.34, .66, .13)):
        p.word("Z", (x, y), s)


def jorts(p):  # Denim, with the seam sewn twice.
    for i in range(16):
        p.line([(i / 16, 0), (i / 16 - .5, 1)], .012, 90)
    for x in (.44, .56):
        for i in range(8):
            p.line([(x, i / 8 + .02), (x, i / 8 + .08)], .026)


def knits(p):  # Knitted.
    for i in range(6):
        for j in range(6):
            x, y = i / 6, j / 6
            for way in (-1, 1):
                p.shape([(0, .02), (0, .10), (.065 * way, .0), (.075 * way, -.075), (.03 * way, -.05)], (x + 1 / 12, y + 1 / 12))


def krackers(p):
    for at in BRICK:
        edge = []
        for k in range(4):
            c, s = math.cos(k * math.pi / 2), math.sin(k * math.pi / 2)
            for i in range(24):
                u = -.19 + .38 * i / 24
                v = -.19 - .016 * abs(math.sin(i / 24 * 4 * math.pi))
                edge.append((u * c - v * s, u * s + v * c))
        p.shape(edge, at)
        for i in range(3):
            for j in range(3):
                p.round((at[0] + (i - 1) * .11, at[1] + (j - 1) * .11), .02, fill=0)


def leaks(p):
    for (x, y, s) in ((.25, .27, 1), (.75, .77, 1), (.72, .25, .5), (.22, .78, .5)):
        drop = [(0, -.24)] + curve(lambda a: (.13 * math.sin(a), .05 - .13 * math.cos(a)), .75, 2 * math.pi - .75)
        p.shape(drop, (x, y), s)
        if s == 1:
            p.line(curve(lambda a: (x + .08 * math.sin(a), y + .05 - .08 * math.cos(a)), 3.6, 4.8, 12), .022, 0)


def lightbulbs(p):
    for at, turn in zip(BRICK, (0, 0)):
        p.shape([(.06, -.25), (-.14, .04), (-.01, .04), (-.07, .25), (.14, -.06), (.01, -.06)], at, 1.0, turn)
    for x, y in ((.75, .25), (.25, .75)):
        for k in range(8):
            a = math.pi * k / 4
            p.line([(x + .06 * math.cos(a), y + .06 * math.sin(a)), (x + .11 * math.cos(a), y + .11 * math.sin(a))], .018)


def manmoths(p):
    for at in BRICK:
        for way in (-1, 1):
            p.shape([(.01 * way, -.05), (.12 * way, -.20), (.24 * way, -.19), (.22 * way, -.02), (.11 * way, .02)], at)
            p.shape([(.01 * way, .0), (.12 * way, .03), (.17 * way, .10), (.10 * way, .19), (.02 * way, .08)], at)
            p.round((at[0] + .155 * way, at[1] - .115), .037, fill=0)
            p.line([(at[0] + .01 * way, at[1] - .08), (at[0] + .05 * way, at[1] - .22)], .012)
        p.round(at, .022, .11)


def mild(p):  # Asleep.
    for x, y, s in ((.20, .34, .34), (.42, .20, .22), (.55, .10, .13), (.70, .84, .34), (.92, .70, .22), (.05, .60, .13)):
        p.word("Z", (x, y), s)


def pancakes(p):  # Stacks, with butter.
    for x, y in ((.25, .27), (.75, .77)):
        for i in range(4):
            p.round((x, y + .15 - i * .075), .20, .062, 0)
            p.round((x, y + .15 - i * .075), .185, .048)
        p.shape([(-.05, -.02), (0, -.045), (.05, -.02), (0, .005)], (x, y - .08), 1.2, 0, 0)


def pigeons(p):  # Footprints up and down the ice.
    for x, y, turn in ((.18, .22, .15), (.40, .42, .15), (.18, .72, .15), (.40, .92, .15), (.68, .20, 3.3), (.90, .45, 3.3), (.68, .70, 3.3), (.90, .95, 3.3)):
        c, s = math.cos(turn), math.sin(turn)
        q = lambda u, v: (x + u * c - v * s, y + u * s + v * c)
        for a in (-.62, 0, .62):
            p.line([q(0, .03), q(.115 * math.sin(a), .03 - .115 * math.cos(a))], .024)
        p.line([q(0, .03), q(0, .09)], .024)


def quacks(p):
    for (x, y), way in zip(BRICK, (1, -1)):
        p.shape([(-.19 * way, -.05), (-.20 * way, .05), (-.12 * way, .15), (.10 * way, .15), (.18 * way, .05), (.13 * way, -.02), (-.05 * way, .0)], (x, y))
        p.round((x + .08 * way, y - .085), .085)
        p.shape([(.14 * way, -.12), (.25 * way, -.075), (.14 * way, -.045)], (x, y))
        p.round((x + .10 * way, y - .10), .016, fill=0)


def rings(p):  # Linked.
    for i in range(4):
        for j in range(2):
            ring(p, (i / 4 + .125 * j, .25 + .5 * j), .17, .04)


def savers(p):
    for at in BRICK:
        p.round(at, .20)
        ring(p, at, .165, .016, 0)
        p.word("$", at, .27, 0)
    for x, y in ((.75, .25), (.25, .75)):
        p.round((x, y), .06)


def shakes(p):  # A straw through the swirl.
    for k in range(3):
        y = (k + .5) / 3
        p.line(curve(lambda x: (x, y + .10 * (abs(((x * 2 + k * .5) % 1) - .5) * 4 - 1) * .8), 0, 1, 160), .06)
        for i in range(2):
            p.round((i / 2 + .25 * (k % 2) + .12, y + .165), .03)


def stares(p):  # Stars that look back.
    for at in BRICK:
        p.shape(star(5, .23, .45), at)
        for way in (-1, 1):
            p.round((at[0] + .055 * way, at[1] - .015), .042, fill=0)
            p.round((at[0] + .055 * way, at[1] - .015), .016)


def strangers(p):  # The side of a taxi.
    for i in range(4):
        for j in range(4):
            if (i + j) % 2 == 0:
                p.shape([(0, 0), (.25, 0), (.25, .25), (0, .25)], (i / 4, j / 4))


def nation_canada(p):  # A hockey stick and a puck, all day long.
    for x, y in BRICK:
        p.line([(x - .14, y - .17), (x + .04, y + .13), (x + .15, y + .13)], .035)
        p.round((x + .10, y - .04), .05)


def nation_usa(p):
    for x, y in BRICK:
        p.shape(star(5, .17, .40), (x, y))
    for y in (.02, .52):
        p.line([(0, y), (1, y)], .022)


def paw(p, at, s):
    p.round((at[0], at[1] + .05 * s), .11 * s, .09 * s)
    for a in (-.13, -.045, .045, .13):
        p.round((at[0] + a * s, at[1] - (.10 - abs(a) * .35) * s), .038 * s, .05 * s)


def nation_russia(p):  # Somebody big came by.
    for at in BRICK:
        paw(p, at, 1.3)


def nation_finland(p):  # Steam.
    for k in range(4):
        x = k / 4 + .12
        p.line(curve(lambda y: (x + .05 * math.sin(4 * math.pi * y + k * math.pi), y), 0, 1), .035 if k % 2 else .06)


def nation_sweden(p):  # Meatballs, and what holds the shelf together.
    for x, y in BRICK:
        p.round((x, y), .14)
        p.round((x - .04, y - .04), .03, fill=120)
    for x, y in ((.75, .25), (.25, .75)):
        p.shape([(math.cos(a * math.pi / 3) * .10, math.sin(a * math.pi / 3) * .10) for a in range(6)], (x, y))
        p.shape([(math.cos(a * math.pi / 3) * .05, math.sin(a * math.pi / 3) * .05) for a in range(6)], (x, y), fill=0)


def nation_czechia(p):  # Boing.
    for i in range(2):
        for k in range(2):
            p.line(curve(lambda x: (x / 2 + k / 2, i / 2 + .42 - .30 * abs(math.sin(math.pi * x))), 0, 1), .025)
            p.round((k / 2 + .25, i / 2 + .12), .055)


def nation_switzerland(p):  # Mostly holes.
    for x, y, r in ((.2, .2, .13), (.62, .12, .07), (.8, .42, .14), (.42, .5, .09), (.15, .68, .08), (.55, .82, .13), (.9, .85, .06)):
        ring(p, (x, y), r, .03)


def nation_germany(p):  # Sausages in a row.
    for i, (x, y) in enumerate(BRICK):
        w = -1 if i else 1
        p.line([(x - .13, y - .09 * w), (x, y - .02 * w), (x + .13, y + .09 * w)], .11)
        p.line([(x - .07, y - .10 * w), (x - .03, y + .01 * w)], .014, fill=0)
        p.line([(x + .04, y - .06 * w), (x + .08, y + .06 * w)], .014, fill=0)


NATIONS = [nation_canada, nation_usa, nation_russia, nation_finland, nation_sweden, nation_czechia, nation_switzerland, nation_germany]
ALL = NATIONS + [avalunch, backhoes, boilers, boos, bottlecaps, breadators, brewins, candycanes, canoedians, cinnators, coconuts, evileggs, eyelanders, flans, fryers, hotwings,
       jetlags, jorts, knits, krackers, leaks, lightbulbs, manmoths, mild, pancakes, pigeons, quacks, rings, savers, shakes, stares, strangers]

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for draw in ALL:
        if len(sys.argv) < 2 or draw.__name__ in sys.argv:
            tile = Tile()
            draw(tile)
            tile.ground.resize((SIZE, SIZE), Image.LANCZOS).save(os.path.join(OUT, draw.__name__ + ".png"), optimize=True)
