/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Window-layer geometry (ADR-028 model H): the pure depth formulas behind
// WindowLayers.qml and the Cube LOD gate, the shared slab unit box, and the
// kwinrc clamps for the WindowLayer* keys. Self-contained (like arcGeometry.js
// and capGeometry.js) so scripts/check-layers.py validates the depths against an
// independent Python oracle without loading the scene. isFiniteNumber/finiteOr
// are the SINGLE source of the string coercion KConfig needs: constants.js,
// arcGeometry.js and capGeometry.js .import this module and alias them, and the
// Python oracle mirrors the same coercion.
//
// Convention (ARQUITECTURA 2.4): +z on the face node is the OUTWARD normal and
// the stack grows OUTWARDS — the whole pile floats, rank 0 one fitted step off
// the face, the top window closest to the observer. Outward stacking crosses no
// inner walls, so the budget is the fixed cap for EVERY shape. The face holes
// stay (without a hole the flat window and its quad would double) and are veiled
// by the plate just behind the face plane. One face unit is one pixel: quads use
// the "#Rectangle" primitive (100 units) scaled by size/100, no extra /100.

// Finite test with the coercion KConfig needs: values arrive as strings and
// Number.isFinite() would reject them. The Number() coercion lives only here.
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

// ADR-028 rule-4 discard, ONE source for the quad and both diagnostics:
// minimized does not exist, docks and the desktop window stay flat in the grab,
// an empty window cannot win a hole. Flags tested "!== true": the safe side is
// always fewer holes, never a hole without a quad.
function layerVisible(win) {
  return win !== null && win !== undefined && win.minimized !== true && win.width > 0 && win.height > 0 && win.dock !== true && win.desktopWindow !== true;
}

// Hard cap of the whole stack in px (the ADR-028 150 px budget): no layer travels
// further out, no matter how many windows a face holds. Fixed budget for EVERY
// shape — outward stacking has no inner walls to protect.
const LAYER_DEPTH_CAP = 150;
// Every quad sits this far IN FRONT of its computed depth so no layer lands on
// z = 0, the face plane. Only WindowLayerGap 0 collapses every layer onto this
// minimal depth (the flat-parity case, gate (e)).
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
const ROTATION_OPACITY_DEFAULT = 0.7;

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
// outer ones onto one plane and lose their order (ARQUITECTURA 2.4 trap). A gap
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
// ALL on +epsilon (flat parity, gate (e)).
function layerDepthOut(rank, step) {
  const mine = finiteOr(rank);
  const gap = finiteOr(step);
  if (mine === null || gap === null) {
    return LAYER_EPSILON;
  }
  return (mine + 1) * gap + LAYER_EPSILON;
}

// Where the plate sits: a magnitude of PLATE_DEPTH_EXTRA BEHIND the face plane
// (callers negate it: z = -2). It veils the face holes — never in front of any quad
// (those start at +epsilon), never deep enough for the interior geometry.
function plateDepth() {
  return PLATE_DEPTH_EXTRA;
}

// The LOD gate (ADR-028 rule 3): distance of a face INDEX to the current desktop's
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

// ---------------------------------------------------------------------------
// Slab CALIBRATION (ADR-028). Qt trap: grabToImage on an item that is a
// Texture.sourceItem of QtQuick3D NEVER completes in KWin (bb=pending forever) and
// disturbs the shared texture — the quads jump during rotation. NEVER call
// grabToImage on the runtime path of a sourceItem. The runtime calibration is
// therefore a FORMULA derived from windowthumbnailitem.cpp (KDE/kwin v6.8.3): the
// capture is the WHOLE visibleGeometry; paintedRect centres the fg-sized image by
// (item − fg·s)/2 then moves it by (vg − fg)·s. With item = the row rect (what
// WindowLayers assigns) and s = 1 the L/R split cancels and only the SUM survives:
// the opaque frame lands centred on the item, inset by (item − frame)/2 per side.
// Both numbers are QML-visible:
//   extra    = row − frameGeometry          (the full shadow span, per axis)
//   sub-rect = (extra/2, extra/2, fgW, fgH) (item px — visibleSubRect)
// crop = the normalised sub-rect (bboxToUv); box = the same rect placed in the face
// (bboxSceneRect): the rim hugs the painted body. extra 0 (frameless/maximized) ->
// identity crop + box == item (A6).
//
// The harness seam feeds bbox rects straight into applyRimInset; NOTHING in the
// runtime path calls grabToImage (clause (o) pins measureCalls == 0 without the
// seam).
//
// The diagnostic marker (WindowLayerMarker): a square of MARKER_SIZE face pixels
// at the row centre, MARKER_Z units IN FRONT of the layer's own face so the slab
// never swallows it. Unlit and opaque: it writes depth like the windows around it,
// so it behaves like real geometry instead of floating over everything.
const MARKER_SIZE = 24;
const MARKER_Z = 1;

