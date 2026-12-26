"""Six different men: head shapes from the MakeHuman base (CC0) and a painted skin for each.

Everything is painted here from numbers, nobody real is copied. A face picture
is wrapped round the head like a label round a can: across is the angle from
the front, down is the height (see game/shaders/skin.gdshader).
"""
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

from human import Base, compact, normals_of
from meshkit import smooth, unit

WIDE, HIGH = 2048, 1024
LOW, TOP = 1.54, 1.90
AXIS_Z = -0.045
EYE = np.array([0.0, 1.765, -0.128])
PICTURES = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "textures", "faces")

# mix: how much of each base shape. The rest are plain amounts, 0 is average.
MEN = [
    dict(mix=(1.0, 0.0, 0.0), muscle=0.7, jaw=0.05, chin=0.003, nose=0.0, brow=0.002, cheek=0.0, skin=(205, 156, 130), red=0.6,
         hair=(58, 40, 28), beard=0.35, tash=0.35, long=0.0, fluff=0.0, freckles=0.0, eye=(82, 104, 120)),
    dict(mix=(1.0, 0.0, 0.0), muscle=0.3, jaw=-0.04, chin=-0.002, nose=-0.002, brow=0.0, cheek=0.003, skin=(222, 172, 148), red=0.8,
         hair=(150, 112, 66), beard=0.05, tash=0.08, long=0.6, fluff=0.0, freckles=0.7, eye=(92, 124, 150)),
    dict(mix=(0.75, 0.25, 0.0), muscle=0.8, jaw=0.03, chin=0.002, nose=0.004, brow=0.003, cheek=-0.002, skin=(182, 130, 100), red=0.5,
         hair=(26, 20, 17), beard=1.0, tash=1.0, long=0.5, fluff=0.0075, freckles=0.0, eye=(74, 50, 32)),
    dict(mix=(0.0, 1.0, 0.0), muscle=0.7, jaw=0.02, chin=0.0, nose=0.0, brow=0.001, cheek=0.0, skin=(134, 92, 69), red=0.25,
         hair=(17, 14, 13), beard=0.40, tash=0.55, long=0.0, fluff=0.001, freckles=0.0, eye=(48, 30, 20)),
    dict(mix=(0.1, 0.0, 0.9), muscle=0.5, jaw=0.0, chin=0.0, nose=0.0, brow=0.0, cheek=0.002, skin=(206, 160, 126), red=0.5,
         hair=(20, 17, 16), beard=0.06, tash=0.16, long=0.35, fluff=0.0, freckles=0.0, eye=(50, 33, 23)),
    dict(mix=(1.0, 0.0, 0.0), muscle=1.0, jaw=0.07, chin=0.004, nose=0.005, brow=0.003, cheek=0.002, skin=(218, 164, 140), red=0.9,
         hair=(128, 66, 34), beard=0.95, tash=0.9, long=1.0, fluff=0.006, freckles=0.5, eye=(86, 118, 104)),
]

_base = None


def base():
    global _base
    if _base is None:
        _base = Base()
    return _base


