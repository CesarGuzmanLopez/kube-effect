#!/usr/bin/env python3
"""Measure each fish .glb local bounds + eye/head node centroids to infer the
forward axis (offline calibration data for FISH_POOL yawAxis)."""

import json, struct, sys
from pathlib import Path

ROOT = Path(
    "/home/cesar/Documents/Proyectos/widgets/kube-effect/package/contents/examples"
)


def parse(p):
    b = p.read_bytes()
    ln = struct.unpack("<I", b[12:16])[0]
    return json.loads(b[20 : 20 + ln])


def bounds(j):
    lo = [1e9] * 3
    hi = [-1e9] * 3
    for m in j.get("meshes", []):
        for pr in m.get("primitives", []):
            acc = j["accessors"][pr["attributes"]["POSITION"]]
            mn = acc.get("min")
            mx = acc.get("max")
            if mn and mx:
                for i in range(3):
                    lo[i] = min(lo[i], mn[i])
                    hi[i] = max(hi[i], mx[i])
    return lo, hi


for name in sorted(ROOT.glob("*.glb")):
    j = parse(name)
    lo, hi = bounds(j)
    ext = [hi[i] - lo[i] for i in range(3)]
    # head hint: node names containing eye/head/snout
    heads = []
    for n in j.get("nodes", []):
        nm = (n.get("name") or "").lower()
        if (
            any(k in nm for k in ("eye", "head", "snout", "mouth"))
            and "translation" in n
        ):
            heads.append((nm, n["translation"]))
    print(
        f"{name.name:24s} ext=({ext[0]:.3f},{ext[1]:.3f},{ext[2]:.3f}) heads={heads[:2]}"
    )
