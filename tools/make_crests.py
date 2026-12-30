"""Draws the team crests into assets/textures. Our own cartoons, nothing taken from
a real team. Needs Pillow, and Edge to turn the drawing into a picture.

    python tools/make_crests.py SCRATCH_FOLDER [team ...]

On another machine, BROWSER says where Chrome or Edge is.
"""
import os
import subprocess
import sys

from PIL import Image

D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "textures").replace("\\", "/")
TMP = os.path.abspath(sys.argv[1]).replace("\\", "/")
EDGE = os.environ.get("BROWSER") or "C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe"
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


def bare(d):
    """A shape that takes its colour from what is round it."""
    return p(d, "").replace('fill=""', "")


def inked(d, fill, dark, width=10):
    return p(d, fill, f'stroke="{dark}" stroke-width="{width}" stroke-linejoin="round"')


def disc(x, y, r, fill="", dark="", width=8, ry=0):
    paint = (f' fill="{fill}"' if fill else "") + (f' stroke="{dark}" stroke-width="{width}"' if dark else "")
    return f'<ellipse cx="{x}" cy="{y}" rx="{r}" ry="{ry or r}"{paint}/>'


def grin(x, y, w, h, dark, teeth=4):
    """An open mouth with a row of teeth."""
    out = p(f"M{x - w} {y}Q{x} {y - h * .3} {x + w} {y}Q{x + w * .85} {y + h} {x} {y + h}Q{x - w * .85} {y + h} {x - w} {y}Z", dark)
    step = 1.5 * w / teeth
    for i in range(teeth):
        a = x - .75 * w + i * step
        out += p(f"M{a + 2} {y - h * .02}L{a + step / 2} {y + h * .42}L{a + step - 2} {y - h * .02}Z", WHITE)
    return out


# A piggy bank with a coin going in.
A = "#071640"
PIG = "M96 262Q96 150 250 146Q300 146 336 164L388 122L394 196Q430 226 434 262L470 268L470 330L426 340Q408 376 372 396L372 456L312 456L304 418L214 418L206 456L146 456L144 392Q96 344 96 262Z"
savers = "".join(line("M100 268Q44 262 52 214Q62 184 84 208", c, w) for c, w in ((A, 60), (WHITE, 40), ("#2d63d8", 22)))
savers += edged(bare(PIG) + disc(238, 92, 54), "#2d63d8", A) + disc(238, 92, 54, "#ffc21c", A, 10) + disc(238, 92, 32, "", "#b97c00", 7).replace("<ellipse", '<ellipse fill="none"')
savers += inked(PIG, "#2d63d8", A) + line("M180 156Q240 140 300 156", A, 16) + p("M130 250Q134 186 206 180Q160 210 158 270Q160 330 190 372Q132 336 130 250Z", "#7ba2f5")
savers += eyes(330, 244, 42, 26, A) + disc(428, 300, 34, "#ffc21c", A, 9, 42) + disc(418, 300, 6, A) + disc(440, 300, 6, A) + line("M318 340Q352 366 386 344", A, 11)

# A flan on fire.
A = "#2a0705"
FLAMES = "M112 250Q80 170 130 108Q140 150 164 158Q160 74 226 28Q226 92 258 112Q286 86 284 40Q352 84 346 158Q376 142 380 104Q432 176 400 250Z"
FLAN = "M132 214L380 214Q396 214 402 232L446 404Q452 436 420 436L92 436Q60 436 66 404L110 232Q116 214 132 214Z"
flans = edged(bare(FLAMES) + bare(FLAN) + disc(256, 436, 228, ry=34), "#ff5a1c", A) + inked(FLAMES, "#ff5a1c", A)
flans += p("M156 230Q138 178 160 158Q190 176 206 134Q218 100 224 84Q240 134 268 142Q298 130 306 100Q336 150 318 184Q350 182 360 170Q370 204 354 230Z", "#ffc53a")
flans += disc(256, 436, 228, WHITE, A, 10, 34) + inked(FLAN, "#ffd35c", A)
flans += inked("M132 214L380 214Q396 214 402 232L414 280Q396 316 376 286Q352 262 336 296Q316 340 292 300Q270 268 246 302Q222 332 202 296Q180 266 160 296Q132 322 98 280L110 232Q116 214 132 214Z", "#a13d0c", A)
flans += eyes(256, 344, 58, 27, A) + line("M206 400Q256 384 306 400", A, 12)

# A candy cane in a hurry.
A = "#170507"
HOOK = "M330 452L236 208Q206 112 292 78Q384 52 410 146"
candycanes = "".join(line(HOOK, c, w) for c, w in ((A, 126), (WHITE, 104), (A, 86), (WHITE, 72)))
candycanes += f'<path d="{HOOK}" fill="none" stroke="#d3102a" stroke-width="72" stroke-dasharray="38 34"/>'
candycanes += "".join(line(f"M{x} {y}L{x + l} {y}", c, w) for x, y, l in ((40, 180, 116), (74, 262, 124), (52, 344, 170)) for c, w in ((A, 36), (WHITE, 18)))
candycanes += disc(282, 208, 88, WHITE, A, 12) + eyes(290, 192, 36, 25, A) + grin(290, 236, 48, 40, A)

