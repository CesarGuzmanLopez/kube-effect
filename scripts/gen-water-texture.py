#!/usr/bin/env python3
"""Generate the Atlantis water tiles + contact-shadow sprite (own work, CC0).

Two tileable 256px tiles: water-surface.png (soft low-frequency swell) and
water-sparkle.png (fine specular glints), plus shadow-radial.png (dark radial
alpha for fake contact shadows). Tileability is verified: mean abs difference
of opposite edges must stay under the threshold. Run from the repo root:
python3 scripts/gen-water-texture.py [outdir]
"""

import math
import sys
from pathlib import Path

from PIL import Image

N = 256
OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else Path("package/contents/backgrounds")
OUT.mkdir(parents=True, exist_ok=True)


def edge_diff(img):
    px = img.load()
    w, h = img.size
    dx = sum(abs(px[0, y][0] - px[w - 1, y][0]) for y in range(h)) / h
    dy = sum(abs(px[x, 0][0] - px[x, h - 1][0]) for x in range(w)) / w
    return (dx + dy) / 2


def make(kind):
    img = Image.new("RGB", (N, N))
    px = img.load()
    for y in range(N):
        for x in range(N):
            u, v = x / N, y / N
            if kind == "surface":
                # soft low-frequency swell: two crossed periodic trains
                w1 = math.sin(2 * math.pi * (2 * u + v))
                w2 = math.sin(2 * math.pi * (u - 2 * v) + 1.3)
                s = 0.5 + 0.5 * (0.6 * w1 + 0.4 * w2)
                g = 120 + 70 * s
                px[x, y] = (int(g * 0.62), int(g * 0.85), int(g))
            else:
                # fine specular glints: periodic interference ridges
                w1 = math.sin(2 * math.pi * (5 * u + 2 * v))
                w2 = math.sin(2 * math.pi * (3 * u - 5 * v) + 0.7)
                r = abs(w1 * w2)
                g = 90 + 165 * (r**3)
                px[x, y] = (int(g * 0.85), int(g * 0.95), int(g))
    return img


for kind, name in (("surface", "water-surface.png"), ("sparkle", "water-sparkle.png")):
    img = make(kind)
    d = edge_diff(img)
    assert d < 12, f"{name} not tileable: edge diff {d}"
    img.save(OUT / name)
    print(f"{name} edge_diff={d:.2f}")

# contact shadow: radial dark alpha (premultiplied look via RGB=0)
sh = Image.new("RGBA", (128, 128))
ps = sh.load()
for y in range(128):
    for x in range(128):
        dx = (x - 63.5) / 63.5
        dy = (y - 63.5) / 63.5
        r = math.sqrt(dx * dx + dy * dy)
        a = max(0.0, 1.0 - r)
        a = a * a * (3 - 2 * a)
        ps[x, y] = (0, 0, 0, int(255 * a))
sh.save(OUT / "shadow-radial.png")
print("shadow-radial.png ok")
