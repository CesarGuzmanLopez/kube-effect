/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Atlantis substrate: STATIC relief mesh (24x24) displaced ONCE with seeded
// value noise (dunes + ripples), edge-smoothed so it never pokes the caps.
// Flora rests on the sampled local height (coherent "physics"), never on a
// fixed plane. Pure JS, deterministic, offscreen-testable.

.import "layerGeometry.js" as LayerGeometry
.import "atlantisGeometry.js" as Geometry

const finiteOr = LayerGeometry.finiteOr;

// Deterministic value noise (hash + smooth interpolation), periodic-free but
// seeded: same seed, same dunes.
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

// Local substrate height (px) at (x, z): dunes 1-2 cycles/width + ripples
// 4-8 cycles at lower amplitude, edge-smoothed to zero at the silhouette.
function heightAt(x, z, radius, halfY, seed) {
  const r = finiteOr(radius) === null || radius <= 0 ? 100 : radius;
  const h = finiteOr(halfY) === null || halfY <= 0 ? 100 : halfY;
  const s = Math.floor(finiteOr(seed) === null ? 0 : seed);
  const u = x / (2 * r) + 0.5;
  const v = z / (2 * r) + 0.5;
  const low = vnoise(u * 1.6, v * 1.6, s) - 0.5;
  const mid = vnoise(u * 6.0, v * 6.0, s + 7) - 0.5;
  const height = 0.70 * low + 0.22 * mid;
  const rho = Math.sqrt(x * x + z * z) / r;
  const edge = 1 - Math.min(1, Math.max(0, (rho - 0.82) / 0.18));
  const sm = edge * edge * (3 - 2 * edge);
  return height * 0.04 * h * 2 * sm;
}

// Static displaced grid (cells x cells) over the square footprint, clipped
// radially to the silhouette; normals recomputed ONCE from the heights.
// useDisc: a CYLINDER's sand is a DISC. The polygon branch clamps to the
// N-gon face planes (the drum's triangle/square silhouette); with useDisc the
// clamp is radial, otherwise the seabed under a cylinder shows the polygon of
// the desktop count instead of filling the drum.
function substrateGeometry(radius, cells, halfY, seed, sides, azimuth0, useDisc) {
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
        const cp = Geometry.clampToWalls(px, pz, { sides: sides, apothem: r * Math.cos(Math.PI / Math.max(3, sides || 4)), azimuth0: azimuth0 || 0 }, 0);
        px = cp.x;
        pz = cp.z;
      }
      const y = heightAt(px, pz, r, halfY, seed);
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
  // central-difference normals from the height field (once)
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
