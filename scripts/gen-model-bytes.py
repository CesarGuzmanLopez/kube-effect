#!/usr/bin/env python3
"""Generate package/contents/ui/modelBytes.js from the shipped .glb models.

The base64 payload is split into package/contents/ui/modelBytes/chunk_NN.js
modules; modelBytes.js keeps the public API and imports every chunk back.

Every bundled model animates without the session-wide
QML_XHR_ALLOW_FILE_READ=1: the animation channels travel base64-encoded in a
JS module the QML engine loads directly. Only the animation data is kept
(animations -> accessors -> bufferViews -> BIN), a fraction of the .glb; the
visual mesh still comes from the .glb through RuntimeLoader.

Run from the repo root (verify.sh checks it is current, build-release.sh
regenerates it before packaging):

    python3 scripts/gen-model-bytes.py
"""

import base64
import json
import pathlib
import struct
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
UI = ROOT / "package/contents/ui"
OUT = UI / "modelBytes.js"
CHUNKS_DIR = UI / "modelBytes"
SRC = ROOT / "package/contents"

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent / "lib"))
from modelbytes_emit import build_modules, render_facade, write_outputs

# Bundled models that carry clips (paths relative to package/contents/).
# Static props (melatonin, the christmas set, snowman, Santa) stay out:
# they read no bytes. The DATA keys below must match the domain constants
# (EXAMPLE_PATHS, FISH_POOL).
MODELS = [
    "assets/aquarium/manta-ray.glb",
    "assets/aquarium/sea-turtle-vuena.glb",
    "assets/aquarium/clownfish-vuena.glb",
    "assets/aquarium/reef-shark.glb",
    "assets/aquarium/sea-turtle.glb",
    "models/clownfish.glb",
    "assets/aquarium/reef-fish.glb",
    "assets/aquarium/reef-fish-vinish.glb",
    "models/fox.glb",
    "assets/aquarium/seahorse.glb",
]


def read_glb(path):
    """(json, bin) of a binary glTF container."""
    raw = path.read_bytes()
    magic, _version, total = struct.unpack("<III", raw[:12])
    if magic != 0x46546C67:
        raise ValueError(f"{path} is not a GLB")
    offset = 12
    js = None
    binc = None
    while offset < total:
        length, kind = struct.unpack("<II", raw[offset : offset + 8])
        chunk = raw[offset + 8 : offset + 8 + length]
        if kind == 0x4E4F534A:
            js = json.loads(chunk.decode("utf-8"))
        elif kind == 0x004E4942:
            binc = chunk
        offset += 8 + length + ((4 - length % 4) % 4)
    return js, binc


def animation_accessors(js):
    """Accessors used by the clip samplers, plus their old->new index map."""
    used = set()
    for anim in js.get("animations", []):
        for sampler in anim.get("samplers", []):
            used.add(sampler["input"])
            used.add(sampler["output"])
    ordered = sorted(used)
    return ordered, {old: new for new, old in enumerate(ordered)}


def compact_buffers(js, binc, used):
    """Copy only the used buffer views into a fresh, 8-byte aligned BIN."""
    views = []
    remap = {}
    binary = bytearray()
    for index, view in enumerate(js["bufferViews"]):
        if index not in used:
            continue
        binary.extend(b"\x00" * ((8 - len(binary) % 8) % 8))
        copied = dict(view)
        copied["byteOffset"] = len(binary)
        binary.extend(
            binc[
                view.get("byteOffset", 0) : view.get("byteOffset", 0)
                + view["byteLength"]
            ]
        )
        remap[index] = len(views)
        views.append(copied)
    return views, remap, binary


def pack_glb(js, binary):
    """Binary glTF container out of the JSON and the BIN payload."""
    json_bytes = json.dumps(js, separators=(",", ":")).encode("utf-8")
    json_bytes += b" " * ((4 - len(json_bytes) % 4) % 4)
    bin_bytes = bytes(binary) + b"\x00" * ((4 - len(binary) % 4) % 4)
    total = 12 + 8 + len(json_bytes) + 8 + len(bin_bytes)
    return (
        struct.pack("<III", 0x46546C67, 2, total)
        + struct.pack("<II", len(json_bytes), 0x4E4F534A)
        + json_bytes
        + struct.pack("<II", len(bin_bytes), 0x004E4942)
        + bin_bytes
    )


def strip_glb(path):
    """Animation-only GLB: same container, everything but the clips dropped."""
    js, binc = read_glb(path)
    if not js.get("animations") or binc is None:
        return None
    ordered, acc_remap = animation_accessors(js)

    accessors = []
    used_views = set()
    for index in ordered:
        acc = dict(js["accessors"][index])
        if "bufferView" in acc:
            used_views.add(acc["bufferView"])
        accessors.append(acc)

    views, view_remap, binary = compact_buffers(js, binc, used_views)
    for acc in accessors:
        if "bufferView" in acc:
            acc["bufferView"] = view_remap[acc["bufferView"]]
    for anim in js["animations"]:
        for sampler in anim.get("samplers", []):
            sampler["input"] = acc_remap[sampler["input"]]
            sampler["output"] = acc_remap[sampler["output"]]

    # KEEP the node NAMES: every animation channel targets a node index and
    # gltfAnimation.buildChannel maps it onto the loaded RuntimeLoader node by
    # objectName, so a nameless node list leaves every channel null. Everything
    # else is stripped: the mesh comes from the .glb file, not from this blob.
    js["nodes"] = [{"name": node.get("name", "")} for node in js.get("nodes", [])]
    for key in ("meshes", "images", "textures", "samplers", "materials", "skins"):
        js.pop(key, None)
    js["accessors"] = accessors
    js["bufferViews"] = views
    js["buffers"] = [{"byteLength": len(binary)}]
    js["scene"] = 0
    js["scenes"] = [{"nodes": []}]
    return pack_glb(js, binary)


def main():
    entries = []
    raw_total = stripped_total = 0
    for name in MODELS:
        path = SRC / name
        if not path.is_file():
            sys.exit(f"error: falta {path.relative_to(ROOT)}")
        blob = strip_glb(path)
        if blob is None:
            sys.exit(f"error: {name} no lleva animaciones")
        raw_total += path.stat().st_size
        stripped_total += len(blob)
        payload = base64.b64encode(blob).decode("ascii")
        entries.append((name, payload))
    chunk_files, model_parts = build_modules(entries)
    facade = render_facade(model_parts)
    write_outputs(OUT, CHUNKS_DIR, facade, chunk_files)
    print(
        f"{OUT.relative_to(ROOT)}  ({len(MODELS)} modelos, "
        f"{raw_total / 1048576:.2f} MB de glb -> {stripped_total / 1048576:.2f} MB, "
        f"{stripped_total * 4 / 3 / 1048576:.2f} MB en base64)"
    )


if __name__ == "__main__":
    main()
