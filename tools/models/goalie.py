"""Builds assets/models/goalie.glb: a goalie on the same skeleton as the skater.

Same bind pose and paint rules as skater.py, plus parts 10 (pads and blocker),
11 (glove leather) and 12 (mask). Colour red = trim, green = dark, on the gear.
"""
import os

import numpy as np

import skater as s
from meshkit import Glb, along, both, box, cone, cut, ellipsoid, join, length, mesh_of, shade, smooth, tube, unit

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "models", "goalie.glb")
PAD, LEATHER, MASK, CAGE = 10, 11, 12, 4


def jersey(p):
    """The skater's jersey pulled over a chest protector: wider, deeper, fatter arms."""
    q = s.mirrored(p)
    d = s.jersey(p * np.array([0.90, 1.0, 0.88]))
    belly = ellipsoid(q, np.array([0.0, 1.18, -0.05]), np.array([0.235, 0.24, 0.17]))
    arm = tube(q, [s.SHOULDER + [0.02, 0.01, 0], s.ELBOW, s.WRIST - 0.05 * unit(s.WRIST - s.ELBOW)], [0.115, 0.108, 0.092])
    folds = s.wave(p, unit(s.WRIST - s.SHOULDER), 0.10, 0.5, 3.0) * smooth(q[:, 0], 0.24, 0.32)
    return join(join(d, belly, 0.05), arm - 0.012 * folds + 0.004, 0.04)


def pants(p):
    return s.pants(p * np.array([0.88, 1.0, 0.86])) - 0.004


PAD_SPOT = np.array([0.135, 0.0, -0.075])


def pad(p):
    q = s.mirrored(p) - PAD_SPOT
    y = q[:, 1]
    wide = np.interp(y, [0.06, 0.16, 0.45, 0.62, 0.88], [0.118, 0.142, 0.142, 0.138, 0.112])
    lean = 0.05 * smooth(y, 0.62, 0.9) - 0.075 * smooth(-y, -0.17, -0.05)
    face = q.copy()
    face[:, 2] -= lean
    face[:, 0] *= 0.142 / wide
    d = box(face, np.array([0, 0.475, 0.0]), np.array([0.142, 0.415, 0.060]), 0.036)
    # Rolls across the knee and shin, and a raised outer edge.
    for at, thick in ((0.70, 0.030), (0.62, 0.028), (0.545, 0.028)):
        d = join(d, box(face, np.array([0, at, -0.052]), np.array([0.132, thick, 0.022]), 0.018), 0.006)
    d = join(d, box(face, np.array([0.118, 0.33, -0.050]), np.array([0.020, 0.20, 0.020]), 0.016), 0.008)
    for x in (-0.02, 0.045):
        d = cut(d, box(face, np.array([x, 0.32, -0.062]), np.array([0.0035, 0.17, 0.006]), 0.002), 0.004)
    # Room for the leg behind.
    return cut(d, tube(s.mirrored(p), [np.array([0.125, 0.95, 0.03]), s.KNEE + [0, 0, 0.03], s.ANKLE], [0.085, 0.075, 0.06]), 0.01)


def pad_paint(v):
    q = s.mirrored(v) - PAD_SPOT
    y = q[:, 1]
    trim = smooth(-np.abs(y - 0.62), -0.125, -0.118) + smooth(-np.abs(y - 0.175 - 0.5 * q[:, 0]), -0.035, -0.030)
    dark = smooth(q[:, 2], 0.030, 0.040) + smooth(-np.abs(y - 0.755), -0.018, -0.014)
    return trim, dark


def blocker_local(q):
    d = box(q, np.array([0.0, 0.075, 0.015]), np.array([0.105, 0.024, 0.185]), 0.020)
    d = join(d, box(q, np.array([0.0, 0.104, 0.015]), np.array([0.080, 0.012, 0.150]), 0.010), 0.008)
    return join(d, s.glove_local(q), 0.012)


