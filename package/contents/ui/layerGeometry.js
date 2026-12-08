/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: CC0-1.0
*/

// Pure depth formulas behind WindowLayers.qml, the Cube LOD decision and the
// kwinrc clamps for the WindowLayer* keys. isFiniteNumber/finiteOr are the
// single source of the KConfig string coercion; other geometry modules alias them.

// Convention: +z on the face node is the outward normal; the pile floats
// outwards, rank 0 one fitted step off the face, top window closest. One
// face unit is one px: "#Rectangle" (100 units) is scaled by size/100.

// Finite test with the coercion KConfig needs: values arrive as strings and
// Number.isFinite would reject them. The Number coercion lives only here.
function isFiniteNumber(value) {
  return Number.isFinite(Number(value));
}

// Number(null) and Number("") are 0, not NaN: an unsaved KConfig value
// (null/empty) must fall back to the schema DEFAULT, never clamp to the floor.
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

// The discard rule, one source for the quad and both diagnostics: docks and
// the desktop window stay flat in the grab, an empty window cannot win a hole.
// Flags tested "!== true": fewer holes, never a hole without a quad.
function layerVisible(win) {
  return win !== null && win !== undefined && win.minimized !== true && win.width > 0 && win.height > 0 && win.dock !== true && win.desktopWindow !== true;
}

// Hard cap of the whole stack, px: no layer travels further out, fixed for
// every shape (outward stacking crosses no inner walls).
const LAYER_DEPTH_CAP = 150;
// Offset in front of the computed depth: no layer lands on z = 0 (the face
// plane). WindowLayerGap 0 collapses every layer here (flat parity).
const LAYER_EPSILON = 0.01;
// Distance behind the face plane for the plate: behind the grab, in front of
// the interior, veils the face holes, strictly behind every quad (those start
// at +epsilon).
const PLATE_DEPTH_EXTRA = 2;
// Dark veil colour behind the whole stack (WindowLayerPlateOpacity only scales
// it); visible through the face holes and nothing else.
const PLATE_COLOR = "#141719";
// Raw kwinrc resolvers: an unset or hand-edited garbage value falls back to the
// schema DEFAULT, never the range floor; everything else is clamped.
const GAP_DEFAULT = 41;
const GAP_MIN = 0;
const GAP_MAX = 600;
const LOD_FACES_DEFAULT = 1;
const LOD_FACES_MIN = 0;
const LOD_FACES_MAX = 8;
const PLATE_OPACITY_DEFAULT = 0.35;
// WindowLayerRotationOpacity (Double 0-1): absolute pile opacity while
// turning; at rest the layers are always 1. ScreenView feeds it to
// Constants.faceOpacity; with WindowLayering off the whole key is inert.
const ROTATION_OPACITY_DEFAULT = 0.3;

function clamped(raw, minimum, maximum, fallback) {
  const value = finiteOr(raw);
  if (value === null) {
    return fallback;
  }
  return Math.min(maximum, Math.max(minimum, value));
}

// WindowLayerGap (Int 0-600 px): the requested depth step per stacking rank. 0 is
// a real value (every layer shares the epsilon depth), so only an unset/non-finite
// entry uses the schema default.
function gapUnits(rawGap) {
  return clamped(rawGap, GAP_MIN, GAP_MAX, GAP_DEFAULT);
}

// WindowLayerLodFaces (Int 0-8): how many faces around the current desktop
// instantiate quads; 0 means ALL of them. Rounded: it indexes faces.
function lodFaces(rawLod) {
  return Math.round(clamped(rawLod, LOD_FACES_MIN, LOD_FACES_MAX, LOD_FACES_DEFAULT));
}

// WindowLayerPlateOpacity (Double 0-1): veil alpha; 0 is a real "no veil"
// value (capOpacity contract).
function plateOpacity(rawOpacity) {
  return clamped(rawOpacity, 0, 1, PLATE_OPACITY_DEFAULT);
}

// The raw 0..1 range passes through (unset/non-finite -> the schema default);
// 0 clamps up at the call site through Constants.faceOpacity's 0.1 fade floor.
function rotationOpacity(rawOpacity) {
  return clamped(rawOpacity, 0, 1, ROTATION_OPACITY_DEFAULT);
}

// The step used between ranks: the configured gap, smaller when the stack
// would not fit the cap (maxRank + 1 steps, the bottom layer floats one step
// off the plane; a fitting gap is never stretched).
function fittedGap(gap, maxRank) {
  const rank = finiteOr(maxRank);
  const steps = Math.max(1, (rank === null ? 1 : Math.floor(rank)) + 1);
  return Math.min(gapUnits(gap), LAYER_DEPTH_CAP / steps);
}

// Outward depth of a layer: rank counts this face's windows with a smaller
// stackingOrder; the stack floats one step off the plane and the outermost
// lands exactly on cap + epsilon when it does not fit (gap 0: all on +epsilon).
function layerDepthOut(rank, step) {
  const mine = finiteOr(rank);
  const gap = finiteOr(step);
  if (mine === null || gap === null) {
    return LAYER_EPSILON;
  }
  return (mine + 1) * gap + LAYER_EPSILON;
}

