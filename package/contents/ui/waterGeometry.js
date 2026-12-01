.import "layerGeometry.js" as LayerGeometry

/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Pure water-volume generator behind WaterMesh.qml; one responsibility per
// file like capGeometry.js, no KWin or scene imports. The water FILLS the
// solid: a polar grid (rings x segments) whose outer ring sits on the LIVE
// hull boundary minus a small inset, plus a lateral skirt extruded down to
// the bottom cap. The walls are the container: the wave fades to zero at the
// rim so the contact line never oscillates, and that line slides along the
// wall following the tilted plane, clamped between floor and ceiling.
// Contract: positions/normals as Qt.vector3d, indexes plain ints, surface
// CCW seen from +Y (the capGeometry fan convention), skirt CCW seen from
// outside (the arcGeometry convention). Degenerate input answers EMPTY
// arrays, the safe mid-sync state.

const finiteOr = LayerGeometry.finiteOr;

// Grid resolution: 12 rings x 48 segments ~= 673 vertices with the skirt.
const WATER_RINGS = 12;
const WATER_SEGMENTS = 48;
// Outer fraction of the radius where the wave fades to zero (rim band).
const WATER_FADE_BAND = 0.3;
const DEG2RAD = Math.PI / 180;

function clamp01(value) {
  return Math.min(1, Math.max(0, value));
}

// Boundary radius at azimuth theta: the drum disc, or the N-gon edge
// r(theta) = apothem / cos((theta mod step) - halfStep) with step = 2pi/n.
// The face planes sit at the apothem; corners reach a/cos(halfStep).
// Degenerate input answers 0.
function boundaryRadius(theta, sides, apothem, useDisc, radius) {
  const angle = finiteOr(theta);
  if (angle === null) {
    return 0;
  }
  if (useDisc === true) {
    const r = finiteOr(radius);
    return r === null || r <= 0 ? 0 : r;
  }
  const a = finiteOr(apothem);
  const rawSides = finiteOr(sides);
  if (a === null || a <= 0 || rawSides === null || Math.floor(rawSides) < 3) {
    return 0;
  }
  const n = Math.floor(rawSides);
  const step = (2 * Math.PI) / n;
  const halfStep = Math.PI / n;
  const phi = angle - step * Math.floor(angle / step) - halfStep;
  return a / Math.cos(phi);
}

// Mean water-plane height for a 0..1 level of the inner height: the bottom
// cap (-halfHeight) at 0, the top cap (+halfHeight) at 1.
function levelHeight(level01, halfHeight) {
  const h = finiteOr(halfHeight);
  if (h === null || h <= 0) {
    return 0;
  }
  const level = finiteOr(level01);
  return -h + clamp01(level === null ? 0 : level) * (2 * h);
}

// Wave fade over the normalized radius u = r/rBoundary: 1 in the interior,
// smoothly 0 at the rim (u = 1) so the contact line stays put. Monotonic.
function edgeFade(u) {
  const x = clamp01(finiteOr(u) === null ? 0 : u);
  const start = 1 - WATER_FADE_BAND;
  if (x <= start) {
    return 1;
  }
  const t = (x - start) / WATER_FADE_BAND;
  return 1 - t * t * (3 - 2 * t);
}

// d(edgeFade)/du: zero outside the rim band, negative inside it.
function edgeFadeDeriv(u) {
  const x = clamp01(finiteOr(u) === null ? 0 : u);
  const start = 1 - WATER_FADE_BAND;
  if (x <= start || x >= 1) {
    return 0;
  }
  const t = (x - start) / WATER_FADE_BAND;
  return -(6 * t * (1 - t)) / WATER_FADE_BAND;
}

// Unit-amplitude wave field: three travelling sines with wavenumbers scaled
// by the characteristic radius rc so the ripple count is size-independent.
// Returns the height and its analytic partial derivatives (dx, dz).
function waveField(x, z, t, rc) {
  const r = finiteOr(rc);
  if (r === null || r <= 0) {
    return { h: 0, dx: 0, dz: 0 };
  }
  const px = finiteOr(x) === null ? 0 : x;
  const pz = finiteOr(z) === null ? 0 : z;
  const pt = finiteOr(t) === null ? 0 : t;
  const k1 = 11 / r;
  const k2 = 9 / r;
  const k3 = 13 / r;
  const p1 = k1 * px + 2.1 * pt;
  const p2 = k2 * pz + 1.7 * pt;
  const p3 = k3 * (px * 0.6 + pz * 0.8) + 2.6 * pt;
  return {
    h: (Math.sin(p1) + Math.sin(p2) + Math.sin(p3)) / 3,
    dx: (k1 * Math.cos(p1) + k3 * 0.6 * Math.cos(p3)) / 3,
    dz: (k2 * Math.cos(p2) + k3 * 0.8 * Math.cos(p3)) / 3
  };
}

