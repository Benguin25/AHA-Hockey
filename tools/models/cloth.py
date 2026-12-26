"""Paints assets/textures/cloth.png and knit.png: creases and weave for the jerseys.

Red and green are how steep the cloth is each way, blue is how high it is.
Both tile. The shader turns them into light and shade.
"""
import os

import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "textures")


def soft(rng, size, wide, high, turn=0.0):
    """Tiling noise, stretched to blobs wide by high pixels and turned."""
    f = np.fft.fft2(rng.normal(size=(size, size)))
    ky, kx = np.meshgrid(np.fft.fftfreq(size), np.fft.fftfreq(size), indexing="ij")
    a, b = kx * np.cos(turn) + ky * np.sin(turn), -kx * np.sin(turn) + ky * np.cos(turn)
    out = np.real(np.fft.ifft2(f * np.exp(-((a * wide) ** 2 + (b * high) ** 2) * 6.0)))
    return out / out.std()


def save(name, h, steep):
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5
    k = steep / max(np.percentile(np.abs(np.stack([gx, gy])), 99.5), 1e-9)
    h = (h - h.min()) / np.ptp(h)
    page = np.stack([gx * k * 0.5 + 0.5, gy * k * 0.5 + 0.5, h], axis=-1)
    Image.fromarray(np.uint8(np.clip(page, 0, 1) * 255)).save(os.path.join(OUT, name))


def main():
    rng = np.random.default_rng(4)
    size = 1024
    h = np.zeros((size, size))
    # Long narrow ridges lying different ways, flat cloth between them.
    for wide, high, turn, much in ((60, 420, 0.12, 1.0), (52, 340, -0.45, 0.8), (46, 260, 0.7, 0.45), (30, 160, 1.35, 0.25)):
        n = soft(rng, size, wide, high, turn)
        where = 1 / (1 + np.exp(-2.2 * soft(rng, size, 210, 210)))
        h += much * where / (1 + (n / 0.42) ** 2) * (wide / 60)
    h += 0.03 * soft(rng, size, 20, 26)
    save("cloth.png", h, 1.0)
    # Jersey mesh: rows of small holes, every other row shifted.
    size, cells = 128, 8
    y, x = np.meshgrid(np.arange(size), np.arange(size), indexing="ij")
    u, v = x / size * cells, y / size * cells
    u = u + 0.5 * (np.floor(v) % 2)
    d = np.hypot((u % 1 - 0.5) * 1.0, (v % 1 - 0.5) * 1.25)
    save("knit.png", 1 / (1 + np.exp(-(d - 0.24) * 22)), 1.0)


if __name__ == "__main__":
    main()