def build(man, like=None):
    """Head and eyes of one man, in bind pose. like is the skull the helmet was made for."""
    b = base()
    white, black, asian = man["mix"]
    v = b.shaped([("caucasian-male-young", white), ("african-male-young", black), ("asian-male-young", asian),
                  ("universal-male-young-averagemuscle-averageweight", 1.0 - man["muscle"]),
                  ("universal-male-young-maxmuscle-averageweight", man["muscle"])])
    scale = 1.03
    eye = 0.5 * (b.head_of(v, "eye.L") + b.head_of(v, "eye.R")) * scale
    v = v * scale + (EYE - eye)
    tris = b.tris("body")
    keep = (v[tris][:, :, 1].min(axis=1) > 1.545) & (np.abs(v[tris][:, :, 0]).max(axis=1) < 0.13)
    hv, ht = compact(v, tris[keep])
    ev, et = compact(v, np.concatenate([b.tris("helper-l-eye"), b.tris("helper-r-eye")]))
    if like is not None:
        # Every skull fits the same helmet: stretch the top half to match.
        mid, half = skull_of(hv)
        for a in (hv, ev):
            up = smooth(a[:, 1], EYE[1] - 0.02, EYE[1] + 0.05)[:, None]
            a += (like[0] + (a - mid) * (like[1] / half) - a) * up

    x, y = np.abs(hv[:, 0]), hv[:, 1]
    front = smooth(-hv[:, 2], 0.06, 0.11)
    jaw = smooth(-y, -1.715, -1.67) * smooth(y, 1.60, 1.645) * smooth(x, 0.015, 0.05) * smooth(-hv[:, 2], 0.0, 0.05)
    hv[:, 0] *= 1.0 + man["jaw"] * jaw
    near = lambda at, r: np.exp(-((np.stack([x, y, hv[:, 2]], axis=1) - at) ** 2).sum(axis=1) / (r * r))
    push = np.zeros_like(hv)
    push[:, 2] -= man["chin"] * near([0, 1.655, -0.14], 0.022) * 1.4
    push[:, 1] -= man["chin"] * near([0, 1.655, -0.14], 0.022)
    push[:, 2] -= man["nose"] * near([0, 1.733, -0.17], 0.016) * 1.2
    push[:, 1] -= man["nose"] * near([0, 1.728, -0.17], 0.014) * 0.5
    push[:, 0] += np.sign(hv[:, 0]) * man["nose"] * near([0.014, 1.722, -0.155], 0.010) * 0.7
    push[:, 2] -= man["brow"] * near([0.03, 1.783, -0.14], 0.016)
    push[:, 0] += np.sign(hv[:, 0]) * man["cheek"] * near([0.055, 1.725, -0.10], 0.028) * 1.4
    hv += push * np.maximum(front, 0.3)[:, None]
    # Below the collar the neck narrows, so his shoulders never poke through the jersey.
    out = np.hypot(hv[:, 0], hv[:, 2] + 0.022)
    most = np.interp(hv[:, 1], [1.54, 1.585, 1.605, 1.622, 1.638], [0.048, 0.055, 0.062, 0.088, 1.0])
    pull = np.minimum(most / np.maximum(out, 1e-6), 1.0)
    hv[:, 0] *= pull
    hv[:, 2] = (hv[:, 2] + 0.022) * pull - 0.022
    hn = normals_of(hv, ht)
    # Beard and long hair stand off the skin.
    lift = man["fluff"] * beard_at(hv, man) + 0.011 * man["long"] * nape_at(hv)
    lift *= 0.75 + 0.5 * noise3(hv * 95.0, 3)
    hv += hn * lift[:, None]
    return hv, normals_of(hv, ht), ht, ev, normals_of(ev, et), et


def skull_of(v):
    skull = v[v[:, 1] > EYE[1] + 0.02]
    mid = np.array([0.0, EYE[1] + 0.025, 0.5 * (skull[:, 2].min() + skull[:, 2].max())])
    return mid, np.array([skull[:, 0].max(), skull[:, 1].max() - mid[1], 0.5 * (skull[:, 2].max() - skull[:, 2].min())])


def noise3(p, seed=0):
    """Smooth random numbers in space, 0 to 1."""
    p = np.asarray(p, dtype=np.float32)
    i = np.floor(p).astype(np.int64)
    f = (p - i).astype(np.float32)
    f = f * f * (3 - 2 * f)
    out = 0.0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                h = (i[..., 0] + dx) * 374761393 + (i[..., 1] + dy) * 668265263 + (i[..., 2] + dz) * 1274126177 + seed * 9176
                h = (h ^ (h >> 13)) * 1103515245 & 0x7FFFFFFF
                h = ((h ^ (h >> 16)) & 0xFFFF) / 65535.0
                out = out + h * np.abs(1 - dx - f[..., 0]) * np.abs(1 - dy - f[..., 1]) * np.abs(1 - dz - f[..., 2])
    return out


# ---- where things grow ----

