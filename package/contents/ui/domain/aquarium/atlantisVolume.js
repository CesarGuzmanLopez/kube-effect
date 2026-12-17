/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Atlantis usable volume (pure JS): face half-planes / drum radius plus the
// water band, read from the solid's wall (wallRadius, wallHalfHeight,
// cylinderActive, starPointPanels, geometryCount, faceAzimuth, globeRadius,
// globeCapShare). Polygon and the folded Star share the core walls,
// the point star keeps its inscribed disc, and only the globe keeps the ball:
// its column is the equatorial band height and its disc is clamped by the
// sphere at the band ceiling.

.import "../common/geometry/layerGeometry.js" as LayerGeometry
.import "../common/geometry/wallGeometry.js" as WallGeo
.import "../interior/globeGeometry.js" as GlobeGeo
.import "atlantisConstants.js" as Atlantis

const finiteOr = LayerGeometry.finiteOr;

function volumeWalls(solid, waterLevel, waveAmpBound) {
  const s = solid;
  // Globe: the tank is the ball only while its lune mesh exists, so the school
  // keeps to the band where the sphere still holds the level circle; a failed
  // mesh keeps the flat walls.
  const sphere = s.globeActive === true;
  // Only the drum, the ball and the point star bound a disc; Polygon and the
  // folded Star share the core half-planes.
  // Interior column: the equatorial band on the sphere (globeGeometry.js owns
  // its height), the cap planes everywhere else.
  const halfY = sphere ? GlobeGeo.globeBandHalfHeight(s.globeRadius, s.globeCapShare) : s.wallHalfHeight;
  const level = finiteOr(waterLevel);
  const surfaceY = -halfY + ((level === null ? Atlantis.DEFAULT_ATLANTIS_WATER_LEVEL : level) / 100) * 2 * halfY;
  // Band of the ball (globeGeometry.js owns the height): the school stays
  // between the band floor and the ceiling, where the sphere holds the disc.
  const bandY = sphere ? GlobeGeo.globeBandY(s.globeRadius) : 0;
  const yMin = sphere ? bandY : -halfY + Math.max(10, halfY * 0.08);
  const yMax = Math.max(yMin + 10, Math.min(surfaceY - Math.max(8, halfY * 0.05), surfaceY - Math.max(4, (surfaceY + halfY) * 0.06) - waveAmpBound));
  const cyl = WallGeo.footprintDisc(s);
  // The band disc must fit the sphere at BOTH edges: min of the two circles.
  const bandRadius = sphere ? Math.min(GlobeGeo.sphereRadiusAt(s.globeRadius, bandY), GlobeGeo.sphereRadiusAt(s.globeRadius, yMax)) : s.wallRadius;
  const walls = cyl ? {
    cylinder: true,
    radius: bandRadius,
    azimuth0: sphere ? 0 : s.faceAzimuth(0)
  } : {
    sides: s.geometryCount,
    apothem: s.wallRadius,
    azimuth0: s.faceAzimuth(0)
  };
  walls.yMin = yMin;
  walls.yMax = yMax;
  walls.surfaceY = surfaceY;
  // Breaching fish read these: only a live sphere bounds the jump arc.
  walls.globe = sphere;
  walls.globeRadius = sphere ? s.globeRadius : 0;
  walls.topY = halfY - 6;
  return walls;
}

// Inradius of a built walls object (fallback: half face width).
function inradiusFrom(walls, fallbackWidth) {
  let r = walls.cylinder === true ? walls.radius : walls.apothem;
  if (!Number.isFinite(r) || r <= 0) {
    r = fallbackWidth;
  }
  return r;
}

// Body-size budget: fishSize percent of the face height.
function budget(faceHeight, fishSize) {
  return faceHeight * (fishSize / 100);
}
