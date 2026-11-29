#!/usr/bin/env python3
"""Offscreen gate for the window layers (ADR-028, model H as amended
2026-11-27: the stack travels OUTWARDS, +z along the face normal).

Instantiates the REAL Cube.qml against the shared stub org.kde.kwin module
(qml_check_harness.STUB_MODULE — one copy, the same VirtualDesktopModel/
WindowFilterModel the wiring gate uses) inside an offscreen QML engine —
and through Cube the live CubeFace node, the WindowLayers quads and plate,
the WindowFilterModel rows and the face grab (DesktopView thumbnails).
Nothing is rendered: the object tree is dumped as JSON and validated by
the pure oracle in layers_contract.py against an independent
re-derivation of the amended ADR-028 formulas. The scenario families cover
the ADR-028 "Puertas" (amended):

  off      flag false, 3 faces  -> (c) zero quads everywhere, every grab
                                 keeps its internalId, plate hidden:
                                 pixel parity with the cube of before.
  fits     gap 20, lod 0        -> (a) z strictly INCREASING with rank and
                                 positive, the WHOLE stack floating (bottom
                                 one fitted step off the plane, top window
                                 outermost), no coplanar pair, and the
                                 fitting gap is NEVER stretched to fill
                                 the cap (b).
  overflow gap 600 (raw)        -> (b) fitted step repartido over the
                                 maxRank + 1 steps of the stack: the
                                 outermost quad lands EXACTLY on cap
                                 (150) + epsilon (a single window with a
                                 gap that does not fit: alone at cap +
                                 epsilon; the bottom rises to cap/3 +
                                 epsilon).
  gap0     gap 0                -> (e) every layer shares z = +epsilon.
  lod      5 faces, lod 1       -> (c) faces at index distance 2 from the
                                 current desktop instantiate NO quads and
                                 the grab keeps every id there.
  sheet    2 faces (flat sheet) -> the FIXED cap applies to the sheet too
                                 (amendment rule: no per-shape budget left;
                                 the old sheet branch died with the inward
                                 stack) — same exact-landing check as the
                                 polygon overflow scenario.
  plate0   plate 0              -> the plate hides, its z still exactly
                                 -2: the veil plane just behind the face
                                 (clause (f): it must stay behind EVERY
                                 quad so the holes never show the interior).
  clamp    gap -50, lod 13,     -> the resolvedors: gap clamps to 0 (all
           plate 3.0               layers at +epsilon), lod to 8 (all
                                   faces active), plate to 1 (visible).
  turning  rotating, key 0.7    -> (g) the pile fades to 0.7 == what the
                                   face machinery answers for the same
                                   key (parity by construction): quads
                                   Blend with material opacity 0.7, plate
                                   0.25 x 0.7.
  solidturn key 1.0 rotating    -> (g) solid windows WHILE turning: the
                                   Mask (cutoff pinned 0.5) and depth
                                   order stay on — the outermost rank
                                   wins every overlap by geometry.
  rotclamp raw -5 rotating      -> resolver 0 + the shared 0.1 fade floor
                                   of Constants.faceOpacity.
  rotunset raw unset rotating   -> the SCHEMA DEFAULT 0.7 answers (never
                                   the range floor, ADR-022).
  offrot   flag OFF with the    -> (g1) the key is inert at ANY value:
           key 0.2, faces 0.5     zero quads, zero layeredIds, grabs
  offrot1  (and the same with   intact, and the live FACE materials
  offrot07  1.0 and 0.7)        follow ONLY faceOpacity — with layers
                                   off the windows are pixels of the
                                   grab and share the desktop's
                                   transparency.

  # Calibration FINAL form (field 2026-11-28, build bd36263): the RUNTIME
  # NEVER grabs — grabToImage on a Texture.sourceItem never completes (bb
  # pending forever) AND disturbs the shared texture (quads jumped while
  # turning). The runtime rect comes from visibleSubRect, the algebra of the
  # real v6.8.3 paintedRect (the painted body lands (row − frame)/2 per
  # side; the split cancels, the sum is QML-visible). The bboxProbe seam
  # stays gate-only (states measured/pending/failed/full). HARD RULE, now a
  # named regression: the LADDER (z by rank) applies in EVERY bbox state —
  # pending/failed render FLAT but with strict rank separation (the field
  # bug coupled the order to the calibration and killed the feature:
  # slab_contract rejects 'pending/failed collapses the ladder'). Clause (o)
  # additionally pins measureCalls == 0 in the stubBboxOff scenario (a grab
  # on the runtime path is THE rejected regression).
  thick    gap 40, request    -> (h) eff = min(300, 40/2) = 20: the layer is
           300                    ONE closed box (source "", geometry,
                                  z-scale eff/100, FRONT pinned on the
                                  ladder — z = ladder - eff/2), sized to the
                                  MEASURED body rect (sx*100 == bbox.w: the
                                  stub paints the body inset 20/10/40/35
                                  inside the 320x200 row, so the box must
                                  read 260x155 — the rim follows the
                                  measurement, not any rect name, A2).
  thickdefault  raw UNSET      -> the fresh-kwinrc path: the schema default
                                  24 survives the whole chain (a typed
                                  property coercing undefined to 0 silently
                                  flattened the reverted attempt); fitted 50
                                  (gap 120, 3 rows) -> eff 24.
  thickfit   request 10        -> the request survives when it already fits
                                  (< half the step): eff 10.
  thickzero  request 0         -> the FLAT path is pixel parity: source
                                  "#Rectangle", no geometry, z-scale 1,
                                  NoCulling, z exactly on the ladder, and the
                                  SlabMesh Loader stays INACTIVE.
  thickcolour edge "#ff0000"   -> the sides baseColor read live == resolved.
  thickgarbage edge garbage    -> the resolver falls back to #141719.
  noframe    stub WITHOUT the  -> frameSource reads "grab" (the provenance
             frameGeometry name  the overlay prints is live-true) and the
                                  geometry is IDENTICAL (window.h:143-164:
                                  x/y/w/h ARE the frame — the box never
                                  branches on the name).
  maximized  stubNoShadow      -> A6: frame == grab == visible (margins 0):
                                  the measurement comes back FULL, the crop
                                  stays identity and box == row == twin size.
  bboxpending seam never       -> every layer renders FLAT (pending state,
           answers               boxLiveCount 0): an un-calibrated scene
                                  shows no canto at all, never a detached one.
  bboxfail   seam returns null -> the documented FLAT fallback with the
                                  bboxFailed flag (the only legal failure,
                                  printed as a NOTE — never a silent OK).
  camerayaw  live camera yaw    -> the rim's SIDE FADE: a face turned away
           120/60                collapses its box DEPTH (no bare bar left
                                  floating over the neighbours) while the
                                  front stays pinned on the ladder.
  marker     WindowLayerMarker   -> clause (p): one red dot per row, at the
             on                   row centre the slab uses, ladder+1, 24 px,
                                  unlit opaque #ff2222 (the diagnostic that
                                  decides by eye whether a rim is offset in
                                  geometry or only in perspective).
  shadowcrop WindowLayerShadow    -> clause (q): the crop AND the box shrink
             30                    by the band the capture carries inside
                                  the item (box 200x95 of a 320x200 row).
  shadow-    key -50 (hand-edited) -> the resolver lands on 0: no crop at
  garbage                          all, box back at the formula rect.
  markeroff  key on, flag OFF     -> zero marker nodes (the key is inert
                                  without layers).

NEVER-RELAX (the class of bug that made the reverted gate green while the
box never existed): with the flag on and a resolved thickness above 0 the
SlabMesh Loader must report Ready; an Error FAILS unless its own message
is the real "QtQuick3D.Helpers ... not installed" (visible NOTE, flat
degradation allowed — the ONLY relaxation, never a silent OK). With the
mesh ready, clause (j) pins materials/subsets live: THREE materials in the
front/back/sides subset order, materials[1] IS materials[0] (one capture,
the mirrored back — never a dark panel, A4), front NoLighting + BackFace
culling (NoCulling leaked the black interior, measured bezel), sides
Fragment-lit 0.7/0.0 with the resolved colour and the front's alphaMode.
Clause (i) is the CALIBRATION PIVOT (the nested retest of 2026-11-28
disproved the "cero-crop" derivation — the fourth failed mental model of
the thumbnail class): the empirical grab failed IN FIELD (grabToImage on a
Texture.sourceItem never completes), so the RUNTIME DERIVES the visible
body from the row vs frameGeometry rects (v6.8.3 paintedRect algebra) and
crop/box FOLLOW that one formula. Offscreen the bboxProbe seam exercises
the measured/pending/failed states deterministically: injected bbox ==
stub contentRect by construction, crop == bbox (V flipped bottom-left),
box rect == bbox, twin body == bbox. States:
pending renders FLAT (never a box with a detached canto); FULL (noShadow
knob = frameless/maximized) is identity crop + box == item (A6); failed
renders FLAT flagged, legal ONLY in the bboxfail scenario. Cost clause (o)
caps the measurement at MAX_MEASURES_PER_LAYER per layer (one grab per
SIZE change, debounced — never per frame). Clause (k) compares the live box
against the
face grab's OWN thumbnail item (the flat twin), and the harness mirrors
the ScreenView headlight gate (Repeater3D model 1/0): flag off = ZERO
light nodes (A5); check-layers.py additionally greps the real files for
the gate expression and the Helpers isolation (only SlabMesh/arc/cap
may import QtQuick3D.Helpers — the effect stays pure QML, nothing
compiles, ever).

For EVERY active face the oracle additionally pins the (d) hole contract
(each layeredIds entry has wId == "" in ITS OWN face grab — the hole
stays, the outward quad floats in front of it — the minimized/dock/
desktopWindow rows keep their id flat), the rank map size (dropped rows
never count), the window-centre positions of the quads, pickable + desktop
re-exposure and the plate position.

--selftest validates the ORACLE (layers_contract.selftest +
slab_contract.selftest): coplanar
layers, over-cap depths, holes without quads, unreleased grabs, LOD-active
faces instantiating, a plate in front of the bottom layer or off the veil
plane, stretched fitted steps, per-layer clamps short of the cap and
off-+epsilon gap-0 planes, plus the slab family (a texture crop, a
grab-sized rim, a box z-scale ignoring the clip, a centre pinned instead
of the front, a back that left the front's material, an unlit rim, an
edge colour off the resolver, thickness beyond half the step, a light
with the flag off, a Loader Error without the missing-module note, a
twin/quad mismatch) must all be REJECTED; the fitting, exact-fit,
zero-gap, boxed, unset-thickness and flat (thickness 0) good dumps must
pass.

Skipped (exit 0) when PySide6 is missing (the shared skip contract).
"""

