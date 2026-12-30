"""Builds assets/models/fans_moving.glb: the same people as in fans.glb, but with joints,
for the few who sit right by the camera. Standing in the MakeHuman rest pose, facing -z.
Same colours and coordinates, so the same shader dresses them (see fans.py).
"""
import os

import numpy as np

from fans import cluster
from human import Base, compact
from meshkit import Glb, normals_of, smooth, unit
import fans

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "models", "fans_moving.glb")
KEEP = ["root", "spine05", "spine03", "spine01", "neck01", "head", "jaw"]
for side in "LR":
    KEEP += [b + "." + side for b in ("clavicle", "upperarm01", "lowerarm01", "wrist", "upperleg01", "lowerleg01", "foot")]


def main():
    base = Base()

    def kept(b):
        while b not in KEEP:
            b = base.bones[b]["parent"]
            if not b:
                return "root"
        return b

    order = sorted(KEEP, key=lambda b: depth(base, b))
    glb = Glb()
    average, heavy = "averageweight", "maxweight"
    for name, sex, size, amount, woman in [("Man", "male", average, 1.0, False), ("Big", "male", heavy, 0.8, False), ("Woman", "female", average, 1.0, True)]:
        shape = [("caucasian-%s-young" % sex, 1.0), ("universal-%s-young-averagemuscle-%s" % (sex, size), amount)]
        plain = base.shaped(shape)
        spots = {b: base.head_of(plain, b) for b in order}
        weights = np.zeros((len(base.verts), len(order)))
        for b, pairs in base.weights.items():
            i = order.index(kept(b))
            for v, w in pairs:
                weights[int(v), i] += float(w)
        v, n, t, colour, rest, weights, moved = person(base, shape, woman, weights)
        top = np.argsort(-weights, axis=1)[:, :4]
        w = np.take_along_axis(weights, top, axis=1)
        w /= w.sum(axis=1, keepdims=True)
        bones = []
        for b in order:
            up = base.bones[b]["parent"]
            up = order.index(kept(up)) if up and b != "root" else -1
            bones.append((name + "_" + b.replace(".", "_"), up, spots[b] + moved))
        skin = glb.skeleton(bones)
        glb.mesh(name, [glb.surface("fan", v, n, t, rest[:, :2], rest[:, 2:], colour, top, w)], skin)
        print(name, len(v), len(t), {b: spots[b].round(2).tolist() for b in order} if name == "Man" else "")
    glb.save(OUT)


def depth(base, b):
    n = 0
    while base.bones[b]["parent"]:
        b = base.bones[b]["parent"]
        n += 1
    return n


def person(base, shape, woman, weights):
    """fans.person without a pose, carrying the weights along."""
    held = {}

    def fine(v, t, *more, cell):
        kind, grow = more[0][:, 0], np.where(cell > 0.02, 0.016, np.where(cell > 0.012, 0.0115, 0.008))
        return cluster(v, t, *more, cell=grow)

    def carry(v, t, *more):
        # The first call still has every vertex of the base mesh.
        if "w" not in held:
            out = compact(v, t, *more, weights)
            held["w"] = out[-1]
            return out[:-1]
        return compact(v, t, *more)

    # Weights go in as part of the last thing that is carried along.
    def with_weights(v, t, *more, cell):
        n = more[-1].shape[1]
        out = fine(v, t, *more[:-1], np.hstack([more[-1], held["w"]]), cell=cell)
        held["w"] = out[-1][:, n:]
        held["n"] = n
        return (*out[:-1], out[-1][:, :n])

    def last(v, t, *more):
        if "n" in held:
            out = compact(v, t, *more, held["w"])
            held["w"] = out[-1]
            return out[:-1]
        return carry(v, t, *more)

    before = fans.compact, fans.cluster
    fans.compact, fans.cluster = last, with_weights
    try:
        v, n, t, colour, rest = fans.person(base, shape, {}, woman, False)
    finally:
        fans.compact, fans.cluster = before
    # He stands on 0 with his hips over the middle; the bones have to follow him there.
    plain = base.shaped(shape)
    hips = 0.5 * (base.head_of(plain, "upperleg01.L") + base.head_of(plain, "upperleg01.R"))
    eye = 0.5 * (base.head_of(plain, "eye.L") + base.head_of(plain, "eye.R"))
    up = float(np.median(v[:, 1] - rest[:, 1]) - eye[1])
    colour[:, 3] = 0.72 + 0.28 * smooth(v[:, 1], 0.15, 1.0)
    return v, n, t, colour, rest, held["w"], np.array([-hips[0], up, -hips[2]])


if __name__ == "__main__":
    main()
