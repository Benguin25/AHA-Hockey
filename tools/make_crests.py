"""Draws the eight team crests into assets/textures. Our own cartoons, nothing taken from
a real team. Needs Pillow, and Edge to turn the drawing into a picture.

    python tools/make_crests.py SCRATCH_FOLDER
"""
import os
import subprocess
import sys

from PIL import Image

D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "textures").replace("\\", "/")
TMP = os.path.abspath(sys.argv[1]).replace("\\", "/")
EDGE = "C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe"
WHITE = "#f2f3f0"


def edged(shape, fill, dark, wide=44):
    """The same shape three times: dark edge, white edge, colour."""
    return "".join(f'<g fill="{c}" stroke="{c}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round">{shape}</g>'
                   for c, w in ((dark, wide), (WHITE, wide * 0.52), (fill, 1)))


def p(d, fill, more=""):
    return f'<path d="{d}" fill="{fill}" {more}/>'


def line(d, colour, width):
    return f'<path d="{d}" fill="none" stroke="{colour}" stroke-width="{width}" stroke-linejoin="round" stroke-linecap="round"/>'


def eyes(x, y, apart, r, dark, iris=WHITE, tilt=0.45):
    """Two cross eyes under heavy brows."""
    out = ""
    for s in (-1, 1):
        cx = x + s * apart
        out += f'<circle cx="{cx}" cy="{y}" r="{r}" fill="{iris}" stroke="{dark}" stroke-width="{r * 0.22}"/><circle cx="{cx - s * r * 0.25}" cy="{y + r * 0.15}" r="{r * 0.42}" fill="{dark}"/>'
        a, b = (cx - s * r * 1.35, y - r * 0.55 + r * tilt), (cx + s * r * 1.45, y - r * 0.55 - r * tilt * 1.6)
        out += line(f"M{a[0]} {a[1]}L{b[0]} {b[1]}", dark, r * 0.62)
    return out


# A cracker with tentacles.
N = "#0b1a3e"
ARMS = ["M150 372Q70 372 62 300Q58 254 96 250Q122 252 116 280", "M362 372Q442 372 450 300Q454 254 416 250Q390 252 396 280",
        "M196 396Q190 462 128 466Q84 464 88 428", "M316 396Q322 462 384 466Q428 464 424 428", "M256 396L256 474"]
arms = "".join(line(a, "{c}", "{w}") for a in ARMS)
krackers = "".join(arms.format(c=c, w=w) for c, w in ((N, 82), (WHITE, 60), ("#2f9fe0", 38)))
BISCUIT = "M118 66l34 -16 34 16 35 -16 35 16 35 -16 35 16 34 -16 34 16 16 34 -16 34 16 35 -16 35 16 35 -16 35 16 34 -16 34 -34 16 -34 -16 -35 16 -35 -16 -35 16 -35 -16 -34 16 -34 -16 -16 -34 16 -34 -16 -35 16 -35 -16 -35 16 -35 -16 -34Z"
krackers += edged(p(BISCUIT, "inherit").replace('fill="inherit"', ""), "#eec87e", N)
krackers += "".join(f'<circle cx="{x}" cy="{y}" r="9" fill="#b98438"/>' for x, y in
                    [(160, 98), (224, 92), (288, 92), (352, 98), (156, 306), (356, 306), (208, 312), (304, 312), (150, 232), (362, 232)])
krackers += eyes(256, 186, 56, 36, N) + p("M178 252Q256 236 334 252Q318 300 256 300Q194 300 178 252Z", N)
krackers += p("M196 251L216 276L234 247ZM316 251L296 276L278 247Z", WHITE)

# A chicken wing on fire.
R = "#1c1416"
FLAME = "M256 24Q300 86 286 130Q330 112 338 66Q392 130 384 204Q420 186 424 150Q470 250 420 342Q360 452 250 470Q120 462 84 342Q58 240 118 158Q124 196 156 204Q150 100 256 24Z"
wings = edged(p(FLAME, "").replace('fill=""', ""), "#d51f26", R)
wings += p("M262 106Q290 160 264 208Q326 190 342 148Q378 232 350 320Q312 420 250 432Q160 424 134 330Q124 270 142 226Q170 254 196 246Q196 160 262 106Z", "#ff9d1f")
MEAT = "M330 206Q372 250 336 316Q300 372 236 366L196 402Q200 432 172 436Q152 434 152 416Q128 414 130 390Q138 368 164 374L198 336Q190 268 238 222Q290 180 330 206Z"
wings += f'<g stroke="{R}" stroke-width="26" stroke-linejoin="round">{p(MEAT, R)}</g>' + p(MEAT, "#a8511a")
wings += p("M198 336L236 366L196 402Q200 432 172 436Q152 434 152 416Q128 414 130 390Q138 368 164 374Z", WHITE)
wings += p("M318 218Q350 246 326 290Q300 250 252 238Q288 206 318 218Z", "#d98336") + eyes(274, 288, 32, 21, R)
wings += line("M240 332Q268 322 300 334", R, 10)

