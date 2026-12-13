/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Floor plate geometry (pure JS). One responsible file: the mat, its plane
// and the mirrored caps share ONE footprint per solid, so the reflection can
// never sit wider than the plate over it.
//
// The plate follows the closing surface: a DISC of the shape's radius for the
// drum, the ball, the folded star (its gear lid), the polygon (the cap's
// corner radius, the N-gon circumradius, so a big FloorSize never leaves the
// lid overhanging the plate) and the 1-2 desktop sheet (half a face, it has no
// wall); a STAR POLYGON for the point-per-panel branch, built from the SAME
// 2N outline vertices as its lid so the top and the floor follow the walls
// instead of a disc. FloorSize scales either footprint, never below 100 %.

.import "../scalars.js" as Scalars

const num = Scalars.num;

// Minimum plate gap. FloorDistance can reach 0 and a plate coplanar with the
// bottom cap (-wallHalfHeight) z-fights with it: the plane always sits at
// least this far below the cap, so the plate stays visible.
const FLOOR_MIN_GAP = 1;

// Tank floor inset on the globe. The seabed/snow disc sits at globeBandY (half
// a radius below the equator) with the sphere circle there, so its rim would
// lie ON the ideal ball; the lune band is a chord mesh running a hair inside
// that ball, and the FLAT disc rim then pokes out through the glass. Inset the
// radius: flat geometry has no chord of its own, so this is the only way to
// keep every point of the floor strictly inside the band mesh.
const GLOBE_TANK_INSET = 0.985;

// Gap from the bottom cap plane to the plate, clamped to the schema range
// (FloorDistance is 0..500 px) and floored at FLOOR_MIN_GAP.
function floorGap(distance) {
  return Math.max(FLOOR_MIN_GAP, Math.min(500, Math.max(0, num(distance, 0))));
}

// Y of the plate: one gap under the bottom cap plane.
function floorPlaneY(wallHalfHeight, distance) {
  return -(Math.max(0, num(wallHalfHeight, 0)) + floorGap(distance));
}

// 2N star footprint radii, alternating outer point and inner notch. Phase 0
// starts with an OUTER point on +Z (the point-star lid); phase 1 starts with
// an INNER point there (the folded-star gear, whose crease sits on the panel
// azimuth). Empty when the inputs cannot describe a star, so the caller falls
// back to the disc.
function starFootprintRadii(points, outerRadius, innerRadius, phase) {
  const n = Math.floor(num(points, 0));
  const outer = num(outerRadius, 0);
  const inner = num(innerRadius, 0);
  if (n < 3 || outer <= 0 || inner <= 0 || inner >= outer) {
    return [];
  }
  const innerFirst = Math.floor(num(phase, 0)) === 1;
  const radii = [];
  for (let i = 0; i < n; ++i) {
    radii.push(innerFirst ? inner : outer);
    radii.push(innerFirst ? outer : inner);
  }
  return radii;
}

// Footprint of the plate for one solid, resolved from the ACTIVE meshes: the
// point star's 2N outline, else a disc of the closing-surface radius. The
// drum and the ball use the tank radius the wall already resolved, so a globe
// without a lune mesh falls back to the polygon plate; the sheet has no wall
// (half a face) and the polygon keeps the cap corner radius, never narrower
// than its N-gon lid. Cube binds its footprint from here.
function shapeFootprint(inputs) {
  const source = inputs !== null && inputs !== undefined ? inputs : {};
  const wall = Math.max(0, num(source.wallRadius, 0));
  const width = Math.max(0, num(source.faceWidth, 0));
  const starPoints = Math.floor(num(source.starPoints, 0));
  const starOuter = Math.max(0, num(source.starOuter, 0));
  const starInner = Math.max(0, num(source.starInner, 0));
  const radii = starFootprintRadii(starPoints, starOuter, starInner);
  if (radii.length > 0) {
    return {
      radius: starOuter,
      star: {
        points: starPoints,
        outer: starOuter,
        inner: starInner,
        phase: 0
      }
    };
  }
  if (source.cylinderActive === true || source.globeActive === true) {
    return {
      radius: wall,
      star: null
    };
  }
  if (source.starFolded === true) {
    return {
      radius: Math.max(0, num(source.starFoldOuter, 0)),
      star: null
    };
  }
  if (source.sheet === true) {
    return {
      radius: 0.5 * width,
      star: null
    };
  }
  return {
    radius: Math.hypot(wall, 0.5 * width),
    star: null
  };
}

