"""Real human shapes from the MakeHuman base mesh (CC0), posed by its own bone weights."""
import json
import os

import numpy as np

from meshkit import normals_of, unit

SOURCE = os.path.join(os.path.dirname(__file__), "..", "..", ".tools", "mh")
SCALE = 0.1  # MakeHuman works in decimetres.


class Base:
    def __init__(self):
        verts, self.groups = [], {}
        faces, group = [], ""
        for line in open(os.path.join(SOURCE, "base.obj"), encoding="utf8"):
            word = line.split()
            if not word:
                continue
            if word[0] == "v":
                verts.append([float(x) for x in word[1:4]])
            elif word[0] == "g":
                group = word[1]
            elif word[0] == "f":
                face = [int(x.split("/")[0]) - 1 for x in word[1:]]
                self.groups.setdefault(group, []).append(face)
        self.verts = np.array(verts)
        rig = json.load(open(os.path.join(SOURCE, "default.mhskel"), encoding="utf8"))
        self.bones, self.joints = rig["bones"], rig["joints"]
        self.weights = json.load(open(os.path.join(SOURCE, "default_weights.mhw"), encoding="utf8"))["weights"]

    def tris(self, group):
        out = []
        for f in self.groups[group]:
            out.append(f[:3])
            if len(f) == 4:
                out.append([f[0], f[2], f[3]])
        return np.array(out)

    def shaped(self, targets):
        """Base shape plus (target file, amount) pairs, in metres, facing -z, feet at 0."""
        v = self.verts.copy()
        for name, amount in targets:
            for line in open(os.path.join(SOURCE, name + ".target"), encoding="utf8"):
                if line[0] == "#" or not line.strip():
                    continue
                i, x, y, z = line.split()
                v[int(i)] += np.array([float(x), float(y), float(z)]) * amount
        v *= SCALE
        v[:, 1] -= v[self.tris("body").reshape(-1), 1].min()
        # MakeHuman faces +z. Turn him round.
        v[:, 0] *= -1.0
        v[:, 2] *= -1.0
        return v

    def joint(self, v, name):
        return v[self.joints[name]].mean(axis=0)

    def head_of(self, v, bone):
        return self.joint(v, self.bones[bone]["head"])

    def pose(self, v, turns):
        """turns: bone name -> 3x3 world-space rotation about that bone's head, on top of its parent's."""
        rest = {b: self.head_of(v, b) for b in self.bones}
        done = {}

        def frame(b):
            if b in done:
                return done[b]
            parent = self.bones[b]["parent"]
            if parent:
                r, t = frame(parent)
            else:
                r, t = np.eye(3), np.zeros(3)
            at = r @ rest[b] + t
            r2 = np.asarray(turns.get(b, np.eye(3))) @ r
            done[b] = (r2, at - r2 @ rest[b])
            return done[b]

        out = np.zeros_like(v)
        total = np.zeros(len(v))
        for b, pairs in self.weights.items():
            r, t = frame(b)
            ids = np.array([int(p[0]) for p in pairs])
            w = np.array([float(p[1]) for p in pairs])
            out[ids] += (v[ids] @ r.T + t) * w[:, None]
            total[ids] += w
        bad = total < 1e-6
        out[~bad] /= total[~bad][:, None]
        out[bad] = v[bad]
        return out

    def main_bone(self):
        """The strongest bone of every vertex, by name."""
        best = np.zeros(len(self.verts))
        name = np.array([""] * len(self.verts), dtype=object)
        for b, pairs in self.weights.items():
            for i, w in pairs:
                if float(w) > best[int(i)]:
                    best[int(i)] = float(w)
                    name[int(i)] = b
        return name


def turn(axis, degrees):
    a = unit(np.asarray(axis, float))
    t = np.radians(degrees)
    k = np.array([[0, -a[2], a[1]], [a[2], 0, -a[0]], [-a[1], a[0], 0]])
    return np.eye(3) + np.sin(t) * k + (1 - np.cos(t)) * k @ k


def compact(verts, tris, *more):
    """Drops vertices no triangle uses."""
    used = np.unique(tris)
    new = -np.ones(len(verts), int)
    new[used] = np.arange(len(used))
    return (verts[used], new[tris], *[m[used] for m in more])


__all__ = ["Base", "turn", "compact", "normals_of"]
