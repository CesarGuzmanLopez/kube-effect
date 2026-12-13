/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

.import "../common/geometry/layerGeometry.js" as LayerGeometry

// Pure star panel generator; no scene imports.

const isFiniteNumber = LayerGeometry.isFiniteNumber;

// Slot count every generator works with: 3 is the smallest closed ring, and a
// non-finite count keeps that floor.
function starSlots(count) {
  const raw = Number(count);
  return Math.max(3, Math.floor(isFiniteNumber(raw) ? raw : 3));
}

// Face gap: real space between two desktops on the ring, like the cylinder.
// Negative overlap is a polygon-only feature, so it clamps to 0 here; garbage
// answers the glued ring.
function starGap(gap) {
  const raw = Number(gap);
  return isFiniteNumber(raw) ? Math.max(0, raw) : 0;
}

// Star panel (3-4 desktops and every odd count): two flat halves meeting at
// a crease that points towards the axis (an inverted V). The outer edges stay
// on the panel plane (z = 0) and the crease sits `depth` behind them, so Cube
// can place the ring where the edges meet and the creases become the inner
// points. UVs: the crease column is 0.5 and each half reaches its own end
// (0 / 1).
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

// Chord of one folded panel on the ring plane: its own width W projected by
// the fold (W*cos(tent), the panel keeps its surface width W) plus the gap g:
// neighbours leave g of ring path between their edges (g*cos(pi/N) as a
// straight-line minimum, because the ring turns at the joint).
function starRingChord(faceWidth, tentDegrees, gap) {
  const width = Number(faceWidth);
  const tent = Number(tentDegrees);
  if (!isFiniteNumber(width) || width <= 0 || !isFiniteNumber(tent)) {
    return 0;
  }
  const flat = width * Math.cos(Math.min(80, Math.max(0, tent)) * Math.PI / 180);
  return flat + starGap(gap);
}

// Node radius of the folded panel: the apothem of the ring N-gon, so the
// panel's outer corners sit its side inside the ring and the g of gap stays
// between neighbours:
//   a = (W*cos(tent) + g) / (2*tan(pi/N)).
// The crease then reaches a - depth towards the axis (the interior wall).
function starRingRadius(faceWidth, count, tentDegrees, gap) {
  const tent = Number(tentDegrees);
  const slots = starSlots(count);
  const chord = starRingChord(faceWidth, tentDegrees, gap);
  if (chord <= 0 || !isFiniteNumber(tent)) {
    return 0;
  }
  return chord / (2 * Math.tan(Math.PI / slots));
}

// Outer (circum) radius of the closed fold ring: a / cos(pi/N), the corner
// vertices the camera frames.
function starOuterRadius(faceWidth, count, tentDegrees, gap) {
  const slots = starSlots(count);
  const ring = starRingRadius(faceWidth, count, tentDegrees, gap);
  return ring > 0 ? ring / Math.cos(Math.PI / slots) : 0;
}

// Inner point radius: where the creases reach (the interior wall).
function starInnerRadius(faceWidth, count, tentDegrees, gap) {
  return Math.max(0, starRingRadius(faceWidth, count, tentDegrees, gap) - starCreaseDepth(faceWidth, tentDegrees));
}

// Polar radius of a folded panel corner: the point where the desktop edge ends,
// g/2 inside the ring vertex. The closing surfaces follow it so they stay flush
// with the glass instead of a chord that cuts inside it.
function starPanelCornerRadius(faceWidth, count, tentDegrees, gap) {
  const ring = starRingRadius(faceWidth, count, tentDegrees, gap);
  const flat = starRingChord(faceWidth, tentDegrees, 0);
  return ring > 0 && flat > 0 ? Math.hypot(ring, 0.5 * flat) : 0;
}

// Angular offset (rad) of that corner from the panel centre azimuth; at g = 0
// it is exactly half a slot, so the corner lands on the ring vertex.
function starPanelCornerAngle(faceWidth, count, tentDegrees, gap) {
  const ring = starRingRadius(faceWidth, count, tentDegrees, gap);
  const flat = starRingChord(faceWidth, tentDegrees, 0);
  return ring > 0 && flat > 0 ? Math.atan2(0.5 * flat, ring) : 0;
}

// Tent angle for a desktop count: with few desktops one panel spans a wide
// ring segment and a full crease would eat the centre. Capping the crease
// depth at 30 % of the GLUED apothem (depth/a = tan(tent)*tan(pi/N) = 0.3)
// solves the angle; it shrinks with N (3: ~9.8 deg, 4: ~16.7 deg, N>=5: the
// configured angle). The gap only enlarges the ring, so the real fraction
// stays below 0.3 (the cap never needs to grow with it).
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

// Layout parity, the single source Cube reads. 3-4 desktops and every odd
// count fold each panel into an inverted V, so the ring closes through the
// fold chord. Even counts from 6 up fold one panel per star point: the panel
// spans the two sides meeting at an outer vertex, so all 2N sides are
// covered and no panel can cross a neighbour (each owns its sector).
function starFolded(count) {
  const slots = starSlots(count);
  return slots <= 4 || slots % 2 === 1;
}