import json
import os
import re
import sys
import tempfile
import time
from pathlib import Path

try:
  from PySide6.QtCore import QUrl, qInstallMessageHandler
  from PySide6.QtGui import QGuiApplication
  from PySide6.QtQml import QQmlComponent, QQmlEngine
except ImportError:  # pragma: no cover - optional dependency
  print("check-layers: skipped (PySide6 is not installed)")
  sys.exit(0)

from layers_contract import selftest, validate
from qml_check_harness import (
  QML_ERROR_SIGNATURES,
  ROOT,
  dispatch,
  selftest_verdict,
  write_stub_module,
)

messages: list[str] = []


def collect_errors(_mode, _context, message):
  if any(signature in message for signature in QML_ERROR_SIGNATURES):
    messages.append(message)


# (name, desktops, layering, raw gap, raw lod, raw plate, current number).
# The knobs travel to QML UNRESOLVED (context properties); Cube clamps
# them through layerGeometry.js and the oracle mirrors the clamps.
_SCENARIOS = [
  (
    "off",
    {
      "desktops": 3,
      "layering": False,
      "gap": 120,
      "lod": 1,
      "plate": 0.25,
      "current": 1,
    },
  ),
  (
    "fits",
    {"desktops": 3, "layering": True, "gap": 20, "lod": 0, "plate": 0.25, "current": 1},
  ),
  (
    "overflow",
    {
      "desktops": 3,
      "layering": True,
      "gap": 600,
      "lod": 0,
      "plate": 0.25,
      "current": 1,
    },
  ),
  (
    "gap0",
    {"desktops": 3, "layering": True, "gap": 0, "lod": 0, "plate": 0.25, "current": 1},
  ),
  (
    "lod",
    {
      "desktops": 5,
      "layering": True,
      "gap": 120,
      "lod": 1,
      "plate": 0.25,
      "current": 1,
    },
  ),
  (
    "sheet",
    {
      "desktops": 2,
      "layering": True,
      "gap": 600,
      "lod": 0,
      "plate": 0.25,
      "current": 1,
    },
  ),
  (
    "plate0",
    {"desktops": 3, "layering": True, "gap": 120, "lod": 0, "plate": 0.0, "current": 1},
  ),
  (
    "clamp",
    {
      "desktops": 3,
      "layering": True,
      "gap": -50,
      "lod": 13,
      "plate": 3.0,
      "current": 1,
    },
  ),
  # --- material contract + the fade key (ADR-028 order amendment) ---
  # rotating with the default key: the pile fades to 0.7 (== what the face
  # answers for FaceRotationOpacity 0.7) and the quads drop to Blend.
  (
    "turning",
    {
      "desktops": 3,
      "layering": True,
      "gap": 20,
      "lod": 0,
      "plate": 0.25,
      "current": 1,
      "rotation": 0.7,
      "rotating": True,
    },
  ),
  # key 1.0 while turning: solid windows, the depth-ordered Mask stays on.
  (
    "solidturn",
    {
      "desktops": 3,
      "layering": True,
      "gap": 20,
      "lod": 0,
      "plate": 0.25,
      "current": 1,
      "rotation": 1.0,
      "rotating": True,
    },
  ),
  # raw -5 while turning: resolver clamps to 0, then the shared face fade
  # floor lifts the value to 0.1 (the same rule the faces obey).
  (
    "rotclamp",
    {
      "desktops": 3,
      "layering": True,
      "gap": 20,
      "lod": 0,
      "plate": 0.25,
      "current": 1,
      "rotation": -5,
      "rotating": True,
    },
  ),
  # key never saved while turning: the SCHEMA DEFAULT 0.7 answers (never
  # the range floor, the ADR-022 rule).
  (
    "rotunset",
    {
      "desktops": 3,
      "layering": True,
      "gap": 20,
      "lod": 0,
      "plate": 0.25,
      "current": 1,
      "rotation": None,
      "rotating": True,
    },
  ),
  # (g1) flag OFF with the key mid-fade AND the faces half transparent:
  # zero quads everywhere, grabs intact, the face materials follow ONLY
  # faceOpacity — the rotation key is provably inert without layers.
  (
    "offrot",
    {
      "desktops": 3,
      "layering": False,
      "gap": 120,
      "lod": 0,
      "plate": 0.25,
      "current": 1,
      "rotation": 0.2,
      "rotating": True,
      "faceOp": 0.5,
    },
  ),
  # (g1) again at the other two test values of the key (1.0 and the
  # default): identical expectations, still inert with the flag off.
  (
    "offrot1",
    {
      "desktops": 3,
      "layering": False,
      "gap": 120,
      "lod": 0,
      "plate": 0.25,
      "current": 1,
      "rotation": 1.0,
      "rotating": True,
      "faceOp": 0.5,
    },
  ),
  (
    "offrot07",
    {
      "desktops": 3,
      "layering": False,
      "gap": 120,
      "lod": 0,
      "plate": 0.25,
      "current": 1,
      "rotation": 0.7,
      "rotating": True,
      "faceOp": 0.5,
    },
  ),
  # --- slab families (ADR-028 amendment 2026-11-28, rebuilt from zero) ---
  # Request 300 against a step of 40: eff clips to 20, box with the front on
  # the ladder (z = ladder - 10), sized to the FRAME rect (A2).
  (
    "thick",
    {
      "desktops": 3,
      "layering": True,
      "gap": 40,
      "lod": 0,
      "plate": 0.25,
      "current": 1,
      "thickness": 300,
    },
  ),
  # raw UNSET (no context property at all): the schema default 0 must
  # survive ScreenView->Cube->WindowLayers (the coercion bug flattened the
  # reverted slab); fitted 50 (gap 120, three rows) keeps eff 24.
  (
    "thickdefault",
    {
      "desktops": 3,
      "layering": True,
      "gap": 120,
      "lod": 0,
      "plate": 0.25,
      "current": 1,
    },
  ),
  # a request under half the step survives verbatim (eff 10).
  (
    "thickfit",
    {
      "desktops": 3,
      "layering": True,
      "gap": 40,
      "lod": 0,
      "plate": 0.25,
      "current": 1,
      "thickness": 10,
    },
  ),
  # 0 = the flat quad model exactly (parity contract).
  (
    "thickzero",
    {
      "desktops": 3,
      "layering": True,
      "gap": 40,
      "lod": 0,
      "plate": 0.25,
      "current": 1,
      "thickness": 0,
    },
  ),
  # custom edge colour, read live off the sides material.
  (
    "thickcolour",
    {
      "desktops": 3,
      "layering": True,
      "gap": 40,
      "lod": 0,
      "plate": 0.25,
      "current": 1,
      "thickness": 24,
      "edgeColor": "#ff0000",
    },
  ),
  # a hand-edited garbage colour falls back to the schema default.
  (
    "thickgarbage",
    {
      "desktops": 3,
      "layering": True,
      "gap": 40,
      "lod": 0,
      "plate": 0.25,
      "current": 1,
      "thickness": 24,
      "edgeColor": "not-a-colour",
    },
  ),
  # the frameGeometry name absent (older wrapper): provenance "grab", the
  # geometry unchanged (x/y/w/h ARE the frame — window.h).
  (
    "noframe",
    {
      "desktops": 3,
      "layering": True,
      "gap": 40,
      "lod": 0,
      "plate": 0.25,
      "current": 1,
      "thickness": 24,
      "noFrameGeometry": True,
    },
  ),
  # A6: frameless/maximized — margins 0, frame == grab == visible: the
  # measurement comes back FULL, the crop stays identity and the box IS the
  # item rect.
  (
    "maximized",
    {
      "desktops": 3,
      "layering": True,
      "gap": 40,
      "lod": 0,
      "plate": 0.25,
      "current": 1,
      "thickness": 24,
      "noShadow": True,
    },
  ),
  # The RUNTIME path (field 2026-11-28: the seam exists for the gate ONLY;
  # KWin runs the formula): crop/box from row vs frameGeometry, ZERO
  # measurement calls, the canto exists from the first frame.
  (
    "formula",
    {
      "desktops": 3,
      "layering": True,
      "gap": 40,
      "lod": 0,
      "plate": 0.25,
      "current": 1,
      "thickness": 24,
      "bboxOff": True,
    },
  ),
  # Runtime formula + frameless (stubNoShadow): extra 0 -> identity crop,
  # box == item (A6), still zero grabs.
  (
    "formulaframeless",
    {
      "desktops": 3,
      "layering": True,
      "gap": 40,
      "lod": 0,
      "plate": 0.25,
      "current": 1,
      "thickness": 24,
      "bboxOff": True,
      "noShadow": True,
    },
  ),
  # Plate key NEVER saved: the schema default (0 since the 2026-11-28
  # opt-in pivot) answers -> the veil exists but is invisible; raising it
  # is the user's choice (the plate0 family mirrors the explicit values).
  (
    "plateunset",
    {
      "desktops": 3,
      "layering": True,
      "gap": 120,
      "lod": 0,
      "current": 1,
    },
  ),
  # The calibration never resolves: every layer renders FLAT (pending state,
  # boxLiveCount 0) — never a box with an unmeasured (detached) canto.
  (
    "bboxpending",
    {
      "desktops": 3,
      "layering": True,
      "gap": 40,
      "lod": 0,
      "plate": 0.25,
      "current": 1,
      "thickness": 24,
      "bboxPending": True,
    },
  ),
  # The calibration FAILS: the documented flat fallback with a visible flag
  # (never a silent OK outside this scenario).
  (
    "bboxfail",
    {
      "desktops": 3,
      "layering": True,
      "gap": 40,
      "lod": 0,
      "plate": 0.25,
      "current": 1,
      "thickness": 24,
      "bboxFail": True,
    },
  ),
  # The rim's SIDE FADE (field 2026-11-28: a box on a face turned away left
  # its dark side floating alone over the neighbouring faces). Camera yaw
  # 120 = face 1 front: full depth there (cos 1), faces 0/2 at cos -0.5
  # collapse to depth 0 with the FRONT still on the ladder; the oracle
  # recomputes layerGeometry.facingFade independently.
  (
    "camerayaw120",
    {
      "desktops": 3,
      "layering": True,
      "gap": 40,
      "lod": 0,
      "plate": 0.25,
      "current": 1,
      "thickness": 24,
      "cameraYaw": 120,
    },
  ),
  # An oblique camera (yaw 60): every face sits at cos 0.5 or -1, so one
  # partial fade (0.63) and one full collapse are exercised in one dump.
  (
    "camerayaw60",
    {
      "desktops": 3,
      "layering": True,
      "gap": 40,
      "lod": 0,
      "plate": 0.25,
      "current": 1,
      "thickness": 24,
      "cameraYaw": 60,
    },
  ),
  # WindowLayerShadow 30 px: the crop AND the box shrink by the band the
  # capture carries inside the item (field proof 2026-11-28: the rim sits
  # outside the visible body on all four axes). Clause (q) mirrors the
  # arithmetic: sub-rect = visibleSubRect inset by 30 per side.
  (
    "shadowcrop",
    {
      "desktops": 3,
      "layering": True,
      "gap": 40,
      "lod": 0,
      "plate": 0.25,
      "current": 1,
      "thickness": 24,
      "bboxOff": True,
      "shadow": 30,
    },
  ),
  # Percent mode at 50: the layer renders at HALF the calibration rect about
  # its centre (rim corners halfway between centre and row corners); crop and
  # box move together, the X keeps the full row rect.
  (
    "rimhalf",
    {
      "desktops": 3,
      "layering": True,
      "gap": 40,
      "lod": 0,
      "plate": 0.25,
      "current": 1,
      "thickness": 24,
      "bboxOff": True,
      "rimMode": 1,
      "rimPercent": 50,
    },
  ),
  # Percent mode at 90: a tenth off each side, the realistic rim inset.
  (
    "rimpercent90",
    {
      "desktops": 3,
      "layering": True,
      "gap": 40,
      "lod": 0,
      "plate": 0.25,
      "current": 1,
      "thickness": 24,
      "bboxOff": True,
      "rimMode": 1,
      "rimPercent": 90,
    },
  ),
  # Percent mode at 0 would collapse the rect to a point; the guard keeps
  # the full rect so the layer never blanks (same guard as an eating band).
  (
    "rimzero",
    {
      "desktops": 3,
      "layering": True,
      "gap": 40,
      "lod": 0,
      "plate": 0.25,
      "current": 1,
      "thickness": 24,
      "bboxOff": True,
      "rimMode": 1,
      "rimPercent": 0,
    },
  ),
  # Band 32 on a MAXIMIZED (frameless) window: the guard must skip it —
  # there is no shadow there, so the crop stays identity and the box stays
  # the whole row (A6). Cropping a shadowless window would cut real content.
  (
    "shadowmax",
    {
      "desktops": 3,
      "layering": True,
      "gap": 40,
      "lod": 0,
      "plate": 0.25,
      "current": 1,
      "thickness": 24,
      "bboxOff": True,
      "noShadow": True,
      "shadow": 32,
    },
  ),
  # A hand-edited kwinrc with garbage / out-of-range shadow: the resolver
  # lands on the schema default or the clamp, never on a negative crop.
  (
    "shadowgarbage",
    {
      "desktops": 3,
      "layering": True,
      "gap": 40,
      "lod": 0,
      "plate": 0.25,
      "current": 1,
      "thickness": 24,
      "bboxOff": True,
      "shadow": -50,
    },
  ),
  # The diagnostic dot ON (WindowLayerMarker): one red square per layered row
  # at the row centre the slab uses, one unit in front of the ladder depth.
  # Clause (p) compares every dot with its quad live.
  (
    "marker",
    {
      "desktops": 3,
      "layering": True,
      "gap": 40,
      "lod": 0,
      "plate": 0.25,
      "current": 1,
      "thickness": 24,
      "bboxOff": True,
      "marker": True,
    },
  ),
  # The dot with the flag OFF must instantiate nothing (the key is inert
  # without layers; clause (p) rejects marker nodes here).
  (
    "markeroff",
    {
      "desktops": 3,
      "layering": False,
      "gap": 40,
      "lod": 0,
      "current": 1,
      "thickness": 24,
      "marker": True,
    },
  ),
]


