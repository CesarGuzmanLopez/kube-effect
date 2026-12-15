/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Rim walls of a bent window layer: boundary detection and extrusion.
.import "./layerCoerce.js" as Coerce
.import "./layerPatch.js" as Patch
.import "./layerSlab.js" as Slab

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
  return [Slab.offsetPoint(pa, na, 0), Slab.offsetPoint(pb, nb, 0), Slab.offsetPoint(pb, nb, thickness), Slab.offsetPoint(pa, na, thickness)];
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
  const parts = Slab.patchParts(patch);
  const requested = Coerce.finiteOr(thickness);
  if (parts.positions.length === 0 || parts.normals.length !== parts.positions.length || parts.indexes.length < 3 || requested === null || requested <= 0) {
    return Patch.emptyPatch();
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
  const rim = Patch.emptyPatch();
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