# A digger with a big mouth.
A = "#170d08"
ARM = "M176 300L150 128L330 66L356 100L214 164L236 300Z"
BUCKET = "M322 74L388 80L476 164Q470 250 392 264L330 196L372 158Z"
CAB = "M56 262L250 262L276 392L56 392Z"
backhoes = edged(bare(ARM) + bare(BUCKET) + bare(CAB) + '<rect x="40" y="380" width="300" height="84" rx="42"/>', "#f5b31a", A)
backhoes += inked(ARM, "#f5b31a", A) + inked(BUCKET, "#d8262f", A) + p("M330 196L352 236L364 214L380 250L390 226L404 262L392 264Z", WHITE, f'stroke="{A}" stroke-width="6"')
backhoes += eyes(406, 146, 25, 17, A) + inked(CAB, "#f5b31a", A) + inked("M78 282L178 282L190 348L78 348Z", "#9fd4ee", A, 8)
backhoes += f'<rect x="40" y="380" width="300" height="84" rx="42" fill="{A}"/>' + "".join(disc(x, 422, 24, "#8b8f98", WHITE, 6) for x in (88, 158, 228, 298))

# A lunch box under a load of snow.
A = "#1d0610"
BOX = "M82 224L430 224Q446 224 446 242L446 440Q446 462 424 462L88 462Q66 462 66 440L66 242Q66 224 82 224Z"
SNOW = "M44 262Q30 190 96 184Q104 132 164 146Q184 84 256 92Q328 84 348 146Q408 132 416 184Q482 190 468 262Q452 300 424 268Q400 246 384 284Q362 318 338 278Q314 252 292 280Q268 314 240 276Q214 250 192 282Q166 312 144 274Q122 250 100 276Q62 302 44 262Z"
GRIP2 = "M176 160Q176 40 256 40Q336 40 336 160"
avalunch = "".join(line(GRIP2, c, w) for c, w in ((A, 70), (WHITE, 48), ("#4f9bd9", 28)))
avalunch += edged(bare(BOX) + bare(SNOW), "#8a1c3c", A) + inked(BOX, "#8a1c3c", A) + p("M66 392H446V440Q446 462 424 462H88Q66 462 66 440Z", "#4f9bd9")
avalunch += inked(SNOW, WHITE, A) + p("M96 214Q120 160 170 176Q196 118 252 126Q190 146 180 200Q130 190 96 214Z", "#c3dcee") + eyes(256, 340, 62, 32, A) + grin(256, 392, 78, 52, A, 6)

# Jean shorts that stand by themselves.
A = "#081634"
JORTS = "M108 86L404 86L424 214L456 420L300 440L256 286L212 440L56 420L88 214Z"
jorts = edged(bare(JORTS), "#3d78c4", A) + inked(JORTS, "#3d78c4", A) + p("M108 86L404 86L411 134L101 134Z", "#2a579b")
jorts += "".join(f'<rect x="{x}" y="78" width="20" height="66" rx="5" fill="#3d78c4" stroke="{A}" stroke-width="7"/>' for x in (134, 358)) + disc(256, 110, 15, "#f0c14b", A, 6)
jorts += line("M100 148Q160 164 172 214M412 148Q352 164 340 214", "#f0c14b", 7) + line("M256 134V280", "#f0c14b", 6)
jorts += eyes(256, 206, 52, 31, A) + line("M206 262Q256 284 306 262", A, 11)
jorts += "".join(line(f"M{x} {y}l{d} 34", c, w) for x, y, d in ((70, 420, -6), (102, 426, 4), (136, 430, -4), (168, 434, 5), (198, 438, -3), (314, 438, 5), (346, 434, -5), (378, 430, 4), (410, 426, -4), (442, 420, 6)) for c, w in ((A, 17), (WHITE, 9)))

# A star that will not look away.
A = "#04120c"
STAR = "M256 28L320 184L488 196L360 304L402 468L256 378L110 468L152 304L24 196L192 184Z"
stares = edged(bare(STAR), "#0c8f58", A) + inked(STAR, "#0c8f58", A, 12) + p("M256 62L304 196L256 230L208 196Z", "#4cc78f")
stares += "".join(disc(x, 252, 58, WHITE, A, 11) + disc(x + s * 5, 256, 17, A) + line(f"M{x - 44} {232}l18 8M{x + 44} {232}l-18 8M{x - 42} {282}l18 -8M{x + 42} {282}l-18 -8", "#d3262f", 5) for x, s in ((194, 1), (318, -1))) + line("M222 352H290", A, 14)

# A stack of pancakes with butter on top.
A = "#2b1006"
def cake(y, w, fill): return disc(256, y, w, fill, A, 10, 46)
pancakes = edged("".join(disc(256, y, w, ry=48) for y, w in ((404, 214), (342, 200), (280, 206), (218, 192))) + '<rect x="196" y="112" width="120" height="70" rx="14"/>', "#e8a94a", A)
pancakes += cake(404, 214, "#d8923a") + cake(342, 200, "#eab35c") + cake(280, 206, "#d8923a") + cake(218, 192, "#f0c274")
pancakes += inked("M106 214Q120 160 256 164Q392 160 406 214Q414 262 398 306Q382 330 370 300Q362 262 338 268Q318 280 316 336Q300 372 286 336Q280 280 246 274Q214 274 210 316Q196 346 182 310Q178 268 150 268Q128 276 126 300Q112 312 108 284Z", "#8e2f0c", A, 9)
pancakes += f'<rect x="196" y="112" width="120" height="70" rx="14" fill="#ffe27a" stroke="{A}" stroke-width="10"/>' + eyes(256, 218, 46, 25, A) + grin(256, 380, 74, 50, A, 5)

