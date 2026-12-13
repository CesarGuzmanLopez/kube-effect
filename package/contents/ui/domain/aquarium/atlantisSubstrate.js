/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: CC0-1.0
*/

// Atlantis substrate: static relief grid displaced ONCE with seeded value
// noise (dunes + ripples), edge-smoothed so it never pokes the caps. Flora
// rests on the sampled local height, never on a fixed plane. Pure JS.

.import "../common/geometry/layerGeometry.js" as LayerGeometry
.import "../common/geometry/hullGeometry.js" as Hull
.import "../common/geometry/floorGeometry.js" as FloorGeo

const finiteOr = LayerGeometry.finiteOr;

// Deterministic value noise (hash + smooth interpolation), aperiodic:
// same seed, same dunes.
function hash2(ix, iy, seed) {
  let h = (ix * 374761393 + iy * 668265263 + seed * 1442695041) | 0;
  h = (h ^ (h >> 13)) * 1274126177 | 0;
  return ((h ^ (h >> 16)) >>> 0) / 4294967295;
}

function vnoise(x, y, seed) {
  const ix = Math.floor(x);
  const iy = Math.floor(y);
  const fx = x - ix;
  const fy = y - iy;
  const sx = fx * fx * (3 - 2 * fx);
  const sy = fy * fy * (3 - 2 * fy);
  const a = hash2(ix, iy, seed);
  const b = hash2(ix + 1, iy, seed);
  const c = hash2(ix, iy + 1, seed);
  const d = hash2(ix + 1, iy + 1, seed);
  return a + (b - a) * sx + (c - a) * sy + (a - b - c + d) * sx * sy;
}

// Local sand height (px) at (x, z): low-frequency dunes plus finer ripples,
// smoothed to zero at the silhouette edge. edgeRadius is the boundary
// distance along this direction (the disc radius, or the star outline
// radius): the relief fades exactly on the footprint, never past it.
function heightAt(x, z, radius, halfY, seed, edgeRadius) {
  const r = finiteOr(radius) === null || radius <= 0 ? 100 : radius;
  const h = finiteOr(halfY) === null || halfY <= 0 ? 100 : halfY;
  const s = Math.floor(finiteOr(seed) === null ? 0 : seed);
  const edgeValue = finiteOr(edgeRadius);
  const bound = edgeValue === null || edgeValue <= 0 ? r : edgeValue;
  const u = x / (2 * r) + 0.5;
  const v = z / (2 * r) + 0.5;
  const low = vnoise(u * 1.6, v * 1.6, s) - 0.5;
  const mid = vnoise(u * 6.0, v * 6.0, s + 7) - 0.5;
  const height = 0.70 * low + 0.22 * mid;
  const rho = Math.sqrt(x * x + z * z) / bound;
  const edge = 1 - Math.min(1, Math.max(0, (rho - 0.82) / 0.18));
  const sm = edge * edge * (3 - 2 * edge);
  return height * 0.04 * h * 2 * sm;
}

// ---- star footprint (both layouts' 2N outline) -------------------------
// 2N boundary radii of a star footprint: alternating outer/inner, following
// the footprint phase (0: outer point on +Z, the point star; 1: inner point
// on +Z, the folded star's gear). Empty when the inputs cannot describe a
// star. floorGeometry.starFootprintRadii is the single source.
function starRadii(star) {
  if (star === null || star === undefined) {
    return [];
  }
  return FloorGeo.starFootprintRadii(star.points, star.outer, star.inner, star.phase);
}

