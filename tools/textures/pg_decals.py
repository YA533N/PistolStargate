# Worn floor paint for the Proving Grounds, drawn procedurally (no outside source).
#   arena_markings.png: a 30 x 30 m sheet: big ring (r 10 m), inner ring (r 2.5 m), eight ticks, start line.
#   hazard_frame.png:   a square frame of yellow/black diagonal stripes for spike-trap areas.
# Usage: python pg_decals.py <out_dir>
import sys, os, numpy as np
from PIL import Image, ImageFilter
out = sys.argv[1]
rng = np.random.default_rng(7)

def wear(h, w, scale, keep):
    """Patchy wear mask: blurred noise at two scales, thresholded softly. 1 = paint kept."""
    n = np.zeros((h, w))
    for s, amp in ((scale, 1.0), (scale // 4, 0.5), (3, 0.35)):
        small = rng.random((max(h // s, 2), max(w // s, 2)))
        n += amp * np.array(Image.fromarray((small * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)) / 255.0
    n /= 1.85
    return np.clip((n - (1 - keep)) * 6 + 0.5, 0, 1)

# ---- arena markings
S = 2048; M = 30.0; px = S / M
y, x = np.mgrid[0:S, 0:S].astype(np.float32)
cx = cy = S / 2
r = np.hypot(x - cx, y - cy) / px
ang = np.arctan2(y - cy, x - cx)
paint = np.zeros((S, S))
line = 0.22
paint = np.maximum(paint, (np.abs(r - 10.0) < line).astype(float))
paint = np.maximum(paint, (np.abs(r - 9.55) < line * 0.5).astype(float))
paint = np.maximum(paint, (np.abs(r - 2.5) < line).astype(float))
for k in range(8):
    a = k * np.pi / 4
    d = np.abs(np.angle(np.exp(1j * (ang - a))))
    paint = np.maximum(paint, ((d * r < line * 0.8) & (r > 10.4) & (r < 12.2)).astype(float))
paint = np.array(Image.fromarray((paint * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2))) / 255.0
alpha = paint * wear(S, S, 160, 0.5) * 0.8
rgb = np.stack([np.full((S, S), 236), np.full((S, S), 230), np.full((S, S), 214)], -1)
Image.fromarray(np.dstack([rgb, alpha * 255]).astype(np.uint8), "RGBA").save(os.path.join(out, "arena_markings.png"))

# ---- hazard frame
H = 512
y, x = np.mgrid[0:H, 0:H].astype(np.float32)
edge = np.minimum.reduce([x, y, H - 1 - x, H - 1 - y]) / H
band = (edge < 0.11).astype(float)
stripe = (((x + y) / (H * 0.07)) % 2) < 1
yellow = np.array([235, 180, 20]); black = np.array([22, 20, 18])
rgb = np.where(stripe[..., None], yellow, black)
alpha = band * wear(H, H, 48, 0.55) * 0.9
Image.fromarray(np.dstack([rgb, alpha * 255]).astype(np.uint8), "RGBA").save(os.path.join(out, "hazard_frame.png"))
print("ok")