// Tank floor footprint: the sand/seabed, the snow ground and the garlands read
// this ONE mapping. It is the plate footprint on every flat and drum solid and
// on the globe the equatorial band disc the tank floor lives on
// (globeFloorRadius, the ball circle at globeBandY, inset by GLOBE_TANK_INSET so
// it never crosses the tessellated band), never the ball radius the plate uses
// below it. Both star layouts carry their own 2N outline: the point
// star its lid polygon (phase 0, outer point on +Z) and the folded star the
// gear of its bottom (phase 1, crease on the panel azimuth), so the substrate
// covers the star instead of the inscribed N-gon. The caller keeps its own
// clip mode from the walls it already knows: the point star draws the star 2N
// outline, the disc shapes their disc, the polygon its N-gon inside the
// radius.
function tankFootprint(inputs) {
  const source = inputs !== null && inputs !== undefined ? inputs : {};
  const globe = source.globeActive === true;
  const globeFloor = Math.max(0, num(source.globeFloorRadius, num(source.wallRadius, 0)));
  const wall = globe ? globeFloor * GLOBE_TANK_INSET : Math.max(0, num(source.wallRadius, 0));
  if (source.starFolded === true) {
    const points = Math.floor(num(source.starPoints, 0));
    const outer = Math.max(0, num(source.starFoldOuter, 0));
    const inner = Math.max(0, num(source.starFoldInner, 0));
    if (starFootprintRadii(points, outer, inner, 1).length > 0) {
      return {
        radius: outer,
        star: {
          points: points,
          outer: outer,
          inner: inner,
          phase: 1
        }
      };
    }
  }
  return shapeFootprint({
    wallRadius: wall,
    faceWidth: source.faceWidth,
    starPoints: source.starPoints,
    starOuter: source.starOuter,
    starInner: source.starInner,
    cylinderActive: source.cylinderActive,
    globeActive: globe,
    starFolded: source.starFolded,
    starFoldOuter: source.starFoldOuter,
    sheet: source.sheet
  });
}

// Footprint of the plate and of the caps it mirrors: one gap under the bottom
// cap, plus either a disc radius (wallRadius is the closing-surface radius of
// the shape; FloorSize 100..600 % only scales it) or the star polygon the
// point-per-panel star draws. `star` is null for every disc footprint.
function floorProfile(inputs) {
  const source = inputs !== null && inputs !== undefined ? inputs : {};
  const halfHeight = Math.max(0, num(source.wallHalfHeight, 0));
  const discRadius = Math.max(0, num(source.wallRadius, 0));
  const percent = Math.max(0, num(source.sizePercent, 100)) / 100;
  const starPoints = Math.floor(num(source.starPoints, 0));
  const starOuter = Math.max(0, num(source.starOuter, 0));
  const starInner = Math.max(0, num(source.starInner, 0));
  const radii = starFootprintRadii(starPoints, starOuter, starInner);
  const isStar = radii.length > 0;
  const baseRadius = isStar ? starOuter : discRadius;
  const star = {
    points: starPoints,
    outer: starOuter * percent,
    inner: starInner * percent,
    radii: []
  };
  for (let i = 0; i < radii.length; ++i) {
    star.radii.push(radii[i] * percent);
  }
  return {
    planeY: floorPlaneY(halfHeight, source.distance),
    baseRadius: baseRadius,
    radius: baseRadius * percent,
    star: isStar ? star : null
  };
}
