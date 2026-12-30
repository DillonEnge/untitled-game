#!/usr/bin/env python3
"""Bakes the noise that air.gdshader shapes clouds with. Run: python3 assets/cloud_noise.py. Needs numpy and Pillow.

A cube of 64, laid out as 8 by 8 slices. It repeats every way. Red is round heaps, green is finer ones, blue is smooth.
"""
import os

import numpy as np
from PIL import Image

N = 64
rng = np.random.default_rng(5)
axis = (np.arange(N) + 0.5) / N


def heaps(count):
    """1 on top of a heap, falling round to 0 between them, with a crease where two meet. Some heaps are lower."""
    points = (np.stack(np.meshgrid(*[np.arange(count)] * 3, indexing="ij"), -1) + rng.random((count,) * 3 + (3,))) / count
    tall = rng.uniform(0.55, 1.0, (count,) * 3)
    grid = np.stack(np.meshgrid(axis, axis, axis, indexing="ij"), -1)
    home = np.floor(grid * count).astype(int)
    best = np.zeros((N,) * 3)
    for near in np.ndindex(3, 3, 3):
        cell = home + np.array(near) - 1
        which = tuple(np.moveaxis(cell % count, -1, 0))
        spot = points[which] + np.floor_divide(cell, count)
        best = np.maximum(best, tall[which] - np.sum((grid - spot) ** 2, -1) * count**2 * 0.9)
    return best


def smooth(low, high):
    waves = np.sqrt(sum(f**2 for f in np.meshgrid(*[np.fft.fftfreq(N, 1 / N)] * 3, indexing="ij")))
    out = np.real(np.fft.ifftn(np.fft.fftn(rng.normal(size=(N,) * 3)) * np.where((waves >= low) & (waves <= high), 1 / np.maximum(waves, 1) ** 1.7, 0)))
    return np.clip(0.5 + out / out.std() * 0.16, 0, 1)


def full(values):
    low, high = np.percentile(values, (0.5, 99.5))
    return np.clip((values - low) / (high - low), 0, 1)


big = full(0.7 * heaps(4) + 0.22 * heaps(8) + 0.08 * heaps(16))
fine = full(0.6 * heaps(6) + 0.28 * heaps(12) + 0.12 * heaps(20))
cube = (np.stack([big, fine, smooth(1, 9)], -1) * 255).astype(np.uint8)
sheet = np.concatenate([np.concatenate(cube[row * 8:row * 8 + 8], 1) for row in range(8)], 0)
Image.fromarray(sheet).save(os.path.join(os.path.dirname(os.path.abspath(__file__)), "cloud_noise.png"))
