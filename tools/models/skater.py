"""Builds assets/models/skater.glb: a hockey player in full gear on a 17-bone skeleton.

Bind pose, metres: feet on y = 0, facing -z, his right is +x. The game poses the
bones from code (game/skater_view.gd), so there are no animations in here.
The shader paints the kit from bind-pose coordinates, stored in the two UV sets:
UV = (x, y), UV2 = (z, part number). COLOR is skin colour on the head, and its
alpha is baked shading everywhere.
"""
import os
import sys

import numpy as np

from human import Base, compact, normals_of
from meshkit import (Glb, along, both, box, cone, cut, ellipsoid, join, length, mesh_of, shade,
                     smooth, tube, unit)

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "models", "skater.glb")
JERSEY, PANTS, SOCK, BOOT, STEEL, GLOVE, HELMET, SKIN, HOLDER, STRAP = range(10)

HIP = np.array([0.0, 1.05, 0.0])
SHOULDER = np.array([0.20, 1.52, 0.0])
ELBOW = SHOULDER + 0.29 * unit([0.62, -0.70, -0.35])
WRIST = ELBOW + 0.275 * unit([0.30, -0.55, -0.78])
THIGH = np.array([0.105, 1.03, 0.0])
KNEE = np.array([0.125, 0.60, -0.01])
ANKLE = np.array([0.135, 0.15, 0.02])
NECK = np.array([0.0, 1.575, 0.0])
HEAD = np.array([0.0, 1.70, -0.02])


def side_of(p, side):
    q = np.array(p, float)
    q[0] *= side
    return q


BONES = [("hips", -1, HIP), ("spine", 0, np.array([0, 1.16, 0.005])), ("chest", 1, np.array([0, 1.34, 0.0])),
         ("neck", 2, NECK), ("head", 3, HEAD)]
for word, side in (("L", -1), ("R", 1)):
    n = len(BONES)
    BONES += [("upper_arm_" + word, 2, side_of(SHOULDER, side)), ("forearm_" + word, n, side_of(ELBOW, side)),
              ("hand_" + word, n + 1, side_of(WRIST, side)), ("thigh_" + word, 0, side_of(THIGH, side)),
              ("shin_" + word, n + 3, side_of(KNEE, side)), ("foot_" + word, n + 4, side_of(ANKLE, side))]
BONE = {b[0]: i for i, b in enumerate(BONES)}


def mirrored(p):
    """Folds left onto right, so every shape is written once."""
    q = p.copy()
    q[:, 0] = np.abs(q[:, 0])
    return q


# ---- cloth ----

def wave(p, way, size, bend=0.35, seed=0.0):
    """Soft ripples that wander and fade in and out, like folds in heavy cloth."""
    warp = np.sin(p[:, 0] * 15 + seed) + np.sin(p[:, 1] * 11 + seed * 2.1) + np.sin(p[:, 2] * 17 + seed * 0.7)
    s = 0.5 + 0.5 * np.sin((p @ unit(way)) * (2 * np.pi / size) + warp * bend * 2.6 + seed)
    patch = 0.55 + 0.45 * np.sin(p[:, 0] * 23 + p[:, 2] * 9 + seed * 3.0) * np.sin(p[:, 1] * 19 + p[:, 2] * 21 + seed * 1.7)
    return s ** 1.6 * patch


def profile(y, table):
    return np.interp(y, [r[0] for r in table], [r[1] for r in table])


CHEST_X = [(0.86, 0.236), (0.95, 0.230), (1.10, 0.208), (1.25, 0.212), (1.40, 0.226), (1.50, 0.205), (1.56, 0.13), (1.62, 0.075), (1.7, 0.06)]
CHEST_Z = [(0.86, 0.186), (0.95, 0.180), (1.10, 0.160), (1.25, 0.163), (1.40, 0.170), (1.50, 0.145), (1.56, 0.105), (1.62, 0.078), (1.7, 0.06)]
SKIRT = 0.905