def helpers_absent_on_disk(engine):
  """The ONLY legitimate slab degradation: no import path of this very
  engine contains QtQuick3D/Helpers (Loader.errorString does not exist on
  the QtQuick Loader of this build — measured, Qt 6.12 — so the disk of the
  engine's own paths is the truth, and the oracle also accepts the future
  message match when a Qt does expose it)."""
  for path in engine.importPathList():
    if (Path(path) / "QtQuick3D" / "Helpers" / "qmldir").exists():
      return False
  return True


def _pump(application, seconds):
  """Let the debounced calibration timers fire (the harness arm() re-arms
  every delegate; the dump must be read AFTER the measurement settles)."""
  deadline = time.monotonic() + seconds
  while time.monotonic() < deadline:
    application.processEvents()
    time.sleep(0.01)


def _instantiate(application, import_root, scenario):
  """One engine per scenario: the stub count and the knobs are CONTEXT
  properties fixed at load time (the check-cylinder-wiring pattern).

  Returns (harness, dump, keep): dump is None on load/create failure and
  keep then carries the problem strings; otherwise keep is the
  (engine, component) pair the caller must keep alive next to the
  harness (PySide would destroy the object tree otherwise)."""
  engine = QQmlEngine()
  engine.addImportPath(str(import_root))
  engine.rootContext().setContextProperty("stubDesktopCount", scenario["desktops"])
  engine.rootContext().setContextProperty("stubLayering", scenario["layering"])
  engine.rootContext().setContextProperty("stubGap", scenario["gap"])
  engine.rootContext().setContextProperty("stubLod", scenario["lod"])
  engine.rootContext().setContextProperty("stubPlate", scenario.get("plate", 0.25))
  # The rotation-opacity family (the ORDER amendment): raw key, simulated
  # cubeMoving and the FACE opacity knob for the parity clause. Absent
  # keys arrive as None -> the QML typeof guard answers null/False and
  # the runtime fallbacks (schema default 0.7, rest) are exercised.
  engine.rootContext().setContextProperty("stubLayerRotation", scenario.get("rotation"))
  engine.rootContext().setContextProperty(
    "stubRotating", scenario.get("rotating", False)
  )
  engine.rootContext().setContextProperty(
    "stubFaceOpacity", scenario.get("faceOp", 1.0)
  )
  engine.rootContext().setContextProperty("stubCurrentNumber", scenario["current"])
  # Slab knobs (the 2026-11-28 rebuild). "thickness" ABSENT means the key was
  # never saved: the context property is not set at all, the QML typeof guard
  # answers undefined and the schema default must survive the chain (the
  # measured coercion bug). edgeColor/noFrameGeometry/noShadow default to the
  # unset/false side so every pre-slab scenario keeps its old meaning.
  if "thickness" in scenario:
    engine.rootContext().setContextProperty("stubThickness", scenario["thickness"])
  if "edgeColor" in scenario:
    engine.rootContext().setContextProperty("stubEdgeColor", scenario["edgeColor"])
  engine.rootContext().setContextProperty(
    "stubNoFrameGeometry", bool(scenario.get("noFrameGeometry"))
  )
  engine.rootContext().setContextProperty(
    "stubNoShadow", bool(scenario.get("noShadow"))
  )
  # Calibration-state knobs (second pivot): "pending" never resolves (the
  # layer must render FLAT), "fail" returns a null bbox (documented flat
  # fallback with a flag). Default false: the seam returns the stub's
  # inset contentRect, the measured path.
  engine.rootContext().setContextProperty(
    "stubBboxPending", bool(scenario.get("bboxPending"))
  )
  engine.rootContext().setContextProperty(
    "stubBboxFail", bool(scenario.get("bboxFail"))
  )
  # stubBboxOff: NO seam — the delegates run the RUNTIME FORMULA path
  # (visibleSubRect, zero measurement calls; clause (o) rejects any grab
  # attempted there — the field regression of 2026-11-28).
  engine.rootContext().setContextProperty("stubBboxOff", bool(scenario.get("bboxOff")))
  # WindowLayerShadow (the crop band): raw on purpose, Cube resolves it and
  # the oracle mirrors the resolution. Absent = never saved = default 0.
  if "shadow" in scenario:
    engine.rootContext().setContextProperty("stubShadow", scenario["shadow"])
  # WindowLayerMarker (diagnostic dot at every layer's row centre): default
  # false — clause (p) pins ZERO marker nodes unless a scenario asks for them.
  # WindowLayerShadow (the crop band): raw on purpose — Cube resolves it
  # through layerGeometry.shadowUnits and the oracle mirrors that. Absent
  # means the key was never saved: the schema default 0 must survive.
  if "shadow" in scenario:
    engine.rootContext().setContextProperty("stubShadow", scenario["shadow"])
  engine.rootContext().setContextProperty("stubMarker", bool(scenario.get("marker")))
  if "rimMode" in scenario:
    engine.rootContext().setContextProperty("stubRimMode", scenario["rimMode"])
  if "rimPercent" in scenario:
    engine.rootContext().setContextProperty("stubRimPercent", scenario["rimPercent"])
  # Live camera yaw for the rim's side fade (WindowLayers.slabFacing): 0
  # keeps the historical scenarios (face 0 front) byte-identical.
  engine.rootContext().setContextProperty("stubCameraYaw", scenario.get("cameraYaw", 0))
  component = QQmlComponent(engine)
  component.loadUrl(QUrl.fromLocalFile(str(ROOT / "scripts/check-layers.qml")))
  if component.isError():
    return None, None, [f"load: {error.toString()}" for error in component.errors()]
  harness = component.create()
  if harness is None:
    return None, None, [f"create: {component.errorString()}"]
  application.processEvents()
  harness.arm()
  _pump(application, 0.6)
  dump = json.loads(str(harness.property("dumpJson")))
  dump["helpersAbsentOnDisk"] = helpers_absent_on_disk(engine)
  return harness, dump, (engine, component)


