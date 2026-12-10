"""Locate colour-classified parts of a decoded GLB inside its bounding box.

usage: python -I locate.py model.glb
Prints, per colour class, the area-weighted centroid and extent as fractions of the bbox
(0 = min, 1 = max on each axis).
"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import render4 as R

j, b = R.load(sys.argv[1])
P, UV, I, tex = R.mesh(j, b)
mn, mx = P.min(0), P.max(0)
size = mx - mn
print("bbox size", np.round(size, 3), "normalised", np.round(size / size.max(), 3), "tris", len(I))
tri = P[I]
cen = tri.mean(1)
area = np.linalg.norm(np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]), axis=1) / 2
uvc = UV[I].mean(1)
th, tw = tex.shape[:2]
col = tex[np.clip((uvc[:, 1] % 1) * th, 0, th - 1).astype(int), np.clip((uvc[:, 0] % 1) * tw, 0, tw - 1).astype(int)].astype(float)
r, g, bl = col[:, 0], col[:, 1], col[:, 2]
mxc = col.max(1); mnc = col.min(1); sat = (mxc - mnc) / np.maximum(mxc, 1)
classes = {
    "dark (stub/seat/knob/cap)": (mxc < 95),
    "yellow/gold (cuffs, reel, watch)": (r > 180) & (g > 140) & (bl < 90) & (r - g < 75),
    "skin (tan/orange)": (r > 190) & (g > 95) & (g < 170) & (bl > 40) & (bl < 130) & (r - g >= 60),
    "cork (brown-tan)": (r > 150) & (r <= 215) & (g > 90) & (g < 160) & (bl < 95) & (r - g < 75) & (r - g > 30),
    "blue (spool)": (bl > 140) & (bl > r + 40),
    "white/silver (watch face, rings)": (mnc > 170) & (sat < 0.2),
}
frac = (cen - mn) / size
for name, m in classes.items():
    if m.sum() == 0:
        print("%-34s none" % name); continue
    w = area[m]; f = frac[m]
    c = (f * w[:, None]).sum(0) / w.sum()
    lo = f.min(0); hi = f.max(0)
    print("%-34s area=%5.1f%%  centroid(x,y,z)=(%.2f, %.2f, %.2f)  x[%.2f..%.2f] y[%.2f..%.2f] z[%.2f..%.2f]" % (
        name, 100 * w.sum() / area.sum(), c[0], c[1], c[2], lo[0], hi[0], lo[1], hi[1], lo[2], hi[2]))
# profile along the longest horizontal axis
ax = 0 if size[0] >= size[2] else 2
print("profile along %s (fraction 0=min .. 1=max): share of area per class" % "XZ"[ax // 2])
for k in range(10):
    m = (frac[:, ax] >= k / 10) & (frac[:, ax] < (k + 1) / 10 + (1e-9 if k == 9 else 0))
    tot = area[m].sum()
    parts = ", ".join("%s %2.0f%%" % (n.split(" ")[0], 100 * area[m & c].sum() / max(tot, 1e-12)) for n, c in classes.items())
    ys = frac[m, 1]
    print("  %.1f-%.1f  y[%.2f..%.2f]  %s" % (k / 10, (k + 1) / 10, ys.min() if m.any() else 0, ys.max() if m.any() else 0, parts))
