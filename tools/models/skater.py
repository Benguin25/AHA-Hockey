"""Builds assets/models/skater.glb: a hockey player in full gear on a 17-bone skeleton.

Bind pose, metres: feet on y = 0, facing -z, his right is +x. The game poses the
bones from code (game/skater_view.gd), so there are no animations in here.
The shader paints the kit from bind-pose coordinates, stored in the two UV sets:
UV = (x, y), UV2 = (z, part number). COLOR is which way cloth faces in the bind
pose, trim and palm on the gloves, and its alpha is baked shading everywhere.
The heads are meshes of their own (Head0, Head1...), and the game shows one.
"""
import importlib
import os
import sys
from multiprocessing import Pool

import numpy as np

import faces
from human import normals_of
from meshkit import (Glb, along, both, box, cone, cut, ellipsoid, join, length, mesh_of, shade,
                     smooth, tube, unit)

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "models", "skater.glb")
JERSEY, PANTS, SOCK, BOOT, STEEL, GLOVE, HELMET, SKIN, HOLDER, STRAP = range(10)
# The goalie has 10 to 12 (see goalie.py).
FIST = 13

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
    """Folds in heavy cloth, 0 where it lies flat to 1 on a ridge. The ridges are
    long, narrow and round. They stand across way, wander, end and split."""
    way = unit(way)
    out = p @ way
    rest = p - out[:, None] * way
    warp = faces.noise3(p * 7.0 + seed * 3.1, 1) - 0.5
    q = rest / (size * 6.5) + ((out + warp * size * bend * 3.0) / size)[:, None] * way
    fold = lambda at, s: 1 / (1 + ((faces.noise3(at + seed * 1.7, s) - 0.5) / 0.13) ** 2)
    where = 0.35 + 0.65 * smooth(faces.noise3(p * 6.0 + seed * 5.0, 6), 0.30, 0.65)
    return where * (0.75 * fold(q * 1.1, 2) + 0.25 * fold(q * 2.3 + 9.0, 4))


def profile(y, table):
    return np.interp(y, [r[0] for r in table], [r[1] for r in table])


CHEST_X = [(0.84, 0.272), (0.95, 0.262), (1.10, 0.244), (1.25, 0.236), (1.38, 0.234), (1.47, 0.212), (1.53, 0.150), (1.58, 0.088), (1.63, 0.066), (1.7, 0.06)]
CHEST_Z = [(0.84, 0.212), (0.95, 0.200), (1.10, 0.180), (1.25, 0.176), (1.40, 0.172), (1.50, 0.142), (1.56, 0.100), (1.60, 0.076), (1.7, 0.06)]
SKIRT = 0.885
# The middle of his neck.
NECK_Z = -0.022


def jersey(p):
    q = mirrored(p)
    rx, rz = profile(q[:, 1], CHEST_X), profile(q[:, 1], CHEST_Z)
    k = ((q[:, 0] / rx) ** 2.5 + (np.abs(q[:, 2]) / rz) ** 2.5) ** (1 / 2.5)
    torso = (k - 1.0) * np.minimum(rx, rz) * 0.85
    torso = np.maximum(torso, q[:, 1] - 1.66)
    # Shoulder pads: one slope from his neck to a square corner, not a ball on each side.
    slope = cone(q * [1, 1, 0.86], [0.030, 1.580, 0.006], [0.200, 1.508, 0.0], 0.056, 0.074)
    chest = ellipsoid(q, np.array([0.075, 1.38, -0.060]), np.array([0.15, 0.16, 0.110]))
    body = join(join(torso, slope, 0.07), chest, 0.07)
    t, _ = along(q, SHOULDER, ELBOW)
    arm = tube(q, [SHOULDER, ELBOW * 0.55 + SHOULDER * 0.45, ELBOW, ELBOW * 0.4 + WRIST * 0.6, WRIST - 0.035 * unit(WRIST - ELBOW)],
               [0.090, 0.093, 0.097, 0.084, 0.068])
    d = join(body, arm, 0.060)
    # Folds: hanging from the shoulders, bunched at the elbow and waist.
    upper, fore = unit(ELBOW - SHOULDER), unit(WRIST - ELBOW)
    near_arm = smooth(q[:, 0], 0.22, 0.30)
    drape = wave(p, [1.0, 0.18, 0.5], 0.150, 0.45, 1.3) * smooth(-q[:, 1], -1.32, -0.95)
    waist = wave(p, [0.25, 1.0, 0.1], 0.125, 0.6, 4.0) * smooth(-np.abs(q[:, 1] - 1.12), -0.14, -0.02)
    pull = wave(q, [0.75, 0.65, 0.0], 0.13, 0.4, 2.2) * smooth(-length(q - np.array([0.2, 1.36, 0])), -0.17, -0.05)
    bunch = wave(p, upper, 0.095, 0.5, 0.4) * smooth(-length(q - ELBOW), -0.17, -0.03)
    cuff = wave(p, fore, 0.075, 0.5, 5.0) * smooth(-length(q - WRIST), -0.20, -0.04)
    d = d + 0.010 - 0.031 * (drape + waist * 0.9 + pull * 0.7) * (1 - near_arm) - 0.027 * (bunch * 1.2 + cuff * 0.7) * near_arm
    # Open neck with a ribbed collar round it, lower in front, and a hem that hangs below the waist.
    lean = p[:, 1] - 1.612 - 0.42 * (p[:, 2] - NECK_Z)
    round_neck = np.hypot(q[:, 0] / 0.98, p[:, 2] - NECK_Z)
    d = cut(d, np.maximum(round_neck - 0.069, -0.05 - lean), 0.006)
    ring = np.hypot(round_neck - 0.0725, (lean + 0.004) * 0.42) - 0.0062
    d = join(d, ring, 0.004)
    hem = SKIRT + 0.012 * np.sin(p[:, 0] * 14 + 1.0) - 0.02 * smooth(p[:, 2], -0.1, 0.15)
    d = both(d, hem - q[:, 1], 0.006)
    # Hollow, so you see up inside the hem instead of a flat lid.
    hollow = np.maximum(d + 0.016, q[:, 1] - (SKIRT + 0.09))
    return cut(d, hollow, 0.004)


