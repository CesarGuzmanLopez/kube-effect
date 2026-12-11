
/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: CC0-1.0
*/

.import "../common/geometry/layerGeometry.js" as LayerGeometry

// Pure cap mesh generators behind CapMesh.qml. Contract: flat XZ mesh at
// y = 0 centred on the node origin, normals (0, 1, 0), CCW fan from +Y,
// UVs 0.5 + x/(2*rho) and 0.5 + z/(2*rho). halfHeight guards validity only;
// the node offsets each cap. Degenerate input answers EMPTY arrays.

// Finite guard for raw kwinrc entries, which can arrive as strings.
const isFiniteNumber = LayerGeometry.isFiniteNumber;

// Rounding can put betaFace a ulp below halfStep, emitting a sliver
// triangle; this tolerance collapses that case onto the inscribed N-gon.
const CAP_BETA_TOL = 1e-9;

// Triangle fan shared by both generators: centre vertex 0 plus m ring
// vertices at azimuths `alphas` on radius `rho`, CCW from +Y.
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

// Cap ring of the POLYGON solid on the real face corners: inscribed N-gon
// (n vertices, midpoints on the face azimuth grid) when the faces touch,
// else 2n corner vertices with straight gap chords. The ring stays inside
// every face plane and inside its own face width, so the cap seals faces,
// not the displacement gaps; the branches agree at zero displacement.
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
    // Faces separated: the real corner pair (a, +/- w/2) of each face.
    rho = Math.hypot(a, w / 2);
    for (let k = 0; k < n; ++k) {
      alphas.push(step * k - betaFace, step * k + betaFace);
    }
  }
  return capFanGeometry(rho, alphas);
}

// Disc of radius `radius` in the XZ plane, fan-triangulated from the
// centre (closes the empty wedges too). Same conventions as
// capPolygonGeometry; `segments` follows the arc mesh, no half-step offset.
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
