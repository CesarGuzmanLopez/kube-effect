/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: CC0-1.0
*/

// Atlantis swim world helpers: Poisson spawn over the real footprint, the
// uniform neighbor grid, and the optional breach parabola + splash picker.
// Pure JS, deterministic by seed. Re-exported by atlantisSwim.js.

.import "../common/geometry/layerGeometry.js" as LayerGeometry
.import "../common/geometry/hullGeometry.js" as Hull
.import "../common/scalars.js" as Scalars
.import "../interior/globeGeometry.js" as GlobeGeo

const finiteOr = LayerGeometry.finiteOr;
// Grid-cell fallback, repeating Swim.PERCEPTION_RADIUS (140): atlantisSwim
// imports THIS module, so importing the constant back would be a cycle.
const FALLBACK_CELL = 140;

const clamp = Scalars.clamp;

function spawnPoisson(walls, count, bodyLen, draw) {
  const inradius = walls.cylinder === true ? walls.radius : walls.apothem;
  const r = Number.isFinite(inradius) && inradius > 0 ? inradius : 100;
  const minDist = Math.max(20, 0.9 * (finiteOr(bodyLen) === null ? 40 : bodyLen));
  const pts = [];
  for (let i = 0; i < count; i++) {
    let best = null;
    for (let tries = 0; tries < 40; tries++) {
      const p = Hull.samplePoint(walls, draw, 6);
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

// Cell key: ONE packed integer instead of an "x|y|z" string (three
// concatenations per fish per tick). Each axis is biased by KEY_BIAS and
// packed in KEY_DIM digits; beyond +-511 cells the key would alias.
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

// Scratch neighbour list: no behaviour needs a distance order (the terms
// are order-independent sums), so it is never sorted nor reallocated.
// The caller must CONSUME it before the next gridNeighbors call.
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

// walls (optional) carries the solid's envelope: topY caps the apex under the
// lid and a live sphere (globe + globeRadius) caps it on the ball, so a globe
// jump never plans an arc far outside the glass.
function startBreach(fish, surfaceY, usableHeight, draw, walls) {
  const w = walls !== null && walls !== undefined ? walls : {};
  const usable = finiteOr(usableHeight) === null ? 0 : usableHeight;
  let apex = surfaceY + usable * (0.60 + 0.40 * draw());
  const lid = finiteOr(w.topY);
  if (lid !== null) {
    apex = Math.min(apex, lid);
  }
  if (w.globe === true) {
    const ball = finiteOr(w.globeRadius);
    if (ball !== null && ball > 0) {
      const px = finiteOr(fish.position.x) === null ? 0 : fish.position.x;
      const pz = finiteOr(fish.position.z) === null ? 0 : fish.position.z;
      const rho = Math.hypot(px, pz);
      apex = Math.min(apex, Math.sqrt(Math.max(0, ball * ball - rho * rho)));
    }
  }
// Airtime 3.0-4.2 s: a short arc would cross the tank so fast it reads
// as a blink; the slow climb to the same apex keeps the jump readable.
  const T = 3.0 + 1.2 * draw();
  const H = Math.max(20, apex - fish.position.y);
// cruise: the pre-jump speed. The fall inflates fish.speed and velocity.y;
// the re-entry restores both.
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
// The arc keeps the swim's horizontal radius (the body never crosses a
// side face) but y is free to LEAVE the water: only the lid caps it.
// Capping y under the surface would leave the jump never-ending.
  const c = clampPosition(fish.position, walls, 0, body, radius);
  fish.position.x = c.x;
  fish.position.z = c.z;
  const hh = finiteOr(halfHeight);
  const ceiling = topY - (hh === null ? 0 : hh);
  fish.position.y = Math.min(fish.position.y, ceiling);
// Globe: the arc lives inside the ball, not just under the lid. Clamp the
// height to the sphere at this horizontal radius, then X/Z to the sphere
// circle at the final height (the tank clamp above kept the flat walls).
  if (walls !== null && walls !== undefined && walls.globe === true) {
    const ball = finiteOr(walls.globeRadius);
    if (ball !== null && ball > 0) {
      const rho = Math.hypot(fish.position.x, fish.position.z);
      fish.position.y = Math.min(fish.position.y, Math.sqrt(Math.max(0, ball * ball - rho * rho)));
      const circle = GlobeGeo.sphereRadiusAt(ball, fish.position.y);
      const radius2 = Math.hypot(fish.position.x, fish.position.z);
      if (circle <= 0) {
        fish.position.x = 0;
        fish.position.z = 0;
      } else if (radius2 > circle) {
        fish.position.x *= circle / radius2;
        fish.position.z *= circle / radius2;
      }
    }
  }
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
// the fall's vertical speed reads as a nose-down dive on landing.
    const cruise = finiteOr(b.cruise);
    const sp = cruise === null || cruise <= 0 ? 1 : cruise;
    const hx = finiteOr(fish.velocity.x) === null ? 0 : fish.velocity.x;
    const hz = finiteOr(fish.velocity.z) === null ? 0 : fish.velocity.z;
    const len = Math.sqrt(hx * hx + hz * hz);
// A third of the cruise DOWNWARD: a dead-level re-entry reads as a bug;
// the fall's own speed reads as a dive.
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


// Rise ceiling of one bubble state: a breach splash keeps its own short
// top above the surface until it respawns; the normal pool stops at water.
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
// returns it, so the hot passes avoid a Qt.vector3d per fish per pass.
function clampPositionInPlace(position, walls, levelY, body, radius, halfHeight) {
// The margin is the body's own horizontal radius when the holder knows
// it: the centre stays far enough inside the face for the head and tail.
  const r = finiteOr(radius);
  const margin = Math.max(6, r !== null ? r : (finiteOr(body) === null ? 0 : body) * 0.55);
  let x = finiteOr(position.x) === null ? 0 : position.x;
  let z = finiteOr(position.z) === null ? 0 : position.z;
  const y = finiteOr(position.y) === null ? 0 : position.y;
  if (walls.halfX !== undefined) {
    const hx = finiteOr(walls.halfX) === null ? 100 : walls.halfX;
    const hz = finiteOr(walls.halfZ) === null ? 100 : walls.halfZ;
// Same inset rule as the polygon: the body radius, never less than 10 %
// of the half size.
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
// the corner between two faces, where CubeFaceDisplacement leaves a seam
// a parked fish shows through. The circle keeps bodies away from faces.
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

// Value-returning clamp (public helper): copies into a fresh vector and
// clamps in place, so the caller's vector is never mutated.
function clampPosition(position, walls, levelY, body, radius, halfHeight) {
  return clampPositionInPlace(Qt.vector3d(
    finiteOr(position.x) === null ? 0 : position.x,
    finiteOr(position.y) === null ? 0 : position.y,
    finiteOr(position.z) === null ? 0 : position.z
  ), walls, levelY, body, radius, halfHeight);
}