def pants(p):
    q = mirrored(p)
    seat = ellipsoid(q, np.array([0.0, 1.03, 0.012]), np.array([0.192, 0.15, 0.158]))
    # A stiff shell: it hangs straight and stands off the leg at the bottom.
    leg = tube(q, [np.array([0.100, 1.0, 0.0]), np.array([0.127, 0.82, -0.002]), np.array([0.136, 0.62, -0.006])],
               [0.120, 0.119, 0.121])
    thigh_pad = box(q, np.array([0.158, 0.84, -0.036]), np.array([0.080, 0.16, 0.086]), 0.055)
    d = join(join(seat, leg, 0.03), thigh_pad, 0.035)
    d = d + 0.003 - 0.009 * wave(p, [0.2, 1.0, 0.2], 0.13, 0.5, 2.0) * smooth(-q[:, 1], -1.04, -0.90)
    d = both(d, 0.640 - 0.10 * (0.12 - q[:, 2]) * 0.25 - q[:, 1], 0.012)
    return cut(d, np.maximum(leg + 0.020, q[:, 1] - 0.72), 0.006)


def sock(p):
    """Wool over shin pads: square in front, round behind, thin only at the skate."""
    q = mirrored(p)
    leg = tube(q, [np.array([0.122, 0.74, 0.0]), KNEE, np.array([0.13, 0.42, 0.012]), np.array([0.134, 0.21, 0.016])],
               [0.090, 0.088, 0.080, 0.062])
    cap = ellipsoid(q, KNEE + [0, 0.010, -0.040], np.array([0.084, 0.098, 0.074]))
    shin = box(q, np.array([0.130, 0.40, -0.036]), np.array([0.070, 0.180, 0.052]), 0.040)
    calf = ellipsoid(q, np.array([0.133, 0.45, 0.048]), np.array([0.064, 0.12, 0.054]))
    d = join(join(join(leg, cap, 0.03), shin, 0.03), calf, 0.03)
    d = d + 0.002 - 0.008 * wave(p, [0.1, 1, 0.1], 0.060, 0.5, 1.0) * smooth(-np.abs(q[:, 1] - 0.25), -0.16, 0.0)
    return both(d, 0.215 - q[:, 1], 0.008)


# ---- skates ----