def static_wiring_problems():
  """File-level checks the live tree cannot see (they live OUTSIDE Cube: the
  ScreenView headlight gate and the Helpers isolation). Pure QML contract:
  no compilation, no Plus dependency — a missing QtQuick3D.Helpers must
  degrade the slab to flat through the Loader alone, so QtQuick3D.Helpers
  may ONLY be imported by the three mesh-holder files."""
  problems = []
  ui = ROOT / "package/contents/ui"
  screen = (ui / "ScreenView.qml").read_text(encoding="utf-8")
  gate = "model: effect.configuration.WindowLayering === true ? 1 : 0"
  if screen.count(gate) != 1:
    problems.append(
      f"ScreenView.qml: headlight gate {gate!r} found {screen.count(gate)}x, "
      "expected exactly 1 (A5: flag off = zero light nodes)"
    )
  if "DirectionalLight" not in screen:
    problems.append(
      "ScreenView.qml: no DirectionalLight (the slab rim lost its headlight)"
    )
  for line in (
    "windowLayerThickness: effect.configuration.WindowLayerThickness",
    "windowLayerEdgeColor: effect.configuration.WindowLayerEdgeColor",
    "windowLayerShadow: effect.configuration.WindowLayerShadow",
    "windowLayerMarker: effect.configuration.WindowLayerMarker === true",
  ):
    if line not in screen:
      problems.append(f"ScreenView.qml: raw wiring missing ({line})")
  # The diagnostic ships ON while the layers are being tested (the user's
  # request 2026-11-28): it paints nothing without WindowLayering, so the
  # virgin cube stays intact either way. Pinned here because the live
  # scenarios drive the value by knob, not by schema default.
  schema = (ROOT / "package/contents/config/main.xml").read_text(encoding="utf-8")
  marker_entry = re.search(
    r'<entry name="WindowLayerMarker" type="Bool">.*?</entry>', schema, re.DOTALL
  )
  if marker_entry is None or "<default>false</default>" not in marker_entry.group(0):
    problems.append(
      "main.xml: WindowLayerMarker must default FALSE (the diagnostic X is "
      "opt-in from Advanced; the normal look has no marks)"
    )
  ui = ROOT / "package/contents/ui"
  cfg = (ui / "config.ui").read_text(encoding="utf-8")
  if 'name="kcfg_WindowLayerMarker"' not in cfg:
    problems.append("config.ui: no kcfg_WindowLayerMarker switch in Advanced")
  for name in (
    "WindowLayers.qml",
    "Cube.qml",
    "CubeFace.qml",
    "ScreenView.qml",
    "main.qml",
  ):
    text = (ui / name).read_text(encoding="utf-8")
    if re.search(r"^\s*import\s+QtQuick3D\.Helpers", text, re.MULTILINE):
      # comments may MENTION the module (they explain the isolation); an
      # IMPORT outside the three mesh holders breaks the pure-QML contract.
      problems.append(f"{name}: imports QtQuick3D.Helpers outside the mesh holders")
  return problems


