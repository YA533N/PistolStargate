"""Floor splatters for Gore (scripts/systems/gore.gd): blood for the aliens, oil for the robots.

Procedural, built like the real thing: an irregular pool where the body fell, streaks thrown out the way the
blood flew, satellite droplets thinning with distance, a darker rim where the edge dries, and a wet sheen
(low roughness and a normal map from the pool's thickness) so it catches the neon.

Usage: python blood_decals.py <out dir (assets/textures/gore)>
Writes for each variant <name>_albedo.png (alpha = coverage), <name>_normal.png and <name>_orm.png
(R occlusion, G roughness, B metal), at 512 px:
    pool_0..3   big death pools, blood
    spray_0..3  small hit splashes, blood
    oil_0..1    death pools, robot oil (the spray shapes are reused for oil hits)
"""
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

N = 512
YY, XX = np.mgrid[0:N, 0:N].astype(np.float32) / N - 0.5


def noise(rng, sigma):
    n = ndimage.gaussian_filter(rng.standard_normal((N, N)).astype(np.float32), sigma, mode="wrap")
    return n / (np.abs(n).max() + 1e-6)


def disc(cx, cy, r, stretch=1.0, angle=0.0):
    c, s = np.cos(angle), np.sin(angle)
    u = (XX - cx) * c + (YY - cy) * s
    v = -(XX - cx) * s + (YY - cy) * c
    return np.clip(1.0 - np.sqrt((u / stretch) ** 2 + v ** 2) / r, 0.0, 1.0)


def splatter(rng, size, streaks, droplets):
    """A thickness field in 0..1: the pool, streaks and droplets."""
    h = np.zeros((N, N), np.float32)
    # The pool: several overlapping blobs, edge broken up by noise.
    for _ in range(rng.integers(4, 8)):
        a = rng.uniform(0, 2 * np.pi)
        d = rng.uniform(0, size * 0.45)
        h = np.maximum(h, disc(np.cos(a) * d, np.sin(a) * d, size * rng.uniform(0.35, 0.7),
                               rng.uniform(1.0, 1.6), rng.uniform(0, np.pi)))
    h = np.clip(h + (noise(rng, 6) * 0.25 + noise(rng, 2) * 0.08) * (h > 0), 0, 1)
    # Streaks thrown out along a main direction (the hit came from somewhere), long and thin, tapering.
    main = rng.uniform(0, 2 * np.pi)
    for _ in range(streaks):
        a = main + rng.normal(0, 0.7)
        start = size * rng.uniform(0.3, 0.6)
        length = rng.uniform(0.08, 0.28)
        for t in np.linspace(0, 1, 9):
            d = start + length * t
            r = 0.022 * (1 - t * 0.8) * rng.uniform(0.7, 1.3)
            h = np.maximum(h, disc(np.cos(a) * d, np.sin(a) * d, r, 2.5, a) * (1 - t * 0.5))
    # Satellite droplets, smaller and sparser further out.
    for _ in range(droplets):
        a = main + rng.normal(0, 1.1)
        d = size * 0.5 + abs(rng.normal(0, 0.16))
        if d > 0.46:
            continue
        r = rng.uniform(0.004, 0.016) * (1.2 - d)
        h = np.maximum(h, disc(np.cos(a) * d, np.sin(a) * d, r, rng.uniform(1, 2.2), a) * rng.uniform(0.5, 1))
    # Nothing reaches the texture's border.
    return h * np.clip((0.5 - np.sqrt(XX ** 2 + YY ** 2)) * 12.0, 0, 1)


def render(h, rng, name, out, palette):
    cover = np.clip((h - 0.06) * 9.0, 0, 1)
    cover = ndimage.gaussian_filter(cover, 0.7)
    inside = h > 0.06
    # Thickness: deep in the middle of a pool, thin at its edges.
    depth = ndimage.distance_transform_edt(inside).astype(np.float32)
    depth = np.clip(depth / 22.0, 0, 1)
    rim = np.clip(1.0 - np.abs(depth - 0.08) / 0.08, 0, 1) * inside      # the drying edge
    grain = noise(rng, 1.2) * 0.5 + noise(rng, 4) * 0.5
    thin_col, thick_col, rim_col = (np.array(c, np.float32) for c in palette["colors"])
    col = thin_col * (1 - depth[..., None]) + thick_col * depth[..., None]
    col = col * (1 - rim[..., None] * 0.6) + rim_col * rim[..., None] * 0.6
    col = col * (1.0 + grain[..., None] * palette["grain"])
    alpha = cover * (0.55 + 0.45 * np.clip(depth * 3, 0, 1))
    rgba = np.dstack([np.clip(col, 0, 1), alpha])
    Image.fromarray((rgba * 255 + 0.5).astype(np.uint8), "RGBA").save(os.path.join(out, f"{name}_albedo.png"))
    # Normal map from the pool's surface: a raised edge (surface tension) and a little ripple.
    height = ndimage.gaussian_filter(np.clip(depth * 3, 0, 1) + rim * 0.4 + grain * 0.04, 1.5)
    gy, gx = np.gradient(height)
    strength = 6.0
    nrm = np.dstack([-gx * strength, gy * strength, np.ones_like(gx)])
    nrm /= np.linalg.norm(nrm, axis=2, keepdims=True)
    Image.fromarray(((nrm * 0.5 + 0.5) * 255 + 0.5).astype(np.uint8)).save(os.path.join(out, f"{name}_normal.png"))
    # Wet where it's deep, drier (rougher) at the rim and in thin smears.
    rough = palette["wet"] + (1 - np.clip(depth * 4, 0, 1)) * 0.35 + rim * 0.2
    orm = np.dstack([np.ones_like(rough), np.clip(rough, 0, 1), np.full_like(rough, palette["metal"])])
    Image.fromarray((orm * 255 + 0.5).astype(np.uint8)).save(os.path.join(out, f"{name}_orm.png"))


BLOOD = {"colors": [(0.46, 0.03, 0.025), (0.27, 0.012, 0.01), (0.14, 0.012, 0.01)], "grain": 0.12, "wet": 0.08, "metal": 0.0}
OIL = {"colors": [(0.07, 0.055, 0.04), (0.018, 0.016, 0.014), (0.03, 0.025, 0.02)], "grain": 0.2, "wet": 0.04, "metal": 0.3}


def main():
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    for i in range(4):
        rng = np.random.default_rng(100 + i)
        render(splatter(rng, 0.3, 10, 160), rng, f"pool_{i}", out, BLOOD)
    for i in range(4):
        rng = np.random.default_rng(200 + i)
        render(splatter(rng, 0.12, 6, 120), rng, f"spray_{i}", out, BLOOD)
    for i in range(2):
        rng = np.random.default_rng(300 + i)
        render(splatter(rng, 0.32, 4, 60), rng, f"oil_{i}", out, OIL)
    print("wrote gore decals to", out)


if __name__ == "__main__":
    main()
