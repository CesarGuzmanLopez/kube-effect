#!/usr/bin/env python3
"""Generate the falling-snow sprite (own work, CC0).

One 96 px RGBA tile: a six-armed snow crystal with a soft core and a faint
glow, so a billboard quad reads as a flake instead of a white dot. Alpha is
the whole story (the material is unlit and blended); the RGB stays white.
Run from the repo root:

    python3 scripts/gen-snow-flake.py [outdir]
"""

import math
import sys
from pathlib import Path

from PIL import Image, ImageFilter

N = 96
OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else Path("package/contents/backgrounds")
OUT.mkdir(parents=True, exist_ok=True)


def arm_distance(x, y, ang, length):
    """Distance from (x, y) to the segment from the centre along ang."""
    dx, dy = math.cos(ang), math.sin(ang)
    t = x * dx + y * dy
    if t < 0 or t > length:
        return None
    # Perpendicular distance.
    return abs(x * -dy + y * dx)


def flake_pixel(x, y):
    """Alpha 0..1 of one pixel: six arms + branches + core."""
    r = math.hypot(x, y)
    if r > 0.98:
        return 0.0
    a = 0.0
    core = max(0.0, 1.0 - r / 0.24)
    a = max(a, core * core)
    for k in range(6):
        ang = k * math.pi / 3
        d = arm_distance(x, y, ang, 0.90)
        if d is not None:
            # Thick arms on purpose: at 8-12 screen px a fine crystal
            # disappears after the downscale, and the flake must read.
            a = max(a, 1.0 - d / 0.10)
        # Side branches at 1/3 and 2/3 of the arm.
        for frac in (0.36, 0.66):
            bx, by = math.cos(ang) * frac, math.sin(ang) * frac
            for s in (-1, 1):
                bang = ang + s * math.pi / 4
                t = (x - bx) * math.cos(bang) + (y - by) * math.sin(bang)
                if 0 <= t <= 0.24:
                    dd = abs((x - bx) * -math.sin(bang) + (y - by) * math.cos(bang))
                    a = max(a, (1.0 - dd / 0.075) * 0.9)
    # Soft halo so the edge does not cut hard at small screen sizes.
    halo = max(0.0, 1.0 - r / 0.62) * 0.30
    return min(1.0, a + halo)


img = Image.new("RGBA", (N, N))
px = img.load()
for y in range(N):
    for x in range(N):
        fx = (x + 0.5) / (N / 2) - 1.0
        fy = (y + 0.5) / (N / 2) - 1.0
        a = flake_pixel(fx, fy)
        px[x, y] = (255, 255, 255, int(255 * max(0.0, min(1.0, a))))

# One gentle blur keeps the arms smooth after the mip-happy downscale.
img = img.filter(ImageFilter.GaussianBlur(0.6))
img.save(OUT / "snow-flake.png")
alphas = [p[3] for p in img.getdata()]
print(
    "snow-flake.png",
    N,
    "px  max alpha",
    max(alphas),
    " nonzero",
    sum(1 for v in alphas if v > 8),
)