# An onion ring that thinks it is a king.
A = "#141416"
CROWN = "M128 176L104 44L190 104L256 24L322 104L408 44L384 176Z"
rings = edged(disc(256, 308, 186, ry=170) + bare(CROWN), "#dc9a35", A) + disc(256, 308, 186, "#dc9a35", A, 11, 170) + disc(256, 318, 88, WHITE, A, 11, 74)
rings += "".join(disc(x, y, 8, "#a9661a") for x, y in ((96, 300), (118, 380), (180, 440), (256, 458), (336, 440), (396, 372), (416, 296), (142, 420), (370, 420), (110, 250), (402, 246)))
rings += inked(CROWN, "#c3c9d1", A) + "".join(disc(x, y, 14, "#d3262f", A, 6) for x, y in ((190, 142), (256, 130), (322, 142))) + eyes(256, 306, 38, 26, A) + line("M222 356Q256 372 290 356", A, 11)

# A canoe that has had enough.
A = "#0a1238"
HULL = "M22 214Q66 236 110 246Q256 268 402 246Q446 236 490 214Q484 352 392 388Q256 418 120 388Q28 352 22 214Z"
PADDLES = "M112 40L142 26L300 372L264 386Z"
canoedians = "".join(line(d, c, w) for c, w in ((A, 66), (WHITE, 46), ("#c98f4a", 24)) for d in ("M126 96L236 300", "M386 96L276 300"))
canoedians += edged(disc(112, 74, 40, ry=62) + disc(400, 74, 40, ry=62), "#c98f4a", A) + edged(bare(HULL), "#c8182c", A) + inked(HULL, "#c8182c", A)
canoedians += p("M32 250Q256 320 480 250L472 282Q256 350 40 282Z", WHITE) + p("M34 262Q256 332 478 262L475 272Q256 341 37 272Z", "#1c3a9c") + eyes(256, 300, 66, 32, A) + line("M196 372Q256 338 316 372", A, 13)
canoedians += "".join(line(f"M40 {y}Q94 {y - 34} 148 {y}T256 {y}T364 {y}T472 {y}", c, w) for y in (444,) for c, w in ((A, 40), (WHITE, 26), ("#5aa7e8", 13)))

# A loaf with fangs.
A = "#111c3c"
LOAF = "M106 224Q52 206 60 142Q72 62 256 58Q440 62 452 142Q460 206 406 224L412 420Q412 452 380 452L132 452Q100 452 100 420Z"
breadators = edged(bare(LOAF), "#f2b01e", A) + inked(LOAF, "#b8691c", A) + p("M138 212Q92 192 98 148Q112 96 256 94Q400 96 414 148Q420 192 374 212L380 416L132 416Z", "#ffdf9a")
breadators += eyes(256, 196, 66, 38, A) + p("M222 252H290L256 288Z", A) + p("M140 300Q256 268 372 300Q376 388 256 394Q136 388 140 300Z", A)
breadators += p("M166 300L186 430L214 292ZM298 292L326 430L346 300Z", WHITE, f'stroke="{A}" stroke-width="7" stroke-linejoin="round"') + p("M226 290L238 316L250 288ZM262 288L274 316L286 290Z", WHITE)

# A devilled egg, or a devil of an egg.
A = "#1a0606"
EGG = "M256 78Q366 92 418 252Q450 430 256 446Q62 430 94 252Q146 92 256 78Z"
HORNS = "M138 178Q64 146 74 36Q118 98 206 106ZM374 178Q448 146 438 36Q394 98 306 106Z"
TAIL = "M400 386Q476 404 470 322"
evileggs = "".join(line(TAIL, c, w) for c, w in ((A, 58), (WHITE, 38), ("#d3101f", 18))) + edged(bare(EGG) + bare(HORNS) + bare("M432 336L470 264L504 340Z"), "#d3101f", A)
evileggs += inked("M432 336L470 264L504 340Z", "#d3101f", A, 8) + inked(HORNS, "#d3101f", A) + inked(EGG, WHITE, A) + disc(256, 306, 124, "#ffc02e", A, 9, 106)
evileggs += eyes(256, 270, 52, 31, A, "#fff6d8", .6) + grin(256, 324, 78, 62, A, 5) + p("M130 236Q148 158 206 126Q170 180 164 236Z", "#d9dcda")