def jersey(p):
    q = mirrored(p)
    rx, rz = profile(q[:, 1], CHEST_X), profile(q[:, 1], CHEST_Z)
    k = ((q[:, 0] / rx) ** 2.5 + (np.abs(q[:, 2]) / rz) ** 2.5) ** (1 / 2.5)
    torso = (k - 1.0) * np.minimum(rx, rz) * 0.85
    torso = np.maximum(torso, q[:, 1] - 1.66)
    pad = ellipsoid(q, SHOULDER + [-0.022, 0.006, 0.0], np.array([0.100, 0.074, 0.102]))
    chest = ellipsoid(q, np.array([0.085, 1.40, -0.075]), np.array([0.12, 0.13, 0.105]))
    body = join(join(torso, pad, 0.05), chest, 0.05)
    t, _ = along(q, SHOULDER, ELBOW)
    arm = tube(q, [SHOULDER, ELBOW * 0.55 + SHOULDER * 0.45, ELBOW, ELBOW * 0.4 + WRIST * 0.6, WRIST - 0.01 * unit(WRIST - ELBOW)],
               [0.094, 0.088, 0.083, 0.074, 0.071])
    d = join(body, arm, 0.045)
    # Folds: hanging from the shoulders, bunched at the elbow and waist.
    upper, fore = unit(ELBOW - SHOULDER), unit(WRIST - ELBOW)
    near_arm = smooth(q[:, 0], 0.22, 0.30)
    drape = wave(p, [1.0, 0.18, 0.5], 0.150, 0.45, 1.3) * smooth(-q[:, 1], -1.32, -0.95)
    waist = wave(p, [0.25, 1.0, 0.1], 0.125, 0.6, 4.0) * smooth(-np.abs(q[:, 1] - 1.12), -0.14, -0.02)
    pull = wave(q, [0.75, 0.65, 0.0], 0.13, 0.4, 2.2) * smooth(-length(q - np.array([0.2, 1.36, 0])), -0.17, -0.05)
    bunch = wave(p, upper, 0.095, 0.5, 0.4) * smooth(-length(q - ELBOW), -0.17, -0.03)
    cuff = wave(p, fore, 0.075, 0.5, 5.0) * smooth(-length(q - WRIST), -0.20, -0.04)
    d = d + 0.006 - 0.019 * (drape + waist * 0.8 + pull * 0.8) * (1 - near_arm) - 0.016 * (bunch * 1.2 + cuff * 0.9) * near_arm
    # Open neck and a hem that hangs below the waist.
    d = cut(d, ellipsoid(q, np.array([0, 1.665, -0.028]), np.array([0.074, 0.075, 0.072])), 0.006)
    hem = SKIRT + 0.012 * np.sin(p[:, 0] * 14 + 1.0) - 0.02 * smooth(p[:, 2], -0.1, 0.15)
    d = both(d, hem - q[:, 1], 0.006)
    # Hollow, so you see up inside the hem instead of a flat lid.
    hollow = np.maximum(d + 0.016, q[:, 1] - (SKIRT + 0.09))
    return cut(d, hollow, 0.004)


def pants(p):
    q = mirrored(p)
    seat = ellipsoid(q, np.array([0.0, 1.03, 0.015]), np.array([0.185, 0.14, 0.158]))
    leg = tube(q, [np.array([0.10, 1.0, 0.0]), np.array([0.122, 0.80, 0.0]), np.array([0.13, 0.62, -0.005])],
               [0.128, 0.128, 0.116])
    thigh_pad = box(q, np.array([0.165, 0.84, -0.03]), np.array([0.075, 0.13, 0.10]), 0.06)
    d = join(join(seat, leg, 0.05), thigh_pad, 0.04)
    d = d - 0.006 * wave(p, [0.2, 1.0, 0.2], 0.09, 0.5, 2.0) * smooth(-q[:, 1], -0.98, -0.8)
    d = both(d, 0.655 - 0.10 * (0.12 - q[:, 2]) * 0.25 - q[:, 1], 0.014)
    return cut(d, np.maximum(leg + 0.022, q[:, 1] - 0.72), 0.006)


