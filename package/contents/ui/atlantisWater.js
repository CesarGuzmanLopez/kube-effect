/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Atlantis water model (option C, texture-dominant): minimal correct CPU
// swell (3 LONG directional sines, effective amplitude <= 1 % of the column,
// wall-attenuated, no Gerstner, no lateral deformation) + containment helpers
// (amplitude budget, per-vertex Y clamp, smoothstep wall attenuation, fish
// ceiling) + the subdivided sheet grid and its LOD. Pure JS, offscreen-testable.
// No slosh: the sheet stays level (user decision, less visual noise).

.import "layerGeometry.js" as LayerGeometry
.import "atlantisGeometry.js" as Geometry

const finiteOr = LayerGeometry.finiteOr;

// Relative wavelengths (x footprint diameter): 25-50 % of the visible width
// (short waves alias on the coarse grid); shares sum 0.9.
const WAVE_L = [0.40, 0.30, 0.45];
const WAVE_SHARE = [0.4, 0.3, 0.2];
const WAVE_DIR = [0, 50, 115];
const WAVE_PHASE = [0.0, 1.7, 3.9];
const WAVE_SPEED = 60;

function clamp(value, min, max) {
  return Math.min(max, Math.max(min, value));
}

function smoothstep(edge0, edge1, x) {
  const t = clamp((x - edge0) / (edge1 - edge0 || 1), 0, 1);
  return t * t * (3 - 2 * t);
}

// Component table: k, A, D, omega, phi (no Gerstner Q).
function waveComponents(diameter, ampTotal, speed) {
  const d = finiteOr(diameter);
  const a = finiteOr(ampTotal);
  const s = finiteOr(speed);
  const dia = d === null || d <= 0 ? 100 : d;
  const amp = a === null || a < 0 ? 0 : a;
  const spd = s === null ? 0.5 : clamp(s, 0, 2);
  const out = [];
  for (let i = 0; i < 3; i++) {
    const L = WAVE_L[i] * dia;
    const k = 2 * Math.PI / L;
    const rad = WAVE_DIR[i] * Math.PI / 180;
    out.push({
      k: k,
      A: amp * WAVE_SHARE[i],
      dx: Math.cos(rad),
      dz: Math.sin(rad),
      omega: k * WAVE_SPEED * spd,
      phi: WAVE_PHASE[i]
    });
  }
  return out;
}

// Vertical swell offset at precomputed D_i.p dots.
function waveHeight(dots, t, comp) {
  const pt = finiteOr(t);
  const tt = pt === null ? 0 : pt;
  let h = 0;
  for (let i = 0; i < comp.length; i++) {
    const c = comp[i];
    h += c.A * Math.sin(c.k * dots[i] - c.omega * tt + c.phi);
  }
  return h;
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

// Fast-spin shake add-on, QUANTISED to four buckets (0 / 25 / 50 / 100 % of
// 1 % of the water column). The mesh buffers do not rebuild per change, but
// the component table is a fresh object and the swell should read as steps;
// four buckets keep both costs bounded. Bucket 0 is also the falling edge,
// so the amplitude returns exactly to the knob.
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

function clampWaveY(y, bottomY, surfaceY, marginY) {
  const m = finiteOr(marginY) === null ? 0 : marginY;
  const lo = (finiteOr(bottomY) === null ? 0 : bottomY) + m;
  const hi = (finiteOr(surfaceY) === null ? 0 : surfaceY) - m;
  const yy = finiteOr(y) === null ? 0 : y;
  if (hi <= lo) {
    return (lo + hi) / 2;
  }
  return clamp(yy, lo, hi);
}

// Distance to the nearest wall (face half-planes / drum radius).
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

// Fish ceiling: surface minus fish margin minus the swell bound.
function fishCeiling(surfaceY, usableHeight, ampBound, fishMarginPct) {
  const s = finiteOr(surfaceY) === null ? 0 : surfaceY;
  const u = finiteOr(usableHeight);
  const uh = u === null || u <= 0 ? 0 : u;
  const b = finiteOr(ampBound) === null ? 0 : ampBound;
  const p = finiteOr(fishMarginPct);
  const pct = p === null ? 6 : clamp(p, 2, 15);
  return s - Math.max(uh * pct / 100, 4) - b;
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

// Subdivided water surface: rings x segments polar grid clipped to the
// silhouette, so the swell displaces the WHOLE sheet (a centre+rim fan
// would stay nearly flat). Same azimuth/UV convention as capGeometry.js:
// x = r*sin(a), z = r*cos(a), u/v in [0,1] over the bounding radius.
// Degenerate input answers EMPTY arrays (the safe mid-sync state).
function waterGridGeometry(sides, apothem, radius, useDisc, rings, segments) {
  const nr = Math.floor(finiteOr(rings) === null ? 0 : rings);
  // POLYGON: two samples per side, so the ring lands on every CORNER and on
  // every face midpoint. A regular angular grid (e.g. 12 around a square)
  // never samples the corners: the boundary becomes a chord and the sheet
  // visibly cuts the polygon's tips. The counted LOD keeps governing the
  // radial rings; the angular count is the silhouette's own.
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

// --- Mesh LOD with hysteresis (~15 %), decided OUTSIDE the animation tick.
// Level 0 = 6x20, 1 = 9x32, 2 = 12x40; boundaries 250 / 700 px of face width.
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