// A sub-rect covering the item within this tolerance IS the whole item
// (frameless/maximized without shadow, extra 0): identity crop, box == frame rect
// (acceptance A6).
const BBOX_IDENTITY_TOL = 1;

// The DERIVED visible sub-rect (item px, y down) of the capture: row rect
// (win.x/y/width/height = what the item is sized to) vs the scripting frameGeometry
// rect. extra = row − frame per axis; the paintedRect centering term puts half of it
// on each side regardless of the L/R split. Null only on degenerate input;
// extra <= tol answers the FULL item rect (identity crop downstream, A6).
function visibleSubRect(rowWidth, rowHeight, frameWidth, frameHeight, shadow) {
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
  return insetShadow(box, shadowUnits(shadow));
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

// The rim inset, user-configurable in TWO modes (WindowLayerRimMode):
//   Pixels  (0): inset N px per side (WindowLayerShadow) — the shadow band.
//   Percent (1): scale the rect about its OWN centre by P/100
//                (WindowLayerRimPercent): P=100 is the full rect, P=50 puts the rim
//                corners halfway between centre and row corners.
// Both move crop AND box together (never one without the other). The X keeps
// marking the full row rect, so the inset is always readable against it.
const RIM_MODE_PIXELS = 0;
const RIM_MODE_PERCENT = 1;
const RIM_PERCENT_DEFAULT = 100;
const RIM_PERCENT_MIN = 0;
const RIM_PERCENT_MAX = 100;

function rimMode(rawMode) {
  const m = finiteOr(rawMode);
  if (m === null) {
    return RIM_MODE_PIXELS;
  }
  return Math.round(m) === RIM_MODE_PERCENT ? RIM_MODE_PERCENT : RIM_MODE_PIXELS;
}

function rimPercent(rawPercent) {
  return clamped(rawPercent, RIM_PERCENT_MIN, RIM_PERCENT_MAX, RIM_PERCENT_DEFAULT);
}

// The rect scaled about its own centre by f (f=1 untouched, f=0.5 half). f <= 0
// would collapse the rect to a point and blank the layer: keep the full rect
// instead, the same guard insetShadow uses for an eating band.
function scaleRect(box, f) {
  if (box === null || box === undefined || f <= 0 || !Number.isFinite(f)) {
    return box;
  }
  const w = box.w * f;
  const h = box.h * f;
  return {
    x: box.x + (box.w - w) / 2,
    y: box.y + (box.h - h) / 2,
    w: w,
    h: h
  };
}

// The calibration rect after the user's rim inset, in the selected mode.
function applyRimInset(box, mode, px, percent) {
  if (box === null || box === undefined) {
    return box;
  }
  if (rimMode(mode) === RIM_MODE_PERCENT) {
    return scaleRect(box, rimPercent(percent) / 100);
  }
  return insetShadow(box, shadowUnits(px));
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

// True when the measured body covers the item (frameless, no shadow): the identity
// state of acceptance A6 (crop identity, box == frame rect).
function bboxIsFull(bbox, itemWidth, itemHeight) {
  const iw = finiteOr(itemWidth);
  const ih = finiteOr(itemHeight);
  if (bbox === null || bbox === undefined || iw === null || ih === null) {
    return false;
  }
  return Math.abs(bbox.x) <= BBOX_IDENTITY_TOL && Math.abs(bbox.y) <= BBOX_IDENTITY_TOL && Math.abs(bbox.w - iw) <= BBOX_IDENTITY_TOL && Math.abs(bbox.h - ih) <= BBOX_IDENTITY_TOL;
}

// The face-local rect of the measured body: the ITEM rect (centred on
// localX/localY, 1 unit = 1 px) shifted by the bbox centre inside it. The box is
// sized and placed to THIS rect (its front covers exactly what the flat twin shows
// of the window, A1; the rim hugs it, A2).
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
// Slab (ADR-028): the depth of the window BODY. Every rule below is pinned by
// scripts/layers_contract.py.
//
// WindowLayerThickness (Int 0-300 px): the REQUEST. The default is 0: no rim out of
// the box, exactly the flat quad model. Any non-zero value is opt-in.
const THICKNESS_DEFAULT = 0;
const THICKNESS_MIN = 0;
const THICKNESS_MAX = 300;
// WindowLayerEdgeColor default: the same dark tone as the plate — the rim reads as
// the shaded body of the glass, never as a new colour in the scene.
const EDGE_COLOR_DEFAULT = "#141719";

function thicknessUnits(rawThickness) {
  return clamped(rawThickness, THICKNESS_MIN, THICKNESS_MAX, THICKNESS_DEFAULT);
}

// The EFFECTIVE slab depth: the clamped request, cut to HALF the fitted step between
// two ranks. With eff <= fittedGap / 2 the back of one slab can never reach the front
// of the next (each front sits exactly one fitted step apart on the ladder), so two
// layers never intersect (acceptance A3). A fitted step of 0 (gap 0, the flat-parity
// collapse) clips the thickness to 0 too.
function thicknessEffective(rawThickness, fitted) {
  const step = finiteOr(fitted);
  const limit = step === null ? THICKNESS_MAX : Math.max(0, step) / 2;
  return Math.min(thicknessUnits(rawThickness), limit);
}

// The slab's SIDES are the thickness cue, and they only READ while the window they
// wrap is readable: as a face turns away from the camera its front foreshortens to a
// hairline and the closed box leaves ONLY the dark side faces on screen — detached
// black bars floating over the neighbouring faces (other faces' boxes seen edge-on).
// The sides therefore fade with the face's facing = cos(angle between the face normal
// and the camera yaw): full from FACING_FADE_FULL, gone below FACING_FADE_MIN. Front,
// back, crop and ladder are untouched — this is rim opacity only, never geometry.
const FACING_FADE_MIN = 0.2;
const FACING_FADE_FULL = 0.65;

function facingFade(cosFacing) {
  const c = finiteOr(cosFacing);
  if (c === null) {
    return 1;
  }
  const t = clamped((c - FACING_FADE_MIN) / (FACING_FADE_FULL - FACING_FADE_MIN), 0, 1, 1);
  return t * t * (3 - 2 * t);
}

// WindowLayerEdgeColor (Color): the rim tone. KConfig hands back the saved string;
// only a 3/6-digit hex survives, everything else (empty, null, garbage, a non-string)
// falls back to the schema default — the resolver-is-the-first-contact rule of every
// layerGeometry helper.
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

// The slab box as ONE closed volume with THREE material subsets
// (ProceduralMeshSubset carries offset/count/name ONLY):
//   subset 0 = FRONT (frontCount indexes) -> materials[0]: textured
//   subset 1 = BACK  (backCount indexes)  -> materials[1]: the SAME textured material
//             object — the mirror comes from the per-position UVs and the viewpoint,
//             one capture, never a dark panel (A4)
//   subset 2 = SIDES (sideCount indexes)  -> materials[2]: the lit edge
//
// slabVertices(width, height, depth) builds an axis-aligned box centred on the origin
// with OUTWARD normals and CCW winding seen from outside (the ProceduralMesh consumer
// renders with Qt's default front-face, so BackFaceCulling culls exactly the inner
// walls from every viewpoint). One unit box (100 x 100 x 100, the "#Rectangle" pixel
// convention: one unit is one pixel) is built ONCE by SlabMesh.qml and never rebuilt:
// the per-window size and the effective thickness arrive through the Model scale,
// NEVER through vertices.
//
// UVs are STATIC by design and the front's match the built-in "#Rectangle" mapping
// (u grows with x, v grows with y): the visible body lands on the DERIVED sub-rect of
// the item (visibleSubRect), so the runtime applies that crop through the Texture
// transform and scales the box to the same rect (A1/A2). The crop is identity only
// when the row already equals the frame (frameless/maximized, A6). The back carries
// the SAME uvs as the front, so seen from behind the image reads horizontally
// mirrored. The sides get a mid-texel uv (solid baseColor; the map never binds for
// them).
//
// Dotted diagonals for the diagnostic (WindowLayerMarker): DASH_STEPS dashes per
// diagonal from the CENTRE of a unit square (100 x 100, the "#Rectangle" pixel
// convention, z = 0) to each of its four corners, each dash shortened by DASH_GAP of
// its step so the line reads as dotted. Meant for ProceduralMesh.Lines: two vertices
// per dash, two indexes per dash. Built ONCE (SlabMesh.qml); the per-window size
// arrives through the Model scale exactly like the box.
const DASH_STEPS = 8;
const DASH_GAP = 0.35;
// One unit further in front than the dot itself: the first dash starts at the centre,
// and two coplanar primitives at the same z would z-fight.
const DASH_Z = 2;

function dashVertex(positions, normals, uvs, corner, t) {
  positions.push(Qt.vector3d(corner[0] * t, corner[1] * t, 0));
  normals.push(Qt.vector3d(0, 0, 1));
  uvs.push(Qt.vector2d(0.5, 0.5));
}

function dashDiagonals(size) {
  const s = finiteOr(size);
  const empty = {
    positions: [],
    normals: [],
    uvs: [],
    indexes: [],
    dashCount: 0
  };
  if (s === null || s <= 0 || DASH_STEPS <= 0) {
    return empty;
  }
  const half = s / 2;
  const corners = [[-half, -half], [half, -half], [half, half], [-half, half]];
  const positions = [];
  const normals = [];
  const uvs = [];
  const indexes = [];
  for (const corner of corners) {
    for (let k = 0; k < DASH_STEPS; ++k) {
      const base = positions.length;
      dashVertex(positions, normals, uvs, corner, (k + DASH_GAP / 2) / DASH_STEPS);
      dashVertex(positions, normals, uvs, corner, (k + 1 - DASH_GAP / 2) / DASH_STEPS);
      indexes.push(base, base + 1);
    }
  }
  return {
    positions: positions,
    normals: normals,
    uvs: uvs,
    indexes: indexes,
    dashCount: positions.length
  };
}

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
  // The four sides share one mid-texel uv (the map never binds for them).
  const sideUv = [[0.5, 0.5], [0.5, 0.5], [0.5, 0.5], [0.5, 0.5]];
  // Face order: +z (front), -z (back), +x, -x, +y, -y. Each face appends four
  // vertices (CCW seen from its outward side) and two triangles.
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
      uv: sideUv
    },
    {
      n: Qt.vector3d(-1, 0, 0),
      v: [[-hw, -hh, -hd], [-hw, -hh, hd], [-hw, hh, hd], [-hw, hh, -hd]],
      uv: sideUv
    },
    {
      n: Qt.vector3d(0, 1, 0),
      v: [[-hw, hh, hd], [hw, hh, hd], [hw, hh, -hd], [-hw, hh, -hd]],
      uv: sideUv
    },
    {
      n: Qt.vector3d(0, -1, 0),
      v: [[-hw, -hh, -hd], [hw, -hh, -hd], [hw, -hh, hd], [-hw, -hh, hd]],
      uv: sideUv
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