def boot(p):
    q = mirrored(p) - ANKLE * [1, 0, 1]
    ankle = tube(q, [np.array([0, 0.255, 0.016]), np.array([0, 0.17, 0.006]), np.array([0, 0.108, 0.020])],
                 [0.059, 0.050, 0.047])
    foot = tube(q, [np.array([0, 0.110, 0.045]), np.array([0, 0.113, -0.05]), np.array([0, 0.100, -0.150])],
                [0.041, 0.045, 0.040])
    toe = ellipsoid(q, np.array([0, 0.098, -0.158]), np.array([0.0445, 0.036, 0.056]))
    # The seam round the toe cap.
    seam = np.abs(q[:, 2] + 0.146 + 0.25 * q[:, 1] - 0.025) - 0.0016
    tongue = box(q, np.array([0, 0.238, -0.054]), np.array([0.040, 0.078, 0.011]), 0.010,
                 basis=[[1, 0, 0], [0, 0.93, 0.36], [0, -0.36, 0.93]])
    d = join(join(join(ankle, foot, 0.03), toe, 0.010), tongue, 0.010)
    d = np.maximum(d, -np.maximum(seam, -d - 0.002))
    laces = np.abs(np.sin(q[:, 1] * 150 + q[:, 2] * 120)) * smooth(-np.abs(q[:, 0]), -0.026, -0.018) * smooth(-q[:, 2], 0.02, 0.05) * smooth(-q[:, 2], -0.13, -0.11)
    d = d - 0.003 * laces
    d = both(d, 0.068 - q[:, 1], 0.006)
    return both(d, q[:, 1] - 0.295 - 0.05 * np.clip(-q[:, 2], 0, 1), 0.01)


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
    rocker = ellipsoid(q, np.array([0, 0.90, -0.045]), np.array([0.9, 0.90, 0.90]))
    return both(d, rocker * 0.6, 0.002)


# ---- gloves, in hand space: x thumb side towards the blade, y out of the back of the hand, z along the fingers ----

GRIP = np.array([0.0, -0.034, 0.078])
GLOVE_SIZE = 1.24
FIST_SIZE = 1.1


def hand_frame(side):
    f = unit(side_of(WRIST, side) - side_of(ELBOW, side))
    s = np.array([-0.25 * side, 0.45, -1.0])
    s = unit(s - f * (s @ f))
    n = np.cross(f, s) * side
    return np.stack([s, n, f]), side_of(WRIST, side)


def glove_local(q):
    """A bit bigger than the hand in it. The hole for the stick stays where it was."""
    return GLOVE_SIZE * hand_shape((q - GRIP) / GLOVE_SIZE + GRIP)


def hand_shape(q):
    # The cuff opens out over the sleeve, split up the sides, and is hollow.
    cuff = tube(q, [np.array([0, 0.004, -0.068]), np.array([0, 0.004, 0.0])], [0.069, 0.054])
    cuff = both(cuff, -0.058 - q[:, 2], 0.010)
    cuff = cut(cuff, np.maximum(tube(q, [np.array([0, 0.004, -0.073]), np.array([0, 0.004, -0.01])], [0.0575, 0.046]), q[:, 2] + 0.040), 0.005)
    back = box(q, np.array([0.0, 0.014, 0.050]), np.array([0.052, 0.032, 0.056]), 0.024)
    d = join(cuff, back, 0.018)
    # Fat padded rolls across the back of the hand and the cuff, each split in two.
    for z, h, wide in ((-0.042, 0.060, 0.052), (-0.017, 0.053, 0.052), (0.006, 0.046, 0.050), (0.040, 0.043, 0.050), (0.072, 0.040, 0.049)):
        roll = box(q, np.array([0.0, h - 0.008, z]), np.array([wide, 0.019, 0.0172]), 0.0155)
        roll = np.maximum(roll, 0.0014 - np.abs(q[:, 0] + 0.006))
        d = join(d, roll, 0.003)
    # Four fingers curled round the shaft.
    for i in range(4):
        x = 0.040 - 0.0262 * i
        r = 0.0155 - 0.0008 * i
        pts = [np.array([x, 0.020, 0.095]), np.array([x, 0.002, 0.132]), np.array([x, -0.040, 0.134]), np.array([x, -0.066, 0.104])]
        d = join(d, tube(q, pts, [r + 0.003, r + 0.003, r + 0.001, r]), 0.003)
        # A pad on top of each finger.
        d = join(d, box(q, np.array([x, 0.026, 0.106]), np.array([0.0118, 0.012, 0.017]), 0.010), 0.003)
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


