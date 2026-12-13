/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: CC0-1.0
*/

// Atlantis usable volume (pure JS): face half-planes / drum radius plus the
// water band, derived from the solid's read-only wall (wallRadius,
// wallHalfHeight, cylinderActive, starPointPanels, geometryCount,
// faceAzimuth, globeRadius). Polygon and the folded Star share the core
// walls, the point star keeps its inscribed disc, and only the globe keeps
// the ball, its disc clamped by the sphere at the band ceiling.
// Aquarium.qml keeps one-line wrappers over these helpers.

.import "../common/geometry/wallGeometry.js" as WallGeo
.import "../interior/globeGeometry.js" as GlobeGeo

// Usable volume walls: face half-planes / drum radius + water band.
function volumeWalls(solid, waterLevel, waveAmpBound) {
  const s = solid;
  // Globe: the tank is the ball only while its lune mesh exists, so the
  // school keeps to the band where the sphere is wide enough for the level
  // circle (no fish through the glass). A failed mesh keeps the flat walls.
  const sphere = s.globeActive === true;
  // Only the drum, the ball and the point star bound a disc; Polygon and the
  // folded Star share the core half-planes at the same desktop count.
  const halfY = s.wallHalfHeight;
  const surfaceY = -halfY + (waterLevel / 100) * 2 * halfY;
  // Equatorial band of the ball (globeGeometry.js owns the height): the
  // school stays between the band floor and the ceiling, where the sphere
  // still contains the disc.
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
  walls.perception = (cyl ? walls.radius : walls.apothem) * 0.5;
  return walls;
}

// Inradius of an already-built walls object (fallback: half face width).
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