def _scenario_notes(name, dump):
  """The visible NOTEs (never silent): the ONLY two documented relaxations
  — the real missing-QtQuick3D.Helpers degradation and the calibration
  pending/failed scenarios."""
  if dump.get("slabLoaderStatus") == 3 and (
    dump.get("helpersAbsentOnDisk")
    or "QtQuick3D.Helpers" in str(dump.get("slabLoaderError", ""))
  ):
    print(
      name
      + ": NOTE QtQuick3D.Helpers is not installed — slab degraded to flat (allowed)"
    )
  if any(
    q.get("bboxState") == "pending" for face in dump["faces"] for q in face["quads"]
  ):
    print(
      name
      + ": NOTE calibration pending — layers render FLAT until the bbox resolves (scenario knob)"
    )
  if any(
    q.get("bboxState") == "failed" for face in dump["faces"] for q in face["quads"]
  ):
    print(name + ": NOTE calibration failed — documented FLAT fallback (scenario knob)")


def _run_scenario(application, import_root, name, scenario, problems, kept):
  """One scenario: instantiate, validate, print the summary line and the
  visible NOTEs."""
  messages.clear()
  _harness, dump, keep = _instantiate(application, import_root, scenario)
  if dump is None:
    problems.extend(f"{name}: {problem}" for problem in keep)
    return
  kept.append(keep)
  problems.extend(f"{name}: {problem}" for problem in validate(dump))
  for message in messages:
    problems.append(f"{name} qml: {message.strip()}")
  counts = [len(face["quads"]) for face in dump["faces"]]
  print(
    name
    + ": faces="
    + str(len(counts))
    + " quads="
    + str(counts)
    + " eff="
    + str(dump["faces"][0]["slabEffNow"] if dump["faces"] else "-")
    + " | "
    + str(dump.get("slabSummary", ""))
  )
  _scenario_notes(name, dump)


