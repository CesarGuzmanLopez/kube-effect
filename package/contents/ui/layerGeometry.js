/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Window-layer geometry (ADR-028 model H as amended 2026-11-27, slab block
// added by the 2026-11-28 rebuild-from-zero amendment): the pure depth
// formulas behind WindowLayers.qml and the Cube LOD gate, the shared unit
// box of the slab, and the kwinrc clamps for the seven WindowLayer* keys.
//
// This module lives apart from constants.js on purpose, exactly like
// arcGeometry.js and capGeometry.js (the ADR-027 precedent): constants.js
// keeps the VALUE resolvers for everything that predates the layers, while
// the layer math — a single responsibility of its own — is self-contained so
// scripts/check-layers.py can validate the depths against an independent
// Python oracle without loading the scene. QML scripts cannot import each
// other, so the finite guard is carried per module (the same copy the other
// two modules make); scripts/check-constants.qml pins every copy to the SAME
// string-coercion behaviour as constants.js.
//
// Conventions (ARQUITECTURA 2.4): +z on the face node is the OUTWARD normal,
// and the amended model pushes the stack OUTWARDS: inwards was measured in
// the nested session (2026-11-27) and the face holes then showed the INSIDE
// of the solid (white wedges of far quads/faces, the mirrored "ABA" label),
// with the windows reading as sunken into the cube. Outwards is the desk
// metaphor: the WHOLE stack floats outwards — the bottom of the pile
// starts one fitted step off the face and the top window is the CLOSEST to
// the observer (measured the other way: rank 0 parked at bare +epsilon
// read as "the bottom window is glued to the desktop all the time").
// There are no inner walls to protect any more, so
// the budget is the fixed cap for EVERY shape (the old per-representation
// min(faceDistance * 0.5, cap) is retired) and the holes of the face grab
// (they stay — without a hole the flat window and its quad would double)
// are veiled by the plate just behind the face plane. The earlier
// exploration's rejection of outward quads ("crossing walls") does not
// apply here: that model had no holes and no veil. One face unit is one
// pixel: the quads use the "#Rectangle" primitive (100 units) scaled by
// size/100, the same convention as the flat face itself — no extra /100, or
// every window would pile at the centre of the face.

// Finite test with the same coercion as the historical isFinite(): KConfig
// values can arrive as strings and Number.isFinite() would reject them. The
// local Number() coercion is kept inside this one place so no call site has
// to remember the difference (identical to the constants.js copy).
function isFiniteNumber(value) {
  return Number.isFinite(Number(value));
}

// Number(null) and Number("") are 0, not NaN: a KConfig value that was never
// saved (null/empty) would otherwise clamp to the RANGE FLOOR instead of the
// schema default (the ADR-022 trap, same rule as constants.js.finiteOr).
function finiteOr(nullable) {
  if (nullable === null || nullable === undefined) {
    return null;
  }
  if (typeof nullable === "string" && nullable.trim() === "") {
    return null;
  }
  const value = Number(nullable);
  return Number.isFinite(value) ? value : null;
}

// Hard cap of the whole stack in px (the 150 px budget of ADR-028): no layer
// ever travels further out, no matter how many windows a face holds. Since
// the amendment this is the budget for EVERY shape — outward stacking has no
// inner walls to protect, so the per-representation formula disappeared.
const LAYER_DEPTH_CAP = 150;
// Every quad sits this much IN FRONT of its computed depth, so no layer ever
// lands exactly on z = 0, the face plane itself. With the whole stack
// floating (the third amendment) even the bottom layer is one fitted step
// ahead of this plane; only WindowLayerGap 0 collapses every layer onto
// this minimal depth (the flat-parity case, gate (e)).
const LAYER_EPSILON = 0.01;
// The plate sits this much BEHIND the face plane (z = -PLATE_DEPTH_EXTRA):
// just behind the grab, in front of the solid's interior. Its job is to veil
// the face holes so the inside of the cube never shows through them, and it
// is always behind every quad (the quads start at +step+epsilon, +epsilon
// only when the gap is 0).
const PLATE_DEPTH_EXTRA = 2;
// The dark veil colour behind the whole stack (WindowLayerPlateOpacity only
// scales it); it is visible through the face holes and nothing else.
const PLATE_COLOR = "#141719";
// Resolvers for the raw kwinrc entries (same rule as the constants.js
// resolvers: an unset or hand-edited garbage value falls back to the schema
// DEFAULT, never to the range floor, and everything else is clamped).
const GAP_DEFAULT = 120;
const GAP_MIN = 0;
const GAP_MAX = 600;
const LOD_FACES_DEFAULT = 1;
const LOD_FACES_MIN = 0;
const LOD_FACES_MAX = 8;
const PLATE_OPACITY_DEFAULT = 0.25;
// WindowLayerRotationOpacity (Double 0-1): the ABSOLUTE opacity of the pile
// while the cube moves. 0.7 is the schema default and equals the face
// rotation default (FaceRotationOpacity), so the turn fade matches the
// face out of the box; 1.0 keeps the windows solid WHILE TURNING too (the
// depth-ordered Mask stays on). At rest the layers are ALWAYS 1 (opaque
// windows) — ScreenView feeds this value as the rotation branch of
// Constants.faceOpacity(1, resolved, cubeMoving), the very mechanism and
// duration (FaceFadeMs) the faces already use, zero new machinery. The 0.1
// fade floor of Constants.faceOpacity applies while rotating, same as the
// faces; the flag off makes the whole key inert (no quads exist at all).
const ROTATION_OPACITY_DEFAULT = 0.7;

function clamped(raw, minimum, maximum, fallback) {
  const value = finiteOr(raw);
  if (value === null) {
    return fallback;
  }
  return Math.min(maximum, Math.max(minimum, value));
}

// WindowLayerGap (Int 0-600 px): the requested depth step per stacking rank.
// 0 is a real value (every layer shares the epsilon depth), so only an
// unset/non-finite entry uses the schema default.
function gapUnits(rawGap) {
  return clamped(rawGap, GAP_MIN, GAP_MAX, GAP_DEFAULT);
}

// WindowLayerLodFaces (Int 0-8): how many faces around the current desktop
// instantiate quads; 0 means ALL of them. Rounded: it indexes faces.
function lodFaces(rawLod) {
  return Math.round(clamped(rawLod, LOD_FACES_MIN, LOD_FACES_MAX, LOD_FACES_DEFAULT));
}

// WindowLayerPlateOpacity (Double 0-1): the veil alpha; 0 is a real
// "no veil" value, exactly like the capOpacity contract.
function plateOpacity(rawOpacity) {
  return clamped(rawOpacity, 0, 1, PLATE_OPACITY_DEFAULT);
}

// WindowLayerRotationOpacity (Double 0-1): the absolute layer opacity while
// rotating; 0 clamps UP through Constants.faceOpacity's 0.1 fade floor at
// the call site (the same face rule), so the raw 0..1 range is passed
// through here and an unset/non-finite entry uses the schema default.
function rotationOpacity(rawOpacity) {
  return clamped(rawOpacity, 0, 1, ROTATION_OPACITY_DEFAULT);
}

// The step actually used between two consecutive ranks: the configured gap,
// SMALLER when the whole stack would not fit the cap. The stack occupies
// maxRank + 1 STEPS (the bottom layer floats one step off the plane — the
// third amendment; parking it on the bare epsilon read as "the bottom
// window is glued to the desktop"): repartitioning one common (smaller)
// step keeps the strict rank order and lands the outermost layer exactly on
// the cap — clamping per layer instead would flatten the outer ones onto one
// plane and lose their order (ARQUITECTURA 2.4, the trap). The budget is the
// fixed cap for every shape (amendment: outward stacking crosses no walls,
// so the old per-representation maxLayerDepth became dead code and was
// removed). A gap that already fits is never stretched to fill the cap.
function fittedGap(gap, maxRank) {
  const rank = finiteOr(maxRank);
  const steps = Math.max(1, (rank === null ? 1 : Math.floor(rank)) + 1);
  return Math.min(gapUnits(gap), LAYER_DEPTH_CAP / steps);
}

// The depth of one layer, measured OUTWARDS from the face plane: rank is the
// number of windows of this face with a SMALLER stackingOrder. The whole
// stack floats: rank 0 (the bottom of the pile) sits one fitted step off the
// face, the top window (rank == maxRank) is the outermost — exactly at the
// cap + epsilon when the stack does not fit (with a single window and a gap
// that does not fit: exactly at the cap too). The epsilon keeps every quad
// strictly in front of z = 0, the face plane; gap 0 puts them ALL on
// +epsilon (flat parity, gate (e)).
function layerDepthOut(rank, step) {
  const mine = finiteOr(rank);
  const gap = finiteOr(step);
  if (mine === null || gap === null) {
    return LAYER_EPSILON;
  }
  return (mine + 1) * gap + LAYER_EPSILON;
}

// Where the plate sits: a magnitude of PLATE_DEPTH_EXTRA BEHIND the face
// plane (callers negate it: z = -2). It veils the face holes — never in
// front of any quad (those start at +epsilon), never deep enough to be
// reached by the interior geometry either.
function plateDepth() {
  return PLATE_DEPTH_EXTRA;
}

// The LOD gate (ADR-028 rule 3): distance of a face INDEX to the current
// desktop's face, wrapped on the ring (the drum's empty slots and the sheet
// share the same index distance). lod <= 0 answers true for every face; an
// unresolvable current index (-1 mid-sync) answers false, so a face without
// a known centre never pays captures it cannot order.
function layerWithinLod(index, currentFaceIndex, faceCount, lod) {
  const budget = finiteOr(lod);
  if (budget === null || budget <= 0) {
    return true;
  }
  const i = finiteOr(index);
  const cur = finiteOr(currentFaceIndex);
  const count = finiteOr(faceCount);
  if (i === null || cur === null || cur < 0 || count === null || count <= 0) {
    return false;
  }
  const raw = Math.abs(i - cur);
  const dist = Math.min(raw, count - raw);
  return dist <= Math.round(budget);
}

// ---------------------------------------------------------------------------
// Slab CALIBRATION (ADR-028 amendment 2026-11-28, second pivot: EMPIRICAL).
// Four mental models of the thumbnail have now failed (the invented subset
// boundsMax, geometry-vs-frameGeometry, the fixed-formula crop, the
// "cero-crop" aligned-item assumption): the nested retest of 2026-11-28
// measured the rim still separated from the visible content, biased
// right/bottom (the asymmetry of the Breeze shadow). The visible rect is no
// longer DERIVED from any model — it is MEASURED: grabToImage of the
// capture item + the bounding box of pixels whose alpha exceeds
// ALPHA_THRESHOLD. The helpers below are the pure half of that machinery
// (the oracle mirrors them); the grab itself lives in WindowLayers.qml.
//
// Threshold justification (measured 2026-11-28 on a QImage reproducing the
// stub's paint: halo alpha 6 + opaque body, bbox at 4/8/32): alpha > 4
// swallowed the diffuse halo (bbox 240x260 instead of the body), > 8 and
// > 32 both recovered the body rect exactly. 8 is the loosest value that
// excludes the halo — Breeze's outer shadow band fades below it, while the
// opaque window body (even of translucent windows) sits far above. If a
// real session ever shows the rim ON the shadow, raise this one constant.
const ALPHA_THRESHOLD = 8;
// A measured bbox that covers the item within this tolerance IS the whole
// item (frameless/maximized without shadow): identity crop, box == frame
// rect (acceptance A6).
const BBOX_IDENTITY_TOL = 1;
// Debounce of the re-measurement (ms): calibration rides on SIZE changes
// (onWidthChanged/onHeightChanged/frameGeometryChanged), never per frame —
// the grab is one extra capture per resize, the LOD keeps ruling the live
// per-frame cost.
const BBOX_DEBOUNCE_MS = 120;
// Target of grabToImage: the item at most this many px on its long side.
// The bbox only needs the SHAPE (10k pixels scanned once per resize, and
// the halo/body alpha survives the downscale).
const BBOX_GRAB_MAX = 128;

// The bbox of the pixels with alpha > threshold of a grabbed QImage,
// returned in ITEM pixels (the image may be a downscaled grab: the scales
// undo it). Null when nothing passes (all-transparent: the caller treats
// it as a failed measurement, never as an empty box).
function alphaBBox(image, itemWidth, itemHeight) {
  const iw = image.width;
  const ih = image.height;
  if (iw <= 0 || ih <= 0) {
    return null;
  }
  const fx = itemWidth / iw;
  const fy = itemHeight / ih;
  let x0 = iw;
  let x1 = -1;
  let y0 = ih;
  let y1 = -1;
  for (let y = 0; y < ih; ++y) {
    for (let x = 0; x < iw; ++x) {
      if (image.pixelColor(x, y).alpha > ALPHA_THRESHOLD) {
        x0 = Math.min(x0, x);
        x1 = Math.max(x1, x);
        y0 = Math.min(y0, y);
        y1 = Math.max(y1, y);
      }
    }
  }
  if (x1 < x0 || y1 < y0) {
    return null;
  }
  return {
    x: x0 * fx,
    y: y0 * fy,
    w: (x1 - x0 + 1) * fx,
    h: (y1 - y0 + 1) * fy
  };
}

// The grab size of an item: at most BBOX_GRAB_MAX on the long side (never
// below 24 so tiny windows keep a usable sample).
function bboxGrabSize(itemWidth, itemHeight) {
  const w = finiteOr(itemWidth);
  const h = finiteOr(itemHeight);
  if (w === null || h === null || w <= 0 || h <= 0) {
    return null;
  }
  const scale = Math.min(1, BBOX_GRAB_MAX / Math.max(w, h));
  return {
    w: Math.max(24, Math.round(w * scale)),
    h: Math.max(24, Math.round(h * scale))
  };
}

// Normalise a measured bbox (item px, y DOWN) to the Texture's coordinate
// transform (uv = position + meshUV * scale, origin BOTTOM-LEFT): the V
// axis flips. Clamped to the item's rect; a degenerate result is null (the
// caller keeps the identity crop).
function bboxToUv(bbox, itemWidth, itemHeight) {
  const iw = finiteOr(itemWidth);
  const ih = finiteOr(itemHeight);
  if (bbox === null || bbox === undefined || iw === null || ih === null || iw <= 0 || ih <= 0) {
    return null;
  }
  const x0 = Math.max(0, Math.min(iw, bbox.x));
  const x1 = Math.max(0, Math.min(iw, bbox.x + bbox.w));
  const y0 = Math.max(0, Math.min(ih, bbox.y));
  const y1 = Math.max(0, Math.min(ih, bbox.y + bbox.h));
  if (x1 - x0 <= 0 || y1 - y0 <= 0) {
    return null;
  }
  return {
    u0: x0 / iw,
    su: (x1 - x0) / iw,
    v0: (ih - y1) / ih,
    sv: (y1 - y0) / ih
  };
}

// True when the measured body covers the item (frameless, no shadow): the
// identity state of acceptance A6 (crop identity, box == frame rect).
function bboxIsFull(bbox, itemWidth, itemHeight) {
  const iw = finiteOr(itemWidth);
  const ih = finiteOr(itemHeight);
  if (bbox === null || bbox === undefined || iw === null || ih === null) {
    return false;
  }
  return Math.abs(bbox.x) <= BBOX_IDENTITY_TOL && Math.abs(bbox.y) <= BBOX_IDENTITY_TOL && Math.abs(bbox.w - iw) <= BBOX_IDENTITY_TOL && Math.abs(bbox.h - ih) <= BBOX_IDENTITY_TOL;
}

// The face-local rect of the measured body: the ITEM rect (centred on
// localX/localY, 1 unit = 1 px) shifted by the bbox centre inside it. The
// box is sized and placed to THIS rect (its front covers exactly what the
// flat twin shows of the window, A1; the rim hugs it, A2).
function bboxSceneRect(bbox, localX, localY, itemWidth, itemHeight) {
  const iw = finiteOr(itemWidth);
  const ih = finiteOr(itemHeight);
  if (bbox === null || bbox === undefined || iw === null || ih === null) {
    return null;
  }
  return {
    x: localX + (bbox.x + bbox.w / 2 - iw / 2),
    y: localY + (ih / 2 - (bbox.y + bbox.h / 2)),
    w: bbox.w,
    h: bbox.h
  };
}

// ---------------------------------------------------------------------------
// Slab (ADR-028 amendment 2026-11-28, rebuilt from zero): the depth of the
// window BODY. Every rule below is pinned by scripts/layers_contract.py.
//
// WindowLayerThickness (Int 0-300 px): the REQUEST. The default is 24, not a
// token value: the first attempt defaulted to 2 px and nothing read on
// screen (measured 2026-11-28). 0 is a real value: exactly the flat quad
// model (pixel parity with the amended cube of HEAD).
const THICKNESS_DEFAULT = 24;
const THICKNESS_MIN = 0;
const THICKNESS_MAX = 300;
// WindowLayerEdgeColor default: the same dark tone as the plate — the rim
// reads as the shaded body of the glass, never as a new colour in the scene.
const EDGE_COLOR_DEFAULT = "#141719";

function thicknessUnits(rawThickness) {
  return clamped(rawThickness, THICKNESS_MIN, THICKNESS_MAX, THICKNESS_DEFAULT);
}

// The EFFECTIVE slab depth: the clamped request, cut to HALF the fitted step
// between two ranks. With eff <= fittedGap / 2 the back of one slab can never
// reach the front of the next (each front sits exactly one fitted step apart
// on the ladder), so two layers never intersect (acceptance A3). A fitted
// step of 0 (gap 0, the flat-parity collapse) clips the thickness to 0 too.
function thicknessEffective(rawThickness, fitted) {
  const step = finiteOr(fitted);
  const limit = step === null ? THICKNESS_MAX : Math.max(0, step) / 2;
  return Math.min(thicknessUnits(rawThickness), limit);
}

// WindowLayerEdgeColor (Color): the rim tone. KConfig hands back the saved
// string ("#rrggbb" from the KCM, or whatever a hand-edited kwinrc holds);
// only a 3/6-digit hex survives, everything else (empty, null, garbage, a
// non-string) falls back to the schema default — the resolver-is-the-first-
// contact rule of every layerGeometry helper.
function edgeColor(rawColor) {
  if (typeof rawColor !== "string") {
    return EDGE_COLOR_DEFAULT;
  }
  const value = rawColor.trim().toLowerCase();
  if (/^#[0-9a-f]{6}$/.test(value)) {
    return value;
  }
  if (/^#[0-9a-f]{3}$/.test(value)) {
    const digits = value.slice(1);
    return "#" + digits[0] + digits[0] + digits[1] + digits[1] + digits[2] + digits[2];
  }
  return EDGE_COLOR_DEFAULT;
}

// The slab box as ONE closed volume with THREE material subsets (the shared-
// mesh decision of the amendment; the reverted attempt died with an invented
// boundsMin/boundsMax API - ProceduralMeshSubset carries offset/count/name
// ONLY, verified in /usr/lib/qt6/qml/QtQuick3D/Helpers/plugins.qmltypes):
//   subset 0 = FRONT (frontCount indexes)  -> materials[0]: textured
//   subset 1 = BACK  (backCount indexes)   -> materials[1]: the SAME textured
//             material object - the mirror comes from the per-position UVs
//             and the viewpoint, one capture, never a dark panel (A4)
//   subset 2 = SIDES (sideCount indexes)   -> materials[2]: the lit edge
//
// slabVertices(width, height, depth) builds an axis-aligned box centred on
// the origin with OUTWARD normals and CCW winding seen from outside (the
// convention CylinderArcMesh/CapMesh verified: the ProceduralMesh consumer
// renders with Qt's default front-face, so BackFaceCulling culls exactly the
// inner walls from every viewpoint). One unit box (100 x 100 x 100, the
// "#Rectangle" pixel convention: one unit is one pixel) is built ONCE by
// SlabMesh.qml and never rebuilt: the per-window size and the effective
// thickness arrive through the Model scale, NEVER through vertices.
//
// UVs are STATIC by design and the front's match the built-in "#Rectangle"
// mapping (u grows with x, v grows with y): the thumbnail item is sized to
// the FRAME rect, and the real WindowThumbnailItem paints its capture so the
// frame's sub-rect lands exactly on the item rect (verified in
// src/scripting/windowthumbnailitem.cpp:407-428 + :400-406, see the ADR-028
// amendment 2026-11-28) - so NO texture crop is needed and NONE may be
// applied: cropping an already frame-aligned capture is what shrank the
// content proportionally in the reverted attempt (acceptance A1/A2). The
// back carries the SAME uvs as the front, so seen from behind the image
// reads horizontally mirrored - "la misma pantalla al revés", like the flat
// NoCulling quad today. The sides get a mid-texel uv (solid baseColor, the
// map never binds for them).
function slabVertices(width, height, depth) {
  const w = finiteOr(width);
  const h = finiteOr(height);
  const d = finiteOr(depth);
  if (w === null || h === null || d === null || w <= 0 || h <= 0 || d <= 0) {
    return {
      positions: [],
      normals: [],
      uvs: [],
      indexes: [],
      frontCount: 0,
      backCount: 0,
      sideCount: 0
    };
  }
  const hw = w / 2;
  const hh = h / 2;
  const hd = d / 2;
  const positions = [];
  const normals = [];
  const uvs = [];
  const indexes = [];
  // Face order: +z (front), -z (back), +x, -x, +y, -y. Each face appends
  // four vertices (CCW seen from its outward side) and two triangles.
  const faces = [
    {
      n: Qt.vector3d(0, 0, 1),
      v: [[-hw, -hh, hd], [hw, -hh, hd], [hw, hh, hd], [-hw, hh, hd]],
      uv: [[0, 0], [1, 0], [1, 1], [0, 1]]
    },
    {
      n: Qt.vector3d(0, 0, -1),
      v: [[hw, -hh, -hd], [-hw, -hh, -hd], [-hw, hh, -hd], [hw, hh, -hd]],
      uv: [[1, 0], [0, 0], [0, 1], [1, 1]]
    },
    {
      n: Qt.vector3d(1, 0, 0),
      v: [[hw, -hh, hd], [hw, -hh, -hd], [hw, hh, -hd], [hw, hh, hd]],
      uv: [[0.5, 0.5], [0.5, 0.5], [0.5, 0.5], [0.5, 0.5]]
    },
    {
      n: Qt.vector3d(-1, 0, 0),
      v: [[-hw, -hh, -hd], [-hw, -hh, hd], [-hw, hh, hd], [-hw, hh, -hd]],
      uv: [[0.5, 0.5], [0.5, 0.5], [0.5, 0.5], [0.5, 0.5]]
    },
    {
      n: Qt.vector3d(0, 1, 0),
      v: [[-hw, hh, hd], [hw, hh, hd], [hw, hh, -hd], [-hw, hh, -hd]],
      uv: [[0.5, 0.5], [0.5, 0.5], [0.5, 0.5], [0.5, 0.5]]
    },
    {
      n: Qt.vector3d(0, -1, 0),
      v: [[-hw, -hh, -hd], [hw, -hh, -hd], [hw, -hh, hd], [-hw, -hh, hd]],
      uv: [[0.5, 0.5], [0.5, 0.5], [0.5, 0.5], [0.5, 0.5]]
    }
  ];
  for (let f = 0; f < faces.length; ++f) {
    const base = f * 4;
    for (let i = 0; i < 4; ++i) {
      positions.push(Qt.vector3d(faces[f].v[i][0], faces[f].v[i][1], faces[f].v[i][2]));
      normals.push(faces[f].n);
      uvs.push(Qt.vector2d(faces[f].uv[i][0], faces[f].uv[i][1]));
    }
    indexes.push(base, base + 1, base + 2, base, base + 2, base + 3);
  }
  return {
    positions: positions,
    normals: normals,
    uvs: uvs,
    indexes: indexes,
    frontCount: 6,
    backCount: 6,
    sideCount: 24
  };
}