def beard_at(p, man):
    """0 to 1: jaw, chin and round the mouth."""
    x, y, z = np.abs(p[..., 0]), p[..., 1], p[..., 2]
    # The edge runs from the ear down the cheek to the corner of the mouth.
    edge = np.interp(x, [0.0, 0.028, 0.045, 0.062, 0.072, 0.09], [1.683, 1.688, 1.694, 1.712, 1.742, 1.76])
    low = np.interp(z, [-0.16, -0.10, -0.05], [1.628, 1.640, 1.675])
    chin = smooth(edge - y, -0.004, 0.010) * smooth(y - low, -0.012, 0.008) * smooth(-z, 0.040, 0.058)
    lip = lips_at(p)
    under = smooth(-np.abs(y - 1.671), -0.006, -0.002) * smooth(x, 0.006, 0.013) * smooth(-x, -0.026, -0.018)
    chin = np.clip(chin * (1 - (0.6 - 0.45 * min(man["beard"], 1.0)) * under), 0, 1) * man["beard"]
    tash = smooth(-np.abs(y - 1.7015 + 0.28 * np.maximum(x - 0.010, 0)), -0.0100, -0.0030) * smooth(-x, -0.037, -0.022) * smooth(-z, 0.10, 0.12) * man["tash"]
    side = smooth(-np.abs(y - 1.688), -0.018, -0.010) * smooth(-np.abs(x - 0.031), -0.006, -0.002) * smooth(-z, 0.10, 0.12) * min(man["tash"], man["beard"])
    return np.maximum(np.maximum(chin, tash), side) * (1 - np.clip(lip * 1.6, 0, 1))


def lips_at(p):
    x, y, z = np.abs(p[..., 0]), p[..., 1], p[..., 2]
    top = np.interp(x, [0.0, 0.0055, 0.016, 0.0265], [1.6955, 1.6975, 1.6945, 1.6895])
    low = np.interp(x, [0.0, 0.010, 0.020, 0.0265], [1.6765, 1.6780, 1.6835, 1.6890])
    return smooth(top - y, -0.0008, 0.0012) * smooth(y - low, -0.0012, 0.0020) * smooth(-x, -0.0275, -0.0255) * smooth(-z, 0.09, 0.11)


def nape_at(p):
    x, y, z = np.abs(p[..., 0]), p[..., 1], p[..., 2]
    return smooth(z, -0.026, 0.004) * smooth(y, 1.655, 1.69) * (1 - ear_at(p))


def ear_at(p):
    x, y, z = np.abs(p[..., 0]), p[..., 1], p[..., 2]
    return smooth(x, 0.0745, 0.079) * smooth(-np.abs(y - 1.748), -0.036, -0.030) * smooth(-np.abs(z + 0.045), -0.034, -0.026)


def hair_at(p, man):
    x, y, z = np.abs(p[..., 0]), p[..., 1], p[..., 2]
    line = np.interp(z, [-0.17, -0.12, -0.085, -0.066, -0.052], [1.835, 1.825, 1.805, 1.765, 1.735])
    top = smooth(y - line, -0.004, 0.010)
    low = 1.690 - 0.025 * man["long"]
    back = smooth(z, -0.030, -0.014) * smooth(y - low, -0.012, 0.018)
    burn = smooth(-np.abs(z + 0.062), -0.012, -0.007) * smooth(y, 1.722, 1.738) * smooth(x, 0.058, 0.066)
    return np.maximum(np.maximum(top, back), burn) * (1 - ear_at(p))


# ---- painting ----

def across(p):
    """Where a point is on the picture, 0 to 1 each way."""
    return 0.5 + np.arctan2(p[..., 0], -(p[..., 2] - AXIS_Z)) / (2 * np.pi), (TOP - p[..., 1]) / (TOP - LOW)


def openness(v, n, t, turns=30, size=256):
    """How much of the sky each vertex sees, from depth pictures taken all round."""
    seen, total = np.zeros(len(v)), np.zeros(len(v))
    lift = v + n * 0.0015
    for k in range(turns):
        h = 1 - 2 * (k + 0.5) / turns
        a = k * 2.399963
        d = np.array([np.cos(a) * np.sqrt(1 - h * h), h, np.sin(a) * np.sqrt(1 - h * h)])
        r = unit(np.cross(d, [0.0, 1.0, 0.01]))
        u = np.cross(r, d)
        c = v.mean(axis=0)
        to = lambda q: (((q - c) @ r / 0.42 + 0.5) * size, ((q - c) @ u / 0.42 + 0.5) * size, (q - c) @ d)
        depth = raster(*to(v), t, size, size)[0]
        px, py, pz = to(lift)
        facing = np.clip(n @ d, 0, 1)
        at = depth[np.clip(py.astype(int), 0, size - 1), np.clip(px.astype(int), 0, size - 1)]
        seen += facing * (pz >= at - 0.0022)
        total += facing
    return seen / np.maximum(total, 1e-6)


