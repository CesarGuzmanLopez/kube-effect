
/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

.import "../common/geometry/layerGeometry.js" as LayerGeometry

// Pure cap mesh generators behind CapMesh.qml: inscribed N-gon, corner chord
// ring, drum lid (a plain disc on the plate, or the wall's own columns on the
// drum), folded-star gear and point-star lid. Contract: flat XZ mesh at
// y = 0 centred on the node origin, normals (0, 1, 0), CCW fan from +Y,
// planar UVs 0.5 + x/(2*uvRadius) and 0.5 + z/(2*uvRadius). halfHeight only
// guards validity; the node offsets each cap. Degenerate input answers EMPTY
// arrays.

// Finite guard for raw kwinrc entries, which can arrive as strings.
const isFiniteNumber = LayerGeometry.isFiniteNumber;

// betaFace an ulp below halfStep would emit a sliver triangle; this snaps it
// onto the inscribed N-gon.
const CAP_BETA_TOL = 1e-9;

// A ring span within this of its slot is glued: the faces share their
// boundary column and it is emitted once (no zero-length segment).
const RING_GLUE_TOL = 1e-9;

// Triangle fan shared by every generator: centre vertex 0 plus m ring
// vertices at azimuths `alphas` on radii `radii` (one number or one per
// vertex), CCW from +Y.
function capFanGeometry(radii, alphas, uvRadius) {
  const m = alphas.length;
  const positions = [];
  const normals = [];
  const uvs = [];
  const indexes = [];
  const perVertex = Array.isArray(radii);
  const uvScale = Number(uvRadius);

  positions.push(Qt.vector3d(0, 0, 0));
  normals.push(Qt.vector3d(0, 1, 0));
  uvs.push(Qt.vector2d(0.5, 0.5));
  for (let i = 0; i < m; ++i) {
    const rho = perVertex ? Number(radii[i]) : Number(radii);
    const x = rho * Math.sin(alphas[i]);
    const z = rho * Math.cos(alphas[i]);
    positions.push(Qt.vector3d(x, 0, z));
    normals.push(Qt.vector3d(0, 1, 0));
    uvs.push(Qt.vector2d(0.5 + x / (2 * uvScale), 0.5 + z / (2 * uvScale)));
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


// Cap ring of the polygon solid on the real face corners: the inscribed
// N-gon (edge midpoints on the face azimuth grid) when the faces touch, else
// the 2n corner vertices joined by straight gap chords. The ring seals the
// faces, not the displacement gaps; both branches meet at zero displacement.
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
  return capFanGeometry(rho, alphas, rho);
}

// Gear lid of the folded star ring (3-4 desktops and every odd count): the
// cross-section walks the WALL, not just the ring. Per panel it visits the crease (innerRadius, at
// the panel-centre azimuth), the panel corner (cornerRadius, cornerAngle from
// the centre), the ring corner (outerRadius, joint azimuth) and the next
// panel's near corner, so the lid stays flush with every panel edge and still
// closes the gap between them. Glued panels (corner == ring vertex) collapse
// to the plain 2N gear. Same conventions as the other caps.
function capGearGeometry(creaseRadius, jointRadius, cornerRadius, cornerAngle, sides, halfHeight) {
  const inner = Number(creaseRadius);
  const outer = Number(jointRadius);
  const corner = Number(cornerRadius);
  const angle = Number(cornerAngle);
  const rawSides = Number(sides);
  const h = Number(halfHeight);
  if (!isFiniteNumber(inner) || inner <= 0 || !isFiniteNumber(outer) || outer <= 0 || inner >= outer || !isFiniteNumber(corner) || corner <= 0 || corner > outer + 1e-6 || !isFiniteNumber(angle) || angle <= 0 || !isFiniteNumber(h) || h <= 0 || !isFiniteNumber(rawSides) || Math.floor(rawSides) < 3) {
    return {
      positions: [],
      normals: [],
      uvs: [],
      indexes: []
    };
  }
  const n = Math.floor(rawSides);
  const step = (2 * Math.PI) / n;
  const half = Math.PI / n;
  const cornerOffset = Math.min(half, angle);
  const alphas = [];
  const radii = [];
  const push = (alpha, rho) => {
    const last = alphas.length - 1;
    // A glued panel's corner IS the ring vertex: keep one of them.
    if (last >= 0 && Math.abs(alpha - alphas[last]) < 1e-9 && Math.abs(rho - radii[last]) < 1e-6) {
      return;
    }
    alphas.push(alpha);
    radii.push(rho);
  };
  for (let k = 0; k < n; ++k) {
    push(step * k, inner);
    push(step * k + cornerOffset, corner);
    push(step * k + half, outer);
    push(step * (k + 1) - cornerOffset, corner);
  }
  return capFanGeometry(radii, alphas, outer);
}

// Star lid of the point-per-panel branch (even counts 6+): a 2N-vertex fan
// alternating the outline's outer points and inner notches. The outer points
// sit on the azimuth grid (panel centres), so the lid edge coincides with
// the panel edges and the solid closes on the wall. Same conventions as the
// other caps.
function capStarGeometry(outerRadius, innerRadius, points, halfHeight) {
  const outer = Number(outerRadius);
  const inner = Number(innerRadius);
  const rawPoints = Number(points);
  const h = Number(halfHeight);
  if (!isFiniteNumber(outer) || outer <= 0 || !isFiniteNumber(inner) || inner <= 0 || inner >= outer || !isFiniteNumber(h) || h <= 0 || !isFiniteNumber(rawPoints) || Math.floor(rawPoints) < 3) {
    return {
      positions: [],
      normals: [],
      uvs: [],
      indexes: []
    };
  }
  const n = Math.floor(rawPoints);
  const step = (2 * Math.PI) / n;
  const alphas = [];
  const radii = [];
  for (let k = 0; k < n; ++k) {
    alphas.push(step * k);
    radii.push(outer);
    alphas.push(step * (k + 0.5));
    radii.push(inner);
  }
  return capFanGeometry(radii, alphas, outer);
}

// Azimuths of a closing ring built from the WALL it caps, in wall order:
// every face contributes the same columns as its arc mesh (span = W/R around
// its own slot), so the ring vertices land on the wall's bottom row and the
// seam is watertight instead of leaving a sub-pixel crack at every face edge,
// while the ring still closes the whole turn over the desktop slits. Glued
// faces (gap 0) share their boundary column, emitted once. Values are radians
// in slot order and may start below 0 (sin/cos wrap).
// Input the caller cannot have measured (a span wider than its slot: faces
// would overlap) and degenerate numbers answer an EMPTY list, so a wrong
// radius can never fold the ring over itself.
function capRingAlphas(faces, faceWidth, radius, columns) {
  const count = Math.floor(Number(faces));
  const width = Number(faceWidth);
  const r = Number(radius);
  const segs = Math.floor(Number(columns));
  if (!isFiniteNumber(count) || count < 1 || !isFiniteNumber(width) || width <= 0 || !isFiniteNumber(r) || r <= 0 || !isFiniteNumber(segs) || segs < 1) {
    return [];
  }
  const slot = (2 * Math.PI) / count;
  const span = width / r;
  if (span > slot + RING_GLUE_TOL) {
    return [];
  }
  const glued = slot - span <= RING_GLUE_TOL;
  const alphas = [];
  for (let k = 0; k < count; ++k) {
    const last = glued ? segs - 1 : segs;
    for (let i = 0; i <= last; ++i) {
      alphas.push(k * slot + (i / segs - 0.5) * span);
    }
  }
  return alphas;
}

// Drum lid: the disc that closes the drum, with its rim on the wall's own arc
// columns (capRingAlphas) so the wall and the cap share their bottom edge and
// the silhouette follows the wall tessellation. Same fan/UV contract as
// capDiscGeometry; the radius is the drum radius, unchanged.
function capDrumGeometry(radius, faceWidth, faces, columns, halfHeight) {
  const r = Number(radius);
  const h = Number(halfHeight);
  const alphas = capRingAlphas(faces, faceWidth, r, columns);
  if (alphas.length < 3 || !isFiniteNumber(r) || r <= 0 || !isFiniteNumber(h) || h <= 0) {
    return {
      positions: [],
      normals: [],
      uvs: [],
      indexes: []
    };
  }
  return capFanGeometry(r, alphas, r);
}

// Disc in the XZ plane, fan-triangulated from the centre (closes the empty
// wedges of a polygon cap too). `segments` is one full turn: no half-step
// offset, and no wall to follow here (the floor plate, a bare lid).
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
  return capFanGeometry(r, alphas, r);
}
