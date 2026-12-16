"""Draws a frame that sim wrote. usage: render.py <pieces.txt> <atlas.png> <frame or "last"> <out.png> [width]"""
import sys
import numpy as np
from PIL import Image

rows = [l.split() for l in open(sys.argv[1])]
frame = rows[-1][0] if sys.argv[3] == "last" else sys.argv[3]
W = int(sys.argv[5]) if len(sys.argv) > 5 else 1920
H = W * 9 // 16
atlas = Image.open(sys.argv[2]).convert("RGBA")
pre = np.asarray(atlas, dtype=np.float32) / 255
canvas = np.zeros((H, W, 3), np.float32)
canvas[:] = (0.25, 0.33, 0.36)
n = 0
for r in rows:
    if r[0] != frame:
        continue
    n += 1
    x, y, w, h, turn = map(float, r[1:6])
    c = int(r[6])
    u1, v1, u2, v2 = map(float, r[7:11])
    rgb = np.array([c & 255, c >> 8 & 255, c >> 16 & 255], np.float32) / 255
    a = (c >> 24) / 255
    # centre, size in pixels; turned about the centre
    cx, cy, pw, ph = x * W, y * H, w * W, h * H
    co, si = np.cos(turn), np.sin(turn)
    ex, ey = (abs(pw * co) + abs(ph * si)) / 2, (abs(pw * si) + abs(ph * co)) / 2
    x0, x1 = max(0, int(np.floor(cx - ex))), min(W, int(np.ceil(cx + ex)))
    y0, y1 = max(0, int(np.floor(cy - ey))), min(H, int(np.ceil(cy + ey)))
    if x0 >= x1 or y0 >= y1:
        continue
    gy, gx = np.mgrid[y0:y1, x0:x1].astype(np.float32) + 0.5
    dx, dy = gx - cx, gy - cy
    s, t = (dx * co + dy * si) / pw + 0.5, (-dx * si + dy * co) / ph + 0.5
    inside = (s >= 0) & (s <= 1) & (t >= 0) & (t <= 1)
    tx = np.clip((u1 + (u2 - u1) * s) * atlas.width - 0.5, 0, atlas.width - 1.001)
    ty = np.clip((v1 + (v2 - v1) * t) * atlas.height - 0.5, 0, atlas.height - 1.001)
    ix, iy = tx.astype(int), ty.astype(int)
    fx, fy = (tx - ix)[..., None], (ty - iy)[..., None]
    q = (pre[iy, ix] * (1 - fx) + pre[iy, ix + 1] * fx) * (1 - fy) + (pre[iy + 1, ix] * (1 - fx) + pre[iy + 1, ix + 1] * fx) * fy
    alpha = (q[..., 3] * a * inside)[..., None]
    part = canvas[y0:y1, x0:x1]
    part[:] = part * (1 - alpha) + q[..., :3] * rgb * alpha
Image.fromarray((canvas * 255).clip(0, 255).astype(np.uint8)).save(sys.argv[4])
print("frame", frame, n, "pieces")
