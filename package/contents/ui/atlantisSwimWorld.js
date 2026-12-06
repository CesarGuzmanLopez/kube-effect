/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Atlantis swim world helpers: Poisson spawn over the real footprint, the
// uniform neighbor grid, and the optional breach parabola + splash picker.
// Pure JS, deterministic by seed. Re-exported by atlantisSwim.js.

.import "layerGeometry.js" as LayerGeometry
.import "atlantisGeometry.js" as Geometry

const finiteOr = LayerGeometry.finiteOr;

function clamp(value, min, max) {
  return Math.min(max, Math.max(min, value));
}

function spawnPoisson(walls, count, bodyLen, draw) {
  const inradius = walls.cylinder === true ? walls.radius : walls.apothem;
  const r = Number.isFinite(inradius) && inradius > 0 ? inradius : 100;
  const minDist = Math.max(20, 0.9 * (finiteOr(bodyLen) === null ? 40 : bodyLen));
  const pts = [];
  for (let i = 0; i < count; i++) {
    let best = null;
    for (let tries = 0; tries < 40; tries++) {
      const p = Geometry.samplePoint(walls, draw, 6);
      const rad = Math.sqrt(p.x * p.x + p.z * p.z);
      if (rad < 0.25 * r) {
        continue;
      }
      let ok = true;
      for (const q of pts) {
        const d = Math.sqrt((p.x - q.x) * (p.x - q.x) + (p.z - q.z) * (p.z - q.z));
        if (d < minDist) {
          ok = false;
          break;
        }
      }
      if (ok) {
        best = p;
        break;
      }
      if (best === null) {
        best = p;
      }
    }
    pts.push(best === null ? { x: 0.4 * r, z: 0 } : best);
  }
  return pts;
}

function buildGrid(fishes, cellSize) {
  const cs = finiteOr(cellSize);
  const cell = cs === null || cs <= 0 ? PERCEPTION_RADIUS : cs;
  const map = Object.create(null);
  for (const f of fishes) {
    const key = Math.floor(f.position.x / cell) + "|" + Math.floor(f.position.y / cell) + "|" + Math.floor(f.position.z / cell);
    if (map[key] === undefined) {
      map[key] = [];
    }
    map[key].push(f);
  }
  return { cell: cell, map: map };
}

function gridNeighbors(grid, position, radius) {
  const span = Math.max(1, Math.ceil(radius / grid.cell));
  const cx = Math.floor(position.x / grid.cell);
  const cy = Math.floor(position.y / grid.cell);
  const cz = Math.floor(position.z / grid.cell);
  const out = [];
  for (let dx = -span; dx <= span; dx++) {
    for (let dy = -span; dy <= span; dy++) {
      for (let dz = -span; dz <= span; dz++) {
        const bucket = grid.map[(cx + dx) + "|" + (cy + dy) + "|" + (cz + dz)];
        if (bucket !== undefined) {
          for (const f of bucket) {
            out.push(f);
          }
        }
      }
    }
  }
  out.sort((a, b) => a.index - b.index);
  return out;
}

function startBreach(fish, surfaceY, usableHeight, draw) {
  const apex = surfaceY + usableHeight * (0.10 + 0.10 * draw());
  const T = 1.2 + 0.8 * draw();
  const H = Math.max(20, apex - fish.position.y);
  fish.breach = { vy: 4 * H / T, g: 8 * H / (T * T), out: false, maxY: fish.position.y, t0: 0 };
  return fish.breach;
}

function breachStep(fish, dt, surfaceY, topY, walls, body) {
  const b = fish.breach;
  if (b === null || b === undefined) {
    return false;
  }
  const h = clamp(finiteOr(dt) === null ? 0.016 : dt, 0.001, 0.05);
  b.vy -= b.g * h;
  fish.position.y += b.vy * h;
  fish.position.x += fish.velocity.x * h * 62.5;
  fish.position.z += fish.velocity.z * h * 62.5;
  const c = clampPosition(fish.position, walls, 0, body);
  fish.position.x = c.x;
  fish.position.z = c.z;
  fish.position.y = Math.min(fish.position.y, topY);
  b.maxY = Math.max(b.maxY, fish.position.y);
  const sp = Math.sqrt(fish.velocity.x * fish.velocity.x + fish.velocity.z * fish.velocity.z) * 62.5 || 1;
  fish.pitch = -Math.asin(clamp(b.vy / Math.sqrt(sp * sp + b.vy * b.vy), -1, 1));
  fish.yaw = Math.atan2(fish.velocity.z, fish.velocity.x);
  fish.velocity.y = b.vy / 62.5;
  fish.speed = Math.sqrt(sp * sp + b.vy * b.vy) / 62.5;
  if (fish.position.y > surfaceY) {
    b.out = true;
  }
  if (b.out && fish.position.y < surfaceY - 6 && b.vy < 0) {
    fish.breach = null;
    return false;
  }
  return true;
}

function breachSchedulerTick(state, dt, rate, count, draw) {
  const r = clamp(finiteOr(rate) === null ? 30 : rate, 0, 100);
  if (r <= 0 || count < 1) {
    return -1;
  }
  state.in -= dt;
  if (state.in > 0) {
    return -1;
  }
  state.in = (60 - 0.4 * r) * (0.5 + 0.5 * draw());
  return Math.floor(draw() * count) % count;
}

function splashPick(states, n) {
  const out = [];
  for (let i = 0; i < states.length && out.length < n; i++) {
    if (states[i].delay > 0) {
      out.push(i);
    }
  }
  return out;
}

function clampPosition(position, walls, levelY, body) {
  const margin = Math.max(6, (finiteOr(body) === null ? 0 : body) * 0.55);
  let x = finiteOr(position.x) === null ? 0 : position.x;
  let z = finiteOr(position.z) === null ? 0 : position.z;
  const y = finiteOr(position.y) === null ? 0 : position.y;
  if (walls.halfX !== undefined) {
    const hx = finiteOr(walls.halfX) === null ? 100 : walls.halfX;
    const hz = finiteOr(walls.halfZ) === null ? 100 : walls.halfZ;
    x = clamp(x, -hx * 0.9, hx * 0.9);
    z = clamp(z, -hz * 0.9, hz * 0.9);
  } else if (walls.cylinder === true) {
    const limit = finiteOr(walls.radius) - margin;
    const rho = Math.sqrt(x * x + z * z);
    if (limit > 0 && rho > limit) {
      x *= limit / rho;
      z *= limit / rho;
    }
  } else {
    const limit = finiteOr(walls.apothem) - margin;
    const normals = Geometry.faceNormals(walls.sides, walls.azimuth0);
    if (limit > 0) {
      for (let pass = 0; pass < 2; pass++) {
        for (const nn of normals) {
          const d = x * nn.x + z * nn.z;
          if (d > limit) {
            x -= (d - limit) * nn.x;
            z -= (d - limit) * nn.z;
          }
        }
      }
    }
  }
  const yMin = finiteOr(walls.yMin);
  const yMax = finiteOr(walls.yMax);
  const hy = finiteOr(levelY) === null ? 0 : levelY;
  const ry = yMin !== null && yMax !== null && yMax > yMin ? clamp(y, yMin, yMax) : clamp(y, hy - 80, hy + 80);
  return Qt.vector3d(x, ry, z);
}

