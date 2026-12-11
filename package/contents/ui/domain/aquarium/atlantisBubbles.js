/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: CC0-1.0
*/

// Atlantis bubble emission (pure JS): footprint walls, emission points and
// respawn state. Node registration and painting stay in AtlantisBubbles.qml;
// `draw` is the caller's seeded RNG (in [0, 1)).

.import "../common/geometry/hullGeometry.js" as Hull

// Fresh footprint walls (read-only): drum radius or N-gon half-planes.
function footprintWalls(solid) {
  const s = solid;
  const cyl = s.cylinderActive === true;
  return cyl ? {
    cylinder: true,
    radius: s.cylinderRadius,
    azimuth0: s.faceAzimuth(0)
  } : {
    sides: s.geometryCount,
    apothem: s.faceDistance,
    azimuth0: s.faceAzimuth(0)
  };
}

// One emission point: a corner (inset off the wall) or a uniform interior
// point, chosen anew on every respawn.
function emissionPoint(walls, draw, halfDiag) {
  if (draw() < 0.5) {
    const corners = Hull.polygonCorners(walls.sides, walls.apothem, walls.radius, walls.cylinder === true, walls.azimuth0);
    if (corners.length > 0) {
      const c = corners[Math.floor(draw() * corners.length) % corners.length];
      // Well inside the corner: the quad centred here stays off the faces.
      const inset = 0.62 + 0.08 * draw();
      return {
        x: c.x * inset,
        z: c.z * inset
      };
    }
  }
  return Hull.samplePoint(walls, draw, halfDiag + 4);
}

// Re-arm one bubble at a new emission point with a fresh staggered delay.
// halfY is the solid half height; walls are a fresh footprintWalls() result.
function respawn(st, halfY, waterLevel, walls, halfDiag, draw) {
  const h = halfY;
  const surfaceY = -h + (waterLevel / 100) * 2 * h;
  const column = Math.max(20, surfaceY - 2 - (-h + 4));
  const p = emissionPoint(walls, draw, halfDiag);
  st.x = p.x;
  st.z = p.z;
  st.y = -h + 4;
  st.speed = column / (3 + draw() * 3);
  st.phase = draw() * 2 * Math.PI;
  st.amp = 2 + draw() * 3;
  st.delay = 400 + draw() * 2200;
  // A respawn is a normal rise again: no jet ceiling survives it.
  st.jet = false;
  st.top = 0;
  const c0 = Hull.clampToWalls(st.x, st.z, walls, halfDiag + 2);
  st.x = c0.x;
  st.z = c0.z;
  return st;
}