def sock(p):
    q = mirrored(p)
    leg = tube(q, [np.array([0.122, 0.74, 0.0]), KNEE, np.array([0.13, 0.42, 0.012]), np.array([0.134, 0.20, 0.018])],
               [0.074, 0.072, 0.066, 0.052])
    cap = ellipsoid(q, KNEE + [0, 0.005, -0.035], np.array([0.066, 0.082, 0.058]))
    shin = box(q, np.array([0.130, 0.40, -0.028]), np.array([0.052, 0.155, 0.040]), 0.034)
    calf = ellipsoid(q, np.array([0.132, 0.44, 0.045]), np.array([0.052, 0.10, 0.042]))
    d = join(join(join(leg, cap, 0.03), shin, 0.03), calf, 0.03)
    d = d - 0.0035 * wave(p, [0.1, 1, 0.1], 0.06, 0.5, 1.0) * smooth(-np.abs(q[:, 1] - 0.22), -0.12, 0.0)
    return both(d, 0.205 - q[:, 1], 0.008)


# ---- skates ----

def boot(p):
    q = mirrored(p) - ANKLE * [1, 0, 1]
    q[:, 0] += 0.0
    ankle = tube(q, [np.array([0, 0.245, 0.012]), np.array([0, 0.17, 0.004]), np.array([0, 0.105, 0.022])],
                 [0.054, 0.047, 0.046])
    foot = tube(q, [np.array([0, 0.108, 0.045]), np.array([0, 0.112, -0.05]), np.array([0, 0.098, -0.155])],
                [0.040, 0.043, 0.039])
    toe = ellipsoid(q, np.array([0, 0.095, -0.165]), np.array([0.047, 0.037, 0.055]))
    tongue = box(q, np.array([0, 0.225, -0.052]), np.array([0.034, 0.075, 0.011]), 0.010,
                 basis=[[1, 0, 0], [0, 0.95, 0.30], [0, -0.30, 0.95]])
    d = join(join(join(ankle, foot, 0.03), toe, 0.012), tongue, 0.012)
    laces = np.abs(np.sin(q[:, 1] * 150 + q[:, 2] * 120)) * smooth(-np.abs(q[:, 0]), -0.028, -0.018) * smooth(-q[:, 2], 0.02, 0.05) * smooth(-q[:, 2], -0.14, -0.12)
    d = d - 0.003 * laces
    d = both(d, 0.068 - q[:, 1], 0.006)
    return both(d, q[:, 1] - 0.285 - 0.05 * np.clip(-q[:, 2], 0, 1), 0.01)


def holder(p):
    q = mirrored(p) - ANKLE * [1, 0, 1]
    sole = box(q, np.array([0, 0.068, -0.05]), np.array([0.034, 0.008, 0.145]), 0.007)
    front = box(q, np.array([0, 0.050, -0.13]), np.array([0.017, 0.022, 0.050]), 0.010)
    rear = box(q, np.array([0, 0.050, 0.045]), np.array([0.017, 0.022, 0.044]), 0.010)
    rail = box(q, np.array([0, 0.036, -0.045]), np.array([0.0085, 0.009, 0.150]), 0.006)
    return join(join(join(front, rear, 0.01), sole, 0.012), rail, 0.012)


def blade(p):
    q = mirrored(p) - ANKLE * [1, 0, 1]
    d = box(q, np.array([0, 0.018, -0.045]), np.array([0.0042, 0.018, 0.152]), 0.003)
    # Turned up at both ends.
    rocker = ellipsoid(q, np.array([0, 0.33, -0.045]), np.array([0.3, 0.33, 0.33]))
    return both(d, rocker * 0.6, 0.002)


# ---- gloves, in hand space: x thumb side towards the blade, y out of the back of the hand, z along the fingers ----

GRIP = np.array([0.0, -0.034, 0.078])


def hand_frame(side):
    f = unit(side_of(WRIST, side) - side_of(ELBOW, side))
    s = np.array([-0.25 * side, 0.45, -1.0])
    s = unit(s - f * (s @ f))
    n = np.cross(f, s) * side
    return np.stack([s, n, f]), side_of(WRIST, side)