// The full water mesh (surface + skirt) in the solid's local frame.
// params: sides, apothem, radius, useDisc, halfHeight, levelY (mean plane
// height px), tiltX/tiltZ (deg), waveAmp (px), phase (s), rings, segments.
// The tilted plane is y = levelY + gx*x + gz*z with gx = tan(tiltZ),
// gz = -tan(tiltX); the analytic normal includes BOTH the tilt and the wave
// (and its rim-fade gradient). Every vertex y is clamped inside the caps so
// the volume never pokes through. Degenerate input answers EMPTY arrays.
function buildWaterMesh(params) {
  const empty = { positions: [], normals: [], uvs: [], indexes: [] };
  const p = params === null || params === undefined ? {} : params;
  const halfHeight = finiteOr(p.halfHeight);
  const useDisc = p.useDisc === true;
  const apothem = finiteOr(p.apothem);
  const radius = finiteOr(p.radius);
  const rawSides = finiteOr(p.sides);
  if (halfHeight === null || halfHeight <= 0) {
    return empty;
  }
  if (useDisc ? (radius === null || radius <= 0) : (apothem === null || apothem <= 0 || rawSides === null || Math.floor(rawSides) < 3)) {
    return empty;
  }
  const ringsN = Math.floor(finiteOr(p.rings) === null ? WATER_RINGS : p.rings);
  const segs = Math.floor(finiteOr(p.segments) === null ? WATER_SEGMENTS : p.segments);
  if (ringsN < 1 || segs < 3) {
    return empty;
  }
  const n = Math.floor(rawSides);
  const rc = useDisc ? radius : apothem;
  const eps = Math.max(0.5, 0.002 * rc);
  // Y inset never exceeds a quarter height: on a sub-pixel mid-sync solid the
  // radial eps could invert the clamp and push geometry outside the caps.
  const epsY = Math.min(eps, 0.25 * halfHeight);
  const floorY = -halfHeight;
  const ceilY = halfHeight;
  const levelY = finiteOr(p.levelY) === null ? 0 : p.levelY;
  const tiltX = finiteOr(p.tiltX) === null ? 0 : p.tiltX;
  const tiltZ = finiteOr(p.tiltZ) === null ? 0 : p.tiltZ;
  const amp = finiteOr(p.waveAmp) === null ? 0 : p.waveAmp;
  const phase = finiteOr(p.phase) === null ? 0 : p.phase;
  const gx = Math.tan(tiltZ * DEG2RAD);
  const gz = -Math.tan(tiltX * DEG2RAD);

  function clampY(y) {
    return Math.min(ceilY - epsY, Math.max(floorY + epsY, y));
  }
  function boundaryAt(theta) {
    return Math.max(0, boundaryRadius(theta, n, apothem, useDisc, radius) - eps);
  }
  // Analytic surface normal at (x, z, r, rb): plane tilt + wave + fade gradient.
  function normalAt(x, z, r, rb, fade, fadeDeriv, wave) {
    let dfdx = 0;
    let dfdz = 0;
    if (r > 1e-6 && rb > 1e-6) {
      const g = fadeDeriv / rb;
      dfdx = g * (x / r);
      dfdz = g * (z / r);
    }
    const dydx = gx + amp * (dfdx * wave.h + fade * wave.dx);
    const dydz = gz + amp * (dfdz * wave.h + fade * wave.dz);
    const nx = -dydx;
    const ny = 1;
    const nz = -dydz;
    const len = Math.hypot(nx, ny, nz) || 1;
    return Qt.vector3d(nx / len, ny / len, nz / len);
  }

  const positions = [];
  const normals = [];
  // uv0 encodes the GPU wave contract: x = edge-fade weight, y = surface flag
  // (1 surface, 0 skirt). The vertex shader displaces only surface vertices.
  const uvs = [];
  const indexes = [];

  // Centre vertex (r = 0): full fade, wave gradient radial term is zero.
  const centreWave = waveField(0, 0, phase, rc);
  positions.push(Qt.vector3d(0, clampY(levelY + amp * centreWave.h), 0));
  normals.push(normalAt(0, 0, 0, 1, 1, 0, centreWave));
  uvs.push(Qt.vector2d(1, 1));

  // Surface rings 1..ringsN; ring i vertex j index = 1 + (i-1)*segs + j.
  // u = r/rBoundary = i/ringsN, so the fade is per-ring (size-independent).
  for (let i = 1; i <= ringsN; ++i) {
    const f = i / ringsN;
    const fade = edgeFade(f);
    const fadeDeriv = edgeFadeDeriv(f);
    for (let j = 0; j < segs; ++j) {
      const theta = (2 * Math.PI * j) / segs;
      const rb = boundaryAt(theta);
      const r = f * rb;
      const x = r * Math.sin(theta);
      const z = r * Math.cos(theta);
      const wave = waveField(x, z, phase, rc);
      const y = clampY(levelY + gx * x + gz * z + amp * fade * wave.h);
      positions.push(Qt.vector3d(x, y, z));
      normals.push(normalAt(x, z, r, rb, fade, fadeDeriv, wave));
      uvs.push(Qt.vector2d(fade, 1));
    }
  }
  function ringIndex(i, j) {
    return 1 + (i - 1) * segs + (j % segs);
  }
  // Centre fan: CCW seen from +Y (the capFan convention).
  for (let j = 0; j < segs; ++j) {
    indexes.push(0, ringIndex(1, j), ringIndex(1, j + 1));
  }
  // Ring quads: (inner_j, outer_j, outer_j+1) + (inner_j, outer_j+1, inner_j+1).
  for (let i = 1; i < ringsN; ++i) {
    for (let j = 0; j < segs; ++j) {
      const a = ringIndex(i, j);
      const b = ringIndex(i, j + 1);
      const c = ringIndex(i + 1, j);
      const d = ringIndex(i + 1, j + 1);
      indexes.push(a, c, d, a, d, b);
    }
  }

  // Skirt: the boundary ring extruded down to the bottom cap. Top ring rides
  // the clamped tilted plane (the sliding contact line, same y as the surface
  // outer ring); bottom ring sits on the floor. Outward radial normals, CCW
  // seen from outside (the arcGeometry convention).
  const topBase = positions.length;
  const botBase = topBase + segs;
  for (let j = 0; j < segs; ++j) {
    const theta = (2 * Math.PI * j) / segs;
    const rb = boundaryAt(theta);
    const x = rb * Math.sin(theta);
    const z = rb * Math.cos(theta);
    const nx = Math.sin(theta);
    const nz = Math.cos(theta);
    positions.push(Qt.vector3d(x, clampY(levelY + gx * x + gz * z), z));
    normals.push(Qt.vector3d(nx, 0, nz));
    uvs.push(Qt.vector2d(0, 0));
  }
  for (let j = 0; j < segs; ++j) {
    const theta = (2 * Math.PI * j) / segs;
    const rb = boundaryAt(theta);
    positions.push(Qt.vector3d(rb * Math.sin(theta), floorY, rb * Math.cos(theta)));
    normals.push(Qt.vector3d(Math.sin(theta), 0, Math.cos(theta)));
    uvs.push(Qt.vector2d(0, 0));
  }
  for (let j = 0; j < segs; ++j) {
    const a = botBase + j;
    const b = topBase + j;
    const c = botBase + ((j + 1) % segs);
    const d = topBase + ((j + 1) % segs);
    indexes.push(a, c, b, b, c, d);
  }

  return { positions: positions, normals: normals, uvs: uvs, indexes: indexes };
}