def raster(px, py, pz, t, wide, high, *fields):
    """Nearest surface per pixel (largest pz), and any per-vertex fields there."""
    depth = np.full((high, wide), -9.0)
    outs = [np.zeros((high, wide) + f.shape[1:]) for f in fields]
    for a, b, c in t:
        x0, x1 = max(int(min(px[a], px[b], px[c])), 0), min(int(max(px[a], px[b], px[c])) + 2, wide)
        y0, y1 = max(int(min(py[a], py[b], py[c])), 0), min(int(max(py[a], py[b], py[c])) + 2, high)
        if x0 >= x1 or y0 >= y1:
            continue
        d = (py[b] - py[c]) * (px[a] - px[c]) + (px[c] - px[b]) * (py[a] - py[c])
        if abs(d) < 1e-9:
            continue
        gx, gy = np.arange(x0, x1)[None, :], np.arange(y0, y1)[:, None]
        w0 = ((py[b] - py[c]) * (gx - px[c]) + (px[c] - px[b]) * (gy - py[c])) / d
        w1 = ((py[c] - py[a]) * (gx - px[c]) + (px[a] - px[c]) * (gy - py[c])) / d
        w2 = 1 - w0 - w1
        z = w0 * pz[a] + w1 * pz[b] + w2 * pz[c]
        part = depth[y0:y1, x0:x1]
        ok = (w0 >= -1e-6) & (w1 >= -1e-6) & (w2 >= -1e-6) & (z > part)
        part[ok] = z[ok]
        for f, o in zip(fields, outs):
            w = np.stack([w0[ok], w1[ok], w2[ok]], axis=1)
            o[y0:y1, x0:x1][ok] = w @ f[[a, b, c]]
    return (depth, *outs)