// Plate depth behind the face plane (callers flip the sign): veils the face
// holes, never in front of a quad, never deep enough for the interior.
function plateDepth() {
  return PLATE_DEPTH_EXTRA;
}

// LOD decision: wrapped index distance on the ring; lod <= 0 answers true for
// every face. An unresolvable current index (-1 mid-sync) answers false: a
// face with no known centre never pays captures it cannot order.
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

// Face-grab resolution LOD: ratio = camera distance / safeViewRadius; a grab
// scaled at these thresholds stays about 1:1 with the pixels actually drawn.
// Only the texture shrinks: picking, window layers and caps keep faceSize.
const GRAB_HALF_RATIO = 2;
// Absolute ceiling of one face grab, in px (see grabScale).
const GRAB_MAX_PX = 2048;
const GRAB_QUARTER_RATIO = 4;

function grabScale(viewRatio, faceWidth, faceHeight) {
  const ratio = finiteOr(viewRatio);
  let scale = 1;
  if (ratio !== null) {
    if (ratio >= GRAB_QUARTER_RATIO) {
      scale = 0.25;
    } else if (ratio >= GRAB_HALF_RATIO) {
      scale = 0.5;
    }
  }
  // Hard pixel cap, independent of the ratio: a 4K RGBA8 grab is ~32 MiB,
  // and several faces would exhaust an integrated GPU's compositor budget.
  const w = finiteOr(faceWidth);
  const h = finiteOr(faceHeight);
  const longest = Math.max(w === null ? 0 : w, h === null ? 0 : h);
  if (longest > GRAB_MAX_PX) {
    scale = Math.min(scale, GRAB_MAX_PX / longest);
  }
  return scale;
}

// Calibration seam only: runtime geometry uses visibleSubRect and never
// grabToImage (probes are test seams).

// A sub-rect within this tolerance of the item IS the whole item (frameless,
// extra 0): identity crop, quad == frame rect.
const BBOX_IDENTITY_TOL = 1;

// Derived visible sub-rect of the capture (item px, y down): extra = row -
// frame per axis, half of it on each side regardless of the L/R split. Null
// on degenerate input; the shadow band applies downstream (insetShadow) only.
function visibleSubRect(rowWidth, rowHeight, frameWidth, frameHeight) {
  const iw = finiteOr(rowWidth);
  const ih = finiteOr(rowHeight);
  const fw = finiteOr(frameWidth);
  const fh = finiteOr(frameHeight);
  if (iw === null || ih === null || fw === null || fh === null || iw <= 0 || ih <= 0 || fw <= 0 || fh <= 0) {
    return null;
  }
  const ex = Math.max(0, iw - fw);
  const ey = Math.max(0, ih - fh);
  const box = {
    x: ex / 2,
    y: ey / 2,
    w: Math.min(fw, iw),
    h: Math.min(fh, ih)
  };
  return box;
}

// WindowLayerShadow (Int 0-120 px, default 0): the band the capture carries
// around the window inside the thumbnail item. The margins are unreadable
// from QML, so the user dials this key; 0 applies no inset.
const SHADOW_DEFAULT = 0;
const SHADOW_MIN = 0;
const SHADOW_MAX = 120;

function shadowUnits(rawShadow) {
  return clamped(rawShadow, SHADOW_MIN, SHADOW_MAX, SHADOW_DEFAULT);
}

// Sub-rect inset by the shadow band on each side; never degenerate: a band
// that would eat the whole rect answers it untouched (a blank layer is worse).
function insetShadow(box, shadow) {
  if (box === null || box === undefined || shadow <= 0) {
    return box;
  }
  const w = box.w - 2 * shadow;
  const h = box.h - 2 * shadow;
  if (w <= 0 || h <= 0) {
    return box;
  }
  return {
    x: box.x + shadow,
    y: box.y + shadow,
    w: w,
    h: h
  };
}

// Normalise a measured bbox (item px, y DOWN) to the Texture's coordinate transform
// (uv = position + meshUV * scale, origin BOTTOM-LEFT): the V axis flips. Clamped to
// the item's rect; a degenerate result is null (the caller keeps the identity crop).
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
// identity state (crop identity, the quad covers the frame rect).
function bboxIsFull(bbox, itemWidth, itemHeight) {
  const iw = finiteOr(itemWidth);
  const ih = finiteOr(itemHeight);
  if (bbox === null || bbox === undefined || iw === null || ih === null) {
    return false;
  }
  return Math.abs(bbox.x) <= BBOX_IDENTITY_TOL && Math.abs(bbox.y) <= BBOX_IDENTITY_TOL && Math.abs(bbox.w - iw) <= BBOX_IDENTITY_TOL && Math.abs(bbox.h - ih) <= BBOX_IDENTITY_TOL;
}