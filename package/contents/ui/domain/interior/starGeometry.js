/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: CC0-1.0
*/

.import "../common/geometry/layerGeometry.js" as LayerGeometry

// Pure star panel generator (one responsibility per file, no scene imports).

const isFiniteNumber = LayerGeometry.isFiniteNumber;

// Slot count every generator works with: 3 is the smallest closed ring and a
// non-finite/empty count keeps the drum's three-slot floor.
function starSlots(count) {
  const raw = Number(count);
  return Math.max(3, Math.floor(isFiniteNumber(raw) ? raw : 3));
}

// Star panel (3-4 desktops and every odd count): two flat halves meeting at
// a CREASE that points towards the axis (an inverted V). The outer edges stay
// on the panel plane (z = 0) and the crease sits `depth` behind them, so Cube
// can place the ring where the edges meet exactly and the creases become the
// inner points.
// UVs: the crease column is 0.5 and each half reaches its own end (0 / 1).
function starPanelGeometry(faceWidth, faceHeight, tentDegrees) {
  const width = Number(faceWidth);
  const height = Number(faceHeight);
  const tent = Number(tentDegrees);
  if (!isFiniteNumber(width) || !isFiniteNumber(height) || !isFiniteNumber(tent) || width <= 0 || height <= 0) {
    return { positions: [], normals: [], uvs: [], indexes: [] };
  }
  const halfWidth = width / 2;
  const halfHeight = height / 2;
  const angle = Math.min(80, Math.max(0, tent)) * Math.PI / 180;
  const sine = Math.sin(angle);
  const cosine = Math.cos(angle);
  const depth = halfWidth * sine;
  const halves = [{ sign: -1 }, { sign: 1 }];
  const positions = [];
  const normals = [];
  const uvs = [];
  const indexes = [];
  for (let h = 0; h < halves.length; ++h) {
    const half = halves[h];
    const base = positions.length;
    const box = [
      { x: 0, y: -halfHeight, u: 0.5, v: 0 },
      { x: half.sign * halfWidth * cosine, y: -halfHeight, u: half.sign < 0 ? 0 : 1, v: 0 },
      { x: half.sign * halfWidth * cosine, y: halfHeight, u: half.sign < 0 ? 0 : 1, v: 1 },
      { x: 0, y: halfHeight, u: 0.5, v: 1 }
    ];
    for (let i = 0; i < box.length; ++i) {
      const corner = box[i];
      const z = -depth * (1 - Math.abs(corner.x) / (halfWidth * cosine));
      positions.push(Qt.vector3d(corner.x, corner.y, z));
      normals.push(Qt.vector3d(-half.sign * sine, 0, cosine));
      uvs.push(Qt.vector2d(corner.u, corner.v));
    }
    if (half.sign < 0) {
      indexes.push(base, base + 2, base + 1, base, base + 3, base + 2);
    } else {
      indexes.push(base, base + 1, base + 2, base, base + 2, base + 3);
    }
  }
  return { positions: positions, normals: normals, uvs: uvs, indexes: indexes };
}

// Distance of the crease behind the panel plane.
function starCreaseDepth(faceWidth, tentDegrees) {
  const width = Number(faceWidth);
  const tent = Number(tentDegrees);
  if (!isFiniteNumber(width) || !isFiniteNumber(tent) || width <= 0) {
    return 0;
  }
  return 0.5 * width * Math.sin(Math.min(80, Math.max(0, tent)) * Math.PI / 180);
}

// Node radius of the folded panel: the APOTHEM of the ring N-gon, so the
// panel's outer corners meet the N-gon vertices and the ring closes:
//   a = W*cos(tent) / (2*tan(pi/N)).
// The crease then reaches a - depth towards the axis (the interior wall).
function starRingRadius(faceWidth, count, tentDegrees) {
  const width = Number(faceWidth);
  const tent = Number(tentDegrees);
  const slots = starSlots(count);
  if (!isFiniteNumber(width) || width <= 0 || !isFiniteNumber(tent)) {
    return 0;
  }
  const chord = width * Math.cos(Math.min(80, Math.max(0, tent)) * Math.PI / 180);
  return chord / (2 * Math.tan(Math.PI / slots));
}