def trapper_local(q):
    # A big open mitt: cuff plate, palm and a deep pocket.
    cuff = tube(q, [np.array([0, 0.0, -0.09]), np.array([0, 0.0, 0.02])], [0.085, 0.070])
    cuff = both(cuff, -0.10 - q[:, 2], 0.01)
    plate = box(q, np.array([0.055, -0.01, -0.045]), np.array([0.075, 0.060, 0.050]), 0.030)
    mitt = ellipsoid(q, np.array([0.045, 0.0, 0.135]), np.array([0.150, 0.075, 0.150]))
    pocket = ellipsoid(q, np.array([0.070, -0.075, 0.155]), np.array([0.112, 0.092, 0.112]))
    fingers = tube(q, [np.array([-0.07, 0.01, 0.07]), np.array([-0.07, 0.0, 0.19]), np.array([0.0, 0.0, 0.265]), np.array([0.09, -0.005, 0.262])],
                   [0.030, 0.034, 0.032, 0.026])
    d = join(join(cut(mitt, pocket, 0.02), fingers, 0.02), join(cuff, plate, 0.03), 0.03)
    return d


def hands(p):
    out = np.full(len(p), 9.0)
    for side, shape in ((-1, trapper_local), (1, blocker_local)):
        rows, at = s.hand_frame(side)
        mine = p[:, 0] * side > 0
        out[mine] = shape((p[mine] - at) @ rows.T)
    return out


