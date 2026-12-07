/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: CC0-1.0
*/

// Atlantis swim world helpers: Poisson spawn over the real footprint, the
// uniform neighbor grid, and the optional breach parabola + splash picker.
// Pure JS, deterministic by seed. Re-exported by atlantisSwim.js.

.import "layerGeometry.js" as LayerGeometry
.import "atlantisGeometry.js" as Geometry

const finiteOr = LayerGeometry.finiteOr;
// Grid-cell fallback. It repeats Swim.PERCEPTION_RADIUS (140) on purpose:
// atlantisSwim.js imports THIS module, so importing the constant back would
// be a cycle; a null cellSize still gets a sane cell instead of a
// ReferenceError.
const FALLBACK_CELL = 140;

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

// Cell key: ONE packed integer instead of an "x|y|z" string (three string
// concatenations per fish per cell per tick). Each axis is biased by KEY_BIAS
// cells and packed in KEY_DIM digits, so the key stays inside 2^30 and is a
// canonical array index. An index beyond +-511 cells (>= 71 000 px from the
// origin at the 140 px fallback cell) would alias: far outside any solid this
// effect draws, and the fish containment never leaves the tank.
const KEY_BIAS = 512;
const KEY_DIM = 1024;

function cellKey(ix, iy, iz) {
  return (ix + KEY_BIAS) * KEY_DIM * KEY_DIM + (iy + KEY_BIAS) * KEY_DIM + (iz + KEY_BIAS);
}

function buildGrid(fishes, cellSize) {
  const cs = finiteOr(cellSize);
  const cell = cs === null || cs <= 0 ? FALLBACK_CELL : cs;
  const map = Object.create(null);
  for (const f of fishes) {
    const key = cellKey(Math.floor(f.position.x / cell), Math.floor(f.position.y / cell), Math.floor(f.position.z / cell));
    if (map[key] === undefined) {
      map[key] = [];
    }
    map[key].push(f);
  }
  return { cell: cell, map: map };
}

// Scratch neighbour list: no behaviour needs a distance order (separation,
// cohesion, alignment and the wall terms are order-independent sums), so the
// list is neither sorted nor reallocated. It is cleared and refilled per
// call; the caller must CONSUME it before the next gridNeighbors call (Boids
// uses it within one fish's step, then calls no other grid query).
let neighborScratch = [];

function gridNeighbors(grid, position, radius) {
  const span = Math.max(1, Math.ceil(radius / grid.cell));
  const cx = Math.floor(position.x / grid.cell);
  const cy = Math.floor(position.y / grid.cell);
  const cz = Math.floor(position.z / grid.cell);
  const out = neighborScratch;
  out.length = 0;
  for (let dx = -span; dx <= span; dx++) {
    for (let dy = -span; dy <= span; dy++) {
      for (let dz = -span; dz <= span; dz++) {
        const bucket = grid.map[cellKey(cx + dx, cy + dy, cz + dz)];
        if (bucket !== undefined) {
          for (let i = 0; i < bucket.length; i++) {
            out.push(bucket[i]);
          }
        }
      }
    }
  }
  return out;
}

function startBreach(fish, surfaceY, usableHeight, draw) {
  const apex = surfaceY + usableHeight * (0.60 + 0.40 * draw());
  // Airtime: a short arc crosses the tank at >1000 px/s and reads as a blink.
  // The measured 1.6 s flight peaks at ~1190 px/s; 3.0-4.2 s decelerates the
  // climb to a readable ~450 px/s with the same apex (gravity does the rest).
  const T = 3.0 + 1.2 * draw();
  const H = Math.max(20, apex - fish.position.y);
  // cruise: the speed the fish had before the jump. The fall inflates
  // fish.speed and leaves a large velocity.y; the re-entry restores both.
  fish.breach = { vy: 4 * H / T, g: 8 * H / (T * T), out: false, maxY: fish.position.y, t0: 0, cruise: fish.speed };
  return fish.breach;
}