// Outer (circum) radius of the closed fold ring: the corner vertices the
// camera frames, a / cos(pi/N).
function starOuterRadius(faceWidth, count, tentDegrees) {
  const slots = starSlots(count);
  const ring = starRingRadius(faceWidth, count, tentDegrees);
  return ring > 0 ? ring / Math.cos(Math.PI / slots) : 0;
}

// Inner point radius: where the creases reach (the interior wall).
function starInnerRadius(faceWidth, count, tentDegrees) {
  return Math.max(0, starRingRadius(faceWidth, count, tentDegrees) - starCreaseDepth(faceWidth, tentDegrees));
}

// Tent angle for a desktop count: with few desktops one panel spans a wide
// ring segment, and a full crease would eat the whole centre. The crease
// depth is capped at 30 % of the APOTHEM, so depth/a = tan(tent)*tan(pi/N) =
// 0.3 solves the angle; it shrinks with N (N=3: ~9.8 deg, N=4: ~16.7 deg,
// N>=5: already at the configured angle, which is the 20 deg cap).
function starTentDegrees(faceWidth, count, maxTentDegrees) {
  const width = Number(faceWidth);
  const maxTent = Number(maxTentDegrees);
  const slots = starSlots(count);
  if (!isFiniteNumber(width) || width <= 0 || !isFiniteNumber(maxTent) || maxTent <= 0) {
    return 0;
  }
  const limit = Math.atan(0.3 / Math.tan(Math.PI / slots)) * 180 / Math.PI;
  return Math.min(maxTent, limit);
}

// Layout parity, the single source Cube reads. 3-4 desktops and every ODD
// count fold each panel into an inverted V, so the ring closes through the
// fold chord. EVEN counts from 6 up fold ONE panel per star point: the panel
// spans the two sides meeting at an outer vertex, so all 2N sides are
// covered and no panel can cross a neighbour (each owns its sector).
function starFolded(count) {
  const slots = starSlots(count);
  return slots <= 4 || slots % 2 === 1;
}

function starPointPanels(count) {
  return !starFolded(count);
}

// Short form for overlays and tests: "folded" | "point".
function starLayout(count) {
  return starFolded(count) ? "folded" : "point";
}

// ---- even counts: one folded panel per star point ---------------------

// Inner/outer radius ratio of the 2N-point outline the panels ride.
// StarPointDepth supplies it in percent; the clamp keeps the pure generators
// valid when they run without the scene (garbage answers the 70 % factory
// depth, so the outline never degenerates).
const STAR_POINT_RATIO_DEFAULT = 0.7;
const STAR_POINT_RATIO_MIN = 0.4;
const STAR_POINT_RATIO_MAX = 0.95;

function starPointRatio(depthPercent) {
  const percent = Number(depthPercent);
  if (!isFiniteNumber(percent)) {
    return STAR_POINT_RATIO_DEFAULT;
  }
  return Math.min(STAR_POINT_RATIO_MAX, Math.max(STAR_POINT_RATIO_MIN, percent / 100));
}

// Outer point radius of the 2N-point outline. One panel spans TWO sides that
// meet at the point, so each side is half a desktop wide and
//   (W/2)^2 = R^2 + (k*R)^2 - 2*k*R^2*cos(pi/N),  k = starPointRatio(depth).
// Solving for R keeps every side exactly half a face wide whatever the
// depth: the points get sharper, the desktop width never changes.
function starPointOuterRadius(faceWidth, count, depthPercent) {
  const width = Number(faceWidth);
  const slots = starSlots(count);
  if (!isFiniteNumber(width) || width <= 0) {
    return 0;
  }
  const ratio = starPointRatio(depthPercent);
  const scale = 1 + ratio * ratio - 2 * ratio * Math.cos(Math.PI / slots);
  return scale > 0 ? 0.5 * width / Math.sqrt(scale) : 0;
}

// Radius of the inner points (notches) of that outline.
function starPointInnerRadius(faceWidth, count, depthPercent) {
  return starPointRatio(depthPercent) * starPointOuterRadius(faceWidth, count, depthPercent);
}