// --- inlet tap / overflow jets -------------------------------------

// Radial sway of a falling jet: a sinusoid bounded to +/-amp, travelling in
// phase and height so the stream reads as falling water.
function jetWobbleOffset(phase, y, amp) {
  const a = finiteOr(amp);
  if (a === null || a === 0) {
    return 0;
  }
  const p = finiteOr(phase) === null ? 0 : phase;
  const yy = finiteOr(y) === null ? 0 : y;
  return a * Math.sin(p * 3 + yy * 0.05);
}

// Overflow gaps of the POLYGON solid: one jet on the angular bisector between
// each adjacent face pair, at the apothem radius, when the faces are separated
// (faceDisplacement > 0). The angular gap is step - 2*betaFace with
// betaFace = atan((w/2)/apothem); it vanishes when the faces touch and goes
// negative on overlap, so touching/overlapping faces answer an EMPTY list.
// width is the gap chord at the corner radius. Degenerate input answers [].
function polygonGapJets(apothem, faceWidth, sides, angleTickDeg) {
  const a = finiteOr(apothem);
  const w = finiteOr(faceWidth);
  const rawSides = finiteOr(sides);
  const tick = finiteOr(angleTickDeg);
  if (a === null || a <= 0 || w === null || w <= 0 || rawSides === null || Math.floor(rawSides) < 3 || tick === null) {
    return [];
  }
  const n = Math.floor(rawSides);
  const step = (2 * Math.PI) / n;
  const betaFace = Math.atan(w / 2 / a);
  const gapAngular = step - 2 * betaFace;
  if (gapAngular <= 1e-9) {
    return [];
  }
  // Chord at the SAME radius the jet rides (a ~ faceDistance), so the ribbon
  // fits the opening at its own radius instead of poking past the hull.
  const width = 2 * a * Math.sin(gapAngular / 2);
  const jets = [];
  for (let k = 0; k < n; ++k) {
    jets.push({ azimuth: tick * (k + 0.5), radius: a, width: width });
  }
  return jets;
}

