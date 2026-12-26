"""Builds assets/models/stick.glb: a shaft (1 m tall, stretched in game) and a blade.

Shaft: from y = 0 at the heel to y = 1 at the butt. Blade: heel at the origin,
toe towards -z, standing on y = 0, with a short neck rising back at 45 degrees.
COLOR is the paint, alpha is baked shading.
"""
import os

import numpy as np

from meshkit import Glb, both, box, cone, join, mesh_of, normals_of, smooth

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "models", "stick.glb")


def shaft():
    ring = [(-0.0105, -0.0155), (0.0105, -0.0155), (0.0145, -0.0115), (0.0145, 0.0115),
            (0.0105, 0.0155), (-0.0105, 0.0155), (-0.0145, 0.0115), (-0.0145, -0.0115)]
    levels = np.concatenate([np.linspace(0, 0.86, 24), np.linspace(0.862, 0.985, 12), [0.986, 1.0]])
    verts, colour = [], []
    for y in levels:
        grow = 1.0
        paint = np.array([0.055, 0.058, 0.066])
        if 0.30 < y < 0.42 or 0.60 < y < 0.64:
            paint = np.array([0.75, 0.76, 0.78])
        if y > 0.861:
            grow, paint = 1.13, np.array([0.86, 0.86, 0.84])
        if y > 0.985:
            grow = 1.45
        for x, z in ring:
            verts.append([x * grow, y, z * grow])
            colour.append([*paint, 1.0])
    tris = []
    for i in range(len(levels) - 1):
        for j in range(8):
            a, b = i * 8 + j, i * 8 + (j + 1) % 8
            tris += [[a, a + 8, b], [b, a + 8, b + 8]]
    end = (len(levels) - 1) * 8
    tris += [[end, end + j + 1, end + j] for j in range(1, 7)]
    v, t = np.array(verts), np.array(tris)
    return v, normals_of(v, t), t, np.array(colour)


def blade_shape(p):
    q = p.copy()
    along = np.clip(-q[:, 2] / 0.31, 0, 1)
    q[:, 0] += 0.022 * along ** 2.2  # The curve that cups the puck.
    d = box(q, np.array([0, 0.040, -0.150]), np.array([0.0062, 0.040, 0.165]), 0.005)
    toe = np.sqrt((q[:, 2] + 0.262) ** 2 + (q[:, 1] - 0.036) ** 2 * 1.4) - 0.054
    d = np.where(q[:, 2] < -0.262, np.maximum(d, toe), d)
    neck = cone(p, np.array([0, 0.038, -0.008]), np.array([0, 0.150, 0.104]), 0.011, 0.0145)
    return join(d, neck, 0.018)


def main():
    glb = Glb()
    v, n, t, c = shaft()
    zero = np.zeros((len(v), 2))
    glb.mesh("Shaft", [glb.surface("stick", v, n, t, zero, zero, c)])
    v, n, t = mesh_of(blade_shape, [-0.05, -0.01, -0.33], [0.05, 0.18, 0.14], 0.0045)
    tape = smooth(-v[:, 2], 0.035, 0.040)
    ridge = 0.8 + 0.2 * np.sin(v[:, 2] * 380)
    c = np.concatenate([np.outer(1 - tape, [0.055, 0.058, 0.066]) + np.outer(tape * ridge, [0.035, 0.035, 0.037]),
                        np.ones((len(v), 1))], axis=1)
    zero = np.zeros((len(v), 2))
    glb.mesh("Blade", [glb.surface("stick", v, n, t, zero, zero, c)])
    glb.save(OUT)
    print("saved stick", len(v))


if __name__ == "__main__":
    main()