# An island with one big eye.
A = "#06183c"
LAND = "M40 402Q86 212 256 200Q426 212 472 402Q256 456 40 402Z"
PALM = "M246 214Q240 150 262 96L292 104Q274 154 282 214Z"
LEAVES = "M276 100Q200 24 128 88Q196 80 226 122Q160 126 146 188Q208 138 276 110Q340 138 398 190Q388 128 326 120Q360 80 426 92Q352 20 276 100Z"
eyelanders = edged(bare(LAND) + bare(PALM) + bare(LEAVES), "#f2742a", A) + inked(PALM, "#9a5a22", A) + inked(LEAVES, "#2f9a56", A) + inked(LAND, "#f2a24a", A)
eyelanders += p("M124 318Q256 196 388 318Q256 424 124 318Z", WHITE, f'stroke="{A}" stroke-width="12" stroke-linejoin="round"') + disc(256, 314, 50, "#1f6fd6", A, 9) + disc(256, 314, 22, A) + disc(272, 298, 10, WHITE)
eyelanders += line("M140 312L98 292M176 276L146 240M372 312L414 292M336 276L366 240", A, 11)
eyelanders += "".join(line(f"M30 {y}Q86 {y - 36} 142 {y}T256 {y}T370 {y}T484 {y}", c, w) for y in (430,) for c, w in ((A, 50), (WHITE, 34), ("#2a7fe0", 18)))

# Nobody knows who he is: a hat, a collar and dark glasses.
A = "#081334"
HAT = "M136 190L156 66Q208 34 256 62Q304 34 356 66L376 190Z"
BRIM = "M30 206Q256 148 482 206Q470 246 256 238Q42 246 30 206Z"
COAT = "M150 316L78 286L42 470L470 470L434 286L362 316L256 420Z"
strangers = edged(bare(HAT) + bare(BRIM) + bare(COAT) + disc(256, 280, 112, ry=126), "#2458cf", A) + disc(256, 280, 112, "#e7b48c", A, 10, 126)
strangers += inked(COAT, "#2458cf", A) + inked("M150 316L78 286L132 470H214L256 420ZM362 316L434 286L380 470H298L256 420Z", "#3d74ee", A) + inked(HAT, "#2458cf", A) + p("M142 156L370 156L376 194H136Z", "#d3262f") + inked(BRIM, "#2458cf", A)
strangers += f'<rect x="156" y="246" width="88" height="56" rx="18" fill="{A}"/><rect x="268" y="246" width="88" height="56" rx="18" fill="{A}"/>' + line("M236 262H276", A, 12) + line("M176 262L200 262M288 262L312 262", "#8fb1ff", 8) + line("M224 350Q256 336 288 350", A, 11)

# A cinnamon roll of the old school.
A = "#240a05"
cinnators = edged(disc(256, 280, 184) + disc(70, 190, 26) + disc(442, 190, 26), "#c4762c", A) + disc(256, 280, 184, "#c4762c", A, 11)
cinnators += line("M256 270Q300 262 296 304Q282 350 226 336Q172 312 188 244Q214 182 292 192Q372 212 368 300Q352 402 246 406Q134 396 122 280Q124 168 244 146Q350 140 398 214", "#6d3210", 20)
cinnators += inked("M108 196Q160 96 262 98Q366 98 410 206Q392 250 370 212Q344 176 326 214Q306 246 284 208Q256 172 234 210Q212 248 190 208Q166 178 148 216Q122 244 108 196Z", WHITE, A, 9)
LEAF = "".join(f'<ellipse cx="{x}" cy="{y}" rx="34" ry="15" transform="rotate({r} {x} {y})"/>' for x, y, r in ((62, 214, 70), (84, 156, 40), (124, 106, 20), (176, 72, 0), (450, 214, -70), (428, 156, -40), (388, 106, -20), (336, 72, 0)))
cinnators += f'<g fill="#f0b429" stroke="{A}" stroke-width="8">{LEAF}</g>' + eyes(256, 272, 56, 32, A) + grin(256, 330, 70, 50, A)

# A pigeon that wants your lunch.
A = "#121214"
BIRD = "M150 210Q140 74 264 62Q376 66 384 178Q392 240 440 300Q470 404 380 452L150 452Q58 420 78 316Q96 250 150 210Z"
BILL = "M168 168L36 206Q70 246 176 236Z"
pigeons = edged(bare(BIRD) + bare(BILL), "#8d95a3", A) + inked(BIRD, "#8d95a3", A) + inked(BILL, "#ffbe1f", A) + line("M52 208Q110 214 168 200", A, 8)
pigeons += p("M156 232Q260 284 382 222Q398 258 414 280Q280 352 112 286Q132 256 156 232Z", "#3aa58a") + p("M132 264Q270 318 398 254L414 280Q280 352 112 286Z", "#9a62c4")
pigeons += inked("M206 330Q310 296 432 352Q420 430 320 446Q222 432 206 330Z", "#6a7280", A) + line("M262 384Q330 396 398 372M284 416Q334 424 376 408", A, 9)
pigeons += disc(234, 148, 38, "#ff7a1f", A, 9) + disc(226, 152, 15, A) + line("M176 112L282 128", A, 20)

# A ghost who plays the trumpet, badly.
A = "#04153c"
GHOST = "M94 470L94 230Q98 52 256 48Q414 52 418 230L418 470L364 424L310 470L256 424L202 470L148 424Z"
boos = edged(bare(GHOST), "#2b6fe0", A) + inked(GHOST, "#f4f7ff", A, 12) + p("M124 410L124 236Q130 110 226 82Q166 140 164 236L164 392L148 384Z", "#b9cdf7")
boos += f'<ellipse cx="200" cy="196" rx="32" ry="46" fill="{A}"/><ellipse cx="312" cy="196" rx="32" ry="46" fill="{A}"/>' + disc(208, 180, 10, WHITE) + disc(320, 180, 10, WHITE) + line("M156 134L226 118M356 134L286 118", A, 17)
boos += disc(256, 308, 44, A, "", 0, 56) + disc(256, 336, 26, "#ffbe1f", "", 0, 20)