def paint(number, head):
    man = MEN[number]
    rng = np.random.default_rng(100 + number)
    hv, hn, ht, ev, en, et = head
    v, t = np.concatenate([hv, ev]), np.concatenate([ht, et + len(hv)])
    is_eye = np.concatenate([np.zeros(len(hv)), np.ones(len(ev))])
    sky = np.concatenate([openness(hv, hn, ht), np.ones(len(ev))])
    u, w = across(v)
    px, py = u * WIDE, w * HIGH
    # Triangles over the seam at the back are drawn once at each end.
    wraps = np.ptp(px[t], axis=1) > WIDE / 2
    radius = np.hypot(v[:, 0], v[:, 2] - AXIS_Z)
    fields = [np.concatenate([v, v]), np.concatenate([is_eye, is_eye]), np.concatenate([sky, sky])]
    count = len(v)
    left, right = np.where(px > WIDE / 2, px - WIDE, px), np.where(px < WIDE / 2, px + WIDE, px)
    fields = [np.concatenate([f, f[:count]]) for f in fields]
    all_t = np.concatenate([t[~wraps], t[wraps] + count, t[wraps] + 2 * count])
    depth, p, eye, sky = raster(np.concatenate([px, left, right]), np.tile(py, 3), np.tile(radius, 3), all_t, WIDE, HIGH, *fields)
    empty = depth < -1
    p[empty] = [0.0, 1.6, 0.03]
    eye = eye > 0.5
    x, y, z = np.abs(p[..., 0]), p[..., 1], p[..., 2]
    front = smooth(-z, 0.07, 0.11)

    c = np.tile(np.array(man["skin"], float), (HIGH, WIDE, 1))

    def mix(colour, amount):
        c[:] = c + (np.array(colour, float) - c) * np.clip(amount, 0, 1)[..., None]

    def times(colour, amount):
        c[:] = c * (1 + (np.array(colour, float) - 1) * np.clip(amount, 0, 1)[..., None])

    spot = lambda at, r: np.exp(-((np.stack([x, y], axis=-1) - at) ** 2 / np.array(r) ** 2).sum(axis=-1)) * front
    # Blood under the skin: cheeks, nose and ears. Yellower forehead, darker round the eyes.
    red = man["red"]
    times([1.05, 0.80, 0.78], red * (0.50 * spot([0.043, 1.722], [0.022, 0.020]) + 0.42 * spot([0.004, 1.729], [0.015, 0.014]) + 0.5 * ear_at(p)))
    times([1.02, 1.01, 0.92], 0.6 * smooth(y, 1.785, 1.81) * front)
    times([0.86, 0.76, 0.78], 0.60 * spot([0.032, 1.7515], [0.015, 0.0055]) + 0.45 * spot([0.032, 1.773], [0.019, 0.006]) + 0.4 * spot([0.018, 1.764], [0.006, 0.008]))
    # Blotches, pores and freckles.
    blotch = noise3(p * 60, number) * 0.6 + noise3(p * 140, number + 7) * 0.4 - 0.5
    c *= (1 + blotch * np.array([[[0.05, 0.13, 0.13]]]) * 1.1)[..., :] if blotch.ndim == 3 else (1 + blotch[..., None] * np.array([0.06, 0.15, 0.15]))
    pores = np.asarray(Image.fromarray(rng.integers(0, 255, (HIGH, WIDE), dtype=np.uint8)).filter(ImageFilter.GaussianBlur(0.9)), float) / 127.5 - 1
    c *= 1 + pores[..., None] * 0.16
    if man["freckles"] > 0:
        page = Image.new("L", (WIDE, HIGH), 0)
        dot = ImageDraw.Draw(page)
        for _ in range(5200):
            col, row, r = rng.uniform(0, WIDE), rng.uniform(0, HIGH), rng.uniform(0.5, 1.7)
            dot.ellipse([col - r * 0.8, row - r, col + r * 0.8, row + r], fill=int(rng.uniform(70, 230)))
        dots = np.asarray(page.filter(ImageFilter.GaussianBlur(0.7)), float) / 255
        times([0.70, 0.54, 0.46], man["freckles"] * dots * np.clip(1.6 * spot([0.026, 1.735], [0.036, 0.024]) + 0.2 * front, 0, 1))
    # Lines: from the nose to the mouth, under the eyes, across the forehead.
    fold = np.abs(x - np.interp(y, [1.690, 1.705, 1.722], [0.036, 0.029, 0.0195]))
    times([0.72, 0.58, 0.56], 0.38 * np.exp(-(fold / 0.0022) ** 2) * smooth(y, 1.686, 1.698) * smooth(-y, -1.725, -1.715) * front)
    for at in (1.808, 1.819):
        line = np.abs(y - at - 0.0025 * np.sin(p[..., 0] * 70 + at * 900))
        times([0.80, 0.70, 0.68], 0.28 * np.exp(-(line / 0.0011) ** 2) * smooth(-x, -0.045, -0.02) * front)
    times([0.72, 0.60, 0.58], 0.32 * np.exp(-((x - 0.0065 - 0.1 * (y - 1.782)) / 0.0011) ** 2) * smooth(-np.abs(y - 1.785), -0.010, -0.004) * front)
    # Lips, with small upright creases and a dark line between them.
    lips = lips_at(p)
    crease = noise3(np.stack([p[..., 0] * 900, p[..., 1] * 90, p[..., 2] * 0], axis=-1), 5)
    dark_skin = 1.0 if sum(man["skin"]) < 320 else 0.0
    mix(np.array(man["skin"]) * ([0.90, 0.70, 0.72] if dark_skin else [0.86, 0.60, 0.60]), 0.72 * lips)
    c *= 1 - (0.16 * lips * crease)[..., None]
    times([0.36, 0.24, 0.24], 0.85 * np.exp(-((y - np.interp(x, [0, 0.012, 0.0265], [1.6892, 1.6900, 1.6892])) / 0.0011) ** 2) * smooth(-x, -0.0275, -0.024) * front)
    # What sees little sky is darker and redder: nostrils, ears, under the lip.
    shut = 1 - np.clip((sky - 0.15) / 0.60, 0, 1)
    times([0.55, 0.36, 0.34], 0.85 * shut * (1 - eye))
    times([0.16, 0.08, 0.08], 0.9 * smooth(-np.hypot((x - 0.0082) / 0.0045, (y - 1.7150) / 0.0024), -1.0, -0.4) * smooth(-z, 0.13, 0.15))

    # Shadow of hair under the skin, then the hairs themselves.
    beard, hair = beard_at(p, man), hair_at(p, man)
    dye = np.array(man["hair"], float)
    ghost = np.maximum(beard_at(p, dict(man, beard=1.0, tash=0.8)) * 0.13, 0)
    mix(np.array(man["skin"]) * [0.70, 0.72, 0.76], ghost * 1.3)
    mix(dye * 0.75, np.clip(beard * np.where(beard > 0.6, 0.85, 0.42), 0, 0.9))
    mix(dye * 0.62, hair * 0.92)

    # Eyeballs: wet white, veins, iris with spokes and a dark rim.
    if eye.any():
        for side in (-1.0, 1.0):
            mine = eye & (p[..., 0] * side > 0)
            ball = ev[ev[:, 0] * side > 0]
            at = 0.5 * (ball.min(axis=0) + ball.max(axis=0))
            dx, dy = p[..., 0] - at[0], y - at[1]
            r = np.hypot(dx, dy)
            spokes = noise3(np.stack([np.arctan2(dy, dx) * 9, r * 500, r * 0], axis=-1), 8)
            white = np.array([214, 204, 196.0]) * (0.86 + 0.14 * smooth(-r, -0.013, -0.007))[..., None]
            iris = np.array(man["eye"], float) * (0.65 + 0.8 * spokes * smooth(r, 0.002, 0.004))[..., None]
            e = white + (iris - white) * smooth(-r, -0.0064, -0.0058)[..., None]
            e *= (1 - 0.65 * np.exp(-((r - 0.0060) / 0.0006) ** 2))[..., None]
            e *= (1 - 0.95 * smooth(-r, -0.0030, -0.0026))[..., None]
            # The upper lid throws a shadow on it.
            e *= (1 - 0.42 * smooth(dy, 0.001, 0.006))[..., None]
            c[mine] = e[mine]
        rim = np.asarray(Image.fromarray((eye * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(3.0)), float) / 255
        edge = np.clip(rim * 2.4, 0, 1) * (1 - eye)
        times([0.30, 0.22, 0.20], edge * np.where(y > EYE[1] - 0.001, 0.95, 0.40))

    picture = Image.fromarray(np.uint8(np.clip(c, 0, 255)))
    # ---- single hairs ----
    pen = ImageDraw.Draw(picture, "RGBA")
    mm = np.array([WIDE / (2 * np.pi * 0.085), HIGH / (TOP - LOW)]) / 1000.0

    def hairs(mask, count, long, way, thick, alpha, spread=0.5, tone=1.0):
        chance = np.clip(mask, 0, None).ravel() * ~empty.ravel() * ~eye.ravel()
        if chance.sum() <= 0:
            return
        for k in rng.choice(chance.size, count, p=chance / chance.sum()):
            row, col = divmod(int(k), WIDE)
            d = np.array(way(p[row, col]), float) + rng.normal(0, spread, 2)
            d = d / max(np.hypot(*d), 1e-6) * long * rng.uniform(0.6, 1.3) * mm
            shade = np.clip(dye * tone * rng.uniform(0.55, 1.55), 0, 255).astype(int)
            pen.line([col, row, col + d[0], row + d[1]], fill=(*shade.tolist(), int(alpha * 255 * rng.uniform(0.6, 1.0))), width=thick)

    out = lambda q: np.sign(q[0])
    hairs(hair, 26000, 9.0, lambda q: (0.55 * out(q), 1.0) if q[1] < 1.80 else (0.8 * out(q), 0.5), 1, 0.75, 0.25, 1.15)
    if man["beard"] > 0.6:
        hairs(beard ** 1.5, 30000, 5.0, lambda q: (0.25 * out(q), 1.0), 1, 0.75, 0.40, 1.1)
    else:
        hairs(beard, int(26000 * max(man["beard"], man["tash"])), 0.9, lambda q: (0.1 * out(q), 1.0), 1, 0.62, 0.5, 0.8)
    ridge = np.interp(x, [0.010, 0.024, 0.040, 0.054], [1.7800, 1.7842, 1.7875, 1.7800])
    thin = np.interp(x, [0.010, 0.020, 0.040, 0.054], [0.0032, 0.0036, 0.0027, 0.0010])
    brow = smooth(-np.abs(y - ridge) / thin, -1.15, -0.55) * smooth(x, 0.0095, 0.0135) * smooth(-x, -0.055, -0.050) * front
    hairs(brow, 1700, 5.5, lambda q: (out(q) * (0.5 + 22 * abs(q[0])), -0.8 + 30 * max(abs(q[0]) - 0.012, 0)), 1, 0.80, 0.22, 0.75)
    os.makedirs(PICTURES, exist_ok=True)
    picture.save(os.path.join(PICTURES, "face_%d.webp" % number), quality=90, method=6)
    return number


def job(number):
    first = build(MEN[0])
    head = first if number == 0 else build(MEN[number], skull_of(first[0]))
    return paint(number, head)


if __name__ == "__main__":
    from multiprocessing import Pool
    with Pool(6) as pool:
        print(pool.map(job, range(len(MEN))))
