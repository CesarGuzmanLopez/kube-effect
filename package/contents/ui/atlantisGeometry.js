/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Atlantis volume geometry: pure containment predicates, uniform-area
// samplers and the bubble emission corners. No KWin, no scene: testable
// offscreen. Azimuth convention matches capGeometry.js and Cube.faceAzimuth:
// x = r*sin(a), z = r*cos(a), angles in DEGREES at the API boundary.
// walls is one of:
//   { halfX, halfZ }                  box (legacy / tests)
//   { sides, apothem, azimuth0 }      convex N-gon, face half-planes
//   { cylinder: true, radius, azimuth0 }  drum, radial containment
// Degenerate inputs answer false / empty: the safe mid-sync state.

.import "layerGeometry.js" as LayerGeometry

const isFiniteNumber = LayerGeometry.isFiniteNumber;

function num(value, def) {
  const n = Number(value);
  return Number.isFinite(n) ? n : def;
}

// Face normals of the N-gon in the XZ plane (outward), azimuth0 + k*360/n.
// Cached by polygon parameters: the swim asks for the same walls per fish and
// per wall pass, and rebuilding the array allocated ~700 objects per frame at
// 40 fish. The returned array is SHARED: callers must never mutate it.
const NORMAL_CACHE = [];
const NORMAL_CACHE_MAX = 8;

function faceNormals(sides, azimuth0) {
  const n = Math.floor(num(sides, 0));
  const a0 = num(azimuth0, 0);
  for (const cached of NORMAL_CACHE) {
    if (cached.sides === n && cached.azimuth0 === a0) {
      return cached.normals;
    }
  }
  const out = [];
  if (n >= 3) {
    for (let k = 0; k < n; k++) {
      const az = (a0 + k * 360 / n) * Math.PI / 180;
      out.push({ x: Math.sin(az), z: Math.cos(az) });
    }
  }
  NORMAL_CACHE.push({
    sides: n,
    azimuth0: a0,
    normals: out
  });
  if (NORMAL_CACHE.length > NORMAL_CACHE_MAX) {
    NORMAL_CACHE.shift();
  }
  return out;
}

// Is (x, z) inside the volume shrunk by margin? Box, polygon half-planes or
// drum radius, per the walls mode.
function insideWalls(x, z, walls, margin) {
  const m = num(margin, 0);
  const px = num(x, NaN);
  const pz = num(z, NaN);
  if (!Number.isFinite(px) || !Number.isFinite(pz) || walls === null || walls === undefined) {
    return false;
  }
  // vector3d stores float32: a rim vertex at ~300 px rounds ~1e-5 past its
  // own face plane; the boundary counts as inside (capGeometry tol pattern).
  const tol = 1e-3;
  if (walls.halfX !== undefined) {
    const hx = num(walls.halfX, 0);
    const hz = num(walls.halfZ, 0);
    return hx > m && hz > m && Math.abs(px) <= hx - m + tol && Math.abs(pz) <= hz - m + tol;
  }
  if (walls.cylinder === true) {
    const r = num(walls.radius, 0);
    return r > m && Math.sqrt(px * px + pz * pz) <= r - m + tol;
  }
  const a = num(walls.apothem, 0);
  const normals = faceNormals(walls.sides, walls.azimuth0);
  if (a <= m || normals.length === 0) {
    return false;
  }
  for (const n of normals) {
    if (px * n.x + pz * n.z > a - m + tol) {
      return false;
    }
  }
  return true;
}

// Project (x, z) back inside the volume shrunk by margin: box clamp, N-gon
// face half-plane projection (two passes so corners settle) or drum radial
// clamp. Degenerate walls answer the centre (the safe mid-sync state).
function clampToWalls(x, z, walls, margin) {
  const m = num(margin, 0);
  const px = num(x, 0);
  const pz = num(z, 0);
  if (walls === null || walls === undefined) {
    return { x: 0, z: 0 };
  }
  if (walls.halfX !== undefined) {
    const hx = num(walls.halfX, 0) - m;
    const hz = num(walls.halfZ, 0) - m;
    if (!(hx > 0) || !(hz > 0)) {
      return { x: 0, z: 0 };
    }
    return { x: Math.max(-hx, Math.min(hx, px)), z: Math.max(-hz, Math.min(hz, pz)) };
  }
  if (walls.cylinder === true) {
    const limit = num(walls.radius, 0) - m;
    if (!(limit > 0)) {
      return { x: 0, z: 0 };
    }
    const rho = Math.sqrt(px * px + pz * pz);
    if (rho > limit) {
      return { x: px * limit / rho, z: pz * limit / rho };
    }
    return { x: px, z: pz };
  }
  const limit = num(walls.apothem, 0) - m;
  const normals = faceNormals(walls.sides, walls.azimuth0);
  if (!(limit > 0) || normals.length === 0) {
    return { x: 0, z: 0 };
  }
  let cx = px;
  let cz = pz;
  for (let pass = 0; pass < 2; pass++) {
    for (const n of normals) {
      const d = cx * n.x + cz * n.z;
      if (d > limit) {
        cx -= (d - limit) * n.x;
        cz -= (d - limit) * n.z;
      }
    }
  }
  return { x: cx, z: cz };
}

