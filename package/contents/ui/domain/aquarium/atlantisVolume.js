/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: CC0-1.0
*/

// Atlantis usable volume (pure JS): face half-planes / drum radius plus the
// water band, derived from the solid's read-only geometry (faceSize,
// cylinderActive, cylinderRadius, faceDistance, geometryCount, faceAzimuth).
// Aquarium.qml keeps one-line wrappers over these helpers.

// Usable volume walls: face half-planes / drum radius + water band.
function volumeWalls(solid, waterLevel, waveAmpBound) {
  const s = solid;
  const halfY = s.faceSize.height / 2;
  const surfaceY = -halfY + (waterLevel / 100) * 2 * halfY;
  const yMin = -halfY + Math.max(10, halfY * 0.08);
  const yMax = Math.max(yMin + 10, Math.min(surfaceY - Math.max(8, halfY * 0.05), surfaceY - Math.max(4, (surfaceY + halfY) * 0.06) - waveAmpBound));
  const cyl = s.cylinderActive === true;
  const walls = cyl ? {
    cylinder: true,
    radius: s.cylinderRadius,
    azimuth0: s.faceAzimuth(0)
  } : {
    sides: s.geometryCount,
    apothem: s.faceDistance,
    azimuth0: s.faceAzimuth(0)
  };
  walls.yMin = yMin;
  walls.yMax = yMax;
  walls.surfaceY = surfaceY;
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