// Overflow seams of the CYLINDER drum: one jet per seam between arcs at the
// bisector azimuth, radius = cylinderRadius, width = the linear surface gap.
// gap <= 0 (arcs touch) answers an EMPTY list. Degenerate input answers [].
function cylinderSeamJets(radius, gap, sides, angleTickDeg) {
  const r = finiteOr(radius);
  const g = finiteOr(gap);
  const rawSides = finiteOr(sides);
  const tick = finiteOr(angleTickDeg);
  if (r === null || r <= 0 || g === null || g <= 0 || rawSides === null || Math.floor(rawSides) < 3 || tick === null) {
    return [];
  }
  const n = Math.floor(rawSides);
  const jets = [];
  for (let k = 0; k < n; ++k) {
    jets.push({ azimuth: tick * (k + 0.5), radius: r, width: g });
  }
  return jets;
}

// Empty slots of the 1-2 DRUM (three slots, fewer real faces): a WIDE jet at
// the centre of each slot without a face (index faceCount..geometryCount-1).
// The opening is the slot chord, so these jets exist even with zero arc gap.
// Degenerate input or no empty slots answers [].
function drumEmptySlotJets(radius, faceCount, geometryCount, angleTickDeg) {
  const r = finiteOr(radius);
  const fc = finiteOr(faceCount);
  const gc = finiteOr(geometryCount);
  const tick = finiteOr(angleTickDeg);
  if (r === null || r <= 0 || fc === null || gc === null || tick === null || Math.floor(gc) < 3) {
    return [];
  }
  const n = Math.floor(gc);
  const faces = Math.max(0, Math.floor(fc));
  const slotChord = 2 * r * Math.sin((tick * Math.PI) / 360);
  const jets = [];
  for (let k = faces; k < n; ++k) {
    jets.push({ azimuth: tick * k, radius: r, width: slotChord * 0.6 });
  }
  return jets;
}

// One ProceduralMesh holding every jet ribbon (tap + overflow). Each jet is a
// thin vertical quad strip {azimuth (deg), radius, width, topY, bottomY} with
// `segments` height levels, swaying radially by jetWobbleOffset. Outward radial
// normals, CCW seen from outside (the arcGeometry convention). A jet with
// width <= 0 or zero height is skipped; an empty/degenerate list answers EMPTY
// arrays. No UVs: the jet material is a flat translucent tint.
function buildJetMesh(jets, phase, wobbleAmp, segments) {
  const empty = { positions: [], normals: [], indexes: [] };
  if (!Array.isArray(jets) || jets.length === 0) {
    return empty;
  }
  const rawSegs = finiteOr(segments);
  const segs = Math.max(1, Math.floor(rawSegs === null ? 8 : rawSegs));
  const ph = finiteOr(phase) === null ? 0 : phase;
  const wob = finiteOr(wobbleAmp) === null ? 0 : wobbleAmp;
  const positions = [];
  const normals = [];
  const indexes = [];
  for (let k = 0; k < jets.length; ++k) {
    const jet = jets[k];
    const az = (finiteOr(jet.azimuth) === null ? 0 : jet.azimuth) * DEG2RAD;
    const rad = finiteOr(jet.radius) === null ? 0 : jet.radius;
    const width = finiteOr(jet.width) === null ? 0 : jet.width;
    const topY = finiteOr(jet.topY) === null ? 0 : jet.topY;
    const botY = finiteOr(jet.bottomY) === null ? 0 : jet.bottomY;
    if (width <= 0 || Math.abs(topY - botY) < 1e-6) {
      continue;
    }
    const nx = Math.sin(az);
    const nz = Math.cos(az);
    const tx = Math.cos(az);
    const tz = -Math.sin(az);
    const hw = width / 2;
    const base = positions.length;
    for (let i = 0; i <= segs; ++i) {
      const y = topY + ((botY - topY) * i) / segs;
      const sway = jetWobbleOffset(ph, y, wob);
      const cx = (rad + sway) * nx;
      const cz = (rad + sway) * nz;
      positions.push(Qt.vector3d(cx - tx * hw, y, cz - tz * hw));
      positions.push(Qt.vector3d(cx + tx * hw, y, cz + tz * hw));
      normals.push(Qt.vector3d(nx, 0, nz));
      normals.push(Qt.vector3d(nx, 0, nz));
    }
    for (let i = 0; i < segs; ++i) {
      const a = base + 2 * i;
      const b = a + 1;
      const c = a + 2;
      const d = a + 3;
      indexes.push(a, c, b, b, c, d);
    }
  }
  return { positions: positions, normals: normals, indexes: indexes };
}