def fist_shape(q):
    """His bare hand, closed. Hidden while he wears gloves."""
    d = tube(q, [np.array([0, 0.0, -0.13]), np.array([0, 0.0, -0.01]), np.array([0, 0.0, 0.03])], [0.038, 0.029, 0.030])
    d = join(d, box(q, np.array([0.0, 0.0, 0.052]), np.array([0.043, 0.019, 0.042]), 0.017), 0.016)
    for i in range(4):
        x = 0.033 - 0.0215 * i
        r = 0.0122 - 0.0006 * i
        pts = [np.array([x, 0.008, 0.084]), np.array([x, -0.002, 0.116]), np.array([x, -0.036, 0.114]), np.array([x, -0.042, 0.078])]
        d = join(d, tube(q, pts, [r + 0.002, r + 0.001, r, r]), 0.0035)
    thumb = tube(q, [np.array([0.034, -0.004, 0.022]), np.array([0.049, -0.028, 0.060]), np.array([0.022, -0.056, 0.088])], [0.0165, 0.0148, 0.0125])
    return join(d, thumb, 0.006)


def fist(p):
    out = np.full(len(p), 9.0)
    for side in (-1, 1):
        rows, at = hand_frame(side)
        mine = p[:, 0] * side > 0
        out[mine] = FIST_SIZE * fist_shape(((p[mine] - at) @ rows.T) / FIST_SIZE)
    return out


def glove_paint(p):
    """How much trim colour, and how much dark palm, each glove vertex gets."""
    out = np.zeros((len(p), 2))
    for side in (-1, 1):
        rows, at = hand_frame(side)
        mine = p[:, 0] * side > 0
        q = (p[mine] - at) @ rows.T
        q = (q - GRIP) / GLOVE_SIZE + GRIP
        # The two rolls on the cuff are in trim, and the palm is dark leather.
        out[mine, 0] = smooth(-q[:, 2], 0.0270, 0.0300) * smooth(-q[:, 2], -0.072, -0.069)
        out[mine, 1] = smooth(-q[:, 1], 0.004, 0.012) * smooth(q[:, 2], 0.0, 0.02)
        out[mine, 1] = smooth(-q[:, 1], 0.010, 0.018) * smooth(q[:, 2], 0.0, 0.01)
    return out


# ---- head ----

class Head:
    """The skull every helmet and mask is made for. Every man's head fits it."""
    def __init__(self):
        self.v, self.n, self.t = faces.build(faces.MEN[0])[:3]
        self.eye = faces.EYE
        self.mid, self.half = faces.skull_of(self.v)
        print("skull", self.mid, self.half)

    def lumps(self, men, cover):
        """A list of surfaces for each man. cover is what throws shade on him."""
        out = []
        for man in men:
            v, n, t, ev, en, et = faces.build(faces.MEN[man], (self.mid, self.half))
            colour = np.zeros((len(v), 4))
            colour[:, 3] = shade(cover, v, n, 0.12)
            eye = np.tile([1.0, 0.0, 0.0, 0.85], (len(ev), 1))
            out.append([(v, n, t, SKIN, colour, *head_weights(v)), (ev, en, et, SKIN, eye, *rigid("head")(ev))])
        return out

    def shell(self, p, grow):
        r = self.half + grow
        q = p - self.mid
        k = ((np.abs(q[:, 0]) / r[0]) ** 2.3 + (np.abs(q[:, 1]) / r[1]) ** 2.3 + (np.abs(q[:, 2]) / r[2]) ** 2.3) ** (1 / 2.3)
        return (k - 1.0) * r.min()

    def helmet(self, p):
        q = p.copy()
        q[:, 0] = np.abs(q[:, 0])
        r = q - self.mid
        d = self.shell(q, 0.017)
        # Raised centre plate and side ridges, the way real helmets are built in layers.
        plate = both(self.shell(q, 0.0225), r[:, 0] - 0.036 - 0.05 * np.clip(r[:, 2], 0, 1), 0.006)
        rear = both(self.shell(q, 0.0225), 0.045 - r[:, 2], 0.006)
        bump = both(self.shell(q, 0.024), np.abs(r[:, 0] - 0.060) - 0.010, 0.010)
        d = join(join(join(d, plate, 0.006), rear, 0.006), both(bump, 0.050 - r[:, 1], 0.012), 0.008)
        # Air vents, cut right through as clean slots.
        for z, long in ((-0.030, 0.011), (0.004, 0.012), (0.040, 0.012)):
            slot = box(q, self.mid + [0.046, 0.095, z], np.array([0.0062, 0.06, long]), 0.006)
            d = cut(d, np.maximum(slot, -self.shell(q, 0.010)), 0.003)
        slot = box(q, self.mid + [0.0, 0.10, -0.048], np.array([0.019, 0.06, 0.0055]), 0.005)
        d = cut(d, np.maximum(slot, -self.shell(q, 0.010)), 0.003)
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
                verts.append(self.mid + [np.sin(a) * (self.half[0] + grow - 0.003), y, -np.cos(a) * (self.half[2] + grow - 0.003)])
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


