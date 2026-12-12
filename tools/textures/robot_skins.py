"""Paint jobs for the casino's security robots (Quaternius robot enemies), from ambientCG PaintedMetal004 (CC0):
scratched paint over bare steel. The paint is recoloured per livery; the scratches, chips and grime stay.

Usage: python robot_skins.py <PaintedMetal004 dir> <out dir (assets/textures/enemies/robots)>
Writes paint_<livery>_albedo.png for each livery below, plus the shared normal, roughness and metalness maps.
"""
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

SIZE = 1024
LIVERIES = {
    "black": (0.06, 0.06, 0.07),
    "red": (0.55, 0.04, 0.05),
    "gold": (0.62, 0.42, 0.1),
    "blue": (0.06, 0.16, 0.42),
    "yellow": (0.75, 0.55, 0.04),
    "white": (0.62, 0.62, 0.6),
}


def load(path, mode="RGB"):
    return np.asarray(Image.open(path).convert(mode).resize((SIZE, SIZE), Image.LANCZOS), dtype=np.float32) / 255.0


def save(arr, path):
    Image.fromarray((np.clip(arr, 0, 1) * 255 + 0.5).astype(np.uint8)).save(path)


def main():
    src, out = sys.argv[1], sys.argv[2]
    os.makedirs(out, exist_ok=True)
    base = os.path.join(src, "PaintedMetal004_1K-JPG_")
    color = load(base + "Color.jpg")
    metal = load(base + "Metalness.jpg", "L")
    # Paint is where the metalness map is low; its brightness variation (wear, scratches) is kept as a tone.
    paint = np.clip(1.0 - metal * 1.4, 0.0, 1.0)
    tone = color[..., 0] / max(float(np.percentile(color[..., 0][paint > 0.8], 60)), 1e-3)
    tone = np.clip(tone, 0.5, 1.4)
    steel = color.mean(axis=2, keepdims=True) * np.array([0.92, 0.94, 1.0]) * 0.75
    # Large soft grime blotches, so a robot doesn't look factory-fresh.
    rng = np.random.default_rng(7)
    grime = ndimage.gaussian_filter(rng.random((SIZE, SIZE)), 40, mode="wrap")
    grime = (grime - grime.min()) / (grime.max() - grime.min())
    grime = 1.0 - 0.22 * np.clip((grime - 0.5) * 2.5, 0, 1)
    for name, rgb in LIVERIES.items():
        painted = np.array(rgb)[None, None, :] * tone[..., None]
        albedo = steel * (1 - paint[..., None]) + painted * paint[..., None]
        save(albedo * grime[..., None], os.path.join(out, f"paint_{name}_albedo.png"))
    Image.open(base + "NormalGL.jpg").convert("RGB").resize((SIZE, SIZE), Image.LANCZOS).save(os.path.join(out, "paint_normal.png"))
    rough = load(base + "Roughness.jpg", "L")
    save(np.clip(rough * 0.9 + (1 - grime) * 0.3, 0, 1), os.path.join(out, "paint_roughness.png"))
    save(metal, os.path.join(out, "paint_metalness.png"))
    print("wrote", len(LIVERIES), "liveries to", out)


if __name__ == "__main__":
    main()