# A light bulb with an idea, and not a good one.
A = "#061a44"
BULB = "M256 34Q412 42 414 192Q412 268 348 324L342 372L170 372L164 324Q100 268 98 192Q100 42 256 34Z"
BASE = "M172 372H340V424L310 470H202L172 424Z"
lightbulbs = edged(bare(BULB) + bare(BASE), "#ffd736", A) + inked(BASE, "#b9c2cf", A) + line("M172 398L340 390M176 428L336 420", A, 9) + inked(BULB, "#ffd736", A)
lightbulbs += p("M130 194Q134 92 222 70Q172 122 172 200Q172 260 196 300Q132 262 130 194Z", "#fff1a6") + eyes(256, 186, 60, 35, A) + p("M188 258L222 250L214 274L262 256L250 284L324 252L286 316L296 296L246 324L254 298L206 316L216 290Z", A)

# A bottle of maple syrup with a leak.
A = "#04143c"
JUG = "M196 96H316V146Q404 176 408 270L408 404Q408 460 352 460H160Q104 460 104 404V270Q108 176 196 146Z"
EAR = "M326 122Q414 104 404 190"
leaks = "".join(line(EAR, c, w) for c, w in ((A, 66), (WHITE, 44), ("#a9501a", 24))) + edged(bare(JUG) + '<rect x="184" y="42" width="144" height="58" rx="14"/>', "#a9501a", A)
leaks += inked(JUG, "#a9501a", A) + f'<rect x="184" y="42" width="144" height="58" rx="14" fill="#2458cf" stroke="{A}" stroke-width="10"/>' + p("M132 280Q136 206 208 176Q168 226 164 290L164 410Q132 408 132 380Z", "#dd8a42")
leaks += f'<rect x="150" y="226" width="212" height="164" rx="20" fill="{WHITE}" stroke="{A}" stroke-width="9"/>' + eyes(256, 284, 48, 28, A, tilt=-.35) + line("M216 358Q256 328 296 358", A, 11)
leaks += inked("M196 300Q164 352 180 384Q200 404 218 382Q230 352 196 300Z", "#5fb4ff", A, 6) + inked("M400 316Q444 322 442 372L442 424Q456 474 430 482Q400 480 410 424V374Z", "#ffa41c", A, 8)

# A moth, and a man.
A = "#0c1118"
WINGS = "M238 186Q180 60 30 72Q18 214 122 260Q60 300 96 408Q196 432 246 306ZM274 186Q332 60 482 72Q494 214 390 260Q452 300 416 408Q316 432 266 306Z"
MOTH = "M256 118Q318 122 314 212Q312 262 296 296L286 420Q256 474 226 420L216 296Q200 262 198 212Q194 122 256 118Z"
manmoths = "".join(line("M232 128Q212 60 156 34M280 128Q300 60 356 34", c, w) for c, w in ((A, 46), (WHITE, 28), (A, 13))) + edged(bare(WINGS) + bare(MOTH), "#5fb0e6", A)
manmoths += inked(WINGS, "#5fb0e6", A) + "".join(disc(x, y, r, WHITE, A, 8) + disc(x, y, r * .45, A) for x, y, r in ((112, 158, 38), (400, 158, 38), (146, 344, 26), (366, 344, 26)))
manmoths += inked(MOTH, "#cbb79c", A) + line("M222 334H290M228 372H284M234 408H278", A, 10) + eyes(256, 194, 31, 26, A) + line("M206 246Q232 226 256 246Q280 226 306 246", A, 17)

# A coconut who lifts.
A = "#0a1a24"
SHELL = "M256 70Q440 78 444 270Q436 456 256 462Q76 456 68 270Q72 78 256 70Z"
coconuts = edged(bare(SHELL) + bare("M190 84Q150 30 100 40Q138 66 152 104ZM322 84Q362 30 412 40Q374 66 360 104ZM230 76L256 14L282 76Z"), "#1f9a5a", A)
coconuts += inked("M190 104Q150 30 100 40Q138 66 152 124ZM322 104Q362 30 412 40Q374 66 360 124ZM222 96L256 14L290 96Z", "#1f9a5a", A) + inked(SHELL, "#8a5426", A)
coconuts += line("M112 200Q100 270 118 340M146 150Q160 128 190 118M400 200Q412 270 394 340M366 150Q352 128 322 118M150 408Q176 428 206 438M362 408Q336 428 306 438", "#c08a4e", 10)
coconuts += eyes(256, 226, 68, 38, A) + p("M140 320Q256 292 372 320Q362 424 256 426Q150 424 140 320Z", WHITE, f'stroke="{A}" stroke-width="11"') + line("M144 362Q256 340 368 362M200 312V410M256 306V424M312 312V410", A, 7)