function starPointPanels(count) {
  return !starFolded(count);
}

// Short form: "folded" | "point". The parity tests are its only caller;
// kept as the parity source of truth.
function starLayout(count) {
  return starFolded(count) ? "folded" : "point";
}

// ---- even counts: one folded panel per star point ---------------------

// Inner/outer radius ratio of the 2N-point outline the panels ride, from
// StarPointDepth in percent. Garbage answers the 70 % factory depth and the
// clamp keeps the outline non-degenerate.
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

// Side of the 2N-point outline: half a desktop plus half the gap, so the two
// sides meeting at a point leave g/2 open at each end of their panel (the
// notch), i.e. g between neighbours along the outline.
function starPointSide(faceWidth, gap) {
  const width = Number(faceWidth);
  if (!isFiniteNumber(width) || width <= 0) {
    return 0;
  }
  return 0.5 * width + 0.5 * starGap(gap);
}

// Outer point radius of the 2N-point outline. One panel spans two sides that
// meet at the point, so each side is the panel half (W/2) plus g/2:
//   side^2 = R^2 + (k*R)^2 - 2*k*R^2*cos(pi/N),  k = starPointRatio(depth).
// Solving for R keeps every side exactly that long whatever the depth: the
// points get sharper, the desktop width never changes.
function starPointOuterRadius(faceWidth, count, depthPercent, gap) {
  const slots = starSlots(count);
  const side = starPointSide(faceWidth, gap);
  if (side <= 0) {
    return 0;
  }
  const ratio = starPointRatio(depthPercent);
  const scale = 1 + ratio * ratio - 2 * ratio * Math.cos(Math.PI / slots);
  return scale > 0 ? side / Math.sqrt(scale) : 0;
}

// Radius of the inner points (notches) of that outline.
function starPointInnerRadius(faceWidth, count, depthPercent, gap) {
  return starPointRatio(depthPercent) * starPointOuterRadius(faceWidth, count, depthPercent, gap);
}

// Angle (deg) at an outer point, measured inside the star: the panel's fold,
// not a free tent. With k -> 1 the star flattens into a regular 2N-gon (angle
// 180 - 180/N); a deep cut (k = 0.4) folds it hard over a needle point.
function starPointAngle(faceWidth, count, depthPercent, gap) {
  const slots = starSlots(count);
  const panelHalf = starPointSide(faceWidth, gap);
  if (panelHalf <= 0) {
    return 0;
  }
  const halfStep = Math.PI / slots;
  const inner = starPointInnerRadius(faceWidth, slots, depthPercent, gap);
  // Distance from the notch to the point's radial line: R_in*sin(pi/N) is
  // also panelHalf*sin(point/2), so the gap only moves the notch further out.
  const sine = inner * Math.sin(halfStep) / panelHalf;
  return 2 * Math.asin(Math.min(1, Math.max(-1, sine))) * 180 / Math.PI;
}

// One desktop folded over a star point. Local frame: the crease (outer point)
// runs along x = 0 at z = 0 and each half is a flat W/2 x H rectangle on its
// outline side, so the ends sit at +/-W/2*sin(point/2) and z = -W/2*cos.
// Normals face outwards (+z, tilted); UVs split 0..0.5 / 0.5..1 at the crease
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

// Exact axis-to-segment distance (clamped projection): a deep cut can put
// the perpendicular foot inside the side, so the wall is not always the inner
// vertex.
function segmentDistance(ax, az, bx, bz) {
  const dx = bx - ax;
  const dz = bz - az;
  const length2 = dx * dx + dz * dz;
  const t = length2 > 0 ? Math.min(1, Math.max(0, -(ax * dx + az * dz) / length2)) : 0;
  return Math.hypot(ax + t * dx, az + t * dz);
}

// Interior core of the point star: the axis's closest approach to a PANEL
// segment (all N agree by symmetry). The gap unglues the panel half from the
// notch, so the segment ends where the desktop does, not at the outline
// vertex. The tank then keeps STAR_WALL_MARGIN off it, like the folded branch.
function starPointWallRadius(faceWidth, count, depthPercent, gap) {
  const outer = starPointOuterRadius(faceWidth, count, depthPercent, gap);
  const inner = starPointInnerRadius(faceWidth, count, depthPercent, gap);
  const side = starPointSide(faceWidth, gap);
  if (outer <= 0 || side <= 0) {
    return 0;
  }
  const half = Math.PI / starSlots(count);
  const notchX = inner * Math.sin(half);
  const notchZ = inner * Math.cos(half);
  // Panel half: from the outer point towards the notch, W/2 long.
  const reach = Math.min(1, 0.5 * Number(faceWidth) / side);
  const endX = notchX * reach;
  const endZ = outer + (notchZ - outer) * reach;
  return segmentDistance(0, outer, endX, endZ);
}
