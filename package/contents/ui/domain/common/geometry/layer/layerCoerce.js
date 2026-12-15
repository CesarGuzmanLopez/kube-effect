/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Pure layer geometry: finite coercion and KConfig resolvers for the
// WindowLayer* keys. isFiniteNumber/finiteOr are the single source of the
// KConfig string coercion; other geometry modules alias them.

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

// Cap of the REAR stair, px: fittedGap shrinks so the rearmost rear cover
// lands on cap + epsilon, fixed for every shape (outward stacking crosses no
// inner walls). A slab adds its thickness on top of every rear: the step is
// fittedGap + t and the front cover is t further out, so the frontmost point
// is steps*(fittedGap + t) + t and can exceed this cap (414 px with the
// factory 24 px and 10 windows, 2670 px with 120 px and 20). That is the
// contract: the cap bounds the rear stair, never the slab front.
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
const PLATE_OPACITY_DEFAULT = 0;
// WindowLayerDeform: factory ON, so each layered window follows its face
// surface. OFF keeps the quad on the flat plane tangent to the face centre
// (the classic look on every shape).
const DEFORM_DEFAULT = true;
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

// WindowLayerDeform (Bool): ON follows the face surface, OFF keeps the flat
// tangent plane. Only an explicit boolean false turns it off (the
// WindowLayering convention); an unset kwinrc key answers the schema default.
function deformEnabled(raw) {
  return raw !== false;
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

// WindowLayerThickness (Int 0..120 px, factory 24): slab edge depth of
// each window layer. 0 is a real value (flat windows), so only an unset
// or non-finite entry uses the schema default; finite values clamp to
// the schema range and floor to whole px.
const DEFAULT_WINDOW_LAYER_THICKNESS = 24;
const WINDOW_LAYER_THICKNESS_MIN = 0;
const WINDOW_LAYER_THICKNESS_MAX = 120;

function windowLayerThickness(raw) {
  const value = finiteOr(raw);
  if (value === null) {
    return DEFAULT_WINDOW_LAYER_THICKNESS;
  }
  return Math.min(WINDOW_LAYER_THICKNESS_MAX, Math.max(WINDOW_LAYER_THICKNESS_MIN, Math.floor(value)));
}

// The raw 0..1 range passes through (unset/non-finite -> the schema default);
// 0 clamps up at the call site through Constants.faceOpacity's 0.1 fade floor.
function rotationOpacity(rawOpacity) {
  return clamped(rawOpacity, 0, 1, ROTATION_OPACITY_DEFAULT);
}

// WindowLayerEdgeColorOn (Bool, factory off) and WindowLayerEdgeSolid (Bool,
// factory on) are SCHEMA DEFAULTS only: the coercion is Constants.flag(raw,
// fallback) at the call site, the one contract every kcfg Bool follows
// (Cube.qml reads both). These constants exist so check-schema.py validates
// the values in main.xml (DEFAULT_CONSTANT_ALIASES).
const EDGE_COLOR_ON_DEFAULT = false;
const EDGE_DEPTH_WRITE_DEFAULT = true;

// WindowLayerEdgeColor (Color, factory grey): the flat edge tint. A valid
// "#rrggbb" or "#aarrggbb" string passes through (trimmed, lowercased; the
// alpha pair is kept - the floor mirror replaces it with its own fade);
// anything else - unset, a stray object, a hand-edited kwinrc - answers the
// factory grey.
const DEFAULT_WINDOW_LAYER_EDGE_COLOR = "#8c8c8c";

function edgeColor(raw) {
  if (typeof raw !== "string") {
    return DEFAULT_WINDOW_LAYER_EDGE_COLOR;
  }
  const value = raw.trim().toLowerCase();
  if (/^#[0-9a-f]{6}$/.test(value) || /^#[0-9a-f]{8}$/.test(value)) {
    return value;
  }
  return DEFAULT_WINDOW_LAYER_EDGE_COLOR;
}
