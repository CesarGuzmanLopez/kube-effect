/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Pure layer geometry behind WindowLayers.qml, the Cube LOD decision and the
// kwinrc clamps for the WindowLayer* keys: depth formulas, the per-shape
// placement (tangent plane, globe lune, drum arc, star halves) and the bent
// window patches (star halves, sphere/drum surface patches).
// isFiniteNumber/finiteOr are the single source of the KConfig string
// coercion; other geometry modules alias them.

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

// Rear step used between ranks: the configured gap, smaller when the REAR
// stair would not fit the cap (maxRank + 1 steps, the bottom layer floats one
// step off the plane; a fitting gap is never stretched). A slab grows this
// step by thickness afterwards (see slabDepthOut), and the front cover adds
// one more thickness: the cap does not bound the frontmost point.
function fittedGap(gap, maxRank) {
  const rank = finiteOr(maxRank);
  const steps = Math.max(1, (rank === null ? 1 : Math.floor(rank)) + 1);
  return Math.min(gapUnits(gap), LAYER_DEPTH_CAP / steps);
}

// Outward depth of a REAR cover: rank counts this face's windows with a
// smaller stackingOrder; the stack floats one step off the plane and the
// outermost rear lands exactly on cap + epsilon when it does not fit (gap 0:
// all on +epsilon). A slab uses slabDepthOut instead.
function layerDepthOut(rank, step) {
  const mine = finiteOr(rank);
  const gap = finiteOr(step);
  if (mine === null || gap === null) {
    return LAYER_EPSILON;
  }
  return (mine + 1) * gap + LAYER_EPSILON;
}

