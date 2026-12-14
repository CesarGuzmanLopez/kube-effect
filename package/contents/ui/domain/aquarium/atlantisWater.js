/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Atlantis water model (pure JS): GPU swell uniforms (two long directional
// sines plus one short detail sine, no Gerstner, amplitude <= 1 % of the
// column, wall-attenuated), containment helpers, and the subdivided sheet
// grid with its LOD. The sheet stays level.

.import "../common/geometry/layerGeometry.js" as LayerGeometry
.import "../common/geometry/wallGeometry.js" as WallGeo
.import "../common/scalars.js" as Scalars

const finiteOr = LayerGeometry.finiteOr;

// Wavelengths relative to the x footprint diameter: two long directional
// sines (big swell) and one short detail sine. The shares sum 0.9, the same
// ceiling as waveAmplitudeBound().
const WAVE_L = [0.40, 0.30, 0.14];
const WAVE_SHARE = [0.45, 0.30, 0.15];
const WAVE_DIR = [0, 50, 115];
const WAVE_PHASE = [0.0, 1.7, 3.9];
const WAVE_SPEED = 60;

const clamp = Scalars.clamp;

function smoothstep(edge0, edge1, x) {
  const t = clamp((x - edge0) / (edge1 - edge0 || 1), 0, 1);
  return t * t * (3 - 2 * t);
}

// Amplitude budget: knob % mapped x0.12, hard-capped at 1 % of the column.
function waveAmplitudeTotal(usableHeight, ampPct) {
  const u = finiteOr(usableHeight);
  const p = finiteOr(ampPct);
  const uh = u === null || u <= 0 ? 0 : u;
  const pct = p === null ? 0 : clamp(p, 0, 30);
  return Math.min(uh * pct / 100 * 0.12, 0.01 * uh);
}

function waveAmplitudeBound(ampTotal) {
  const a = finiteOr(ampTotal);
  return (a === null || a < 0 ? 0 : a) * 0.9;
}

// Uniform payload for the vertex shader swell: wave numbers, amplitudes,
// direction components, angular speeds, phases and the hard displacement
// bound (0.9 * amp). diameter uses the same scale as waterGridGeometry.
function waveUniforms(diameter, ampTotal, speed) {
  const d = finiteOr(diameter);
  const a = finiteOr(ampTotal);
  const s = finiteOr(speed);
  const dia = d === null || d <= 0 ? 100 : d;
  const amp = a === null || a < 0 ? 0 : a;
  const spd = s === null ? 0.5 : clamp(s, 0, 2);
  const k = [];
  const A = [];
  const dx = [];
  const dz = [];
  const omega = [];
  const phase = [];
  for (let i = 0; i < 3; i++) {
    const L = WAVE_L[i] * dia;
    const ki = 2 * Math.PI / L;
    const rad = WAVE_DIR[i] * Math.PI / 180;
    k.push(ki);
    A.push(amp * WAVE_SHARE[i]);
    dx.push(Math.cos(rad));
    dz.push(Math.sin(rad));
    omega.push(ki * WAVE_SPEED * spd);
    phase.push(WAVE_PHASE[i]);
  }
  return {
    k: Qt.vector3d(k[0], k[1], k[2]),
    a: Qt.vector3d(A[0], A[1], A[2]),
    dirX: Qt.vector3d(dx[0], dx[1], dx[2]),
    dirZ: Qt.vector3d(dz[0], dz[1], dz[2]),
    omega: Qt.vector3d(omega[0], omega[1], omega[2]),
    phase: Qt.vector3d(phase[0], phase[1], phase[2]),
    bound: waveAmplitudeBound(amp)
  };
}

// Fast-spin shake add-on in four buckets (0 / 25 / 50 / 100 % of 1 % of the
// column): bucket 0 returns the amplitude exactly to the knob, so the component
// table only rebuilds when the bucket changes.
function swellShake(usableHeight, disturbance) {
  const u = finiteOr(usableHeight);
  const d = finiteOr(disturbance);
  const uh = u === null || u <= 0 ? 0 : u;
  const dist = d === null || d <= 0 ? 0 : clamp(d, 0, 1);
  const bucket = dist > 0.85 ? 1 : dist > 0.6 ? 0.5 : dist > 0.4 ? 0.25 : 0;
  return uh * 0.01 * bucket;
}

// Total swell amplitude fed to the mesh: the knob plus the shake add-on.
function swellAmp(base, usableHeight, disturbance) {
  const b = finiteOr(base);
  return (b === null || b < 0 ? 0 : b) + swellShake(usableHeight, disturbance);
}

// Distance to the nearest wall (face half-planes, drum radius or apothem).
function wallDistance(x, z, walls) {
  const px = finiteOr(x) === null ? 0 : x;
  const pz = finiteOr(z) === null ? 0 : z;
  if (walls === null || walls === undefined) {
    return 0;
  }
  if (walls.halfX !== undefined) {
    const hx = finiteOr(walls.halfX) === null ? 0 : walls.halfX;
    const hz = finiteOr(walls.halfZ) === null ? 0 : walls.halfZ;
    return Math.min(hx - Math.abs(px), hz - Math.abs(pz));
  }
  if (walls.cylinder === true) {
    const r = finiteOr(walls.radius) === null ? 0 : walls.radius;
    return r - Math.sqrt(px * px + pz * pz);
  }
  const a = finiteOr(walls.apothem) === null ? 0 : walls.apothem;
  const n = Math.floor(finiteOr(walls.sides) === null ? 0 : walls.sides);
  if (n < 3 || a <= 0) {
    return 0;
  }
  let best = a;
  for (let k = 0; k < n; k++) {
    const az = ((finiteOr(walls.azimuth0) === null ? 0 : walls.azimuth0) + k * 360 / n) * Math.PI / 180;
    const d = a - (px * Math.sin(az) + pz * Math.cos(az));
    if (d < best) {
      best = d;
    }
  }
  return best;
}

function wallAttenuation(x, z, walls, marginWall) {
  const m = finiteOr(marginWall);
  const mw = m === null || m <= 0 ? 1 : m;
  return smoothstep(0, mw, wallDistance(x, z, walls));
}

// Radial extent of the silhouette at azimuth theta (rad): the drum radius,
// or the N-gon face-plane intersection a / max_k cos(theta - alpha_k).
function silhouetteRadius(theta, sides, apothem, radius, useDisc) {
  if (useDisc === true) {
    const r = finiteOr(radius);
    return r === null || r <= 0 ? 0 : r;
  }
  const n = Math.floor(finiteOr(sides) === null ? 0 : sides);
  const a = finiteOr(apothem);
  if (n < 3 || a === null || a <= 0) {
    return 0;
  }
  let best = 0;
  for (let k = 0; k < n; k++) {
    const d = Math.cos(theta - k * 2 * Math.PI / n);
    if (d > best) {
      best = d;
    }
  }
  return best > 1e-9 ? a / best : 0;
}

// Walls the sheet is clipped to (single source): the drum radius, the point
// star's inscribed disc, the ball circle at the sheet level, or the N-gon
// half-planes (Polygon and the folded star). globeRadiusAtSheet is
// globeGeometry.sphereRadiusAt(solid.globeRadius, sheetY).
function sheetWalls(solid, globeRadiusAtSheet) {
  const s = solid;
  if (WallGeo.footprintDisc(s)) {
    return {
      cylinder: true,
      radius: s.globeActive === true ? globeRadiusAtSheet : s.wallRadius,
      azimuth0: 0
    };
  }
  return {
    sides: s.geometryCount,
    apothem: s.wallRadius,
    azimuth0: s.faceAzimuth(0)
  };
}

// Subdivided water surface: rings x segments polar grid clipped to the
// silhouette, so the swell displaces the whole sheet (a centre+rim fan stays
// nearly flat). Same azimuth/UV convention as capGeometry.js.
function waterGridGeometry(sides, apothem, radius, useDisc, rings, segments) {
  const nr = Math.floor(finiteOr(rings) === null ? 0 : rings);
  // POLYGON: two samples per side, so a ring lands on corners and face
  // midpoints (a regular angular grid misses the corners and its boundary
  // chords cut the silhouette tips). `segments` governs the disc only.
  const ns = useDisc === true ? Math.floor(finiteOr(segments) === null ? 0 : segments) : 2 * Math.max(3, Math.floor(finiteOr(sides) === null ? 0 : sides));
  const empty = {
    positions: [],
    normals: [],
    uvs: [],
    indexes: []
  };
  if (nr < 1 || ns < 3) {
    return empty;
  }
  const rhoRef = useDisc === true ? finiteOr(radius) : (finiteOr(apothem) === null ? 0 : apothem / Math.cos(Math.PI / Math.max(3, Math.floor(finiteOr(sides) === null ? 0 : sides))));
  if (rhoRef === null || !(rhoRef > 0) || silhouetteRadius(0, sides, apothem, radius, useDisc) <= 0) {
    return empty;
  }
  const positions = [Qt.vector3d(0, 0, 0)];
  const normals = [Qt.vector3d(0, 1, 0)];
  const uvs = [Qt.vector2d(0.5, 0.5)];
  const rmax = [];
  for (let j = 0; j < ns; j++) {
    rmax.push(silhouetteRadius(j * 2 * Math.PI / ns, sides, apothem, radius, useDisc));
  }
  for (let i = 1; i <= nr; i++) {
    const f = i / nr;
    for (let j = 0; j < ns; j++) {
      const theta = j * 2 * Math.PI / ns;
      const r = f * rmax[j];
      const x = r * Math.sin(theta);
      const z = r * Math.cos(theta);
      positions.push(Qt.vector3d(x, 0, z));
      normals.push(Qt.vector3d(0, 1, 0));
      uvs.push(Qt.vector2d(0.5 + x / (2 * rhoRef), 0.5 + z / (2 * rhoRef)));
    }
  }
  const indexes = [];
  for (let j = 0; j < ns; j++) {
    indexes.push(0, 1 + j, 1 + (j + 1) % ns);
  }
  for (let i = 0; i < nr - 1; i++) {
    const b = 1 + i * ns;
    const b2 = 1 + (i + 1) * ns;
    for (let j = 0; j < ns; j++) {
      const j1 = (j + 1) % ns;
      indexes.push(b + j, b2 + j, b2 + j1);
      indexes.push(b + j, b2 + j1, b + j1);
    }
  }
  return {
    positions: positions,
    normals: normals,
    uvs: uvs,
    indexes: indexes
  };
}

// --- Mesh LOD (rings x segments) with ~15 % hysteresis, decided OUTSIDE
// the animation tick; boundaries 250 / 700 px of face width.
const LOD_RINGS = [4, 6, 8];
const LOD_SEGS = [8, 12, 16];
const LOD_BOUNDS = [250, 700];

function lodLevel(sizePx, current) {
  const s = finiteOr(sizePx);
  const cur = clamp(Math.floor(finiteOr(current) === null ? 1 : current), 0, 2);
  const size = s === null ? 0 : s;
  const target = size < LOD_BOUNDS[0] ? 0 : size < LOD_BOUNDS[1] ? 1 : 2;
  if (target > cur) {
    return size >= LOD_BOUNDS[cur] * 1.15 ? target : cur;
  }
  if (target < cur) {
    return size <= LOD_BOUNDS[cur - 1] * 0.85 ? target : cur;
  }
  return cur;
}

function lodMesh(level) {
  const l = clamp(Math.floor(finiteOr(level) === null ? 1 : level), 0, 2);
  return { rings: LOD_RINGS[l], segments: LOD_SEGS[l] };
}
