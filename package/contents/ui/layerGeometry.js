/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Window-layer geometry (model H): the pure depth formulas behind
// WindowLayers.qml and the Cube LOD decision, and the kwinrc clamps for
// the WindowLayer* keys. Self-contained (like
// arcGeometry.js and capGeometry.js) so diagnostics can validate the
// depths without loading the scene. isFiniteNumber/finiteOr
// are the SINGLE source of the string coercion KConfig needs: constants.js,
// arcGeometry.js and capGeometry.js .import this module and alias them.

// Convention: +z on the face node is the OUTWARD normal.
// the stack grows OUTWARDS — the whole pile floats, rank 0 one fitted step off
// the face, the top window closest to the observer. Outward stacking crosses no
// inner walls, so the budget is the fixed cap for EVERY shape. The face holes
// stay (without a hole the flat window and its quad would double) and are veiled
// by the plate just behind the face plane. One face unit is one pixel: quads use
// the "#Rectangle" primitive (100 units) scaled by size/100, no extra /100.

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

// The discard rule, ONE source for the quad and both diagnostics:
// minimized does not exist, docks and the desktop window stay flat in the grab,
// an empty window cannot win a hole. Flags tested "!== true": the safe side is
// always fewer holes, never a hole without a quad.
function layerVisible(win) {
  return win !== null && win !== undefined && win.minimized !== true && win.width > 0 && win.height > 0 && win.dock !== true && win.desktopWindow !== true;
}

// Hard cap of the whole stack in px (the 150 px budget): no layer travels
// further out, no matter how many windows a face holds. Fixed budget for EVERY
// shape — outward stacking has no inner walls to protect.
const LAYER_DEPTH_CAP = 150;
// Every quad sits this far IN FRONT of its computed depth so no layer lands on
// z = 0, the face plane. Only WindowLayerGap 0 collapses every layer onto this
// minimal depth (the flat-parity case).
const LAYER_EPSILON = 0.01;
// The plate sits this far BEHIND the face plane (z = -PLATE_DEPTH_EXTRA): just
// behind the grab, in front of the solid's interior. It veils the face holes so
// the cube interior never shows, and is always behind every quad (quads start at
// +step+epsilon, +epsilon only when the gap is 0).
const PLATE_DEPTH_EXTRA = 2;
// Dark veil colour behind the whole stack (WindowLayerPlateOpacity only scales
// it); visible through the face holes and nothing else.
const PLATE_COLOR = "#141719";
// Raw kwinrc resolvers: an unset or hand-edited garbage value falls back to the
// schema DEFAULT, never the range floor; everything else is clamped.
const GAP_DEFAULT = 30;
const GAP_MIN = 0;
const GAP_MAX = 600;
const LOD_FACES_DEFAULT = 1;
const LOD_FACES_MIN = 0;
const LOD_FACES_MAX = 8;
const PLATE_OPACITY_DEFAULT = 0;
// WindowLayerRotationOpacity (Double 0-1): the ABSOLUTE pile opacity while the
// cube moves. 0.7 default equals FaceRotationOpacity so the turn fade matches the
// face out of the box; 1.0 keeps windows solid WHILE TURNING too (the
// depth-ordered Mask stays on). At rest the layers are ALWAYS 1. ScreenView feeds
// this as the rotation branch of Constants.faceOpacity(1, resolved, cubeMoving);
// the 0.1 fade floor applies while rotating, same as the faces. Flag off makes the
// whole key inert (no quads exist at all).
const ROTATION_OPACITY_DEFAULT = 0.5;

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

// WindowLayerPlateOpacity (Double 0-1): the veil alpha; 0 is a real "no veil"
// value, exactly like the capOpacity contract.
function plateOpacity(rawOpacity) {
  return clamped(rawOpacity, 0, 1, PLATE_OPACITY_DEFAULT);
}

// WindowLayerRotationOpacity (Double 0-1): the absolute layer opacity while
// rotating; 0 clamps UP through Constants.faceOpacity's 0.1 fade floor at the call
// site, so the raw 0..1 range passes through here and an unset/non-finite entry
// uses the schema default.
function rotationOpacity(rawOpacity) {
  return clamped(rawOpacity, 0, 1, ROTATION_OPACITY_DEFAULT);
}

