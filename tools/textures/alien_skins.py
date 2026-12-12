# Re-skins the three alien enemies (Scout, Gunner, Brute) in the game's look: gritty, dark, realistic skin lit by
# neon. The Alien Pack's own maps are bright cartoon colours, so:
# - colour: a dark base hue per enemy, keeping the pack's painted pattern as faint tone changes, with real leather
#   pores (ambientCG Leather026, CC0) and blotchy grime on top;
# - the pack's "metallic" map is really a mask of the painted markings (stripes, spirals, the eye): those become
#   bioluminescent markings, glowing in the enemy's neon colour (thin lines fully, big patches only at their rim);
# - normal: the pack's normal map with the leather's pores blended in; roughness: leathery, wet on the markings.
# Usage: python alien_skins.py <Alien_Pack/Textures/Shared> <assets/textures/leather_026> <out dir>
# Writes <kind>_albedo.png, <kind>_normal.png, <kind>_roughness.png, <kind>_emission.png (1024 px) per enemy.
import sys, os
import numpy as np
from PIL import Image
from scipy import ndimage

PACK, LEATHER, OUT = sys.argv[1:4]
SIZE = 1024
# kind: pack model number, dark base skin colour (sRGB 0-1), neon colour of the markings
KINDS = {
    "scout": (2, (0.16, 0.19, 0.15), (0.2, 1.0, 0.85)),    # olive-grey skin, toxic cyan glow
    "gunner": (3, (0.22, 0.09, 0.08), (1.0, 0.45, 0.1)),   # oxblood skin, orange glow round the big eye
    "brute": (4, (0.12, 0.13, 0.19), (1.0, 0.2, 0.75)),    # bruised slate skin, magenta glow
}
rng = np.random.default_rng(7)


def load(path, mode="RGB"):
    return np.asarray(Image.open(path).convert(mode).resize((SIZE, SIZE), Image.LANCZOS), np.float32) / 255.0


def tile(img, times):
    # The leather tiled over the whole UV square (UV islands are small, so pores stay pore-sized).
    reps = int(np.ceil(times))
    big = np.tile(img, (reps, reps, 1) if img.ndim == 3 else (reps, reps))
    return np.asarray(Image.fromarray((big * 255).astype(np.uint8)).resize((SIZE, SIZE), Image.LANCZOS), np.float32) / 255.0


def luminance(rgb):
    return rgb[..., 0] * 0.2126 + rgb[..., 1] * 0.7152 + rgb[..., 2] * 0.0722


def save(name, arr):
    Image.fromarray((np.clip(arr, 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(OUT, name), optimize=True)


leather_col = luminance(tile(load(os.path.join(LEATHER, "Leather026_1K-JPG_Color.jpg")), 3))
leather_col = (leather_col - leather_col.mean()) / (leather_col.std() + 1e-6)          # pores and creases, mean 0
leather_rough = tile(load(os.path.join(LEATHER, "Leather026_1K-JPG_Roughness.jpg"), "L"), 3)
leather_nrm = tile(load(os.path.join(LEATHER, "Leather026_1K-JPG_NormalGL.jpg")), 3) * 2 - 1
os.makedirs(OUT, exist_ok=True)

for kind, (n, base, neon) in KINDS.items():
    albedo_src = load(os.path.join(PACK, f"Alien{n}_Albedo.png"))
    mask = load(os.path.join(PACK, f"Alien{n}_Metallic.png"), "L") > 0.3
    normal_src = load(os.path.join(PACK, f"Alien{n}_Normal.png")) * 2 - 1

    # Grime: soft blotches at two sizes, darkening up to 40%.
    grime = ndimage.gaussian_filter(rng.random((SIZE, SIZE)), 24) + 0.5 * ndimage.gaussian_filter(rng.random((SIZE, SIZE)), 6)
    grime = (grime - grime.min()) / (np.ptp(grime) + 1e-6)
    lum = luminance(albedo_src)
    pattern = (lum - lum.mean()) / (lum.std() + 1e-6)

    tone = 1.0 + 0.12 * pattern + 0.16 * leather_col          # painted pattern as faint tone, leather pores
    tone *= 0.6 + 0.4 * (1.0 - grime ** 1.5)
    albedo = np.asarray(base)[None, None, :] * tone[..., None]
    # Markings under the glow: a darker shade of the neon colour, so they read even where the glow is weak.
    albedo = np.where(mask[..., None], np.asarray(neon)[None, None, :] * (0.32 + 0.06 * leather_col[..., None]), albedo)

    rough = 0.66 + 0.25 * (leather_rough - leather_rough.mean()) + 0.1 * grime
    rough = np.where(mask, 0.32, rough)

    # Normal: pack normal + leather pores (UDN blend), OpenGL convention like the pack and Leather026.
    nrm = normal_src.copy()
    nrm[..., :2] += leather_nrm[..., :2] * 0.55
    nrm /= np.linalg.norm(nrm, axis=-1, keepdims=True) + 1e-6

    # Glow: thin markings fully; patches wider than ~14 px get a bright rim and a faint inside.
    core = ndimage.binary_erosion(mask, iterations=7)
    glow = np.where(mask & ~core, 1.0, 0.0) + np.where(core, 0.22, 0.0)
    glow = ndimage.gaussian_filter(glow, 0.8)
    emission = glow[..., None] * np.asarray(neon)[None, None, :]

    save(f"{kind}_albedo.png", albedo)
    save(f"{kind}_normal.png", nrm * 0.5 + 0.5)
    save(f"{kind}_roughness.png", rough)
    save(f"{kind}_emission.png", emission)
    print(kind, "markings %.1f%% of the texture, glowing core %.1f%%" % (mask.mean() * 100, core.mean() * 100))