# A ball of wool in a knight's helmet.
A = "#15171b"
knits = "".join(line("M372 392Q470 408 452 470", c, w) for c, w in ((A, 48), (WHITE, 30), ("#c9a14a", 14))) + "".join(line(d, c, w) for c, w in ((A, 54), (WHITE, 34), ("#9aa3ad", 16)) for d in ("M150 330L52 62", "M362 330L460 62"))
knits += edged(disc(256, 284, 172), "#c9a14a", A) + disc(256, 284, 172, "#c9a14a", A, 11)
knits += line("M96 330Q190 440 330 438M100 372Q196 460 300 450M412 330Q360 420 262 452M422 288Q380 392 300 432M92 296Q160 400 260 430", "#86641d", 9)
HELM = "M112 288Q104 104 256 98Q408 104 400 288L344 312L330 236H282L272 372H240L230 236H182L168 312Z"
knits += inked(HELM, "#b4bcc6", A) + p("M140 260Q142 146 226 124Q184 172 178 224L160 284Z", "#e4e9ee") + inked("M238 106Q236 28 330 30Q300 56 334 84Q292 80 274 106Z", "#c8182c", A) + eyes(256, 268, 47, 24, A)

# A bottle cap with a temper.
import math
A = "#0a1238"
TEETH = "M" + "L".join("%.1f %.1f" % (256 + r * math.cos(a), 256 + r * math.sin(a)) for a, r in ((math.pi * i / 21, 226 if i % 2 else 196) for i in range(42))) + "Z"
bottlecaps = edged(bare(TEETH), "#d3182c", A) + inked(TEETH, "#d3182c", A) + disc(256, 256, 160, WHITE, A, 9) + disc(256, 256, 136, "#1c3a9c", A, 7)
bottlecaps += "".join(disc(x, y, r, "#6f93f0") for x, y, r in ((170, 180, 11), (196, 150, 7), (344, 186, 9), (320, 154, 6), (256, 142, 8))) + eyes(256, 232, 58, 35, A) + grin(256, 298, 78, 60, A, 5)

# A plane that needs a nap.
A = "#071c36"
PLANE = "M256 28Q316 66 318 160L318 210L488 322V376L318 334L306 410L370 452V484L256 462L142 484V452L206 410L194 334L24 376V322L194 210L194 160Q196 66 256 28Z"
jetlags = edged(bare(PLANE), "#5aa6e0", A) + inked(PLANE, "#5aa6e0", A) + p("M256 44Q304 78 304 150H208Q208 78 256 44Z", "#c8182c") + line("M60 348L190 300M452 348L322 300", WHITE, 12)
jetlags += "".join(disc(x, 208, 29, WHITE, A, 8) + p(f"M{x - 31} 210A31 31 0 0 1 {x + 31} 210Z", "#2d6ea6", f'stroke="{A}" stroke-width="7"') + disc(x, 220, 9, A) + line(f"M{x - 20} 250Q{x} 262 {x + 20} 250", "#2d6ea6", 8) for x in (224, 288))
jetlags += disc(256, 304, 22, A, "", 0, 30)
jetlags += "".join(p(f"M{x} {y}h{w}v{w * .24}l{-w * .62} {w * .56}h{w * .62}v{w * .24}h{-w}v{-w * .24}l{w * .62} {-w * .56}h{-w * .62}Z", WHITE, f'stroke="{A}" stroke-width="{w * .3}" stroke-linejoin="round" paint-order="stroke"') for x, y, w in ((356, 128, 46), (420, 54, 66)))

def star_points(x, y, r):
    return "L".join("%.1f %.1f" % (x + k * math.sin(math.pi * i / 5), y - k * math.cos(math.pi * i / 5)) for i, k in ((i, r * .42 if i % 2 else r) for i in range(10)))


# The countries. A moose with good manners.
A = "#1a0d0a"
ANTLER = "M196 172Q150 170 128 128Q92 140 60 116Q84 108 88 92Q56 88 40 58Q76 66 96 60Q86 36 98 16Q122 44 140 52Q150 30 172 26Q164 62 178 92Q190 124 226 140Z"
FACE = "M172 150Q256 112 340 150Q368 210 346 280Q390 330 372 400Q340 474 256 476Q172 474 140 400Q122 330 166 280Q144 210 172 150Z"
antlers = f'<g>{bare(ANTLER)}</g><g transform="translate(512 0) scale(-1 1)">{bare(ANTLER)}</g>'
nation_canada = edged(antlers + bare(FACE), "#c8182c", A) + f'<g fill="#e0b070" stroke="{A}" stroke-width="10" stroke-linejoin="round">{antlers}</g>'
nation_canada += inked(FACE, "#8a4a28", A) + inked("M160 330Q256 270 352 330Q384 400 340 436Q256 482 172 436Q128 400 160 330Z", "#c98a58", A, 9)
nation_canada += inked("M168 152Q176 84 256 78Q336 84 344 152Q256 124 168 152Z", "#c8182c", A, 9) + disc(256, 72, 26, WHITE, A, 8) + eyes(256, 224, 48, 30, A, tilt=.1)
nation_canada += disc(214, 350, 13, A, "", 0, 17) + disc(298, 350, 13, A, "", 0, 17) + line("M196 404Q256 444 316 404", A, 11)