// Outward depth of one slab layer's REAR cover: the base stair plus one
// thickness per rank, so the rear-to-rear step is fittedGap + t and the front
// cover of one quad sits exactly fittedGap behind the next rear outward:
//   rear(r)  = (r + 1) * (fittedGap + t) + epsilon
//   front(r) = rear(r) + t
//   rear(r+1) - front(r) = fittedGap
// The cap in fittedGap bounds rear() only; front() adds t on top (see
// LAYER_DEPTH_CAP). thickness 0 or garbage keeps the plain stair.
function slabDepthOut(rank, step, thickness) {
  const base = layerDepthOut(rank, step);
  const depth = finiteOr(thickness);
  const mine = finiteOr(rank);
  const gap = finiteOr(step);
  if (depth === null || depth <= 0 || mine === null || gap === null) {
    return base;
  }
  return base + (mine + 1) * depth;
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

// ---- globe lune: window quads on the ball -----------------------------
// Face-local px (x, y; origin at the face centre, y UP) -> the point the SAME
// grab px lands on when the lune mesh maps the face texture onto the sphere.
// The face node frame puts the sphere centre at (0, 0, -R) and the lune
// generator maps texture px LINEARLY to angles: the lune spans its own width,
// W/R rad, so one grab px owns 1/R rad (x/R). The gap lives in the sphere
// radius, never in the lune span. Latitude = y/H * 2*halfSpan: every
// longitude shares the band's vertical span, so the desktop is stretched on
// purpose. A very large window's corners still float off the curve (a quad is
// flat by construction).
// normal is the outward radial unit (the quad's local +Z) and position is the
// quad centre in the face frame. A quad is FLAT: its centre hugs the ball,
// its corners float off it (inherent to a flat quad on a sphere).
// Degenerate input answers radius 0 so the caller keeps the flat placement.
function globeLayerPlacement(faceX, faceY, faceHeight, radius, halfSpan) {
  const r = finiteOr(radius);
  if (r === null || r <= 0) {
    return {
      azimuth: 0,
      latitude: 0,
      radius: 0,
      normal: {
        x: 0,
        y: 0,
        z: 1
      },
      position: {
        x: 0,
        y: 0,
        z: 0
      }
    };
  }
  const x = finiteOr(faceX) === null ? 0 : Number(faceX);
  const y = finiteOr(faceY) === null ? 0 : Number(faceY);
  const height = finiteOr(faceHeight);
  const span = finiteOr(halfSpan);
  // A garbage/zero band would collapse the placement onto the equator: keep
  // the mesh's own maximum latitude as the safe answer.
  const latitudeSpan = span === null || span <= 0 ? Math.PI / 4 : Math.min(Math.PI / 2 * 0.999, span);
  const azimuth = x / r;
  const latitude = height === null || height <= 0 ? 0 : y / height * 2 * latitudeSpan;
  const sinLatitude = Math.sin(latitude);
  const cosLatitude = Math.cos(latitude);
  const normal = {
    x: Math.sin(azimuth) * cosLatitude,
    y: sinLatitude,
    z: Math.cos(azimuth) * cosLatitude
  };
  return {
    azimuth: azimuth,
    latitude: latitude,
    radius: r,
    normal: normal,
    position: {
      x: r * normal.x,
      y: r * normal.y,
      z: r * normal.z - r
    }
  };
}

// Flat/tangent placement of every shape: the quad lies on the plane tangent
// to the face CENTRE (the face node's own XY plane, z = 0) and keeps its +Z
// normal there. Sphere, cylinder, star and polygon all answer this when
// WindowLayerDeform is off.
function planeLayerPlacement(faceX, faceY) {
  const x = finiteOr(faceX);
  const y = finiteOr(faceY);
  return {
    position: {
      x: x === null ? 0 : x,
      y: y === null ? 0 : y,
      z: 0
    },
    normal: {
      x: 0,
      y: 0,
      z: 1
    }
  };
}

// ---- cylinder arc: window quads on the drum ---------------------------
// Face-local px -> the SAME point the arc mesh maps that grab px to:
// phi = x/R with the node on the drum and the axis at (0, 0, -R), so
//   position = (R sin phi, y, R cos phi - R), normal = (sin phi, 0, cos phi).
// Latitude is free (the drum does not bend vertically). Degenerate radius
// answers radius 0 and the flat placement, like the globe helper.
function cylinderLayerPlacement(faceX, faceY, radius) {
  const r = finiteOr(radius);
  const x = finiteOr(faceX);
  const y = finiteOr(faceY);
  if (r === null || r <= 0) {
    return {
      azimuth: 0,
      radius: 0,
      normal: {
        x: 0,
        y: 0,
        z: 1
      },
      position: {
        x: x === null ? 0 : x,
        y: y === null ? 0 : y,
        z: 0
      }
    };
  }
  const azimuth = (x === null ? 0 : x) / r;
  const sin = Math.sin(azimuth);
  const cos = Math.cos(azimuth);
  return {
    azimuth: azimuth,
    radius: r,
    normal: {
      x: sin,
      y: 0,
      z: cos
    },
    position: {
      x: r * sin,
      y: y === null ? 0 : y,
      z: r * cos - r
    }
  };
}

// ---- star panels: window quads on the fold ----------------------------
// One desktop is folded along the face centre (local x = 0). Two layouts,
// the same crease the desktop and the panel mesh use:
//   folded (inverted V): x' = cos(tent)*px, z' = depth*(|px|/halfW - 1)
//     with depth = halfW*sin(tent): outer ends on the panel plane (z' = 0),
//     the crease `depth` towards the axis.
//   point (one panel per star point): x' = sin(point/2)*px,
//     z' = -cos(point/2)*|px|: crease at the outer point (z' = 0), the ends
//     on the two inner sides.
// px is face-local px (the SAME px the face texture maps), y stays vertical.
// The normal is the OUTWARD unit of the half the point falls on; on the
// crease itself the bisector +Z is the safe answer. Null on degenerate input.
const STAR_LAYER_MAX_TENT = 80;

// Local surface of one half of a FOLDED (inverted V) star panel.
function foldedHalfSurface(x, halfWidth, angleDegrees) {
  const tent = Math.min(STAR_LAYER_MAX_TENT, Math.max(0, angleDegrees)) * Math.PI / 180;
  const sine = Math.sin(tent);
  const cosine = Math.cos(tent);
  const sign = x < 0 ? -1 : 1;
  return {
    x: cosine * x,
    z: halfWidth * sine * (Math.abs(x) / halfWidth - 1),
    nx: x === 0 ? 0 : -sign * sine,
    nz: x === 0 ? 1 : cosine
  };
}

// Local surface of one half of a POINT star panel (crease on the point).
function pointHalfSurface(x, angleDegrees) {
  const half = Math.min(89, Math.max(0, angleDegrees)) * Math.PI / 360;
  const sine = Math.sin(half);
  const cosine = Math.cos(half);
  const sign = x < 0 ? -1 : 1;
  return {
    x: sine * x,
    z: -cosine * Math.abs(x),
    nx: x === 0 ? 0 : sign * cosine,
    nz: x === 0 ? 1 : sine
  };
}

function starLayerSurface(faceX, faceY, faceWidth, faceHeight, pointPanels, angleDegrees) {
  const width = finiteOr(faceWidth);
  const height = finiteOr(faceHeight);
  const angle = finiteOr(angleDegrees);
  if (width === null || width <= 0 || height === null || height <= 0 || angle === null) {
    return null;
  }
  const x = finiteOr(faceX) === null ? 0 : Number(faceX);
  const y = finiteOr(faceY) === null ? 0 : Number(faceY);
  const local = pointPanels === true ? pointHalfSurface(x, angle) : foldedHalfSurface(x, width / 2, angle);
  return {
    position: {
      x: local.x,
      y: y,
      z: local.z
    },
    normal: {
      x: local.nx,
      y: 0,
      z: local.nz
    }
  };
}

// One layered window as a BENT quad on the folded star panel: the window is
// split at the crease (face px x = 0) into at most two flat quads, each on
// its own half, sharing the crease edge. UVs stay window-relative (0..1
// across the rect), so the texture crop still applies; a window centred on
// the crease spans u 0..0.5 / 0.5..1. The rect is clamped to the panel so a
// layer never pokes outside its half. The caller shifts the whole patch out
// along the face +Z by its rank depth (a PARALLEL ladder: the per-half gap is
// depth*cos(fold) and grows a tangential shear, never a coplanar layer).
// Empty arrays on degenerate input.
// rect {x, y, w, h} in face px, face {w, h}, layout {pointPanels, angle}.
function starLayerPatch(rect, face, layout) {
  const source = rect !== null && rect !== undefined ? rect : {};
  const panel = face !== null && face !== undefined ? face : {};
  const mode = layout !== null && layout !== undefined ? layout : {};
  const faceW = finiteOr(panel.w);
  const faceH = finiteOr(panel.h);
  const w = finiteOr(source.w);
  const h = finiteOr(source.h);
  const lx = finiteOr(source.x);
  const ly = finiteOr(source.y);
  const pointPanels = mode.pointPanels === true;
  const angleDegrees = finiteOr(mode.angle);
  const empty = {
    positions: [],
    normals: [],
    uvs: [],
    indexes: []
  };
  if (faceW === null || faceW <= 0 || faceH === null || faceH <= 0 || w === null || w <= 0 || h === null || h <= 0 || lx === null || ly === null || angleDegrees === null) {
    return empty;
  }
  const halfWidth = faceW / 2;
  const left = lx - w / 2;
  const right = lx + w / 2;
  const x0 = Math.max(-halfWidth, Math.min(halfWidth, left));
  const x1 = Math.max(-halfWidth, Math.min(halfWidth, right));
  if (x1 <= x0) {
    return empty;
  }
  const y0 = ly - h / 2;
  const y1 = ly + h / 2;
  const ranges = [];
  if (x0 < 0) {
    ranges.push([x0, Math.min(x1, 0)]);
  }
  if (x1 > 0) {
    ranges.push([Math.max(x0, 0), x1]);
  }
  const positions = [];
  const normals = [];
  const uvs = [];
  const indexes = [];
  for (const range of ranges) {
    const a = range[0];
    const b = range[1];
    if (b - a <= 0) {
      continue;
    }
    const normal = starLayerSurface((a + b) / 2, 0, faceW, faceH, pointPanels, angleDegrees).normal;
    const base = positions.length;
    const corners = [{
      x: a,
      y: y0
    }, {
      x: b,
      y: y0
    }, {
      x: b,
      y: y1
    }, {
      x: a,
      y: y1
    }];
    for (const corner of corners) {
      const surface = starLayerSurface(corner.x, corner.y, faceW, faceH, pointPanels, angleDegrees);
      positions.push(Qt.vector3d(surface.position.x, surface.position.y, surface.position.z));
      normals.push(Qt.vector3d(normal.x, normal.y, normal.z));
      uvs.push(Qt.vector2d((corner.x - left) / w, (corner.y - (ly - h / 2)) / h));
    }
    indexes.push(base, base + 1, base + 2, base, base + 2, base + 3);
  }
  return {
    positions: positions,
    normals: normals,
    uvs: uvs,
    indexes: indexes
  };
}

// ---- curved patches: one window bent on the ball / drum ---------------
// A layered window on a curved face is a SUBDIVIDED surface patch, not a flat
// quad: the window rect (face px) is clamped to the face, cut into cols x
// rows cells and every vertex goes to the surface with the SAME mapping the
// face mesh uses (globe: longitude = px/R, latitude = py/H*2*halfSpan; drum:
// phi = px/R). Normals are the radial unit of the
// surface, so the content bends with it and stays lit like the face. UVs stay
// relative to the UNCROPPED rect, so the capture crop still applies and a
// clamped rect crops the window instead of stretching it (same rule as the
// star patch). The caller translates the whole patch by its rank depth along
// the outward normal at the window centre: one shared direction never
// intersects the copy below, so overlapping layers still sort.
const LAYER_PATCH_COL_PX = 120;
const LAYER_PATCH_ROW_PX = 240;
const LAYER_PATCH_MAX_COLS = 16;
const LAYER_PATCH_MAX_ROWS = 8;

// Tessellation of one window patch: one column per 120 px and one row per
// 240 px of the window, clamped to 16 x 8 (a 1920 px window is 16 columns, a
// 1080 px one 5 rows: the chord error on the factory sphere stays under a
// pixel there). Cost: one small ProceduralMesh per window, (cols+1)*(rows+1)
// vertices, rebuilt only when the rect, the face size or the radius/span
// changes (pure bindings), never per frame.
function layerPatchBudget(windowWidth, windowHeight) {
  const w = finiteOr(windowWidth);
  const h = finiteOr(windowHeight);
  const cols = w === null || w <= 0 ? 1 : Math.min(LAYER_PATCH_MAX_COLS, Math.max(1, Math.ceil(w / LAYER_PATCH_COL_PX)));
  const rows = h === null || h <= 0 ? 1 : Math.min(LAYER_PATCH_MAX_ROWS, Math.max(1, Math.ceil(h / LAYER_PATCH_ROW_PX)));
  return {
    cols: cols,
    rows: rows
  };
}

function emptyPatch() {
  return {
    positions: [],
    normals: [],
    uvs: [],
    indexes: []
  };
}

// One curved window patch; mode "sphere" or "cylinder". The rect is clamped
// to the face on both axes, so the patch can never leave its face (the face
// texture spans exactly [-W/2, W/2] x [-H/2, H/2]); a rect that misses the
// face, a degenerate size or a radius <= 0 answers EMPTY arrays (the caller
// keeps the flat placement).
// Clamped rect + unclamped UV frame of one window, or null when the inputs
// are degenerate or the rect misses the face. Split out of curvedLayerPatch
// so the patch builder stays a flat grid loop.
function patchBounds(rect, face) {
  const source = rect !== null && rect !== undefined ? rect : {};
  const panel = face !== null && face !== undefined ? face : {};
  const faceW = finiteOr(panel.w);
  const faceH = finiteOr(panel.h);
  const w = finiteOr(source.w);
  const h = finiteOr(source.h);
  const lx = finiteOr(source.x);
  const ly = finiteOr(source.y);
  if (faceW === null || faceW <= 0 || faceH === null || faceH <= 0 || w === null || w <= 0 || h === null || h <= 0 || lx === null || ly === null) {
    return null;
  }
  const left = lx - w / 2;
  const bottom = ly - h / 2;
  const x0 = Math.max(-faceW / 2, left);
  const x1 = Math.min(faceW / 2, left + w);
  const y0 = Math.max(-faceH / 2, bottom);
  const y1 = Math.min(faceH / 2, bottom + h);
  if (x1 <= x0 || y1 <= y0) {
    return null;
  }
  return { faceW: faceW, faceH: faceH, w: w, h: h, left: left, bottom: bottom, x0: x0, x1: x1, y0: y0, y1: y1 };
}

function curvedLayerPatch(rect, face, layout, mode) {
  const bounds = patchBounds(rect, face);
  const config = layout !== null && layout !== undefined ? layout : {};
  const radius = finiteOr(config.radius);
  if (bounds === null || radius === null || radius <= 0) {
    return emptyPatch();
  }
  const faceH = bounds.faceH;
  const w = bounds.w;
  const h = bounds.h;
  const left = bounds.left;
  const bottom = bounds.bottom;
  const x0 = bounds.x0;
  const x1 = bounds.x1;
  const y0 = bounds.y0;
  const y1 = bounds.y1;
  const onSphere = mode === "sphere";
  const halfSpan = finiteOr(config.halfSpan);
  const budget = layerPatchBudget(w, h);
  const cols = budget.cols;
  const rows = budget.rows;
  const rowLength = cols + 1;
  const positions = [];
  const normals = [];
  const uvs = [];
  const indexes = [];
  for (let j = 0; j <= rows; ++j) {
    const y = y0 + (y1 - y0) * (j / rows);
    for (let i = 0; i <= cols; ++i) {
      const x = x0 + (x1 - x0) * (i / cols);
      const point = onSphere ? globeLayerPlacement(x, y, faceH, radius, halfSpan) : cylinderLayerPlacement(x, y, radius);
      positions.push(Qt.vector3d(point.position.x, point.position.y, point.position.z));
      normals.push(Qt.vector3d(point.normal.x, point.normal.y, point.normal.z));
      uvs.push(Qt.vector2d((x - left) / w, (y - bottom) / h));
    }
  }
  for (let j = 0; j < rows; ++j) {
    for (let i = 0; i < cols; ++i) {
      const a = j * rowLength + i;
      const b = a + rowLength;
      const c = a + 1;
      const d = b + 1;
      // i then j: d/dx x d/dy is the outward normal on the lune and the arc,
      // so both triangles wind CCW seen from outside.
      indexes.push(a, c, b, c, d, b);
    }
  }
  return {
    positions: positions,
    normals: normals,
    uvs: uvs,
    indexes: indexes
  };
}

// Globe lune: sphere centre at (0, 0, -R) in the face frame, radial normals.
function globeLayerPatch(rect, face, layout) {
  return curvedLayerPatch(rect, face, layout, "sphere");
}

// Drum: axis at (0, 0, -R), phi = px/R, radial normals, y vertical.
function cylinderLayerPatch(rect, face, layout) {
  return curvedLayerPatch(rect, face, layout, "cylinder");
}

// ---- slab covers: front cover and edge rim of one patch ---------------
// One patch vertex pushed out along its own normal: the single source of the
// slab displacement, shared by the front cover and the rim walls, so a cover
// and its wall always meet on the same line.
function offsetPoint(position, normal, distance) {
  return Qt.vector3d(position.x + normal.x * distance, position.y + normal.y * distance, position.z + normal.z * distance);
}

// Patch arrays behind the null/absent guards both slab builders share: a
// missing part answers an empty array, so the callers only test lengths.
function patchParts(patch) {
  const source = patch !== null && patch !== undefined ? patch : {};
  return {
    positions: source.positions !== undefined && source.positions !== null ? source.positions : [],
    normals: source.normals !== undefined && source.normals !== null ? source.normals : [],
    uvs: source.uvs !== undefined && source.uvs !== null ? source.uvs : [],
    indexes: source.indexes !== undefined && source.indexes !== null ? source.indexes : []
  };
}

// The whole patch pushed out along its vertex normals: the FRONT cover of a
// slab, in the same pose as the rear patch (the caller only adds the rank
// offset). UVs, normals and indexes are copied untouched: the depth introduces
// no new UV, so both covers show the same capture. distance 0 is an identity
// copy; a patch without positions (or with a normals array that does not match
// them) answers EMPTY arrays, like every generator here.
function patchOffset(patch, distance) {
  const parts = patchParts(patch);
  if (parts.positions.length === 0 || parts.normals.length !== parts.positions.length) {
    return emptyPatch();
  }
  const requested = finiteOr(distance);
  const depth = requested === null ? 0 : requested;
  const shifted = [];
  for (let i = 0; i < parts.positions.length; ++i) {
    shifted.push(offsetPoint(parts.positions[i], parts.normals[i], depth));
  }
  return {
    positions: shifted,
    normals: parts.normals.slice(),
    uvs: parts.uvs.slice(),
    indexes: parts.indexes.slice()
  };
}

// One edge wall of a FLAT slab as a four-vertex quad in the wall's local
// frame, with capture-relative UVs (0..1 across the window). The old
// "#Rectangle" had no per-edge UV, so it needed its own Texture per wall;
// baking the UVs here lets the four walls share the front cover's cropped
// Texture (ONE capture per layer) and compose the bbox crop for free.
// Local axes match the old 100x100 #Rectangle scaled by thickness/100:
//   vertical   (left/right): x = slab depth (-t/2..t/2), y = -50..50
//   horizontal (top/bottom): x = -50..50, y = slab depth (-t/2..t/2)
// The caller keeps the same position and rotation, so local x (or y) maps to
// the slab depth through the parent's z scale (1 unit = 1 px there).
// Winding is CCW seen from local -Z, matching the stored normal (0,0,-1);
// the four rotations turn that into the outward wall normal (NoCulling is
// still required by the mirror's inverted scale). UVs: left samples u 0..t/W
// (u=0 at the front border), right 1-t/W..1; top v 1-t/H..1, bottom 0..t/H.
// Degenerate input answers empty arrays.
function slabWallGeometry(edge, thickness, faceWidth, faceHeight) {
  const empty = {
    positions: [],
    normals: [],
    uvs: [],
    indexes: []
  };
  const t = finiteOr(thickness);
  const w = finiteOr(faceWidth);
  const h = finiteOr(faceHeight);
  if (t === null || t <= 0 || w === null || w <= 0 || h === null || h <= 0) {
    return empty;
  }
  const vertical = edge === "left" || edge === "right";
  if (!vertical && edge !== "top" && edge !== "bottom") {
    return empty;
  }
  const half = t / 2;
  const corners = vertical ? [[-half, -50], [-half, 50], [half, 50], [half, -50]] : [[-50, -half], [-50, half], [50, half], [50, -half]];
  const positions = [];
  const uvs = [];
  for (const corner of corners) {
    const x = corner[0];
    const y = corner[1];
    positions.push(Qt.vector3d(x, y, 0));
    if (vertical) {
      const u = edge === "left" ? (x + half) / w : 1 - (half - x) / w;
      uvs.push(Qt.vector2d(u, (y + 50) / 100));
    } else {
      const v = edge === "top" ? 1 - (half - y) / h : (y + half) / h;
      uvs.push(Qt.vector2d((x + 50) / 100, v));
    }
  }
  const normal = Qt.vector3d(0, 0, -1);
  return {
    positions: positions,
    normals: [normal, normal, normal, normal],
    uvs: uvs,
    indexes: [0, 1, 2, 0, 2, 3]
  };
}

// Length below which an edge (or a cross product) counts as degenerate, px.
const RIM_EPSILON = 1e-9;

// Wall normal of one boundary edge: the edge direction crossed with the vertex
// normal, i.e. the unit perpendicular to the edge that lies in the tangent
// plane and points AWAY from the patch. That is also the winding the quad
// below is stored with (a, b, b', a' seen from outside), so shading and
// culling agree. An edge parallel to its normal degenerates the cross: the
// vertex normal is the safe answer.
function rimEdgeNormal(ux, uy, uz, normal) {
  const cx = uy * normal.z - uz * normal.y;
  const cy = uz * normal.x - ux * normal.z;
  const cz = ux * normal.y - uy * normal.x;
  const length = Math.hypot(cx, cy, cz);
  if (Number.isNaN(length) || length <= RIM_EPSILON) {
    return normal;
  }
  return Qt.vector3d(cx / length, cy / length, cz / length);
}

// Push every element of a fixed-size quad record onto a patch array (this
// engine has no call spread).
function pushAll(target, values) {
  for (const value of values) {
    target.push(value);
  }
}

// Unordered key of one edge, lower index first, so a record survives the
// direction the triangles store.
function edgeKey(a, b) {
  return a < b ? a + ":" + b : b + ":" + a;
}

// Boundary bookkeeping of one patch: one record per unordered edge plus the
// traversal order, so the rim output is deterministic (the patches wind CCW
// from outside, so that order runs along the boundary loop).
function boundaryEdges(indexes) {
  const edges = {};
  const order = [];
  for (let t = 0; t + 2 < indexes.length; t += 3) {
    const corners = [indexes[t], indexes[t + 1], indexes[t + 2]];
    for (let k = 0; k < 3; ++k) {
      const a = corners[k];
      const b = corners[(k + 1) % 3];
      const key = edgeKey(a, b);
      const seen = edges[key];
      if (seen === undefined) {
        edges[key] = {
          a: a,
          b: b,
          count: 1
        };
        order.push(key);
      } else {
        seen.count += 1;
      }
    }
  }
  return { edges: edges, order: order };
}

// Unit direction of one edge, or null when it is collapsed: a NaN length
// counts as degenerate, like a zero one.
function unitEdgeDirection(pa, pb) {
  const dx = pb.x - pa.x;
  const dy = pb.y - pa.y;
  const dz = pb.z - pa.z;
  const length = Math.hypot(dx, dy, dz);
  if (Number.isNaN(length) || length <= RIM_EPSILON) {
    return null;
  }
  return { x: dx / length, y: dy / length, z: dz / length };
}

// Wall quad corners of one edge: rear a/b, then the copies pushed out along
// their own normals (the same offsetPoint the front cover uses), so a cover
// and its wall always meet on the same line.
function rimQuadPositions(pa, pb, na, nb, thickness) {
  return [offsetPoint(pa, na, 0), offsetPoint(pb, nb, 0), offsetPoint(pb, nb, thickness), offsetPoint(pa, na, thickness)];
}

// One outward wall normal per corner, in (a, b, b', a') order.
function rimQuadNormals(direction, na, nb) {
  return [rimEdgeNormal(direction.x, direction.y, direction.z, na), rimEdgeNormal(direction.x, direction.y, direction.z, nb), rimEdgeNormal(direction.x, direction.y, direction.z, nb), rimEdgeNormal(direction.x, direction.y, direction.z, na)];
}

// Capture UVs of the two edge ends, copied untouched: the bent rim is NOT a
// folded stripe. Both ends of a boundary edge carry the same capture UV (a
// patch border line, or the same point), so the wall repeats that 1 px line
// across the whole thickness t; it reads as the edge material rather than a
// folded continuation of the face. A patch without UVs answers 0,0.
function rimQuadUvs(uvs, positions, a, b) {
  const hasUvs = uvs.length === positions.length;
  const uvA = hasUvs ? uvs[a] : Qt.vector2d(0, 0);
  const uvB = hasUvs ? uvs[b] : Qt.vector2d(0, 0);
  return [uvA, uvB, uvB, uvA];
}

// Append the wall quad of one boundary edge in two triangles; skips a shared
// edge (interior), an out-of-range corner and a collapsed edge.
function appendRimQuad(rim, edge, parts, thickness) {
  if (edge.count !== 1) {
    return;
  }
  const a = edge.a;
  const b = edge.b;
  if (a < 0 || b < 0 || a >= parts.positions.length || b >= parts.positions.length) {
    return;
  }
  const pa = parts.positions[a];
  const pb = parts.positions[b];
  const na = parts.normals[a];
  const nb = parts.normals[b];
  const direction = unitEdgeDirection(pa, pb);
  if (direction === null) {
    return;
  }
  const base = rim.positions.length;
  pushAll(rim.positions, rimQuadPositions(pa, pb, na, nb, thickness));
  pushAll(rim.normals, rimQuadNormals(direction, na, nb));
  pushAll(rim.uvs, rimQuadUvs(parts.uvs, parts.positions, a, b));
  rim.indexes.push(base, base + 1, base + 2, base, base + 2, base + 3);
}

// Quantised geometric point key for the crease dedupe below: two patch halves
// that share an edge in space (the star fold at x = 0) compute identical
// corners, so their two walls would be coincident with opposite normals and
// blend twice.
const RIM_POINT_QUANTUM = 1e-4;

function rimPointKey(point) {
  const q = 1 / RIM_POINT_QUANTUM;
  return Math.round(point.x * q) + "," + Math.round(point.y * q) + "," + Math.round(point.z * q);
}

function rimGeometricEdgeKey(pa, pb) {
  const a = rimPointKey(pa);
  const b = rimPointKey(pb);
  return a < b ? a + "|" + b : b + "|" + a;
}

// Edge walls (rim) of one BENT window layer (sphere, drum, star half), where
// the four flat SlabWall rectangles cannot follow the curve: every edge used
// by exactly one triangle becomes a quad (a, b, b', a'). A geometric edge
// shared by two boundary records (the star fold's coincident crease, one per
// half) is skipped on both sides: it is an interior seam, not an outer edge.
// Degenerate input (no patch, closed surface, collapsed edge, bad normals)
// answers EMPTY arrays.
function edgeRimPatch(patch, thickness) {
  const parts = patchParts(patch);
  const requested = finiteOr(thickness);
  if (parts.positions.length === 0 || parts.normals.length !== parts.positions.length || parts.indexes.length < 3 || requested === null || requested <= 0) {
    return emptyPatch();
  }
  const boundary = boundaryEdges(parts.indexes);
  const shared = {};
  for (const key of boundary.order) {
    const edge = boundary.edges[key];
    if (edge.count !== 1 || edge.a < 0 || edge.b < 0 || edge.a >= parts.positions.length || edge.b >= parts.positions.length) {
      continue;
    }
    const geometric = rimGeometricEdgeKey(parts.positions[edge.a], parts.positions[edge.b]);
    shared[geometric] = (shared[geometric] === undefined ? 0 : shared[geometric]) + 1;
  }
  const rim = emptyPatch();
  for (const key of boundary.order) {
    const edge = boundary.edges[key];
    if (edge.count !== 1 || edge.a < 0 || edge.b < 0 || edge.a >= parts.positions.length || edge.b >= parts.positions.length) {
      continue;
    }
    if (shared[rimGeometricEdgeKey(parts.positions[edge.a], parts.positions[edge.b])] > 1) {
      continue;
    }
    appendRimQuad(rim, edge, parts, requested);
  }
  return rim;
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
// on degenerate input.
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