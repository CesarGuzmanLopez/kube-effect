# SPDX-FileCopyrightText: 2026 Cesar Guzman
# SPDX-License-Identifier: GPL-3.0-or-later
"""Generates the directional test wallpaper for kwin-nested-test.sh."""

import sys

from PIL import Image, ImageDraw, ImageFont

out, w, h = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
img = Image.new("RGB", (w, h), (18, 32, 64))
d = ImageDraw.Draw(img)
step = 100
for x in range(0, w, step):
    d.line([(x, 0), (x, h)], fill=(40, 70, 120), width=1)
for y in range(0, h, step):
    d.line([(0, y), (w, y)], fill=(40, 70, 120), width=1)
d.rectangle([0, 0, w // 2, h // 2], fill=(30, 90, 150))
d.polygon([(w // 2, 8), (w // 2 - 40, 90), (w // 2 + 40, 90)], fill=(240, 240, 60))
d.rectangle([8, 8, 60, 60], outline=(240, 80, 80), width=6)
try:
    f = ImageFont.truetype("DejaVuSans-Bold.ttf", max(28, h // 20))
except Exception:  # noqa: BLE001
    f = ImageFont.load_default()
d.text((w // 2 - 150, h - 80), "ARRIBA", fill=(255, 255, 255), font=f)
img.save(out)