def glove_local(q):
    cuff = tube(q, [np.array([0, 0.0, -0.075]), np.array([0, 0.002, 0.0])], [0.066, 0.052])
    cuff = both(cuff, -0.085 - q[:, 2], 0.01)
    back = box(q, np.array([0.0, 0.014, 0.050]), np.array([0.052, 0.032, 0.056]), 0.024)
    d = join(cuff, back, 0.018)
    # Padded rolls across the back of the hand and cuff.
    for z, h in ((-0.045, 0.047), (0.0, 0.040), (0.036, 0.041), (0.070, 0.038)):
        roll = box(q, np.array([0.0, h - 0.010, z]), np.array([0.050, 0.016, 0.0165]), 0.014)
        d = join(d, roll, 0.004)
    # Four fingers curled round the shaft.
    for i in range(4):
        x = 0.040 - 0.0262 * i
        r = 0.0155 - 0.0008 * i
        pts = [np.array([x, 0.020, 0.095]), np.array([x, 0.002, 0.132]), np.array([x, -0.040, 0.134]), np.array([x, -0.066, 0.104])]
        d = join(d, tube(q, pts, [r + 0.003, r + 0.003, r + 0.001, r]), 0.003)
    thumb = tube(q, [np.array([0.045, 0.0, 0.020]), np.array([0.060, -0.030, 0.052]), np.array([0.054, -0.064, 0.080])],
                 [0.021, 0.0205, 0.017])
    palm = box(q, np.array([0, -0.014, 0.05]), np.array([0.044, 0.020, 0.045]), 0.018)
    return join(join(d, thumb, 0.008), palm, 0.008)


def glove(p):
    out = np.full(len(p), 9.0)
    for side in (-1, 1):
        rows, at = hand_frame(side)
        mine = p[:, 0] * side > 0
        out[mine] = glove_local((p[mine] - at) @ rows.T)
    return out


def glove_paint(p):
    """How much trim colour, and how much dark palm, each glove vertex gets."""
    out = np.zeros((len(p), 2))
    for side in (-1, 1):
        rows, at = hand_frame(side)
        mine = p[:, 0] * side > 0
        q = (p[mine] - at) @ rows.T
        out[mine, 0] = smooth(-np.abs(q[:, 2] + 0.050), -0.020, -0.016) + smooth(-np.abs(q[:, 2] - 0.070), -0.017, -0.013) * smooth(q[:, 1], 0.0, 0.01)
        out[mine, 1] = smooth(-q[:, 1], 0.010, 0.018) * smooth(q[:, 2], 0.0, 0.01)
    return out


# ---- head ----

