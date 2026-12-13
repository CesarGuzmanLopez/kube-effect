/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: CC0-1.0
*/

// Atlantis bubble emission (pure JS): footprint walls, emission points and
// respawn state. Node registration and painting stay in AtlantisBubbles.qml;
// `draw` is the caller's seeded RNG (in [0, 1)).

.import "../common/geometry/hullGeometry.js" as Hull
.import "../common/geometry/wallGeometry.js" as WallGeo
.import "../interior/globeGeometry.js" as GlobeGeo

// Fresh footprint walls (read-only): the drum radius, the point star's
// inscribed disc or the N-gon half-planes of the interior wall (Polygon and
// the folded Star share the core walls). The optional ceilingY is the highest
// point the pool reaches (the water surface): on the globe the disc is
// clamped by the sphere there, so no bubble side leaves the ball.
function footprintWalls(solid, ceilingY) {
  const s = solid;
  // Sphere-active only: a globe whose lune mesh failed keeps the flat
  // polygon walls the tank resolved (apothem, no ball).
  if (s.globeActive === true) {
    const r = s.globeRadius;
    const band = GlobeGeo.globeBandRadius(r);
    const ceiling = GlobeGeo.sphereRadiusAt(r, ceilingY);
    return {
      cylinder: true,
      radius: ceiling > 0 ? Math.min(band, ceiling) : band,
      azimuth0: 0
    };
  }
  if (WallGeo.footprintDisc(s)) {
    return {
      cylinder: true,
      radius: s.wallRadius,
      azimuth0: 0
    };
  }
  return {
    sides: s.geometryCount,
    apothem: s.wallRadius,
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

// Pool floor: the band floor on the globe (a little above the seabed plane)
// and 4 px above the solid floor otherwise. The ball's floor sits at -R/2,
// far above -R, so bubbles never start under the seabed or outside the ball.
function poolStartY(halfY, sphere, radius) {
  const h = Number(halfY);
  if (sphere === true) {
    return GlobeGeo.globeBandY(radius) + 4;
  }
  return 4 - (Number.isFinite(h) ? h : 0);
}

// Top of a normal bubble: the water surface, never below its own floor.
function poolTopY(startY, surfaceY) {
  const floor = Number.isFinite(startY) ? startY : 0;
  const surface = Number.isFinite(surfaceY) ? surfaceY : floor;
  return Math.max(floor + 8, surface - 2);
}

// Re-arm one bubble at a new emission point with a fresh staggered delay.
// startY is the pool floor (poolStartY), surfaceY the water plane and walls a
// fresh footprintWalls() result.
function respawn(st, startY, surfaceY, walls, halfDiag, draw) {
  const floor = Number.isFinite(startY) ? startY : 0;
  const surface = Number.isFinite(surfaceY) ? surfaceY : floor;
  const column = Math.max(20, surface - 2 - floor);
  const p = emissionPoint(walls, draw, halfDiag);
  st.x = p.x;
  st.z = p.z;
  st.y = floor;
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