def main():
  os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
  # Bindings run; nothing is rendered, so the software backend suffices.
  os.environ.setdefault("QT_QUICK_BACKEND", "software")
  qInstallMessageHandler(collect_errors)
  application = QGuiApplication(sys.argv)

  problems: list[str] = static_wiring_problems()
  kept: list = []
  with tempfile.TemporaryDirectory(prefix="kube-stub-") as temporary:
    import_root = write_stub_module(temporary)
    for name, scenario in _SCENARIOS:
      _run_scenario(application, import_root, name, scenario, problems, kept)
  if problems:
    print("check-layers: FAIL")
    for problem in problems:
      print(f" - {problem}")
    return 1
  print(
    "check-layers: OK (real Cube/WindowLayers: z strictly increasing with "
    "rank and positive with the WHOLE stack floating (outward, bottom one "
    "fitted step off the plane), outermost exactly on the fixed cap with "
    "the fitted step for every shape including the sheet, gap-0 "
    "+epsilon parity, LOD and flag-off pixel parity, holes exactly where "
    "layeredIds say, dropped rows flat, plate on the -2 veil plane behind "
    "every quad, kwinrc clamps, the Mask/Blend material contract over "
    "layerOpacity (rest Mask + pinned cutoff + opacity 1, turning Blend, "
    "key 1.0 solid Mask, plate Blend x plate-opacity times the fade), the "
    "face-material parity with the flag off at any rotation value, AND the "
    "slab family (h)-(q): runtime FORMULA box (visibleSubRect algebra of "
    "the real v6.8.3 paintedRect; the bboxProbe seam exercises "
    "measured/pending/failed/full for the state machine only, ZERO grabs "
    "in the runtime scenario) with the FRONT pinned on the ladder, eff = "
    "min(request, fitted/2) with the default 0 surviving an unset key, "
    "crop == the state's rect (formula/measured) or identity "
    "(pending/failed/full), the LADDER (z by rank) unconditional in every "
    "state (pending/failed render FLAT with strict monotony), back == "
    "front material (one mirrored capture), BackFace culling, Fragment-lit "
    "edge with the resolved colour, the never-relax SlabMesh Loader (only "
    "the real missing-module note relaxes), the headlight mirror 1/0, the "
    "plate default 0 (opt-in veil, plateunset vs explicit branches) and the "
    "ScreenView/Helpers static wiring)"
  )
  return 0


if __name__ == "__main__":
  sys.exit(
    dispatch(sys.argv, lambda: selftest_verdict("check-layers", selftest()), main)
  )
