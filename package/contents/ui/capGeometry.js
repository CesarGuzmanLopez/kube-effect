.import "layerGeometry.js" as LayerGeometry

/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Pure cap mesh generators (ADR-027) behind CapMesh.qml, apart from
// constants.js so one file holds one responsibility. Contract: vertices in
// the XZ plane (y = 0) centred on the node origin, normals (0, 1, 0), fan
// CCW seen from +Y, UVs u = 0.5 + x/(2 rho), v = 0.5 + z/(2 rho). The +/-
// halfHeight offset belongs to the NODE: ONE flat mesh serves both caps
// (the bottom one rotated 180 deg about Z). Degenerate input answers EMPTY
// arrays, the safe mid-sync state.

// Finite guard for raw kwinrc entries: values can arrive as strings, so
// Number() first. Single source of the rule: layerGeometry.js.
const isFiniteNumber = LayerGeometry.isFiniteNumber;

// Azimuth tolerance for the touching-faces case: float rounding can push
// betaFace a single ulp below halfStep, which would emit two almost-
// duplicate ring vertices and a sliver triangle. betaFace >= halfStep - tol
// collapses that case onto the N-gon: ONE vertex per corner pair.
const CAP_BETA_TOL = 1e-9;

// Triangle fan shared by both generators: centre vertex 0 plus m ring
// vertices at azimuths `alphas` on radius `rho`; indexes (0, 1+i,
// 1+(i+1) mod m) wind CCW seen from +Y for increasing azimuth.
function capFanGeometry(rho, alphas) {
  const m = alphas.length;
  const positions = [];
  const normals = [];
  const uvs = [];
  const indexes = [];

  positions.push(Qt.vector3d(0, 0, 0));
  normals.push(Qt.vector3d(0, 1, 0));
  uvs.push(Qt.vector2d(0.5, 0.5));
  for (let i = 0; i < m; ++i) {
    const x = rho * Math.sin(alphas[i]);
    const z = rho * Math.cos(alphas[i]);
    positions.push(Qt.vector3d(x, 0, z));
    normals.push(Qt.vector3d(0, 1, 0));
    uvs.push(Qt.vector2d(0.5 + x / (2 * rho), 0.5 + z / (2 * rho)));
  }
  for (let i = 0; i < m; ++i) {
    indexes.push(0, 1 + i, 1 + ((i + 1) % m));
  }

  return {
    positions: positions,
    normals: normals,
    uvs: uvs,
    indexes: indexes
  };
}

// Cap ring of the POLYGON solid on the real FACE CORNERS (ADR-027). With
// a = apothem (the live faceDistance), w = faceWidth, step = 2*pi/n,
// halfStep = pi/n, betaFace = atan((w/2) / a):
// - betaFace >= halfStep - CAP_BETA_TOL (faces touch): inscribed N-gon,
//   rho = a / cos(halfStep), alpha = step * (k + 0.5) — n vertices, every
//   edge midpoint on a face plane and on the face azimuth grid.
// - otherwise (displacement separates the faces): face corners + straight
//   gap chords, rho = hypot(a, w/2), alpha = step*k +/- betaFace — 2n
//   vertices with strictly increasing azimuths: CCW fan, no duplicated
//   vertex, no degenerate triangle.
// The branches agree exactly at zero displacement (no jump). Invariants
// per face LOCAL frame: dot(v, n_k) <= a (no ring vertex past any face
// plane) and |dot(v, t_k)| <= w/2 (none past its own face corner); the gap
// chords lie INSIDE the planes, so the cap seals the faces, not the holes.
// Degenerate input (non-finite or <= 0 apothem/faceWidth/halfHeight,
// sides < 3) answers EMPTY arrays.
function capPolygonGeometry(apothem, faceWidth, sides, halfHeight) {
  const a = Number(apothem);
  const w = Number(faceWidth);
  const rawSides = Number(sides);
  const h = Number(halfHeight);
  if (!isFiniteNumber(a) || a <= 0 || !isFiniteNumber(w) || w <= 0 || !isFiniteNumber(h) || h <= 0 || !isFiniteNumber(rawSides) || Math.floor(rawSides) < 3) {
    return {
      positions: [],
      normals: [],
      uvs: [],
      indexes: []
    };
  }
  const n = Math.floor(rawSides);
  const step = (2 * Math.PI) / n;
  const halfStep = Math.PI / n;
  const betaFace = Math.atan(w / 2 / a);

  const alphas = [];
  let rho;
  if (betaFace >= halfStep - CAP_BETA_TOL) {
    // Faces touch: inscribed N-gon, edge midpoints on the face azimuth grid.
    rho = a / Math.cos(halfStep);
    for (let k = 0; k < n; ++k) {
      alphas.push(step * (k + 0.5));
    }
  } else {
    // Faces separated: two vertices per face, the real corners (a, +/- w/2)
    // in the face's local frame.
    rho = Math.hypot(a, w / 2);
    for (let k = 0; k < n; ++k) {
      alphas.push(step * k - betaFace, step * k + betaFace);
    }
  }
  return capFanGeometry(rho, alphas);
}

// Disc of radius `radius` in the XZ plane, fan-triangulated from the
// centre: the cylinder cap at any segment count (ADR-027: it closes the
// empty wedges too). Same conventions as capPolygonGeometry; `segments`
// follows the arc mesh so the silhouette matches the drum. No half-step
// offset: a disc is rotationally symmetric. Degenerate input (non-finite
// or <= 0 radius/halfHeight, segments < 3) answers EMPTY arrays.
function capDiscGeometry(radius, segments, halfHeight) {
  const r = Number(radius);
  const rawSegments = Number(segments);
  const h = Number(halfHeight);
  if (!isFiniteNumber(r) || r <= 0 || !isFiniteNumber(h) || h <= 0 || !isFiniteNumber(rawSegments) || Math.floor(rawSegments) < 3) {
    return {
      positions: [],
      normals: [],
      uvs: [],
      indexes: []
    };
  }
  const s = Math.floor(rawSegments);
  const step = (2 * Math.PI) / s;
  const alphas = [];
  for (let k = 0; k < s; ++k) {
    alphas.push(step * k);
  }
  return capFanGeometry(r, alphas);
}