// The step actually used between two consecutive ranks: the configured gap,
// SMALLER when the whole stack would not fit the cap. The stack occupies
// maxRank + 1 STEPS (the bottom layer floats one step off the plane);
// repartitioning one common smaller step keeps the strict rank order and lands the
// outermost layer exactly on the cap. Clamping per layer instead would flatten the
// outer ones onto one plane and lose their order. A gap
// that already fits is never stretched to fill the cap.
function fittedGap(gap, maxRank) {
  const rank = finiteOr(maxRank);
  const steps = Math.max(1, (rank === null ? 1 : Math.floor(rank)) + 1);
  return Math.min(gapUnits(gap), LAYER_DEPTH_CAP / steps);
}

// The depth of one layer, measured OUTWARDS from the face plane: rank is the
// number of windows of this face with a SMALLER stackingOrder. The whole stack
// floats: rank 0 sits one fitted step off the face, the top window
// (rank == maxRank) is the outermost — exactly at cap + epsilon when the stack does
// not fit. The epsilon keeps every quad strictly in front of z = 0; gap 0 puts them
// ALL on +epsilon (flat parity).
function layerDepthOut(rank, step) {
  const mine = finiteOr(rank);
  const gap = finiteOr(step);
  if (mine === null || gap === null) {
    return LAYER_EPSILON;
  }
  return (mine + 1) * gap + LAYER_EPSILON;
}

// Where the plate sits: a magnitude of PLATE_DEPTH_EXTRA BEHIND the face plane
// (callers flip the sign: z = -2). It veils the face holes — never in front of any quad
// (those start at +epsilon), never deep enough for the interior geometry.
function plateDepth() {
  return PLATE_DEPTH_EXTRA;
}

// The LOD decision: distance of a face INDEX to the current desktop's
// face, wrapped on the ring (the drum's empty slots and the sheet share the same
// index distance). lod <= 0 answers true for every face; an unresolvable current
// index (-1 mid-sync) answers false, so a face without a known centre never pays
// captures it cannot order.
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

// Face-grab resolution LOD. Every face texture is a per-frame composite
// (one WindowThumbnail per window) stretched over the face plane, so its cost
// is the texel count and the drawn size shrinks with camera distance. The
// ratio is camera distance / safeViewRadius. At 2 the face covers about half
// the screen height on a 16:9 4K output (safeViewRadius is close to faceFit
// for a square face), where a half-size grab is 1:1 with the pixels actually
// drawn; at 4 the face covers about a quarter and a quarter-size grab is 1:1
// again. Past those thresholds the grab stays larger than the screen, so the
// distant state costs a fraction of the close state with no visible softness.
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
  // Hard pixel cap, independent of the ratio: one RGBA8 grab is ~32 MiB at
  // 4K, and a dual-4K desktop with several faces exhausts an integrated GPU.
  // 2048 px keeps every face texture within a sane compositor budget.
  const w = finiteOr(faceWidth);
  const h = finiteOr(faceHeight);
  const longest = Math.max(w === null ? 0 : w, h === null ? 0 : h);
  if (longest > GRAB_MAX_PX) {
    scale = Math.min(scale, GRAB_MAX_PX / longest);
  }
  return scale;
}

// ---------------------------------------------------------------------------
// Calibration never calls grabToImage on a Texture.sourceItem in KWin.
// Runtime geometry uses the visibleSubRect formula; probes provide test seams.

// A sub-rect covering the item within this tolerance IS the whole item
// (frameless/maximized without shadow, extra 0): identity crop, quad == frame
// rect.
const BBOX_IDENTITY_TOL = 1;

// The DERIVED visible sub-rect (item px, y down) of the capture: row rect
// (win.x/y/width/height = what the item is sized to) vs the scripting frameGeometry
// rect. extra = row − frame per axis; the paintedRect centering term puts half of it
// on each side regardless of the L/R split. Null only on degenerate input;
// extra <= tol answers the FULL item rect (identity crop downstream). The
// shadow band is applied downstream (insetShadow), never here.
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

// WindowLayerShadow (Int 0-120 px, default 0): the band the capture carries AROUND
// the window inside the thumbnail item (the shadow the decoration draws and the
// class paints inside the item's texture). The margins are not readable from QML
// (no visibleGeometry, no shadow properties in window.h), so the user dials this
// key; 0 applies no inset.
const SHADOW_DEFAULT = 0;
const SHADOW_MIN = 0;
const SHADOW_MAX = 120;

function shadowUnits(rawShadow) {
  return clamped(rawShadow, SHADOW_MIN, SHADOW_MAX, SHADOW_DEFAULT);
}

// The sub-rect inset by shadow on each side. Never degenerate: a band that would
// eat the whole rect answers the rect untouched (a crop of nothing is worse than no
// crop — it would blank the layer).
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