class Head:
    def __init__(self):
        base = Base()
        v = base.shaped([("caucasian-male-young", 1.0), ("universal-male-young-averagemuscle-averageweight", 0.5),
                         ("universal-male-young-maxmuscle-averageweight", 0.5)])
        scale = 1.07
        joint = base.head_of(v, "head") * scale
        eye = 0.5 * (base.head_of(v, "eye.L") + base.head_of(v, "eye.R")) * scale
        v = v * scale + (np.array([0.0, 1.765, -0.128]) - eye)
        self.eye = np.array([0.0, 1.765, -0.128])
        tris = base.tris("body")
        keep = (v[tris][:, :, 1].min(axis=1) > 1.545) & (np.abs(v[tris][:, :, 0]).max(axis=1) < 0.13)
        self.v, self.t = compact(v, tris[keep])
        self.n = normals_of(self.v, self.t)
        eyes = np.concatenate([base.tris("helper-l-eye"), base.tris("helper-r-eye")])
        self.ev, self.et = compact(v, eyes)
        self.en = normals_of(self.ev, self.et)
        skull = self.v[self.v[:, 1] > self.eye[1] + 0.02]
        self.top = skull[:, 1].max()
        self.mid = np.array([0.0, self.eye[1] + 0.025, 0.5 * (skull[:, 2].min() + skull[:, 2].max())])
        self.half = np.array([skull[:, 0].max(), self.top - self.mid[1], 0.5 * (skull[:, 2].max() - skull[:, 2].min())])
        print("skull", self.mid, self.half, joint)

    def paint(self):
        """Colour per vertex: skin, lips, brows, stubble and hair."""
        p, e = self.v, self.eye
        c = np.tile(np.array([0.72, 0.48, 0.37]), (len(p), 1))
        x, y, z = np.abs(p[:, 0]), p[:, 1] - e[1], p[:, 2]
        front = smooth(-z, 0.06, 0.10)

        def mix(colour, amount):
            c[:] = c + (np.array(colour) - c) * np.clip(amount, 0, 1)[:, None]

        mix([0.74, 0.40, 0.32], 0.35 * front * smooth(-np.abs(y + 0.042), -0.022, 0.0) * smooth(x, 0.02, 0.045))
        beard = front * smooth(-y, 0.045, 0.062) * smooth(y, -0.135, -0.10)
        mix([0.36, 0.25, 0.20], 0.42 * beard)
        mix([0.62, 0.30, 0.27], 0.75 * front * smooth(-x, -0.027, -0.018) * smooth(-np.abs(y + 0.078), -0.010, -0.004))
        mix([0.20, 0.13, 0.09], 0.8 * front * smooth(-np.abs(y - 0.019 - 0.004 * np.sin(x * 60)), -0.0075, -0.003) * smooth(x, 0.010, 0.016) * smooth(-x, -0.052, -0.044))
        mix([0.45, 0.28, 0.22], 0.5 * front * smooth(-np.abs(y), -0.013, -0.006) * smooth(-np.abs(x - 0.031), -0.02, -0.01))
        back = smooth(z, -0.035, -0.01) * smooth(y, -0.085, -0.06)
        ear = smooth(x, 0.076, 0.082)
        mix([0.16, 0.10, 0.07], np.maximum(back * (1 - ear), smooth(y, 0.06, 0.075)))
        return c

    def shell(self, p, grow):
        r = self.half + grow
        q = p - self.mid
        k = ((np.abs(q[:, 0]) / r[0]) ** 2.3 + (np.abs(q[:, 1]) / r[1]) ** 2.3 + (np.abs(q[:, 2]) / r[2]) ** 2.3) ** (1 / 2.3)
        return (k - 1.0) * r.min()

    def helmet(self, p):
        q = p.copy()
        q[:, 0] = np.abs(q[:, 0])
        r = q - self.mid
        d = self.shell(q, 0.020)
        # Raised centre plate and side ridges, the way real helmets are built in layers.
        plate = np.maximum(self.shell(q, 0.027), r[:, 0] - 0.034 - 0.05 * np.clip(r[:, 2], 0, 1))
        rear = np.maximum(self.shell(q, 0.027), 0.045 - r[:, 2])
        d = join(join(d, plate, 0.004), rear, 0.004)
        for z in (-0.035, 0.005, 0.045):
            slot = box(q, self.mid + [0.052, 0.095, z], np.array([0.007, 0.06, 0.013]), 0.006)
            d = cut(d, np.maximum(slot, -self.shell(q, 0.012)), 0.003)
        slot = box(q, self.mid + [0.0, 0.10, -0.045], np.array([0.016, 0.06, 0.006]), 0.005)
        d = cut(d, np.maximum(slot, -self.shell(q, 0.012)), 0.003)
        # Lower edge: high over the brow, down round the ears and back of the head.
        edge = np.interp(r[:, 2], [-0.12, -0.075, -0.045, -0.01, 0.035, 0.075, 0.13], [0.030, 0.026, 0.0, -0.060, -0.066, -0.062, -0.058])
        d = both(d, edge - r[:, 1], 0.006)
        ear = ellipsoid(q, self.mid + [self.half[0] + 0.012, -0.045, 0.012], np.array([0.010, 0.030, 0.026]))
        return cut(d, join(self.shell(q, 0.004), ear, 0.004), 0.004)

    def visor(self):
        """A curved clear sheet, tilted out at the bottom, lower over the nose."""
        turns, rows = np.linspace(-1.32, 1.32, 41), np.linspace(0.0, 1.0, 7)
        verts = []
        for a in turns:
            low = -0.050 + 0.022 * smooth(np.array([abs(a)]), 0.25, 1.1)[0]
            for r in rows:
                y = 0.038 + (low - 0.038) * r
                grow = 0.026 + 0.012 * r
                verts.append(self.mid + [np.sin(a) * (self.half[0] + grow), y, -np.cos(a) * (self.half[2] + grow)])
        tris = []
        for i in range(len(turns) - 1):
            for j in range(len(rows) - 1):
                k = i * len(rows) + j
                tris += [[k, k + len(rows), k + 1], [k + 1, k + len(rows), k + len(rows) + 1]]
        v, t = np.array(verts), np.array(tris)
        n = normals_of(v, t)
        return v, n * np.sign(((v - self.mid) * n).sum(axis=1, keepdims=True)), t

    def strap(self, p):
        q = p.copy()
        q[:, 0] = np.abs(q[:, 0])
        chin = np.array([0.0, self.eye[1] - 0.122, self.eye[2] + 0.030])
        jaw = np.array([0.066, self.eye[1] - 0.082, self.eye[2] + 0.080])
        ear = self.mid + [self.half[0] + 0.012, -0.060, -0.005]
        return tube(q, [chin, jaw, ear], [0.0055, 0.0055, 0.0055])