# A box of fries.
F = "#1d1512"
FRIES = [(118, 96, -9), (160, 54, -5), (204, 84, -2), (246, 38, 1), (290, 76, 3), (332, 50, 6), (374, 100, 10)]
sticks = "".join(f'<rect x="{x - 4}" y="{y}" width="38" height="230" rx="4" transform="rotate({a} {x + 15} 300)"/>' for x, y, a in FRIES)
BOX = "M84 214Q256 292 428 214L392 470L120 470Z"
fryers = edged(sticks + p(BOX, "").replace('fill=""', ""), "#ffc53a", F)
fryers += "".join(f'<rect x="{x - 4}" y="{y}" width="38" height="230" rx="4" fill="{"#ffc53a" if i % 2 else "#ffd971"}" stroke="{F}" stroke-width="8" transform="rotate({a} {x + 15} 300)"/>' for i, (x, y, a) in enumerate(FRIES))
fryers += p(BOX, "#ee5a12", f'stroke="{F}" stroke-width="12" stroke-linejoin="round"') + p("M150 254L176 262L184 464L160 464ZM362 254L336 262L328 464L352 464Z", WHITE)
fryers += eyes(256, 342, 44, 30, F) + p("M206 402Q256 386 306 402Q296 438 256 438Q216 438 206 402Z", F) + p("M222 400L236 418L248 396ZM290 400L276 418L264 396Z", WHITE)

# A very relaxed green pepper.
G = "#0c2a1c"
PEPPER = "M256 128Q300 92 356 112Q440 144 430 256Q424 384 340 452Q300 478 256 446Q212 478 172 452Q88 384 82 256Q72 144 156 112Q212 92 256 128Z"
STEM = "M236 132Q232 84 196 62L226 36Q276 62 280 132Z"
mild = edged(p(PEPPER, "").replace('fill=""', "") + p(STEM, "").replace('fill=""', ""), "#2f9a56", G)
mild += p("M150 140Q104 176 110 262Q116 340 160 398Q138 270 150 140Z", "#6cc98a") + p(STEM, "#8a5f2c", f'stroke="{G}" stroke-width="8"')
mild += line("M256 134Q246 176 256 204M256 446Q248 424 256 404", G, 9)
for s in (-1, 1):
    mild += line(f"M{256 + s * 34} 266Q{256 + s * 70} 300 {256 + s * 106} 266", G, 15)
mild += line("M208 346Q256 384 304 346", G, 14)
mild += "".join(p(f"M{x} {y}h{w}v{w * .24}l{-w * .62} {w * .56}h{w * .62}v{w * .24}h{-w}v{-w * .24}l{w * .62} {-w * .56}h{-w * .62}Z", WHITE, f'stroke="{G}" stroke-width="{w * .3}" stroke-linejoin="round" paint-order="stroke"') for x, y, w in ((352, 92, 40), (408, 38, 58)))

# A bear that is a mug of root beer.
B = "#14120f"
EARS = '<circle cx="96" cy="96" r="42"/><circle cx="362" cy="104" r="42"/>'
MUG = "M84 150L372 150L358 470L98 470Z"
HANDLE = "M368 214Q466 206 460 306Q454 404 362 398"
brewins = "".join(line(HANDLE, c, w) for c, w in ((B, 84), (WHITE, 62), ("#f6b51e", 38)))
FOAM = "M72 176Q52 128 98 108Q112 58 168 74Q206 30 254 62Q306 38 332 84Q396 84 388 142Q392 178 356 182Q340 214 306 190Q290 232 252 200Q222 240 190 198Q160 222 136 190Q92 210 72 176Z"
brewins += edged(EARS + p(MUG, "").replace('fill=""', "") + p(FOAM, "").replace('fill=""', ""), "#f6b51e", B)
brewins += '<circle cx="92" cy="90" r="22" fill="#6b3d12"/><circle cx="366" cy="98" r="22" fill="#6b3d12"/>' + p(MUG, "#f6b51e", f'stroke="{B}" stroke-width="10"')
brewins += p("M112 210L126 454L150 454L140 210Z", "#ffdf83") + p(FOAM, WHITE, f'stroke="{B}" stroke-width="10" stroke-linejoin="round"')
brewins += eyes(228, 286, 58, 33, B) + f'<ellipse cx="228" cy="378" rx="66" ry="50" fill="#ffe7a8" stroke="{B}" stroke-width="8"/>' + p("M200 350Q228 338 256 350Q250 376 228 380Q206 376 200 350Z", B)
brewins += line("M228 380L228 396Q206 416 186 400M228 396Q250 416 270 400", B, 9)

