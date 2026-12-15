/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Curved window patches: one window bent on the ball / drum.
.import "./layerCoerce.js" as Coerce
.import "./layerPlacement.js" as Placement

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
  const w = Coerce.finiteOr(windowWidth);
  const h = Coerce.finiteOr(windowHeight);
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
  const faceW = Coerce.finiteOr(panel.w);
  const faceH = Coerce.finiteOr(panel.h);
  const w = Coerce.finiteOr(source.w);
  const h = Coerce.finiteOr(source.h);
  const lx = Coerce.finiteOr(source.x);
  const ly = Coerce.finiteOr(source.y);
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
  const radius = Coerce.finiteOr(config.radius);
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
  const halfSpan = Coerce.finiteOr(config.halfSpan);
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
      const point = onSphere ? Placement.globeLayerPlacement(x, y, faceH, radius, halfSpan) : Placement.cylinderLayerPlacement(x, y, radius);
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