# ---- weights ----

def blend(p, pairs):
    """pairs: (bone name, weights array). Keeps the four strongest."""
    w = np.stack([x[1] for x in pairs], axis=1)
    ids = np.array([BONE[x[0]] for x in pairs])
    order = np.argsort(-w, axis=1)[:, :4]
    top = np.take_along_axis(w, order, axis=1)
    joints = ids[order]
    if top.shape[1] < 4:
        pad = 4 - top.shape[1]
        top = np.pad(top, ((0, 0), (0, pad)))
        joints = np.pad(joints, ((0, 0), (0, pad)))
    return joints, top / np.maximum(top.sum(axis=1, keepdims=True), 1e-9)


def body_weights(p):
    q = mirrored(p)
    upper, fore = unit(ELBOW - SHOULDER), unit(WRIST - ELBOW)
    out = (q - SHOULDER) @ upper + 0.25 * (q[:, 0] - SHOULDER[0])
    off = np.minimum(along(q, SHOULDER, ELBOW)[1], along(q, ELBOW, WRIST)[1])
    arm = smooth(out, -0.045, 0.10) * smooth(q[:, 0], 0.150, 0.235) * smooth(-off, -0.150, -0.105)
    bend = smooth((q - ELBOW) @ unit(upper + fore), -0.055, 0.055)
    y = q[:, 1]
    spine, chest = smooth(y, 1.02, 1.20), smooth(y, 1.20, 1.38)
    hips = 1 - spine
    left = p[:, 0] < 0
    pairs = [("hips", (1 - arm) * hips), ("spine", (1 - arm) * spine * (1 - chest)), ("chest", (1 - arm) * chest)]
    for word, mine in (("L", left), ("R", ~left)):
        pairs += [("upper_arm_" + word, arm * (1 - bend) * mine), ("forearm_" + word, arm * bend * mine)]
    return blend(p, pairs)


def leg_weights(p):
    y = p[:, 1]
    hips = smooth(y, 0.86, 1.06)
    knee = smooth(-y, -0.665, -0.535)
    right = smooth(p[:, 0], -0.035, 0.035)
    pairs = [("hips", hips)]
    for word, mine in (("L", 1 - right), ("R", right)):
        pairs += [("thigh_" + word, (1 - hips) * (1 - knee) * mine), ("shin_" + word, (1 - hips) * knee * mine)]
    return blend(p, pairs)


def sock_weights(p):
    y = p[:, 1]
    knee = smooth(-y, -0.665, -0.535)
    foot = smooth(-y, -0.235, -0.19) * 0.6
    left = p[:, 0] < 0
    pairs = []
    for word, mine in (("L", left), ("R", ~left)):
        pairs += [("thigh_" + word, (1 - knee) * mine), ("shin_" + word, knee * (1 - foot) * mine), ("foot_" + word, foot * mine)]
    return blend(p, pairs)


def rigid(name):
    def give(p):
        left = p[:, 0] < 0
        if name == "head":
            return blend(p, [("head", np.ones(len(p)))])
        return blend(p, [(name + "_L", left * 1.0), (name + "_R", ~left * 1.0)])
    return give