# A cheeseburger in sunglasses.
A = "#0c1430"
BUN = "M52 226Q56 76 256 70Q456 76 460 226Z"
FOOT = "M62 366H450Q452 446 380 448H132Q60 446 62 366Z"
nation_usa = edged(bare(BUN) + bare(FOOT) + '<rect x="40" y="220" width="432" height="160" rx="40"/>', "#d8913c", A)
nation_usa += inked(FOOT, "#d8913c", A) + '<rect x="46" y="312" width="420" height="66" rx="33" fill="#6a3018" stroke="%s" stroke-width="10"/>' % A
nation_usa += inked("M52 288H460L412 312L376 348L330 312H250L206 356L160 312H92Z", "#ffc93c", A, 9)
nation_usa += inked("M40 262Q66 300 98 268Q130 304 164 268Q196 304 228 268Q260 304 292 268Q324 304 356 268Q388 304 420 268Q452 298 472 262Q474 224 440 222H72Q38 224 40 262Z", "#4fa84a", A, 9) + inked(BUN, "#e8a94a", A)
nation_usa += "".join(disc(x, y, 9, WHITE, A, 4, 6) for x, y in ((150, 122), (206, 98), (262, 108), (318, 96), (370, 124)))
nation_usa += inked("M104 150H244L236 206Q178 232 122 206ZM268 150H408L390 206Q334 232 276 206Z", "#1c3a9c", A, 10) + line("M96 150H416", "#c8182c", 14)
nation_usa += line("M132 170L156 192M296 170L320 192", WHITE, 8)

# A bear in a fur hat who wants a hug.
A = "#1c0a08"
HEAD = "M106 214Q120 130 256 126Q392 130 406 214Q444 330 380 410Q320 470 256 470Q192 470 132 410Q68 330 106 214Z"
HAT = "M84 190Q80 60 256 52Q432 60 428 190Q440 226 420 236Q256 190 92 236Q72 226 84 190Z"
FLAPS = "M88 210Q34 270 62 372Q104 378 118 330Q128 260 124 214ZM424 210Q478 270 450 372Q408 378 394 330Q384 260 388 214Z"
nation_russia = edged(bare(HEAD) + bare(HAT) + bare(FLAPS), "#8f4a24", A) + inked(HEAD, "#8f4a24", A) + inked(FLAPS, "#5a5f6c", A) + inked(HAT, "#767c8a", A)
nation_russia += inked("M116 128Q136 70 256 66Q376 70 396 128Q256 96 116 128Z", "#b81424", A, 8) + p("M" + star_points(256, 96, 26) + "Z", "#ffc93c", f'stroke="{A}" stroke-width="6"')
nation_russia += eyes(256, 262, 62, 32, A, tilt=.25) + inked("M182 344Q256 300 330 344Q346 420 256 430Q166 420 182 344Z", "#d8a878", A, 8) + disc(256, 336, 28, A, "", 0, 19) + line("M210 378Q256 418 302 378", A, 10)

# A bucket of hot water, and the steam.
A = "#0a1c40"
BUCKET = "M88 220H424L392 456Q256 486 120 456Z"
STEAM = ["M160 190Q120 140 164 104Q200 68 168 26", "M256 180Q216 132 260 94Q296 60 260 18", "M352 190Q312 140 356 104Q392 68 360 26"]
steam = "".join(line(a, "{c}", "{w}") for a in STEAM)
nation_finland = "".join(steam.format(c=c_, w=w) for c_, w in ((A, 62), (WHITE, 44), ("#8ec4ff", 24)))
nation_finland += edged(bare(BUCKET), "#c98a4a", A) + inked(BUCKET, "#c98a4a", A) + "".join(line(f"M{x} 226L{256 + (x - 256) * .82} 462", "#8a5626", 8) for x in (144, 200, 312, 368))
nation_finland += inked("M96 262H416L412 294H100ZM112 398H400L396 428H116Z", "#1c5ac0", A, 8) + eyes(256, 318, 54, 31, A) + grin(256, 356, 58, 38, A, 4)
nation_finland += line("M430 470L470 150", A, 34) + line("M430 470L470 150", "#e8b878", 18) + inked("M440 128Q478 100 498 134Q500 176 468 184Q430 172 440 128Z", "#e8b878", A, 9)

# A meatball that means it.
A = "#0a1f44"
nation_sweden = edged(disc(256, 300, 184) + bare("M246 130V24H262V130Z") + bare("M256 28H396V122H256Z"), "#8a4a28", A) + disc(256, 300, 184, "#8a4a28", A, 11)
nation_sweden += "".join(disc(x, y, r, "#6a3418") for x, y, r in ((140, 250, 16), (372, 268, 13), (166, 384, 14), (352, 384, 17), (256, 450, 12)))
nation_sweden += inked("M92 214Q140 110 256 112Q372 110 420 214Q396 262 366 218Q340 180 318 234Q292 270 270 216Q244 184 222 236Q196 268 174 222Q136 190 118 236Q100 240 92 214Z", "#e8c890", A, 9)
nation_sweden += line("M256 130V24", A, 18) + inked("M256 26H396V122H256Z", "#1c5cb0", A, 9) + p("M296 30H316V118H296ZM260 64H392V84H260Z", "#ffd23c") + eyes(256, 300, 62, 36, A) + grin(256, 358, 80, 62, A, 5)

