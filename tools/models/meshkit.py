"""Small modelling kit: shapes as distance functions, turned into meshes, and a .glb writer.

A shape is a function from points (N, 3) to distances (N,). Negative is inside.
"""
import json
import struct

import numpy as np


# ---- shapes ----

def length(v):
    return np.sqrt((v * v).sum(axis=-1))


def unit(v):
    v = np.asarray(v, float)
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def ellipsoid(p, centre, radii):
    q = (p - centre) / radii
    k0 = length(q)
    k1 = length(q / radii)
    return np.where(k1 > 1e-9, k0 * (k0 - 1.0) / np.maximum(k1, 1e-9), -np.min(radii))


def along(p, a, b):
    """How far along the segment a-b each point is, 0 to 1, and its distance to it."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    ab = b - a
    t = np.clip(((p - a) @ ab) / (ab @ ab), 0.0, 1.0)
    return t, length(p - a - t[:, None] * ab)


def cone(p, a, b, ra, rb):
    """Capsule whose radius changes from ra to rb. Close enough to a true distance."""
    t, d = along(p, a, b)
    return d - (ra + (rb - ra) * t)


def tube(p, points, radii):
    """Chain of cones, smoothly joined."""
    d = None
    for i in range(len(points) - 1):
        e = cone(p, points[i], points[i + 1], radii[i], radii[i + 1])
        d = e if d is None else join(d, e, 0.02)
    return d


def box(p, centre, half, round_by=0.0, basis=None):
    q = p - centre
    if basis is not None:
        q = q @ np.asarray(basis, float).T
    q = np.abs(q) - (np.asarray(half, float) - round_by)
    return length(np.maximum(q, 0.0)) + np.minimum(q.max(axis=-1), 0.0) - round_by


def join(a, b, k):
    """Union with a soft seam k wide."""
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
    return b + (a - b) * h - k * h * (1.0 - h)


def cut(a, b, k=0.004):
    """a with b taken out."""
    return -join(-a, b, k)


def both(a, b, k=0.004):
    return -join(-a, -b, k)


def smooth(x, lo, hi):
    t = np.clip((x - lo) / (hi - lo), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


# ---- meshing ----

def gradient(shape, p, e=0.0015):
    g = np.zeros_like(p)
    for axis in range(3):
        step = np.zeros(3)
        step[axis] = e
        g[:, axis] = shape(p + step) - shape(p - step)
    return unit(g)


def mesh_of(shape, lo, hi, cell):
    """Surface nets. Returns vertices, normals and triangles (counter-clockwise outside)."""
    lo, hi = np.asarray(lo, float), np.asarray(hi, float)
    n = np.ceil((hi - lo) / cell).astype(int) + 1
    axes = [lo[i] + np.arange(n[i]) * cell for i in range(3)]
    grid = np.stack(np.meshgrid(*axes, indexing="ij"), axis=-1)
    f = shape(grid.reshape(-1, 3)).reshape(n)
    inside = f < 0.0
    m = n - 1
    total = np.zeros(m)
    centre = np.zeros((*m, 3))
    corners = [(i, j, k) for i in (0, 1) for j in (0, 1) for k in (0, 1)]

    def corner(a, c):
        return a[c[0]:c[0] + m[0], c[1]:c[1] + m[1], c[2]:c[2] + m[2]]

    for c in corners:
        for axis in range(3):
            if c[axis]:
                continue
            d = list(c)
            d[axis] = 1
            fa, fb = corner(f, c), corner(f, d)
            crosses = corner(inside, c) != corner(inside, d)
            t = np.where(crosses, fa / np.where(crosses, fa - fb, 1.0), 0.0)
            at = np.broadcast_to(np.array(c, float), centre.shape).copy()
            at[..., axis] = t
            centre += at * crosses[..., None]
            total += crosses
    used = total > 0
    index = -np.ones(m, int)
    index[used] = np.arange(used.sum())
    cells = np.argwhere(used)
    verts = lo + (cells + centre[used] / total[used][:, None]) * cell

    tris = []
    for axis in range(3):
        u, v = (axis + 1) % 3, (axis + 2) % 3
        a = [slice(None)] * 3
        b = [slice(None)] * 3
        a[axis], b[axis] = slice(0, -1), slice(1, None)
        s0, s1 = inside[tuple(a)], inside[tuple(b)]
        edges = np.argwhere(s0 != s1)
        edges = edges[(edges[:, u] > 0) & (edges[:, v] > 0) & (edges[:, u] < m[u]) & (edges[:, v] < m[v])]
        flip = ~s0[tuple(edges.T)]
        q = []
        for du, dv in ((1, 1), (0, 1), (0, 0), (1, 0)):
            c = edges.copy()
            c[:, u] -= du
            c[:, v] -= dv
            q.append(index[tuple(c.T)])
        q = np.stack(q, axis=1)
        q[flip] = q[flip][:, ::-1]
        tris += [q[:, [0, 1, 2]], q[:, [0, 2, 3]]]
    tris = np.concatenate(tris)
    # Pull the vertices onto the true surface.
    for _ in range(2):
        g = gradient(shape, verts)
        verts = verts - g * np.clip(shape(verts), -cell * 0.5, cell * 0.5)[:, None]
    return verts, gradient(shape, verts), tris


def shade(shape, verts, normals, reach=0.22):
    """How open to the light each vertex is, 0 to 1."""
    dark = np.zeros(len(verts))
    for h, w in ((0.012, 1.0), (0.03, 1.0), (0.07, 0.9), (0.13, 0.7), (reach, 0.5)):
        dark += w * np.clip(h - shape(verts + normals * h), 0.0, h) / h
    return np.clip(1.0 - dark / 2.6, 0.0, 1.0)


def normals_of(verts, tris):
    n = np.zeros_like(verts)
    face = np.cross(verts[tris[:, 1]] - verts[tris[:, 0]], verts[tris[:, 2]] - verts[tris[:, 0]])
    for i in range(3):
        np.add.at(n, tris[:, i], face)
    return unit(n)


# ---- .glb ----

class Glb:
    def __init__(self):
        self.doc = {"asset": {"version": "2.0", "generator": "tools/models"}, "scene": 0,
                    "scenes": [{"nodes": []}], "nodes": [], "meshes": [], "accessors": [],
                    "bufferViews": [], "buffers": [{}], "materials": []}
        self.blob = bytearray()

    def _put(self, array, kind, component, target=None, limits=False, unit_range=False):
        while len(self.blob) % 4:
            self.blob.append(0)
        view = {"buffer": 0, "byteOffset": len(self.blob), "byteLength": array.nbytes}
        if target:
            view["target"] = target
        self.blob += array.tobytes()
        self.doc["bufferViews"].append(view)
        accessor = {"bufferView": len(self.doc["bufferViews"]) - 1, "componentType": component,
                    "count": len(array), "type": kind}
        if unit_range:
            accessor["normalized"] = True
        if limits:
            accessor["min"] = array.min(axis=0).tolist()
            accessor["max"] = array.max(axis=0).tolist()
        self.doc["accessors"].append(accessor)
        return len(self.doc["accessors"]) - 1

    def surface(self, material, verts, normals, tris, uv, uv2, colour, joints=None, weights=None):
        names = [m["name"] for m in self.doc["materials"]]
        if material not in names:
            self.doc["materials"].append({"name": material})
            names.append(material)
        f = lambda a: np.ascontiguousarray(a, dtype="<f4")
        attributes = {
            "POSITION": self._put(f(verts), "VEC3", 5126, 34962, True),
            "NORMAL": self._put(f(normals), "VEC3", 5126, 34962),
            "TEXCOORD_0": self._put(f(uv), "VEC2", 5126, 34962),
            "TEXCOORD_1": self._put(f(uv2), "VEC2", 5126, 34962),
            "COLOR_0": self._put(np.ascontiguousarray(np.round(np.clip(colour, 0, 1) * 255), dtype="u1"), "VEC4", 5121, 34962, unit_range=True)}
        if joints is not None:
            attributes["JOINTS_0"] = self._put(np.ascontiguousarray(joints, dtype="u1"), "VEC4", 5121, 34962)
            # Whole steps of 1/255 that still add up to one.
            w = np.round(weights * 255).astype(int)
            w[np.arange(len(w)), w.argmax(axis=1)] += 255 - w.sum(axis=1)
            attributes["WEIGHTS_0"] = self._put(np.ascontiguousarray(w, dtype="u1"), "VEC4", 5121, 34962, unit_range=True)
        return {"attributes": attributes, "material": names.index(material),
                "indices": self._put(np.ascontiguousarray(tris.reshape(-1), dtype="<u4"), "SCALAR", 5125, 34963)}

    def mesh(self, name, surfaces, skin=None):
        self.doc["meshes"].append({"name": name, "primitives": surfaces})
        node = {"name": name, "mesh": len(self.doc["meshes"]) - 1}
        if skin is not None:
            node["skin"] = skin
        self.doc["nodes"].append(node)
        self.doc["scenes"][0]["nodes"].append(len(self.doc["nodes"]) - 1)

    def skeleton(self, bones):
        """bones: list of (name, parent index or -1, bind position). No bind rotation."""
        first = len(self.doc["nodes"])
        for name, parent, at in bones:
            base = np.zeros(3) if parent < 0 else np.asarray(bones[parent][2])
            self.doc["nodes"].append({"name": name, "translation": (np.asarray(at) - base).tolist()})
            if parent < 0:
                self.doc["scenes"][0]["nodes"].append(len(self.doc["nodes"]) - 1)
            else:
                self.doc["nodes"][first + parent].setdefault("children", []).append(len(self.doc["nodes"]) - 1)
        inverse = np.tile(np.eye(4), (len(bones), 1, 1))
        for i, bone in enumerate(bones):
            inverse[i, 3, :3] = -np.asarray(bone[2])  # Column-major storage.
        self.doc.setdefault("skins", []).append({
            "inverseBindMatrices": self._put(np.ascontiguousarray(inverse.reshape(-1, 16), dtype="<f4"), "MAT4", 5126),
            "joints": list(range(first, first + len(bones)))})
        return len(self.doc["skins"]) - 1

    def save(self, path):
        while len(self.blob) % 4:
            self.blob.append(0)
        self.doc["buffers"][0]["byteLength"] = len(self.blob)
        text = json.dumps(self.doc, separators=(",", ":")).encode()
        text += b" " * (-len(text) % 4)
        with open(path, "wb") as f:
            f.write(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(text) + 8 + len(self.blob)))
            f.write(struct.pack("<II", len(text), 0x4E4F534A) + text)
            f.write(struct.pack("<II", len(self.blob), 0x004E4942) + bytes(self.blob))