def head_weights(p):
    up = smooth(p[:, 1], 1.60, 1.68)
    return blend(p, [("neck", 1 - up), ("head", up)])


def main():
    head = Head()
    parts = [
        (JERSEY, jersey, [-0.60, 0.86, -0.42], [0.60, 1.70, 0.26], 0.0095, body_weights),
        (PANTS, pants, [-0.30, 0.60, -0.22], [0.30, 1.22, 0.22], 0.0105, leg_weights),
        (SOCK, sock, [-0.24, 0.17, -0.14], [0.24, 0.80, 0.14], 0.009, sock_weights),
        (BOOT, boot, [-0.21, 0.05, -0.24], [0.21, 0.34, 0.12], 0.0065, rigid("foot")),
        (HOLDER, holder, [-0.19, 0.02, -0.24], [0.19, 0.085, 0.14], 0.0055, rigid("foot")),
        (STEEL, blade, [-0.16, -0.005, -0.24], [0.16, 0.045, 0.14], 0.0040, rigid("foot")),
        (GLOVE, glove, [-0.64, 0.88, -0.50], [0.64, 1.36, -0.12], 0.0062, rigid("hand")),
        (HELMET, head.helmet, [-0.15, 1.66, -0.20], [0.15, 1.98, 0.17], 0.0058, rigid("head")),
        (STRAP, head.strap, [-0.13, 1.60, -0.16], [0.13, 1.80, 0.06], 0.0040, rigid("head")),
    ]

    def everything(p):
        return np.minimum.reduce([part[1](p) for part in parts[:7]] + [
            head.helmet(p), ellipsoid(p, head.mid + [0, -0.03, 0], head.half + [-0.01, 0.03, -0.01])])

    lumps = []
    for number, shape, lo, hi, cell, weigh in parts:
        v, n, t = mesh_of(shape, lo, hi, cell)
        joints, weights = weigh(v)
        ao = shade(everything, v, n)
        colour = np.concatenate([np.zeros((len(v), 3)), ao[:, None]], axis=1)
        if number == GLOVE:
            colour[:, :2] = glove_paint(v)
        lumps.append((v, n, t, number, colour, joints, weights))
        print("part", number, len(v), "vertices", len(t), "triangles")
    ao = shade(lambda p: np.minimum(head.helmet(p), jersey(p)), head.v, head.n, 0.12)
    joints, weights = head_weights(head.v)
    lumps.append((head.v, head.n, head.t, SKIN, np.concatenate([head.paint(), ao[:, None]], axis=1), joints, weights))
    centre = np.where(head.ev[:, :1] < 0, -1.0, 1.0) * np.array([[0.031, 0, 0]]) + head.eye
    off = length((head.ev - centre)[:, :2])
    eye = np.where((off < 0.0025)[:, None], [[0.02, 0.02, 0.02]], np.where((off < 0.0062)[:, None], [[0.16, 0.28, 0.38]], [[0.82, 0.80, 0.78]]))
    joints, weights = rigid("head")(head.ev)
    lumps.append((head.ev, head.en, head.et, SKIN, np.concatenate([eye, np.full((len(eye), 1), 0.7)], axis=1), joints, weights))

    glb = Glb()
    skin = glb.skeleton(BONES)

    def pack(some, material):
        shift = 0
        tris = []
        for lump in some:
            tris.append(lump[2] + shift)
            shift += len(lump[0])
        cat = lambda i: np.concatenate([l[i] for l in some])
        v = cat(0)
        part = np.concatenate([np.full(len(l[0]), float(l[3])) for l in some])
        return glb.surface(material, v, cat(1), np.concatenate(tris), v[:, :2], np.stack([v[:, 2], part], axis=1),
                           cat(4), cat(5), cat(6))

    surfaces = [pack(lumps, "kit")]
    v, n, t = head.visor()
    joints, weights = rigid("head")(v)
    surfaces.append(pack([(v, n, t, HELMET, np.ones((len(v), 4)), joints, weights)], "visor"))
    glb.mesh("Skater", surfaces, skin)
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    glb.save(OUT)
    print("saved", OUT, os.path.getsize(OUT) // 1024, "KB")


if __name__ == "__main__":
    sys.exit(main())