# A cheque that came back.
A = "#14204a"
PAPER = "M44 96H468V330H44Z"
nation_czechia = "".join(line("M176 350L336 372L176 396L336 420L176 444L336 468", k, w) for k, w in ((A, 58), (WHITE, 40), ("#b8c0d0", 20)))
nation_czechia += f'<g transform="rotate(-7 256 210)">{edged(bare(PAPER), "#dfe8f8", A)}{inked(PAPER, "#eef3fb", A)}{p("M54 106H458V140H54Z", "#2c4ca0")}{line("M70 300H190M330 300H440", "#8aa0d0", 8)}{eyes(256, 208, 60, 36, A)}{grin(256, 262, 66, 44, A, 4)}'
nation_czechia += f'<text x="366" y="250" transform="rotate(-24 366 250)" font-family="Arial Black,Arial" font-weight="900" font-size="0" fill="#c8182c"></text></g>' + inked("M58 72L130 44L158 104L88 134Z", "#c8182c", A, 9)

# A cheese with a few holes in its story.
A = "#2a1408"
WEDGE = "M36 286L300 92Q440 110 478 254V424H36Z"
nation_switzerland = edged(bare(WEDGE), "#ffc93c", A) + inked(WEDGE, "#ffc93c", A) + inked("M36 286L300 92Q440 110 478 254V286Z", "#ffe08a", A, 9)
nation_switzerland += "".join(disc(x, y, r, "#d8941c", A, 7, ry) for x, y, r, ry in ((84, 384, 24, 22), (424, 330, 26, 24), (438, 400, 14, 13), (290, 146, 24, 14), (392, 190, 28, 17), (170, 238, 22, 13)))
nation_switzerland += eyes(252, 316, 56, 32, A) + grin(252, 362, 68, 46, A, 4) + inked("M330 54H372V92H410V134H372V172H330V134H292V92H330Z", "#d8242c", A, 9) + p("M343 74H359V105H390V121H359V152H343V121H312V105H343Z", WHITE)

# A sausage in a bun, flexing.
A = "#1c1008"
ROLL = "M52 300Q40 190 150 196H362Q472 190 460 300Q462 420 350 424H162Q50 420 52 300Z"
WURST = "M20 236Q10 150 96 158Q256 200 416 158Q502 150 492 236Q486 306 400 310Q256 340 112 310Q26 306 20 236Z"
nation_germany = edged(bare(ROLL) + bare(WURST), "#e8b060", A) + inked(ROLL, "#e8b060", A) + inked(WURST, "#b84a24", A)
nation_germany += "".join(line(f"M{x} 186L{x + 22} 212", "#7a2a10", 9) for x in (74, 122, 358, 406)) + eyes(256, 236, 54, 32, A) + grin(256, 284, 62, 40, A, 4)
nation_germany += "".join(line("M84 366Q136 326 186 366T288 366T390 366L430 350", k, w) for k, w in ((A, 32), ("#ffd23c", 18)))
nation_germany += inked("M150 150L176 66Q256 30 336 66L362 150Q256 122 150 150Z", "#2f7a48", A, 9) + inked("M162 120Q256 92 350 120L362 150Q256 122 150 150Z", "#141418", A, 6) + inked("M330 72Q372 10 392 22Q396 56 350 96Z", WHITE, A, 7)

ART = dict(krackers=krackers, hotwings=wings, fryers=fryers, mild=mild, brewins=brewins, quacks=quacks, shakes=shakes, boilers=boilers,
           savers=savers, flans=flans, candycanes=candycanes, backhoes=backhoes, avalunch=avalunch, jorts=jorts, stares=stares, pancakes=pancakes,
           rings=rings, canoedians=canoedians, breadators=breadators, evileggs=evileggs, eyelanders=eyelanders, strangers=strangers,
           cinnators=cinnators, pigeons=pigeons, boos=boos, lightbulbs=lightbulbs, leaks=leaks, manmoths=manmoths, coconuts=coconuts,
           knits=knits, bottlecaps=bottlecaps, jetlags=jetlags,
           nation_canada=nation_canada, nation_usa=nation_usa, nation_russia=nation_russia, nation_finland=nation_finland, nation_sweden=nation_sweden, nation_czechia=nation_czechia, nation_switzerland=nation_switzerland, nation_germany=nation_germany)
if __name__ == "__main__":
    for name, art in ART.items():
        if sys.argv[2:] and name not in sys.argv[2:]:
            continue
        page = f"{TMP}/{name}.html"
        with open(page, "w") as f:
            f.write(f'<style>*{{margin:0}}</style><svg width=1024 height=1024 viewBox="-14 -14 540 540">{art}</svg>')
        subprocess.run([EDGE, "--headless=new", "--no-sandbox", "--disable-gpu", "--hide-scrollbars", "--default-background-color=00000000",
                        f"--user-data-dir={TMP}/ec", "--window-size=1024,1200", f"--screenshot={TMP}/{name}.png", "file:///" + page],
                       stdin=subprocess.DEVNULL, capture_output=True, timeout=30)
        Image.open(f"{TMP}/{name}.png").convert("RGBA").crop((0, 0, 1024, 1024)).resize((512, 512), Image.LANCZOS).save(f"{D}/crest_{name}.png")
