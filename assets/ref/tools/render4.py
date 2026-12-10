"""Textured orthographic renders of a decoded GLB from the four horizontal directions.

usage: python -I render4.py out.png model.glb [model2.glb ...]
Each row: panels "seen from +X", "seen from -X", "seen from +Z", "seen from -Z".
Also prints bounding-box size normalised to longest = 1.0.
"""
import sys, struct, json, io, os
import numpy as np
from PIL import Image, ImageDraw

S = 280  # panel size


def load(path):
    d = open(path, "rb").read()
    clen = struct.unpack("<I", d[12:16])[0]
    j = json.loads(d[20:20 + clen])
    b = d[20 + clen + 8:]
    return j, b


def acc(j, b, i, n, dt):
    a = j["accessors"][i]
    bv = j["bufferViews"][a["bufferView"]]
    off = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
    item = np.dtype(dt).itemsize * n
    stride = bv.get("byteStride", item)
    if stride == item:
        return np.frombuffer(b, dtype=dt, count=a["count"] * n, offset=off).reshape(-1, n).astype(np.float64 if dt == "<f4" else np.int64)
    raw = np.frombuffer(b, dtype=np.uint8, count=(a["count"] - 1) * stride + item, offset=off)
    out = np.zeros((a["count"], n), dtype=np.float64 if dt == "<f4" else np.int64)
    for k in range(a["count"]):
        out[k] = np.frombuffer(raw[k * stride:k * stride + item].tobytes(), dtype=dt)
    return out


def mesh(j, b):
    P, UV, I = [], [], []
    base = 0
    for m in j["meshes"]:
        for p in m["primitives"]:
            pos = acc(j, b, p["attributes"]["POSITION"], 3, "<f4")
            uv = acc(j, b, p["attributes"]["TEXCOORD_0"], 2, "<f4")
            ia = j["accessors"][p["indices"]]
            idx = acc(j, b, p["indices"], 1, "<u2" if ia["componentType"] == 5123 else "<u4").reshape(-1, 3)
            P.append(pos); UV.append(uv); I.append(idx + base); base += len(pos)
    img = j["images"][0]
    bv = j["bufferViews"][img["bufferView"]]
    tex = np.asarray(Image.open(io.BytesIO(b[bv.get("byteOffset", 0):bv.get("byteOffset", 0) + bv["byteLength"]])).convert("RGB"))
    return np.vstack(P), np.vstack(UV), np.vstack(I), tex


def render(P, UV, I, tex, view):
    mn, mx = P.min(0), P.max(0)
    c = (mn + mx) / 2
    s = (S - 30) / (mx - mn).max()
    if view == "+X":   h, depth = -(P[:, 2] - c[2]), P[:, 0]
    elif view == "-X": h, depth = (P[:, 2] - c[2]), -P[:, 0]
    elif view == "+Z": h, depth = (P[:, 0] - c[0]), P[:, 2]
    elif view == "-Z": h, depth = -(P[:, 0] - c[0]), -P[:, 2]
    else:              h, depth = (P[:, 0] - c[0]), P[:, 1]   # top view: +X right, +Z down
    sx = S / 2 + h * s
    if view == "+Y":
        sy = S / 2 + (P[:, 2] - c[2]) * s
    else:
        sy = S / 2 - (P[:, 1] - c[1]) * s
    col = np.full((S, S, 3), 255, np.uint8)
    zb = np.full((S, S), -1e9)
    th, tw = tex.shape[:2]
    for t in I:
        x = sx[t]; y = sy[t]
        x0 = max(int(np.floor(x.min())), 0); x1 = min(int(np.ceil(x.max())), S - 1)
        y0 = max(int(np.floor(y.min())), 0); y1 = min(int(np.ceil(y.max())), S - 1)
        if x1 < x0 or y1 < y0:
            continue
        den = (y[1] - y[2]) * (x[0] - x[2]) + (x[2] - x[1]) * (y[0] - y[2])
        if abs(den) < 1e-12:
            continue
        gx, gy = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
        w0 = ((y[1] - y[2]) * (gx - x[2]) + (x[2] - x[1]) * (gy - y[2])) / den
        w1 = ((y[2] - y[0]) * (gx - x[2]) + (x[0] - x[2]) * (gy - y[2])) / den
        w2 = 1 - w0 - w1
        m = (w0 >= -1e-6) & (w1 >= -1e-6) & (w2 >= -1e-6)
        if not m.any():
            continue
        z = w0 * depth[t[0]] + w1 * depth[t[1]] + w2 * depth[t[2]]
        sub = zb[y0:y1 + 1, x0:x1 + 1]
        m &= z > sub
        if not m.any():
            continue
        u = w0 * UV[t[0], 0] + w1 * UV[t[1], 0] + w2 * UV[t[2], 0]
        v = w0 * UV[t[0], 1] + w1 * UV[t[1], 1] + w2 * UV[t[2], 1]
        px = np.clip((u % 1.0) * tw, 0, tw - 1).astype(int)
        py = np.clip((v % 1.0) * th, 0, th - 1).astype(int)
        sub[m] = z[m]
        col[y0:y1 + 1, x0:x1 + 1][m] = tex[py[m], px[m]]
    return Image.fromarray(col)


def main():
    out = sys.argv[1]
    files = sys.argv[2:]
    views = ["+X", "-X", "+Z", "-Z", "+Y"]
    sheet = Image.new("RGB", (S * 5, S * len(files)), "white")
    dr = ImageDraw.Draw(sheet)
    for r, f in enumerate(files):
        j, b = load(f)
        P, UV, I, tex = mesh(j, b)
        size = P.max(0) - P.min(0)
        n = size / size.max()
        print("%-26s tris=%6d bbox x,y,z = %.3f, %.3f, %.3f (normalised %.3f, %.3f, %.3f)" % (os.path.basename(f), len(I), size[0], size[1], size[2], n[0], n[1], n[2]))
        for k, v in enumerate(views):
            sheet.paste(render(P, UV, I, tex, v), (k * S, r * S))
            dr.rectangle([k * S, r * S, k * S + S - 1, r * S + S - 1], outline="black")
            dr.text((k * S + 6, r * S + 4), "%s  %s" % (os.path.basename(f)[:-4], ("TOP (+X right, +Z down)" if v == "+Y" else "seen from " + v)), fill="black")
    sheet.save(out)


if __name__ == "__main__":
    main()
