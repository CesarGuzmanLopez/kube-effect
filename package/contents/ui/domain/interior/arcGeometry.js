
/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

.import "../common/geometry/layerGeometry.js" as LayerGeometry

// Pure cylinder arc generator behind CylinderArcMesh.qml; no KWin imports.

// Finite guard for raw kwinrc entries, which can arrive as strings.
const isFiniteNumber = LayerGeometry.isFiniteNumber;

// Garbage `segments` fallback; matches CYLINDER_SEGMENTS in core.js.
const FALLBACK_SEGMENTS = 64;

// One face-arc in its own frame: mid-point at the origin, drum axis at
// (0, 0, -R). Every face shares this mesh and is placed by
// rotate(azimuth) * (0, 0, R) with eulerRotation.y = azimuth, so each face
// keeps a distinct transparent-pass sort centroid. Grid: s in [0, W],
// t in [0, H].
//   phi = (s - W/2)/R; P = (R sin phi, t - H/2, R cos phi - R)
//   normal = (sin phi, 0, cos phi), radial outward; uv = (s/W, t/H)
// The arc measures exactly W on the surface, otherwise the texture
// compresses. #Rectangle conventions: bottom-left UV origin, CCW winding
// seen from outside. Non-finite or non-positive W/H/R answers EMPTY arrays
// (an empty ProceduralMesh draws nothing).
function cylinderArcGeometry(faceWidth, faceHeight, radius, segments) {
  const width = Number(faceWidth);
  const height = Number(faceHeight);
  const r = Number(radius);
  if (!isFiniteNumber(width) || !isFiniteNumber(height) || !isFiniteNumber(r) || width <= 0 || height <= 0 || r <= 0) {
    return {
      positions: [],
      normals: [],
      uvs: [],
      indexes: []
    };
  }
  const rawSegments = Number(segments);
  const segs = isFiniteNumber(rawSegments) ? Math.max(1, Math.floor(rawSegments)) : FALLBACK_SEGMENTS;

  const positions = [];
  const normals = [];
  const uvs = [];
  const indexes = [];

  for (let i = 0; i <= segs; ++i) {
    // Column i at arc-length s = W*i/segs; phi runs -theta/2..+theta/2, theta = W/R.
    const phi = ((width * i) / segs - width / 2) / r;
    const sine = Math.sin(phi);
    const cosine = Math.cos(phi);
    // Bottom (v = 0) then top (v = 1): column indexes are (2i, 2i + 1).
    positions.push(Qt.vector3d(r * sine, -height / 2, r * cosine - r), Qt.vector3d(r * sine, height / 2, r * cosine - r));
    normals.push(Qt.vector3d(sine, 0, cosine), Qt.vector3d(sine, 0, cosine));
    uvs.push(Qt.vector2d(i / segs, 0), Qt.vector2d(i / segs, 1));
  }

  for (let i = 0; i < segs; ++i) {
    const a = 2 * i; //     bottom, column i
    const b = a + 1; //     top,    column i
    const c = a + 2; //     bottom, column i + 1
    const d = a + 3; //     top,    column i + 1
    indexes.push(a, c, b, b, c, d);
  }

  return {
    positions: positions,
    normals: normals,
    uvs: uvs,
    indexes: indexes
  };
}
