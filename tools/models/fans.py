"""Builds assets/models/fans.glb: people for the stands, from the MakeHuman base mesh (CC0).

Each mesh is one person in one pose, feet on y = 0, facing -z, hips over the origin.
COLOR.r says what is what (0 skin, 0.25 top, 0.5 trousers, 0.75 shoes, 1 hair),
g is how far up the body it moves when he fidgets, b is 1 for a woman, alpha is baked shading.
UV and UV2 are where each spot was before he sat down: sideways and up from the
eyes, then back from the eyes and up from the hips. The shader paints faces and
clothes there, so they follow him into any pose.
The crowd shader turns that into clothes.
"""
import os

import numpy as np

from human import Base, compact, normals_of, turn
from meshkit import Glb, smooth, unit

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "models", "fans.glb")
X, Y, Z = np.eye(3)


def cluster(v, t, *more, cell):
    """Merges vertices that share a small box. cell: size per vertex."""
    level = np.unique(cell, return_inverse=True)[1]
    key = np.concatenate([np.floor(v / cell[:, None]).astype(int), level[:, None]], axis=1)
    # Never merge across a change of clothes.
    key = np.concatenate([key, np.round(more[0][:, :1] * 4).astype(int)], axis=1)
    _, first, group = np.unique(key, axis=0, return_index=True, return_inverse=True)
    group = group.reshape(-1)
    count = np.bincount(group)[:, None]

    def average(a):
        out = np.zeros((len(count), a.shape[1]))
        np.add.at(out, group, a)
        return out / count

    t = group[t]
    t = t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2])]
    return average(v), t, *[average(m) for m in more]


def person(base, shape, turns, woman, sitting):
    v = base.shaped(shape)
    body = base.tris("body")
    bone = base.main_bone()
    kind = np.zeros(len(v))
    grow = np.zeros(len(v))
    neck = base.head_of(v, "neck01")
    eye = 0.5 * (base.head_of(v, "eye.L") + base.head_of(v, "eye.R"))
    hip = base.head_of(v, "upperleg01.L")[1]
    for i, b in enumerate(bone):
        if b.startswith(("spine", "clavicle", "shoulder", "breast", "root", "pelvis", "upperarm", "lowerarm")):
            kind[i], grow[i] = 0.25, 0.026
            if b.startswith("lowerarm02"):
                grow[i] = 0.016
            if b.startswith(("root", "pelvis")) and v[i, 1] < hip + 0.015:
                kind[i], grow[i] = 0.5, 0.016
        elif b.startswith(("upperleg", "lowerleg")):
            kind[i], grow[i] = 0.5, 0.020 if b.startswith("upperleg") else 0.024
            if v[i, 1] > hip - 0.03:
                kind[i], grow[i] = 0.25, 0.028
        elif b.startswith(("foot", "toe")):
            kind[i], grow[i] = 0.75, 0.012
        elif b.startswith("neck") and v[i, 1] < neck[1] + 0.012:
            kind[i], grow[i] = 0.25, 0.012
    y, z = v[:, 1] - eye[1], v[:, 2] - eye[2]
    on_head = v[:, 1] > neck[1] + 0.02
    line = 0.062 - 0.10 * smooth(z, 0.045, 0.10) - 0.07 * smooth(z, 0.10, 0.15)
    if woman:
        line = line - 0.11 * smooth(z, 0.075, 0.12)
    hair = on_head & (y > line)
    kind[hair] = 1.0
    grow[hair] = 0.024 if woman else 0.013
    if woman:
        # Long hair down to the shoulders.
        low = smooth(-y, 0.02, 0.16) * hair
        grow = grow + 0.022 * low
    v = v + normals_of(v, body) * grow[:, None]
    lift = smooth(v[:, 1], hip * 0.9, eye[1])
    rest = np.stack([v[:, 0], v[:, 1] - eye[1], v[:, 2] - eye[2], v[:, 1] - hip], axis=1)
    v0 = v
    v = base.pose(v, turns)
    hips = 0.5 * (base.head_of(v, "upperleg01.L") + base.head_of(v, "upperleg01.R"))
    v[:, [0, 2]] -= hips[[0, 2]]
    colour = np.stack([kind, lift, np.full(len(v), float(woman)), np.ones(len(v))], axis=1)
    # Lips, lids and nostrils fold in on themselves and catch the light. A rounder
    # head hides that, and the shader paints the features.
    around = rest[:, :3] - np.array([0.0, 0.01, 0.085])
    turned = base.pose(v0 + unit(around) * 0.01, turns) - base.pose(v0, turns)
    v, t, colour, rest, turned = compact(v, body, colour, rest, turned)
    v[:, 1] -= v[:, 1].min()
    head = v[:, 1] > v[:, 1].max() - 0.27
    v, t, colour, rest, turned = cluster(v, t, colour, rest, turned, cell=np.where(head, 0.013, np.where(colour[:, 0] == 0.0, 0.011, 0.028)))
    colour[:, 0] = np.round(colour[:, 0] * 4) / 4
    v, t, colour, rest, turned = compact(v, t, colour, rest, turned)
    # Cheap shading: dark low down and where the body folds.
    ao = 0.55 + 0.45 * smooth(v[:, 1], 0.15, 1.0)
    if sitting:
        ao *= 1.0 - 0.35 * smooth(-np.abs(v[:, 1] - 0.55), -0.12, 0.0) * smooth(-np.abs(v[:, 2] + 0.12), -0.18, 0.0)
    colour[:, 3] = ao
    n = normals_of(v, t)
    face = smooth(rest[:, 1], -0.15, -0.10)[:, None]
    n = unit(n * (1.0 - 0.8 * face) + unit(turned) * 0.8 * face)
    return v, n, t, colour, rest