def main():
    head = s.Head()

    def mask(p):
        q = p.copy()
        q[:, 0] = np.abs(q[:, 0])
        r = q - head.mid
        shell = head.shell(q, 0.030)
        chin = ellipsoid(q, head.mid + [0, -0.075, -0.055], np.array([0.085, 0.085, 0.098]))
        d = join(shell, chin, 0.03)
        ridge = np.maximum(d - 0.007, r[:, 0] - 0.020)
        d = join(d, both(ridge, 0.03 - r[:, 1]), 0.004)
        d = both(d, -0.150 - r[:, 1] + 0.75 * np.clip(r[:, 2] + 0.02, 0, 0.12), 0.008)
        window = box(q, head.mid + [0, -0.022, -0.16], np.array([0.062, 0.046, 0.09]), 0.030)
        d = cut(d, window, 0.006)
        return cut(d, join(head.shell(q, 0.012), chin + 0.014, 0.03), 0.004)

    def cage(p):
        q = p.copy()
        q[:, 0] = np.abs(q[:, 0])
        r = q - head.mid
        surface = np.abs(join(head.shell(q, 0.030), ellipsoid(q, head.mid + [0, -0.075, -0.055], np.array([0.085, 0.085, 0.098])), 0.03) - 0.004)
        across = np.abs((r[:, 1] + 0.022 + 0.011) % 0.022 - 0.011)
        upright = np.abs((r[:, 0] + 0.016) % 0.032 - 0.016)
        bars = np.minimum(np.hypot(surface, across), np.hypot(surface, upright)) - 0.0026
        window = box(q, head.mid + [0, -0.022, -0.16], np.array([0.066, 0.050, 0.10]), 0.030)
        return np.maximum(bars, window)

    parts = [
        (s.JERSEY, jersey, [-0.68, 0.84, -0.46], [0.68, 1.70, 0.30], 0.0105, s.body_weights),
        (s.PANTS, pants, [-0.34, 0.60, -0.26], [0.34, 1.22, 0.26], 0.0115, s.leg_weights),
        (s.SOCK, s.sock, [-0.24, 0.17, -0.14], [0.24, 0.80, 0.14], 0.011, s.sock_weights),
        (PAD, pad, [-0.32, 0.02, -0.24], [0.32, 0.93, 0.06], 0.0085, s.rigid("shin")),
        (s.BOOT, s.boot, [-0.21, 0.05, -0.24], [0.21, 0.34, 0.12], 0.0075, s.rigid("foot")),
        (s.HOLDER, s.holder, [-0.19, 0.02, -0.24], [0.19, 0.085, 0.14], 0.0060, s.rigid("foot")),
        (s.STEEL, s.blade, [-0.16, -0.005, -0.24], [0.16, 0.045, 0.14], 0.0045, s.rigid("foot")),
        (LEATHER, hands, [-0.78, 0.76, -0.66], [0.78, 1.42, -0.06], 0.0078, s.rigid("hand")),
        (MASK, mask, [-0.16, 1.58, -0.24], [0.16, 1.98, 0.18], 0.0055, s.rigid("head")),
        (CAGE, cage, [-0.10, 1.68, -0.24], [0.10, 1.85, -0.06], 0.0022, s.rigid("head")),
    ]

    def everything(p):
        return np.minimum.reduce([part[1](p) for part in parts[:5]] + [hands(p), mask(p)])

    lumps = []
    for number, shape, lo, hi, cell, weigh in parts:
        v, n, t = mesh_of(shape, lo, hi, cell)
        colour = np.zeros((len(v), 4))
        colour[:, 3] = 0.9 if number == CAGE else shade(everything, v, n)
        if number == PAD:
            colour[:, 0], colour[:, 1] = pad_paint(v)
        if number == LEATHER:
            blocker = v[:, 0] > 0
            rows, at = s.hand_frame(1)
            q = (v - at) @ rows.T
            colour[:, 0] = blocker * smooth(q[:, 1], 0.092, 0.098)
            colour[:, 1] = blocker * smooth(-q[:, 1], -0.050, -0.046)
            colour[:, 2] = blocker * 1.0
        joints, weights = weigh(v)
        lumps.append((v, n, t, number, colour, joints, weights))
        print("part", number, len(t), "triangles")
    ao = shade(mask, head.v, head.n, 0.12)
    joints, weights = s.head_weights(head.v)
    lumps.append((head.v, head.n, head.t, s.SKIN, np.concatenate([head.paint(), ao[:, None] * 0.8], axis=1), joints, weights))

    glb = Glb()
    skin = glb.skeleton(s.BONES)
    shift, tris = 0, []
    for lump in lumps:
        tris.append(lump[2] + shift)
        shift += len(lump[0])
    cat = lambda i: np.concatenate([l[i] for l in lumps])
    v = cat(0)
    part = np.concatenate([np.full(len(l[0]), float(l[3])) for l in lumps])
    glb.mesh("Goalie", [glb.surface("kit", v, cat(1), np.concatenate(tris), v[:, :2], np.stack([v[:, 2], part], axis=1), cat(4), cat(5), cat(6))], skin)

    # His stick, in the skater stick's space: heel at the origin, toe to -z, paddle up the shaft.
    def goal_stick(p):
        way = unit([0, 0.80, 0.60])
        blade = box(p, np.array([0, 0.050, -0.165]), np.array([0.010, 0.050, 0.195]), 0.008)
        turn = np.array([[1, 0, 0], [0, way[1], way[2]], [0, -way[2], way[1]]])
        paddle = box(p, way * 0.36, np.array([0.0115, 0.36, 0.044]), 0.009, turn)
        shaft = box(p, way * 0.98, np.array([0.0125, 0.36, 0.0150]), 0.007, turn)
        knob = ellipsoid(p, way * 1.34, np.array([0.022, 0.03, 0.026]))
        return join(join(join(blade, paddle, 0.02), shaft, 0.012), knob, 0.01)

    v, n, t = mesh_of(goal_stick, [-0.04, -0.02, -0.40], [0.04, 1.14, 0.88], 0.0068)
    up = v @ unit([0, 0.80, 0.60])
    c = np.ones((len(v), 4))
    c[:, :3] = 0.80
    c[:, :3] = np.where(((v[:, 2] < -0.02) & (up < 0.12))[:, None], 0.05, c[:, :3])
    c[:, :3] = np.where(((up > 0.30) & (up < 0.36) | (up > 0.40) & (up < 0.43))[:, None], [0.03, 0.09, 0.30], c[:, :3])
    c[:, :3] = np.where((up > 1.20)[:, None], 0.86, c[:, :3])
    zero = np.zeros((len(v), 2))
    glb.mesh("Stick", [glb.surface("stick", v, n, t, zero, zero, c)])
    glb.save(OUT)
    print("saved", os.path.getsize(OUT) // 1024, "KB")


if __name__ == "__main__":
    main()