// Distance from the origin to the star boundary along (x, z). The outline is
// star-shaped about its centre, so the ray meets exactly one edge per turn;
// radii is a starRadii() array. Degenerate input answers the outer radius.
function starBoundaryRadius(x, z, radii) {
  const count = radii !== null && radii !== undefined ? radii.length : 0;
  if (count < 6) {
    return 0;
  }
  const rho = Math.sqrt(x * x + z * z);
  if (rho <= 0) {
    return radii[0];
  }
  const dx = x / rho;
  const dz = z / rho;
  const step = 2 * Math.PI / count;
  let best = Infinity;
  for (let m = 0; m < count; ++m) {
    const next = (m + 1) % count;
    const ax = radii[m] * Math.sin(m * step);
    const az = radii[m] * Math.cos(m * step);
    const bx = radii[next] * Math.sin((m + 1) * step);
    const bz = radii[next] * Math.cos((m + 1) * step);
    const ex = bx - ax;
    const ez = bz - az;
    const det = ex * dz - dx * ez;
    if (Math.abs(det) < 1e-12) {
      continue;
    }
    // Ray t*d meets edge A + s*(B-A); keep the positive hit on the segment.
    const t = (ex * az - ax * ez) / det;
    const s = (dx * az - dz * ax) / det;
    if (t > 0 && s >= -1e-9 && s <= 1 + 1e-9) {
      best = Math.min(best, t);
    }
  }
  return Number.isFinite(best) && best > 0 ? best : radii[0];
}

// Boundary vertices of a star footprint, same phase as the lid: 2N radii,
// alternating outer/inner. Used by the relief and the tests.
function starOutline(star) {
  const radii = starRadii(star);
  const step = radii.length > 0 ? 2 * Math.PI / radii.length : 0;
  const out = [];
  for (let m = 0; m < radii.length; ++m) {
    out.push({
      x: radii[m] * Math.sin(m * step),
      z: radii[m] * Math.cos(m * step),
      radius: radii[m]
    });
  }
  return out;
}

// Outward normal of the relief at (x, z), central differences of the same
// height field (the polygon fan has no Cartesian neighbour rows).
function reliefNormal(x, z, outer, halfY, seed, radii, step) {
  function sample(px, pz) {
    const edge = starBoundaryRadius(px, pz, radii);
    return heightAt(px, pz, outer, halfY, seed, edge > 0 ? edge : outer);
  }
  const dx = (sample(x + step, z) - sample(x - step, z)) / (2 * step);
  const dz = (sample(x, z + step) - sample(x, z - step)) / (2 * step);
  const len = Math.sqrt(dx * dx + 1 + dz * dz);
  return Qt.vector3d(-dx / len, 1 / len, -dz / len);
}

// Radial fan of a STAR footprint: one centre vertex plus "rings" rings of
// exactly 2N vertices each, every vertex on the same fraction of its outline
// vertex. The boundary ring IS the footprint polygon (2N vertices at their
// outer/inner radii) and no triangle leaves it: each ring is the footprint
// scaled about the centre, so the fan covers the concave star instead of
// clipping it to an inscribed N-gon. Same relief and UV contract: the height
// field is sampled per vertex and the UVs are 0.5 + px/(2*outer).
function starSubstrateGeometry(radii, rings, halfY, seed) {
  const count = radii.length;
  const empty = {
    positions: [],
    normals: [],
    uvs: [],
    indexes: []
  };
  if (count < 6) {
    return empty;
  }
  let outer = 0;
  for (const radius of radii) {
    outer = Math.max(outer, radius);
  }
  if (!(outer > 0)) {
    return empty;
  }
  const rows = Math.max(4, Math.floor(finiteOr(rings) === null ? 24 : rings));
  const step = outer / (2 * rows);
  const angleStep = 2 * Math.PI / count;
  const positions = [];
  const normals = [];
  const uvs = [];
  const indexes = [];
  // Centre vertex, then one ring per radial fraction.
  positions.push(Qt.vector3d(0, heightAt(0, 0, outer, halfY, seed, outer), 0));
  normals.push(reliefNormal(0, 0, outer, halfY, seed, radii, step));
  uvs.push(Qt.vector2d(0.5, 0.5));
  for (let k = 1; k <= rows; k++) {
    const fraction = k / rows;
    for (let a = 0; a < count; a++) {
      const angle = a * angleStep;
      const bound = radii[a];
      const px = Math.sin(angle) * bound * fraction;
      const pz = Math.cos(angle) * bound * fraction;
      const y = heightAt(px, pz, outer, halfY, seed, bound);
      positions.push(Qt.vector3d(px, y, pz));
      normals.push(reliefNormal(px, pz, outer, halfY, seed, radii, step));
      uvs.push(Qt.vector2d(0.5 + px / (2 * outer), 0.5 + pz / (2 * outer)));
    }
  }
  // Fan from the centre to the first ring.
  for (let a = 0; a < count; a++) {
    indexes.push(0, 1 + a, 1 + (a + 1) % count);
  }
  // Quad rings (the same winding as the cap fan).
  for (let k = 1; k < rows; k++) {
    const inner = 1 + (k - 1) * count;
    const outerRing = 1 + k * count;
    for (let a = 0; a < count; a++) {
      const next = (a + 1) % count;
      indexes.push(inner + a, outerRing + a, inner + next);
      indexes.push(inner + next, outerRing + a, outerRing + next);
    }
  }
  return {
    positions: positions,
    normals: normals,
    uvs: uvs,
    indexes: indexes
  };
}