def both_sides(name, left, right):
    return {name + ".L": left, name + ".R": right}


def seat(lean=8, knees=0):
    """Thighs forward, shins down. His left is -x."""
    turns = {}
    for s, sign in (("L", -1), ("R", 1)):
        turns["upperleg01." + s] = turn(Y, -sign * knees) @ turn(X, 84)
        turns["lowerleg01." + s] = turn(X, -86)
    turns["spine05"] = turn(X, -lean * 0.5)
    turns["spine03"] = turn(X, -lean * 0.5)
    turns["neck01"] = turn(X, lean * 0.6 - 8)
    return turns


def arms(up_l, fore_l, up_r, fore_r):
    return {"upperarm01.L": up_l, "lowerarm01.L": fore_l, "upperarm01.R": up_r, "lowerarm01.R": fore_r}


def mirror(m):
    f = np.diag([-1.0, 1.0, 1.0])
    return f @ m @ f


def main():
    base = Base()
    man = [("caucasian-male-young", 1.0), ("universal-male-young-averagemuscle-averageweight", 1.0)]
    big = [("caucasian-male-young", 1.0), ("universal-male-young-averagemuscle-maxweight", 0.8)]
    woman = [("caucasian-female-young", 1.0), ("universal-female-young-averagemuscle-averageweight", 1.0)]
    lap = (turn(X, 12) @ turn(Z, 24), turn(X, 28) @ turn(Y, -24))
    knees = (turn(X, 34) @ turn(Z, 20), turn(X, 22) @ turn(Y, -30))
    clap = (turn(X, 30) @ turn(Z, 22), turn(X, 62) @ turn(Y, -34))
    high = (turn(Z, -98) @ turn(X, 10), turn(Z, -22) @ turn(X, 10))
    # Written for his left arm, which is on the -x side.
    pair = lambda a: arms(a[0], a[1], mirror(a[0]), mirror(a[1]))
    people = {
        "SitMan": (man, {**seat(6, 6), **pair(lap)}, False, True),
        "SitManLean": (man, {**seat(26, 10), **pair(knees)}, False, True),
        "SitBig": (big, {**seat(4, 12), **pair(lap)}, False, True),
        "SitWoman": (woman, {**seat(5, 2), **pair(lap)}, True, True),
        "ClapWoman": (woman, {**seat(10, 2), **pair(clap)}, True, True),
        "ClapMan": (man, {**seat(10, 6), **pair(clap)}, False, True),
        "StandMan": (man, pair((turn(Z, 40) @ turn(X, 4), turn(X, 14) @ turn(Y, -10))), False, False),
        "StandFold": (man, pair((turn(X, 22) @ turn(Z, 34), turn(X, 74) @ turn(Y, -62))), False, False),
        "StandClap": (man, pair((turn(X, 34) @ turn(Z, 22), turn(X, 66) @ turn(Y, -34))), False, False),
        "StandCheer": (man, pair(high), False, False),
        "StandCheerWoman": (woman, pair(high), True, False),
    }
    glb = Glb()
    for name, (shape, turns, is_woman, sitting) in people.items():
        v, n, t, c, rest = person(base, shape, turns, is_woman, sitting)
        glb.mesh(name, [glb.surface("fan", v, n, t, rest[:, :2], rest[:, 2:], c)])
        print(name, len(v), len(t), v.min(0).round(2), v.max(0).round(2))
    glb.save(OUT)


if __name__ == "__main__":
    main()
