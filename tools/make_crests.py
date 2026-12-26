"""Draws the six newer team crests into assets/textures. Needs Pillow, and Edge to turn the drawing into a picture.

    python tools/make_crests.py SCRATCH_FOLDER
"""
import os
import subprocess
import sys

from PIL import Image

D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "textures").replace("\\", "/")
TMP = sys.argv[1]
EDGE = "C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe"
WHITE = "#f2f3f0"


def pts(half):
    """A left half, from bottom to top, made whole."""
    both = half + [(512 - x, y) for x, y in reversed(half)]
    return "M" + "L".join(f"{x} {y}" for x, y in both) + "Z"


def poly(*p):
    return "M" + "L".join(f"{x} {y}" for x, y in p) + "Z"


def twice(d, fill):
    return f'<path d="{d}" fill="{fill}"/><path d="{d}" fill="{fill}" transform="matrix(-1 0 0 1 512 0)"/>'


def edged(shape, fill, dark):
    """The same shape three times: dark edge, white edge, colour."""
    return "".join(f'<g fill="{c}" stroke="{c}" stroke-width="{w}" stroke-linejoin="round">{shape}</g>' for c, w in ((dark, 46), (WHITE, 24), (fill, 1)))


FOX = pts([(256, 462), (200, 398), (118, 330), (72, 232), (84, 58), (184, 142), (256, 128)])
fox = edged(f'<path d="{FOX}"/>', "#e8641b", "#1d1a1c")
fox += twice(poly((104, 104), (164, 152), (106, 200)), "#1d1a1c")
fox += twice(poly((256, 456), (204, 396), (92, 286), (176, 300), (232, 352), (256, 396)), WHITE)
fox += twice(poly((140, 226), (224, 268), (196, 288), (158, 268)), WHITE)
fox += f'<path d="{poly((222, 408), (290, 408), (256, 454))}" fill="#1d1a1c"/>'

OWL = pts([(256, 470), (160, 428), (88, 330), (74, 200), (58, 52), (176, 112), (256, 134)])
owl = edged(f'<path d="{OWL}"/>', "#5b2a91", "#17102a")
owl += twice(poly((256, 470), (178, 424), (124, 350), (200, 388), (256, 392)), "#b48be0")
owl += twice("M184 178a64 64 0 1 0 .1 0Z", WHITE) + twice("M190 200a42 42 0 1 0 .1 0Z", "#f5b52e") + twice("M194 220a22 22 0 1 0 .1 0Z", "#17102a")
owl += twice(poly((58, 52), (100, 176), (256, 268), (256, 178), (176, 112)), "#b48be0")
owl += f'<path d="{poly((256, 252), (290, 304), (256, 372), (222, 304))}" fill="#f5b52e" stroke="#17102a" stroke-width="8"/>'

AXE = '<path d="M240 66h32v414h-32Z"/><path d="M286 84L372 48Q424 138 372 228L286 192Z"/><path d="M240 100h-34v76h34Z"/>'
both_axes = f'<g transform="rotate(42 256 270)">{AXE}</g><g transform="matrix(-1 0 0 1 512 0) rotate(42 256 270)">{AXE}</g>'
HEAD = '<path d="M286 84L372 48Q424 138 372 228L286 192Z" fill="#1f6b43"/><path d="M352 58L372 48Q424 138 372 228L352 218Q392 138 352 58Z" fill="#f2f3f0"/>'
axes = edged(both_axes, "#c99a5b", "#0d2a1c")
axes += f'<g transform="rotate(42 256 270)">{HEAD}</g><g transform="matrix(-1 0 0 1 512 0) rotate(42 256 270)">{HEAD}</g>'
TREE = pts([(244, 420), (244, 380), (176, 380), (218, 322), (190, 322), (226, 266), (206, 266), (256, 176)])
axes += edged(f'<path d="{TREE}"/>', "#1f6b43", "#0d2a1c").replace('"46"', '"34"').replace('"24"', '"16"')

SHIELD = "M256 474C130 420 74 320 74 90Q170 84 256 44Q342 84 438 90C438 320 382 420 256 474Z"
BOLT = poly((316, 34), (128, 286), (236, 286), (190, 490), (392, 212), (280, 212))
volt = edged(f'<path d="{SHIELD}"/>', "#17181c", "#17181c")
volt += f'<path d="{BOLT}" fill="{WHITE}" stroke="#17181c" stroke-width="40" stroke-linejoin="round"/><path d="{BOLT}" fill="#ffc81e" stroke="{WHITE}" stroke-width="16" stroke-linejoin="round"/><path d="{BOLT}" fill="#ffc81e"/>'

WHALE = "M34 196Q86 190 112 236Q136 186 190 194Q176 258 142 284Q176 206 290 196Q408 196 420 296Q424 392 300 420Q160 436 104 300Q48 270 34 196Z"
HORN = poly((352, 214), (482, 30), (408, 246))
nar = edged(f'<path d="{WHALE}"/><path d="{HORN}"/>', "#12a5a0", "#06303a")
nar += f'<path d="M418 318Q412 398 300 420Q190 430 134 344Q230 392 320 366Q380 350 418 318Z" fill="{WHITE}"/><path d="{HORN}" fill="{WHITE}"/>'
nar += '<path d="M372 186L416 210M396 152L434 170M420 118L452 132M444 86L466 96" stroke="#06303a" stroke-width="11"/>'
nar += f'<path d="{poly((318, 262), (384, 288), (344, 304))}" fill="{WHITE}"/><path d="M196 356Q206 440 268 458Q270 400 250 364Z" fill="#06303a"/>'

ANVIL = "M44 196L176 196L176 172L468 172L468 226Q352 232 336 300L346 346L404 396L404 446L144 446L144 396L202 346L212 304Q196 264 132 256Q72 244 44 196Z"
STAR = poly((256, 28), (276, 82), (330, 92), (284, 118), (290, 160), (256, 136), (222, 160), (228, 118), (182, 92), (236, 82))
anvil = edged(f'<path d="{ANVIL}"/><path d="{STAR}"/>', "#8b94a0", "#15171b")
anvil += f'<path d="M176 172L468 172L468 196L176 196Z" fill="{WHITE}"/><path d="M144 418h260v28h-260Z" fill="#4c535d"/><path d="{STAR}" fill="#ff5a36"/>'

# The axe blades reach past the edge of the picture.
axes = f'<g transform="translate(256 256) scale(.9) translate(-256 -256)">{axes}</g>'

for name, art in dict(foxes=fox, owls=owl, axemen=axes, voltage=volt, narwhals=nar, anvils=anvil).items():
    page = f"{TMP}/{name}.html"
    with open(page, "w") as f:
        f.write(f'<style>*{{margin:0}}</style><svg width=1024 height=1024 viewBox="0 0 512 512">{art}</svg>')
    subprocess.run([EDGE, "--headless=new", "--disable-gpu", "--hide-scrollbars", "--default-background-color=00000000",
                    f"--user-data-dir={TMP}/ec", "--window-size=1024,1200", f"--screenshot={TMP}/{name}.png", "file:///" + page],
                   stdin=subprocess.DEVNULL, capture_output=True, timeout=30)
    Image.open(f"{TMP}/{name}.png").convert("RGBA").crop((0, 0, 1024, 1024)).resize((512, 512), Image.LANCZOS).save(f"{D}/crest_{name}.png")
