/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: CC0-1.0
*/

// Atlantis volume geometry (pure JS): containment predicates, uniform-area
// samplers, bubble emission corners. Azimuths are degrees at the API boundary,
// same convention as capGeometry.js. Degenerate inputs answer false / empty.

.import "layerGeometry.js" as LayerGeometry

const isFiniteNumber = LayerGeometry.isFiniteNumber;

function num(value, def) {
  const n = Number(value);
  return Number.isFinite(n) ? n : def;
}

// Outward face normals of the N-gon, cached by (sides, azimuth0): the swim
// rebuilds them per fish and wall pass. The returned array is SHARED: callers
// must never mutate it.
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
  // vector3d stores float32: rim vertices round a hair past their own face
  // plane, so the boundary counts as inside.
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

// Project (x, z) back inside the shrunk volume: box clamp, two passes of
// N-gon half-plane projection (corners settle) or drum radial clamp.
// Degenerate walls answer the centre.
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

// Uniform-IN-AREA point inside the volume, rejection-sampled with the
// caller's seeded draw: no ring bias, corners included. Falls back to the
// centre after the try cap.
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

// Emission corners of the footprint: N-gon vertices at apothem/cos(pi/n) on
// azimuth0 + step*(k+0.5); drum points on cylinderRadius at azimuth0 + step*k.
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

// Is the face at this azimuth front-facing for a camera at camYaw (both
// degrees, Cube.faceAzimuth convention)? The mirror only reflects quads of
// front-facing faces; back faces would show rear layers through it.
function frontFacing(faceAzDeg, camYawDeg) {
  const a = num(faceAzDeg, 0);
  const c = num(camYawDeg, 0);
  return Math.cos((a - c) * Math.PI / 180) > 0.02;
}
