/* SPDX-FileCopyrightText: 2026 Cesar Guzman */
/* SPDX-License-Identifier: GPL-3.0-or-later */
.pragma library
.import "../../package/contents/ui/domain/interior/starGeometry.js" as Star

// Rotation about +Y, the placement convention of Cube/CubeFace.
function rotY(x, z, degrees) {
  const a = degrees * Math.PI / 180;
  return { x: x * Math.cos(a) + z * Math.sin(a), z: -x * Math.sin(a) + z * Math.cos(a) };
}

// Outline vertex m of the 2N-point star: even m is an outer point, odd m an
// inner notch, all on the half-step azimuth grid.
function outlineVertex(m, n, outer, inner) {
  const alpha = m * Math.PI / n;
  const r = m % 2 === 0 ? outer : inner;
  return { x: r * Math.sin(alpha), z: r * Math.cos(alpha) };
}

// World plan point of one panel geometry vertex (node at the outer point,
// turned to the panel azimuth).
function worldPoint(p, azimuthDeg, radius) {
  const q = rotY(p.x, p.z, azimuthDeg);
  return { x: q.x + radius * Math.sin(azimuthDeg * Math.PI / 180), z: q.z + radius * Math.cos(azimuthDeg * Math.PI / 180) };
}

// Corner of a folded panel in the solid frame: the node sits on the ring
// APOTHEM along its slot azimuth and the outer edge lies on the panel plane
// (local z = 0) at +/- half its folded width.
function panelCorner(index, slots, side) {
  var tent = Star.starTentDegrees(1600, slots, 30);
  var apothem = Star.starRingRadius(1600, slots, tent);
  var x = side * 0.5 * 1600 * Math.cos(tent * Math.PI / 180);
  var angle = 2 * Math.PI * index / slots;
  return {
    x: apothem * Math.sin(angle) + x * Math.cos(angle),
    z: apothem * Math.cos(angle) - x * Math.sin(angle)
  };
}

// Outer corner of a folded panel in the solid frame, with the face gap: the
// node rides the ring apothem of the gapped ring.
function gappedCorner(index, slots, side, gap) {
  var tent = Star.starTentDegrees(1600, slots, 30);
  var apothem = Star.starRingRadius(1600, slots, tent, gap);
  var x = side * 0.5 * 1600 * Math.cos(tent * Math.PI / 180);
  var angle = 2 * Math.PI * index / slots;
  return {
    x: apothem * Math.sin(angle) + x * Math.cos(angle),
    z: apothem * Math.cos(angle) - x * Math.sin(angle)
  };
}