def pack(glb, some, material):
    """Several lumps as one surface."""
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


def gear():
    """What he wears: part number, shape, box round it, cell size and bone weights. Then what throws shade."""
    head = Head()
    parts = [
        (JERSEY, jersey, [-0.63, 0.84, -0.44], [0.63, 1.70, 0.28], 0.0085, body_weights),
        (PANTS, pants, [-0.32, 0.60, -0.24], [0.32, 1.22, 0.24], 0.0095, leg_weights),
        (SOCK, sock, [-0.26, 0.17, -0.18], [0.26, 0.84, 0.15], 0.009, sock_weights),
        (BOOT, boot, [-0.21, 0.05, -0.24], [0.21, 0.36, 0.12], 0.0052, rigid("foot")),
        (HOLDER, holder, [-0.19, 0.02, -0.24], [0.19, 0.085, 0.14], 0.0055, rigid("foot")),
        (STEEL, blade, [-0.16, -0.005, -0.24], [0.16, 0.045, 0.14], 0.0040, rigid("foot")),
        (GLOVE, glove, [-0.68, 0.82, -0.58], [0.68, 1.42, -0.08], 0.0058, rigid("hand")),
        (HELMET, head.helmet, [-0.15, 1.66, -0.20], [0.15, 1.98, 0.17], 0.0040, rigid("head")),
        (STRAP, head.strap, [-0.13, 1.60, -0.16], [0.13, 1.80, 0.06], 0.0040, rigid("head")),
        (FIST, fist, [-0.68, 0.82, -0.58], [0.68, 1.42, -0.08], 0.0052, rigid("hand")),
    ]
    skull = lambda p: ellipsoid(p, head.mid + [0, -0.03, 0], head.half + [-0.01, 0.03, -0.01])
    around = [part[1] for part in parts[:7]] + [head.helmet, skull]
    cover = lambda p: np.minimum(head.helmet(p), jersey(p))
    return head, parts, around, cover


def colours(number, v, n):
    colour = np.zeros((len(v), 4))
    if number == GLOVE:
        colour[:, :2] = glove_paint(v)
    elif number in (JERSEY, PANTS, SOCK):
        colour[:, :3] = np.abs(n)
    return colour


_worn = {}


def one(job):
    """One piece of gear, or one man's head. Runs in a process of its own."""
    module, kind, i = job
    kit = importlib.import_module(module)
    if module not in _worn:
        _worn[module] = kit.gear()
    head, parts, around, cover = _worn[module]
    if kind == "head":
        return head.lumps([i], cover)[0]
    number, shape, lo, hi, cell, weigh = parts[i]
    v, n, t = mesh_of(shape, lo, hi, cell)
    colour = kit.colours(number, v, n)
    # A fist only ever shows without the glove round it.
    near = [a for a in around if a is not glove] + [fist] if number == FIST else around
    colour[:, 3] = shade(lambda p: np.minimum.reduce([a(p) for a in near]), v, n)
    print("part", number, len(t), "triangles", flush=True)
    return (v, n, t, number, colour, *weigh(v))


def everything(module, parts, heads):
    """All the gear and all the heads, several at a time."""
    jobs = [(module, "gear", i) for i in range(parts)] + [(module, "head", i) for i in range(heads)]
    with Pool(min(8, max(os.cpu_count() - 3, 1))) as pool:
        done = pool.map(one, jobs, chunksize=1)
    return done[:parts], done[parts:]


def main():
    head, parts = gear()[:2]
    lumps, men = everything("skater", len(parts), len(faces.MEN))
    glb = Glb()
    skin = glb.skeleton(BONES)

    surfaces = [pack(glb, lumps, "kit")]
    v, n, t = head.visor()
    joints, weights = rigid("head")(v)
    surfaces.append(pack(glb, [(v, n, t, HELMET, np.ones((len(v), 4)), joints, weights)], "visor"))
    glb.mesh("Skater", surfaces, skin)
    for i, some in enumerate(men):
        glb.mesh("Head%d" % i, [pack(glb, some, "skin")], skin)
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    glb.save(OUT)
    print("saved", OUT, os.path.getsize(OUT) // 1024, "KB")


if __name__ == "__main__":
    sys.exit(main())