# A bath duck with a temper.
Q = "#1a1030"
DUCK = "M196 262Q134 216 146 138Q162 52 254 46Q346 50 362 138Q368 200 330 246Q372 262 412 250Q446 234 462 190Q488 300 442 380Q392 468 262 470Q112 468 74 366Q52 288 110 252Q150 238 196 262Z"
BEAK = "M176 142Q110 130 44 168Q34 190 62 200Q38 218 62 232Q126 246 184 204Z"
quacks = edged(p(DUCK, "").replace('fill=""', "") + p(BEAK, "").replace('fill=""', ""), "#ffcf2e", Q)
quacks += p("M230 312Q318 280 402 318Q388 408 292 414Q222 404 230 312Z", "#f0a413", f'stroke="{Q}" stroke-width="10" stroke-linejoin="round"')
quacks += p(BEAK, "#f2641c", f'stroke="{Q}" stroke-width="10" stroke-linejoin="round"') + line("M62 200Q120 204 170 180", Q, 9)
quacks += f'<circle cx="238" cy="142" r="32" fill="{WHITE}" stroke="{Q}" stroke-width="8"/><circle cx="228" cy="148" r="14" fill="{Q}"/>' + line("M186 126L282 92", Q, 20)
quacks += p("M84 382Q150 438 262 440Q386 438 434 378Q392 468 262 470Q130 468 84 382Z", "#8a4fd0")
quacks += p("M196 250Q258 286 336 248L346 272Q258 314 184 274Z", "#8a4fd0", f'stroke="{Q}" stroke-width="8" stroke-linejoin="round"')

# A milkshake with teeth.
S = "#06303a"
CUP = "M112 196L400 196L352 474L160 474Z"
FIN = "M176 160Q206 60 318 34Q296 92 340 160Z"
CREAM = "M92 204Q80 160 128 150Q150 108 200 126Q256 96 312 126Q362 108 384 150Q432 160 420 204Z"
STRAW = "M352 150L396 20L426 30L386 160Z"
shape = "".join(p(d, "").replace('fill=""', "") for d in (CUP, FIN, CREAM, STRAW))
shakes = edged(shape, "#12a5a0", S) + p(STRAW, "#ff5f7e", f'stroke="{S}" stroke-width="8"') + p(FIN, "#0d7f84", f'stroke="{S}" stroke-width="10" stroke-linejoin="round"')
shakes += p(CREAM, WHITE, f'stroke="{S}" stroke-width="10" stroke-linejoin="round"') + p(CUP, "#12a5a0", f'stroke="{S}" stroke-width="10" stroke-linejoin="round"')
shakes += p("M138 210L176 462L200 462L170 210Z", "#6ed8d2") + eyes(256, 262, 56, 31, S)
shakes += p("M166 330Q256 304 346 330Q334 432 256 434Q178 432 166 330Z", S) + p("M176 328L196 366L216 320L238 362L256 316L274 362L296 320L316 366L336 328Q256 304 176 328Z", WHITE)
shakes += p("M196 414L214 386L234 428ZM316 414L298 386L278 428ZM240 432L256 396L272 432Z", WHITE)

# A kettle about to blow.
K = "#15171b"
POT = "M118 236Q124 150 236 150Q348 150 354 236L386 420Q388 462 340 466L132 466Q84 462 86 420Z"
SPOUT = "M362 300Q408 292 420 224L396 206L470 172L482 214L462 222Q456 346 376 374Z"
LID = '<rect x="206" y="112" width="60" height="44" rx="16"/>'
GRIP = "M128 214Q96 74 236 66Q376 74 344 214"
boilers = "".join(line(GRIP, c, w) for c, w in ((K, 76), (WHITE, 54), (K, 32)))
boilers += edged(p(POT, "").replace('fill=""', "") + p(SPOUT, "").replace('fill=""', "") + LID, "#8b97a6", K)
boilers += LID.replace("<rect", '<rect fill="#ff5a26"') + p(SPOUT, "#6d7885", f'stroke="{K}" stroke-width="8"') + p(POT, "#8b97a6", f'stroke="{K}" stroke-width="8"')
boilers += p("M140 246Q146 178 214 170Q170 210 160 300L142 420L112 420Z", "#c6ced8") + p("M96 414L376 414Q392 462 340 466L132 466Q80 462 96 414Z", "#ff5a26")
boilers += line("M436 140Q410 112 440 86Q468 60 440 30", K, 40) + line("M436 140Q410 112 440 86Q468 60 440 30", WHITE, 20)
boilers += eyes(236, 278, 54, 33, K) + p("M178 344Q236 326 294 344Q284 394 236 394Q188 394 178 344Z", K) + p("M196 341L212 364L226 337ZM276 341L260 364L246 337Z", WHITE)

ART = dict(krackers=krackers, hotwings=wings, fryers=fryers, mild=mild, brewins=brewins, quacks=quacks, shakes=shakes, boilers=boilers)
if __name__ == "__main__":
    for name, art in ART.items():
        page = f"{TMP}/{name}.html"
        with open(page, "w") as f:
            f.write(f'<style>*{{margin:0}}</style><svg width=1024 height=1024 viewBox="-14 -14 540 540">{art}</svg>')
        subprocess.run([EDGE, "--headless=new", "--disable-gpu", "--hide-scrollbars", "--default-background-color=00000000",
                        f"--user-data-dir={TMP}/ec", "--window-size=1024,1200", f"--screenshot={TMP}/{name}.png", "file:///" + page],
                       stdin=subprocess.DEVNULL, capture_output=True, timeout=30)
        Image.open(f"{TMP}/{name}.png").convert("RGBA").crop((0, 0, 1024, 1024)).resize((512, 512), Image.LANCZOS).save(f"{D}/crest_{name}.png")