// Bounding radius of the footprint (the rejection-sampling box).
function boundRadius(walls) {
  if (walls === null || walls === undefined) {
    return 0;
  }
  if (walls.halfX !== undefined) {
    return Math.max(num(walls.halfX, 0), num(walls.halfZ, 0));
  }
  if (walls.cylinder === true) {
    return num(walls.radius, 0);
  }
  const n = Math.floor(num(walls.sides, 0));
  const a = num(walls.apothem, 0);
  if (n < 3 || a <= 0) {
    return 0;
  }
  return a / Math.cos(Math.PI / n);
}

// Uniform-IN-AREA point inside the volume (rejection sampling with the
// caller's seeded draw): no ring bias, corners included. Falls back to the
// centre after the try cap so a degenerate volume never spins.
function samplePoint(walls, draw, margin) {
  const bound = boundRadius(walls);
  if (!(bound > 0) || typeof draw !== "function") {
    return { x: 0, z: 0 };
  }
  for (let i = 0; i < 40; i++) {
    const x = (2 * draw() - 1) * bound;
    const z = (2 * draw() - 1) * bound;
    if (insideWalls(x, z, walls, margin)) {
      return { x: x, z: z };
    }
  }
  return { x: 0, z: 0 };
}

// Emission corners of the solid footprint: N-gon vertices at
// rho = apothem/cos(pi/n) on the corner azimuths azimuth0 + step*(k+0.5);
// drum points on cylinderRadius at azimuth0 + step*k. Degenerate -> [].
function polygonCorners(sides, apothem, cylinderRadius, cylinderActive, azimuth0) {
  const n = Math.floor(num(sides, 0));
  const a0 = num(azimuth0, 0);
  if (n < 3) {
    return [];
  }
  const step = 360 / n;
  let r;
  let offset;
  if (cylinderActive === true) {
    r = num(cylinderRadius, 0);
    offset = 0;
  } else {
    const a = num(apothem, 0);
    if (a <= 0) {
      return [];
    }
    r = a / Math.cos(Math.PI / n);
    offset = step * 0.5;
  }
  if (!(r > 0)) {
    return [];
  }
  const out = [];
  for (let k = 0; k < n; k++) {
    const az = (a0 + offset + k * step) * Math.PI / 180;
    out.push({ x: r * Math.sin(az), z: r * Math.cos(az) });
  }
  return out;
}

// Distance to the nearest wall (face half-planes / drum radius); the swell
// fades to flat inside marginWall so sheets never poke through the faces.
function wallDistance(x, z, walls) {
  const px = num(x, 0);
  const pz = num(z, 0);
  if (walls === null || walls === undefined) {
    return 0;
  }
  if (walls.halfX !== undefined) {
    const hx = num(walls.halfX, 0);
    const hz = num(walls.halfZ, 0);
    return Math.min(hx - Math.abs(px), hz - Math.abs(pz));
  }
  if (walls.cylinder === true) {
    const r = num(walls.radius, 0);
    return r - Math.sqrt(px * px + pz * pz);
  }
  const a = num(walls.apothem, 0);
  const n = Math.floor(num(walls.sides, 0));
  if (n < 3 || a <= 0) {
    return 0;
  }
  let best = a;
  for (let k = 0; k < n; k++) {
    const az = (num(walls.azimuth0, 0)) + k * 360 / n;
    const rad = az * Math.PI / 180;
    const d = a - (px * Math.sin(rad) + pz * Math.cos(rad));
    if (d < best) {
      best = d;
    }
  }
  return best;
}

// Is a face at this azimuth front-facing for a camera at camYaw? Both in
// degrees, same convention as Cube.faceAzimuth / the camera orbit. The
// mirror only reflects window quads of front-facing faces (back faces would
// show rear layers through the reflection).
function frontFacing(faceAzDeg, camYawDeg) {
  const a = num(faceAzDeg, 0);
  const c = num(camYawDeg, 0);
  return Math.cos((a - c) * Math.PI / 180) > 0.02;
}

// The flat sheet's two ends (the gate keeps Atlantis off sheets; the helper
// completes the footprint vocabulary for tests and defensive callers).
function sheetEnds(faceWidth) {
  const w = num(faceWidth, 0);
  if (!(w > 0)) {
    return [];
  }
  return [{ x: -w / 2, z: 0 }, { x: w / 2, z: 0 }];
}