// Angle (deg) at an OUTER point: the two sides meeting there, measured
// inside the star. It is the panel's fold, not a free tent: with k -> 1 the
// star flattens into a regular 2N-gon (angle 180 - 180/N) and the desktops
// lie almost flat; a deep cut (k = 0.4) folds them hard over a needle point.
function starPointAngle(faceWidth, count, depthPercent) {
  const width = Number(faceWidth);
  const slots = starSlots(count);
  if (!isFiniteNumber(width) || width <= 0) {
    return 0;
  }
  const halfStep = Math.PI / slots;
  const inner = starPointInnerRadius(width, slots, depthPercent);
  const sine = inner * Math.sin(halfStep) / (0.5 * width);
  return 2 * Math.asin(Math.min(1, Math.max(-1, sine))) * 180 / Math.PI;
}

// ONE desktop folded over a star point. Local frame: the crease (outer point)
// runs along x = 0 at z = 0 and each half is a flat W/2 x H rectangle on its
// outline side, so the ends sit at +/-W/2*sin(point/2) and z = -W/2*cos.
// Normals face outwards (+z, tilted), UVs split 0..0.5 / 0.5..1 at the crease
// so the two halves carry one whole desktop.
function starPointPanelGeometry(faceWidth, faceHeight, pointDegrees) {
  const width = Number(faceWidth);
  const height = Number(faceHeight);
  const point = Number(pointDegrees);
  if (!isFiniteNumber(width) || !isFiniteNumber(height) || !isFiniteNumber(point) || width <= 0 || height <= 0 || point <= 0 || point >= 180) {
    return { positions: [], normals: [], uvs: [], indexes: [] };
  }
  const halfWidth = width / 2;
  const halfHeight = height / 2;
  const half = point * Math.PI / 360;
  const spanX = halfWidth * Math.sin(half);
  const spanZ = halfWidth * Math.cos(half);
  const cosine = Math.cos(half);
  const sine = Math.sin(half);
  const halves = [{ sign: -1 }, { sign: 1 }];
  const positions = [];
  const normals = [];
  const uvs = [];
  const indexes = [];
  for (let h = 0; h < halves.length; ++h) {
    const sign = halves[h].sign;
    const base = positions.length;
    const box = [
      { x: 0, z: 0, y: -halfHeight, u: 0.5, v: 0 },
      { x: sign * spanX, z: -spanZ, y: -halfHeight, u: sign < 0 ? 0 : 1, v: 0 },
      { x: sign * spanX, z: -spanZ, y: halfHeight, u: sign < 0 ? 0 : 1, v: 1 },
      { x: 0, z: 0, y: halfHeight, u: 0.5, v: 1 }
    ];
    for (let i = 0; i < box.length; ++i) {
      const corner = box[i];
      positions.push(Qt.vector3d(corner.x, corner.y, corner.z));
      normals.push(Qt.vector3d(sign * cosine, 0, sine));
      uvs.push(Qt.vector2d(corner.u, corner.v));
    }
    if (sign < 0) {
      indexes.push(base, base + 2, base + 1, base, base + 3, base + 2);
    } else {
      indexes.push(base, base + 1, base + 2, base, base + 2, base + 3);
    }
  }
  return { positions: positions, normals: normals, uvs: uvs, indexes: indexes };
}

// Exact distance from the axis to one panel segment (clamped projection).
// A deep cut can put the perpendicular foot inside the side, so the wall is
// not always the inner vertex.
function segmentDistance(ax, az, bx, bz) {
  const dx = bx - ax;
  const dz = bz - az;
  const length2 = dx * dx + dz * dz;
  const t = length2 > 0 ? Math.min(1, Math.max(0, -(ax * dx + az * dz) / length2)) : 0;
  return Math.hypot(ax + t * dx, az + t * dz);
}

// Interior core of the point star: the closest approach of the axis to any
// panel segment (all N agree by symmetry). The tank keeps STAR_WALL_MARGIN
// off this core, exactly like the folded branch.
function starPointWallRadius(faceWidth, count, depthPercent) {
  const outer = starPointOuterRadius(faceWidth, count, depthPercent);
  const inner = starPointInnerRadius(faceWidth, count, depthPercent);
  if (outer <= 0) {
    return 0;
  }
  const half = Math.PI / starSlots(count);
  return segmentDistance(0, outer, inner * Math.sin(half), inner * Math.cos(half));
}
