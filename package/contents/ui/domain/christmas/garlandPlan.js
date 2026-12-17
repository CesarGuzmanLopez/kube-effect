/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Pure garland geometry of the Christmas globe: plain numbers in and out
// (px, degrees), so the layout stays testable without a scene. The
// QML wrapper turns the results into Qt vectors.

.import "../common/geometry/hullGeometry.js" as Hull
.import "../common/geometry/floorGeometry.js" as FloorGeo

// Corners of the solid rim: a star footprint's 2N outline (the SAME polygon
// the floor, the lid and the ground draw; the footprint phase puts an outer
// point or an inner notch on +Z), a fine ring around the drum, or the
// polygon vertices for a flat solid.
function rimCorners(cylinderActive, cylinderRadius, rimInset, geometryCount, faceDistance, azimuth0, star) {
  const radii = star !== null && star !== undefined ? FloorGeo.starFootprintRadii(star.points, star.outer, star.inner, star.phase) : [];
  if (radii.length > 0) {
    // Footprint phase: alternating outer/inner from +Z.
    const step = 2 * Math.PI / radii.length;
    const out = [];
    for (let i = 0; i < radii.length; ++i) {
      out.push({ x: radii[i] * Math.sin(i * step), z: radii[i] * Math.cos(i * step) });
    }
    return out;
  }
  if (cylinderActive === true) {
    const n = 8;
    const r = Math.max(20, cylinderRadius * rimInset);
    const out = [];
    for (let i = 0; i < n; ++i) {
      const a = 2 * Math.PI * i / n;
      out.push({ x: Math.cos(a) * r, z: Math.sin(a) * r });
    }
    return out;
  }
  return Hull.polygonCorners(geometryCount, faceDistance, cylinderRadius, false, azimuth0);
}

// Helix bulb around the central tree: the radius follows the cone but
// never enters the tree's fitted half width (the widest silhouette the
// model can paint), with a small clearance.
function helixPos(index, bulbCount, treeHeight, floorY, treeHalfWidth) {
  const t = index / Math.max(1, bulbCount);
  const az = Math.PI * 5 * t;
  const cone = treeHeight * 0.30 * (1 - 0.82 * t);
  const outside = treeHalfWidth + treeHeight * 0.02;
  const radius = Math.max(cone, outside);
  return { x: Math.cos(az) * radius, y: floorY + treeHeight * (0.10 + 0.80 * t), z: Math.sin(az) * radius };
}

// One row spans two ADJACENT corners (the wall between them), pulled in by
// the rim inset so the poles stand inside the solid.
function rowCorner(row, which, corners, rowCount, rimInset) {
  const n = corners.length;
  if (n < 2) {
    return { x: 0, y: 0, z: 0 };
  }
  const start = Math.floor(n * Math.max(0, Math.min(rowCount - 1, row)) / Math.max(1, rowCount));
  const idx = (start + (which === 0 ? 0 : 1)) % n;
  const c = corners[idx];
  return { x: c.x * rimInset, y: 0, z: c.z * rimInset };
}

// Row frame: centre at the chord midpoint, local +X along the chord.
function rowCenterX(row, corners, rowCount, rimInset) {
  const a = rowCorner(row, 0, corners, rowCount, rimInset);
  const b = rowCorner(row, 1, corners, rowCount, rimInset);
  return (a.x + b.x) / 2;
}

function rowCenterZ(row, corners, rowCount, rimInset) {
  const a = rowCorner(row, 0, corners, rowCount, rimInset);
  const b = rowCorner(row, 1, corners, rowCount, rimInset);
  return (a.z + b.z) / 2;
}

function rowHalfSpan(row, corners, rowCount, rimInset) {
  const a = rowCorner(row, 0, corners, rowCount, rimInset);
  const b = rowCorner(row, 1, corners, rowCount, rimInset);
  return Math.max(20, Math.hypot(b.x - a.x, b.z - a.z) / 2);
}

function rowYaw(row, corners, rowCount, rimInset) {
  const a = rowCorner(row, 0, corners, rowCount, rimInset);
  const b = rowCorner(row, 1, corners, rowCount, rimInset);
  // A Y rotation maps local +X to (cos, 0, -sin): yaw = -chord angle.
  return -Math.atan2(b.z - a.z, b.x - a.x) * 180 / Math.PI;
}

function rowTop(floorY, poleHeight) {
  return floorY + poleHeight;
}

// Local Y of the cable at fraction t (0..1 along the row).
function cableY(tt, topY, sag) {
  return topY - sag * Math.sin(Math.PI * tt);
}