// Static displaced grid, clipped to the silhouette; normals recomputed ONCE.
// Three silhouettes: a cylinder's DISC (useDisc: the polygon clamp would show
// the N-gon of the desktop count instead of filling the drum), the polygon
// N-gon, or a STAR footprint (either layout's 2N outline, delegated to the
// fan above). The relief fades out on whichever boundary applies.
function substrateGeometry(radius, cells, halfY, seed, sides, azimuth0, useDisc, star) {
  const radii = starRadii(star);
  if (radii.length > 0) {
    return starSubstrateGeometry(radii, cells, halfY, seed);
  }
  const n = Math.max(4, Math.floor(finiteOr(cells) === null ? 24 : cells));
  const r = finiteOr(radius) === null || radius <= 0 ? 100 : radius;
  const positions = [];
  const normals = [];
  const uvs = [];
  const indexes = [];
  const hs = [];
  for (let j = 0; j <= n; j++) {
    for (let i = 0; i <= n; i++) {
      const x = (i / n * 2 - 1) * r;
      const z = (j / n * 2 - 1) * r;
      const rho = Math.sqrt(x * x + z * z);
      const k = rho > r ? r / rho : 1;
      let px = x * k;
      let pz = z * k;
      if (useDisc !== true) {
        const cp = Hull.clampToWalls(px, pz, { sides: sides, apothem: r * Math.cos(Math.PI / Math.max(3, sides || 4)), azimuth0: azimuth0 || 0 }, 0);
        px = cp.x;
        pz = cp.z;
      }
      const y = heightAt(px, pz, r, halfY, seed, r);
      hs.push(y);
      positions.push(Qt.vector3d(px, y, pz));
      uvs.push(Qt.vector2d(0.5 + px / (2 * r), 0.5 + pz / (2 * r)));
      normals.push(Qt.vector3d(0, 1, 0));
    }
  }
  const stride = n + 1;
  for (let j = 0; j < n; j++) {
    for (let i = 0; i < n; i++) {
      const a = j * stride + i;
      const b = a + 1;
      const c = a + stride;
      const d = c + 1;
      indexes.push(a, c, b, b, c, d);
    }
  }
  // central-difference normals from the height field
  for (let j = 0; j <= n; j++) {
    for (let i = 0; i <= n; i++) {
      const il = Math.max(0, i - 1);
      const ir = Math.min(n, i + 1);
      const jd = Math.max(0, j - 1);
      const ju = Math.min(n, j + 1);
      const dx = (hs[j * stride + ir] - hs[j * stride + il]) / ((ir - il) * (2 * r / n) || 1);
      const dz = (hs[ju * stride + i] - hs[jd * stride + i]) / ((ju - jd) * (2 * r / n) || 1);
      const len = Math.sqrt(dx * dx + 1 + dz * dz);
      normals[j * stride + i] = Qt.vector3d(-dx / len, 1 / len, -dz / len);
    }
  }
  return { positions: positions, normals: normals, uvs: uvs, indexes: indexes };
}
