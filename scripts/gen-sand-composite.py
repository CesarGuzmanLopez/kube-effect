#!/usr/bin/env python3
"""Compose the Atlantis substrate tile offline (CC0 base + own edits).

Base: aerial_beach_02_1k.jpg (Poly Haven, CC0, Dimitrios Savva) fetched by the
coordinator into /tmp/opencode/water-assets/. Adds lighter dry patches and
fine grain, keeps tileability (periodic overlays only). One texture, one
material: no runtime height blending. Run from the repo root:
python3 scripts/gen-sand-composite.py [base.jpg] [out.jpg]
"""

import math
import random
import sys
from pathlib import Path

from PIL import Image, ImageEnhance

BASE = (
    Path(sys.argv[1])
    if len(sys.argv) > 1
    else Path("/tmp/opencode/water-assets/aerial_beach_02_1k.jpg")
)
OUT = (
    Path(sys.argv[2])
    if len(sys.argv) > 2
    else Path("package/contents/backgrounds/sand-composite.jpg")
)

img = Image.open(BASE).convert("RGB")
img = img.resize((512, 512))
img = ImageEnhance.Color(img).enhance(0.85)
px = img.load()
rng = random.Random(11)
# periodic dry patches (tileable) + grain
for y in range(512):
    for x in range(512):
        u, v = x / 512, y / 512
        patch = 0.5 + 0.5 * math.sin(
            2 * math.pi * (u + 0.35 * math.sin(2 * math.pi * v))
        )
        patch *= 0.5 + 0.5 * math.sin(
            2 * math.pi * (2 * v + 0.3 * math.sin(2 * math.pi * u))
        )
        dry = max(0.0, patch - 0.55) * 0.55
        grain = rng.uniform(-0.03, 0.03)
        r, g, b = px[x, y]
        f = 1.0 + dry + grain
        px[x, y] = (min(255, int(r * f)), min(255, int(g * f)), min(255, int(b * f)))
# tileability: blend opposite edges softly
w, h = img.size
for i in range(8):
    t = (8 - i) / 8 * 0.5
    for y in range(h):
        a = px[i, y]
        b = px[w - 1 - i, y]
        m = tuple(int(a[c] * (1 - t) + b[c] * t) for c in range(3))
        px[i, y] = m
        px[w - 1 - i, y] = m
    for x in range(w):
        a = px[x, i]
        b = px[x, h - 1 - i]
        m = tuple(int(a[c] * (1 - t) + b[c] * t) for c in range(3))
        px[x, i] = m
        px[x, h - 1 - i] = m
OUT.parent.mkdir(parents=True, exist_ok=True)
img.save(OUT, quality=88)
print("substrate ->", OUT)