function breachStep(fish, dt, surfaceY, topY, walls, body, radius, halfHeight) {
  const b = fish.breach;
  if (b === null || b === undefined) {
    return false;
  }
  const h = clamp(finiteOr(dt) === null ? 0.016 : dt, 0.001, 0.05);
  b.vy -= b.g * h;
  fish.position.y += b.vy * h;
  fish.position.x += fish.velocity.x * h * 62.5;
  fish.position.z += fish.velocity.z * h * 62.5;
  // Horizontally the arc keeps the SAME radius as the swim, so the body never
  // crosses a side face. Vertically it must be free to LEAVE the water (the
  // water clamp belongs to swimming): only the lid stops it. Passing the half
  // height to clampPosition would cap y under the surface, the fish never
  // crossed it and the jump never ended, so it sank and stayed down.
  const c = clampPosition(fish.position, walls, 0, body, radius);
  fish.position.x = c.x;
  fish.position.z = c.z;
  const hh = finiteOr(halfHeight);
  const ceiling = topY - (hh === null ? 0 : hh);
  fish.position.y = Math.min(fish.position.y, ceiling);
  b.maxY = Math.max(b.maxY, fish.position.y);
  const sp = Math.sqrt(fish.velocity.x * fish.velocity.x + fish.velocity.z * fish.velocity.z) * 62.5 || 1;
  fish.pitch = -Math.asin(clamp(b.vy / Math.sqrt(sp * sp + b.vy * b.vy), -1, 1));
  fish.yaw = Math.atan2(fish.velocity.z, fish.velocity.x);
  fish.velocity.y = b.vy / 62.5;
  fish.speed = Math.sqrt(sp * sp + b.vy * b.vy) / 62.5;
  if (fish.position.y > surfaceY) {
    b.out = true;
  }
  // Any descending arc ends once it is back under the surface, whether or not
  // it ever cleared it: a jump whose apex stayed inside the water must not own
  // the fish forever.
  if (b.vy < 0 && fish.position.y < surfaceY - 6) {
    fish.breach = null;
    // Re-entry: resume the pre-jump cruise ON THE HORIZONTAL PLANE. Keeping
    // the fall's vertical speed made the fish dive nose-down for the next
    // frames, which reads as "swimming vertically" the moment it lands.
    const cruise = finiteOr(b.cruise);
    const sp = cruise === null || cruise <= 0 ? 1 : cruise;
    const hx = finiteOr(fish.velocity.x) === null ? 0 : fish.velocity.x;
    const hz = finiteOr(fish.velocity.z) === null ? 0 : fish.velocity.z;
    const len = Math.sqrt(hx * hx + hz * hz);
    // A third of the cruise DOWNWARD: a fish that re-enters dead level reads
    // as a bug, while the fall's own speed (several cruises) read as a dive.
    const drop = sp * 0.35;
    if (len > 1e-6) {
      fish.velocity = Qt.vector3d(hx / len * sp, -drop, hz / len * sp);
    } else {
      fish.velocity = Qt.vector3d(Math.cos(fish.yaw) * sp, -drop, Math.sin(fish.yaw) * sp);
    }
    fish.speed = Math.sqrt(sp * sp + drop * drop);
    fish.pitch = Math.asin(drop / fish.speed);
    fish.regain = 2.0;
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

// Rise ceiling of one bubble state: a breach splash keeps its own short top
// above the surface until it respawns, while the normal pool stops at the
// water surface. Pure so the jet is testable offscreen.
function bubbleTop(state, fallbackTop) {
  if (state !== null && state !== undefined && state.jet === true) {
    const top = finiteOr(state.top);
    if (top !== null && top > 0) {
      return top;
    }
  }
  const fallback = finiteOr(fallbackTop);
  return fallback === null ? 0 : fallback;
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

// In-place clamp: writes the contained x/y/z back into `position` and
// returns it, so the hot overlap pass and the integrator re-contain without a
// Qt.vector3d per fish per pass. The scalar math is the single source for
// clampPosition too.
function clampPositionInPlace(position, walls, levelY, body, radius, halfHeight) {
  // The margin is the body's own horizontal radius when the holder knows it:
  // the centre then stays far enough inside the face for the head and tail.
  const r = finiteOr(radius);
  const margin = Math.max(6, r !== null ? r : (finiteOr(body) === null ? 0 : body) * 0.55);
  let x = finiteOr(position.x) === null ? 0 : position.x;
  let z = finiteOr(position.z) === null ? 0 : position.z;
  const y = finiteOr(position.y) === null ? 0 : position.y;
  if (walls.halfX !== undefined) {
    const hx = finiteOr(walls.halfX) === null ? 100 : walls.halfX;
    const hz = finiteOr(walls.halfZ) === null ? 100 : walls.halfZ;
    // Same inset rule as the polygon: the body radius, never less than the
    // legacy 10 % of the half size.
    const ix = Math.max(hx * 0.1, margin);
    const iz = Math.max(hz * 0.1, margin);
    x = clamp(x, -Math.max(0, hx - ix), Math.max(0, hx - ix));
    z = clamp(z, -Math.max(0, hz - iz), Math.max(0, hz - iz));
  } else if (walls.cylinder === true) {
    const limit = finiteOr(walls.radius) - margin;
    const rho = Math.sqrt(x * x + z * z);
    if (limit > 0 && rho > limit) {
      x *= limit / rho;
      z *= limit / rho;
    }
  } else {
    // INSCRIBED CIRCLE, not the per-face half-spaces: both half-spaces admit
    // the corner between two faces, where the faces are pushed out by
    // CubeFaceDisplacement and leave a seam. A fish parked at that corner was
    // visible through the seam, over the desktop. The inscribed circle keeps
    // every body its margin away from the faces and never near a vertex.
    const limit = finiteOr(walls.apothem) - margin;
    const rho = Math.sqrt(x * x + z * z);
    if (limit > 0 && rho > limit) {
      x *= limit / rho;
      z *= limit / rho;
    }
  }
  const yMin = finiteOr(walls.yMin);
  const yMax = finiteOr(walls.yMax);
  const hy = finiteOr(levelY) === null ? 0 : levelY;
  // With a known half height the TOP and BOTTOM stay inside the column:
  // floor raised, water surface lowered. A crossed range (tiny tank, big fish)
  // falls back to the plain clamp so the fish never gets a dead position.
  const half = finiteOr(halfHeight);
  if (half !== null && half > 0 && yMin !== null) {
    const surface = finiteOr(walls.surfaceY);
    const ceiling = yMax !== null ? (surface !== null ? Math.min(yMax, surface) : yMax) : surface;
    const floor = yMin + half;
    const top = ceiling !== null ? ceiling - half : null;
    if (top !== null && top > floor) {
      position.x = x;
      position.y = clamp(y, floor, top);
      position.z = z;
      return position;
    }
  }
  const ry = yMin !== null && yMax !== null && yMax > yMin ? clamp(y, yMin, yMax) : clamp(y, hy - 80, hy + 80);
  position.x = x;
  position.y = ry;
  position.z = z;
  return position;
}

// Value-returning clamp (the public helper, also unit-tested): copies the
// input into a fresh vector and clamps it in place, so the caller's vector is
// never mutated.
function clampPosition(position, walls, levelY, body, radius, halfHeight) {
  return clampPositionInPlace(Qt.vector3d(
    finiteOr(position.x) === null ? 0 : position.x,
    finiteOr(position.y) === null ? 0 : position.y,
    finiteOr(position.z) === null ? 0 : position.z
  ), walls, levelY, body, radius, halfHeight);
}

