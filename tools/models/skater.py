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


CHEST_X = [(0.86, 0.250), (0.95, 0.244), (1.10, 0.224), (1.25, 0.228), (1.40, 0.240), (1.50, 0.215), (1.56, 0.13), (1.62, 0.075), (1.7, 0.06)]
CHEST_Z = [(0.86, 0.196), (0.95, 0.190), (1.10, 0.170), (1.25, 0.172), (1.40, 0.178), (1.50, 0.150), (1.56, 0.105), (1.62, 0.078), (1.7, 0.06)]
SKIRT = 0.905
# The middle of his neck.
NECK_Z = -0.022


def jersey(p):
    q = mirrored(p)
    rx, rz = profile(q[:, 1], CHEST_X), profile(q[:, 1], CHEST_Z)
    k = ((q[:, 0] / rx) ** 2.5 + (np.abs(q[:, 2]) / rz) ** 2.5) ** (1 / 2.5)
    torso = (k - 1.0) * np.minimum(rx, rz) * 0.85
    torso = np.maximum(torso, q[:, 1] - 1.66)
    pad = ellipsoid(q, SHOULDER + [-0.004, 0.004, 0.0], np.array([0.112, 0.080, 0.114]))
    chest = ellipsoid(q, np.array([0.085, 1.40, -0.075]), np.array([0.12, 0.13, 0.105]))
    body = join(join(torso, pad, 0.05), chest, 0.05)
    t, _ = along(q, SHOULDER, ELBOW)
    arm = tube(q, [SHOULDER, ELBOW * 0.55 + SHOULDER * 0.45, ELBOW, ELBOW * 0.4 + WRIST * 0.6, WRIST - 0.01 * unit(WRIST - ELBOW)],
               [0.106, 0.099, 0.095, 0.086, 0.080])
    d = join(body, arm, 0.045)
    # Folds: hanging from the shoulders, bunched at the elbow and waist.
    upper, fore = unit(ELBOW - SHOULDER), unit(WRIST - ELBOW)
    near_arm = smooth(q[:, 0], 0.22, 0.30)
    drape = wave(p, [1.0, 0.18, 0.5], 0.150, 0.45, 1.3) * smooth(-q[:, 1], -1.32, -0.95)
    waist = wave(p, [0.25, 1.0, 0.1], 0.125, 0.6, 4.0) * smooth(-np.abs(q[:, 1] - 1.12), -0.14, -0.02)
    pull = wave(q, [0.75, 0.65, 0.0], 0.13, 0.4, 2.2) * smooth(-length(q - np.array([0.2, 1.36, 0])), -0.17, -0.05)
    bunch = wave(p, upper, 0.095, 0.5, 0.4) * smooth(-length(q - ELBOW), -0.17, -0.03)
    cuff = wave(p, fore, 0.075, 0.5, 5.0) * smooth(-length(q - WRIST), -0.20, -0.04)
    d = d + 0.010 - 0.022 * (drape + waist * 0.9 + pull * 0.7) * (1 - near_arm) - 0.021 * (bunch * 1.2 + cuff * 0.9) * near_arm
    # Open neck with a ribbed collar round it, lower in front, and a hem that hangs below the waist.
    lean = p[:, 1] - 1.612 - 0.42 * (p[:, 2] - NECK_Z)
    round_neck = np.hypot(q[:, 0] / 0.98, p[:, 2] - NECK_Z)
    d = cut(d, np.maximum(round_neck - 0.074, -0.05 - lean), 0.006)
    ring = np.hypot(round_neck - 0.080, lean * 0.62) - 0.0105
    d = join(d, ring, 0.010)
    hem = SKIRT + 0.012 * np.sin(p[:, 0] * 14 + 1.0) - 0.02 * smooth(p[:, 2], -0.1, 0.15)
    d = both(d, hem - q[:, 1], 0.006)
    # Hollow, so you see up inside the hem instead of a flat lid.
    hollow = np.maximum(d + 0.016, q[:, 1] - (SKIRT + 0.09))
    return cut(d, hollow, 0.004)


def pants(p):
    q = mirrored(p)
    seat = ellipsoid(q, np.array([0.0, 1.03, 0.015]), np.array([0.185, 0.14, 0.158]))
    leg = tube(q, [np.array([0.10, 1.0, 0.0]), np.array([0.122, 0.80, 0.0]), np.array([0.13, 0.62, -0.005])],
               [0.136, 0.138, 0.126])
    thigh_pad = box(q, np.array([0.165, 0.84, -0.03]), np.array([0.075, 0.13, 0.10]), 0.06)
    d = join(join(seat, leg, 0.05), thigh_pad, 0.04)
    d = d + 0.003 - 0.011 * wave(p, [0.2, 1.0, 0.2], 0.10, 0.5, 2.0) * smooth(-q[:, 1], -1.02, -0.86)
    d = both(d, 0.655 - 0.10 * (0.12 - q[:, 2]) * 0.25 - q[:, 1], 0.014)
    return cut(d, np.maximum(leg + 0.022, q[:, 1] - 0.72), 0.006)


def sock(p):
    q = mirrored(p)
    leg = tube(q, [np.array([0.122, 0.74, 0.0]), KNEE, np.array([0.13, 0.42, 0.012]), np.array([0.134, 0.20, 0.018])],
               [0.080, 0.078, 0.071, 0.055])
    cap = ellipsoid(q, KNEE + [0, 0.005, -0.035], np.array([0.074, 0.090, 0.064]))
    shin = box(q, np.array([0.130, 0.40, -0.030]), np.array([0.058, 0.160, 0.046]), 0.034)
    calf = ellipsoid(q, np.array([0.132, 0.44, 0.045]), np.array([0.052, 0.10, 0.042]))
    d = join(join(join(leg, cap, 0.03), shin, 0.03), calf, 0.03)
    d = d + 0.002 - 0.006 * wave(p, [0.1, 1, 0.1], 0.055, 0.5, 1.0) * smooth(-np.abs(q[:, 1] - 0.24), -0.16, 0.0)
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
    """A bit bigger than the hand in it. The hole for the stick stays where it was."""
    return 1.13 * hand_shape((q - GRIP) / 1.13 + GRIP)


def hand_shape(q):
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
        (JERSEY, jersey, [-0.63, 0.86, -0.44], [0.63, 1.70, 0.28], 0.0085, body_weights),
        (PANTS, pants, [-0.32, 0.60, -0.24], [0.32, 1.22, 0.24], 0.0105, leg_weights),
        (SOCK, sock, [-0.25, 0.17, -0.16], [0.25, 0.80, 0.14], 0.009, sock_weights),
        (BOOT, boot, [-0.21, 0.05, -0.24], [0.21, 0.34, 0.12], 0.0065, rigid("foot")),
        (HOLDER, holder, [-0.19, 0.02, -0.24], [0.19, 0.085, 0.14], 0.0055, rigid("foot")),
        (STEEL, blade, [-0.16, -0.005, -0.24], [0.16, 0.045, 0.14], 0.0040, rigid("foot")),
        (GLOVE, glove, [-0.66, 0.84, -0.54], [0.66, 1.38, -0.10], 0.0060, rigid("hand")),
        (HELMET, head.helmet, [-0.15, 1.66, -0.20], [0.15, 1.98, 0.17], 0.0040, rigid("head")),
        (STRAP, head.strap, [-0.13, 1.60, -0.16], [0.13, 1.80, 0.06], 0.0040, rigid("head")),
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
    colour[:, 3] = shade(lambda p: np.minimum.reduce([a(p) for a in around]), v, n)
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
