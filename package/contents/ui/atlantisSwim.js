/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Atlantis swim model, clean-room rewrite. Classic Boids in px/tick units at
// a 62.5 Hz reference clock, integrated with real dt (clamped <= 0.05 s):
//   separation in body lengths | alignment | soft cohesion
//   + per-fish sinusoidal wander (persistent phase/frequency)
//   + TANGENTIAL wall steering (turn parallel before the limit; the normal
//     velocity component is never cancelled, no snaps)
//   + speed renormalised to the species cruise AFTER all forces (a fish can
//     never decay to a standstill at the centre of mass)
//   + size-limited turn rate and a vertical share cap (|pitch| <= ~7 deg).
// Spawn is Poisson-disk over the real footprint (see spawnPoisson). Breach is
// an optional simple parabola layered on top. No OU, no startle, no depth
// bands, no straggler seek, no root-motion tricks: the Boids owns position.
// Pure JS, deterministic by seed, offscreen-testable.

.import "layerGeometry.js" as LayerGeometry
.import "atlantisGeometry.js" as Geometry
.import "atlantisSwimWorld.js" as World

const finiteOr = LayerGeometry.finiteOr;

const MAX_FISH = 40;
const DEFAULT_SEED = 0;
const PERCEPTION_RADIUS = 140;
const MIN_DISTANCE = 30;
const MAX_SPEED = 1.6;
const MIN_SPEED = 0.4;
// rad/s per size class: small maneuverable, large calm.
const TURN_RATE = [2.6, 2.2, 1.8];
// Steering accelerations in px/tick^2 (62.5 Hz reference). Each term is
// BOUNDED: an unnormalised cohesion (proportional to distance) always wins
// and collapses the school into a ball at the centre.
const SEP_ACCEL = 0.12;
const ALIGN_ACCEL = 0.04;
const COH_ACCEL = 0.01;
const WANDER_ACCEL = 0.01;
const WALL_ACCEL = 0.18;
const MAX_ACCEL = 0.16;

let seedState = DEFAULT_SEED;

function setSeed(value) {
  const n = finiteOr(value);
  seedState = Number.isFinite(n) ? Math.floor(n) : DEFAULT_SEED;
  return seedState;
}

function frandom() {
  seedState = (seedState * 1103515245 + 12345) & 0x7fffffff;
  return seedState / 0x80000000;
}

function clamp(value, min, max) {
  return Math.min(max, Math.max(min, value));
}

// ---------------------------------------------------------------- spawn ---

// Poisson-disk 2D over the real footprint: rejection sampling with a minimum
// pair distance (0.9 body lengths) and a centre exclusion (0.25 radius), so
// the school never starts piled in the middle. Deterministic via draw().

// ---------------------------------------------------------------- state ---

function Fish(index, seed, halfX, halfZ, levelY, waterLevel, species) {
  this.index = index;
  this.species = clamp(Math.floor(finiteOr(species) === null ? 1 : species), 0, 2);
  this.position = Qt.vector3d(0, finiteOr(levelY) === null ? 0 : levelY, 0);
  const ang = 2 * Math.PI * frandom();
  this.velocity = Qt.vector3d(Math.cos(ang), 0, Math.sin(ang));
  this.speed = MIN_SPEED + (MAX_SPEED - MIN_SPEED) * frandom();
  this.yaw = ang;
  this.pitch = 0;
  this.clock = 0;
  this.wph = [2 * Math.PI * frandom(), 2 * Math.PI * frandom(), 2 * Math.PI * frandom()];
  this.wf = [0.20 + 0.25 * frandom(), 0.20 + 0.25 * frandom(), 0.20 + 0.25 * frandom()];
  this.breach = null;
}

// Deterministic per-fish proportions (local LCG, index + seed).
function fishProportions(index, seed) {
  const si = finiteOr(index);
  const ss = finiteOr(seed);
  let s = ((ss === null ? 0 : Math.floor(ss)) + (si === null ? 0 : Math.floor(si)) * 7919) & 0x7fffffff;
  function draw() {
    s = (s * 1103515245 + 12345) & 0x7fffffff;
    return s / 0x80000000;
  }
  return { height: 0.7 + 0.6 * draw(), width: 0.6 + 0.8 * draw(), length: 0.8 + 0.4 * draw() };
}

// Heading (deg) -> node euler Y (deg) for the model's measured forward axis.
function headingToYawDeg(phiDeg, axis) {
  if (axis === "Xp") return -phiDeg;
  if (axis === "Xm") return 180 - phiDeg;
  if (axis === "Zm") return 270 - phiDeg;
  return 90 - phiDeg; // Zp
}

// ---------------------------------------------------------------- forces ---

function unitOf(x, y, z) {
  const len = Math.sqrt(x * x + y * y + z * z);
  if (!(len > 1e-9)) {
    return { x: 0, y: 0, z: 0 };
  }
  return { x: x / len, y: y / len, z: z / len };
}

// Reynolds steering: each returned force is a DIRECTION plus how crowded the
// fish is; the caller turns it into a bounded acceleration.
function neighborForces(fish, pool, perception, minDist) {
  let sx = 0;
  let sy = 0;
  let sz = 0;
  let ax = 0;
  let ay = 0;
  let az = 0;
  let cx = 0;
  let cy = 0;
  let cz = 0;
  let crowd = 0;
  let n = 0;
  for (const o of pool) {
    if (o.index === fish.index) {
      continue;
    }
    const dx = fish.position.x - o.position.x;
    const dy = fish.position.y - o.position.y;
    const dz = fish.position.z - o.position.z;
    const d2 = dx * dx + dy * dy + dz * dz;
    if (d2 >= perception * perception) {
      continue;
    }
    const d = Math.sqrt(d2);
    if (d < minDist) {
      const w = (minDist - d) / minDist;
      const u = unitOf(dx, dy, dz);
      sx += u.x * w;
      sy += u.y * w;
      sz += u.z * w;
      crowd += w;
    }
    ax += o.velocity.x;
    ay += o.velocity.y;
    az += o.velocity.z;
    cx += o.position.x;
    cy += o.position.y;
    cz += o.position.z;
    n++;
  }
  return {
    sep: unitOf(sx, sy, sz),
    crowd: clamp(crowd, 0, 1),
    ali: n > 0 ? unitOf(ax, ay, az) : unitOf(0, 0, 0),
    coh: n > 0 ? unitOf(cx / n - fish.position.x, cy / n - fish.position.y, cz / n - fish.position.z) : unitOf(0, 0, 0),
    n: n
  };
}

// Repulsion inside a 15 % band of the limit (box / N-gon / drum), bounded by
// WALL_ACCEL.
function wallForce(position, walls, body) {
  const x = finiteOr(position.x) === null ? 0 : position.x;
  const z = finiteOr(position.z) === null ? 0 : position.z;
  const margin = Math.max(6, (finiteOr(body) === null ? 0 : body) * 0.55);
  if (walls.halfX !== undefined) {
    const hx = finiteOr(walls.halfX) === null ? 100 : walls.halfX;
    const hz = finiteOr(walls.halfZ) === null ? 100 : walls.halfZ;
    const near = Math.min(1 - Math.abs(x) / hx, 1 - Math.abs(z) / hz);
    if (near > 0.15) {
      return { x: 0, y: 0, z: 0 };
    }
    const push = (0.15 - near) / 0.15;
    return { x: -Math.sign(x) * push * WALL_ACCEL, y: 0, z: -Math.sign(z) * push * WALL_ACCEL };
  }
  const radial = walls.cylinder === true;
  const outer = radial ? finiteOr(walls.radius) : finiteOr(walls.apothem);
  const limit = outer - margin;
  if (!(limit > 0)) {
    return { x: 0, y: 0, z: 0 };
  }
  const band = outer * 0.15;
  if (radial) {
    const rho = Math.sqrt(x * x + z * z);
    if (rho <= limit - band || rho === 0) {
      return { x: 0, y: 0, z: 0 };
    }
    const push = clamp((rho - (limit - band)) / band, 0, 1) * WALL_ACCEL;
    return { x: -x / rho * push, y: 0, z: -z / rho * push };
  }
  const normals = Geometry.faceNormals(walls.sides, walls.azimuth0);
  let px = 0;
  let pz = 0;
  for (const nn of normals) {
    const d = x * nn.x + z * nn.z;
    if (d > limit - band) {
      const push = clamp((d - (limit - band)) / band, 0, 1) * WALL_ACCEL;
      px -= nn.x * push;
      pz -= nn.z * push;
    }
  }
  return { x: px, y: 0, z: pz };
}

// Tangential steering: near a face, blend the heading toward the wall tangent
// (turn parallel, keep the speed). Never cancels the normal component.
function tangentialSteer(fish, walls) {
  if (walls.halfX !== undefined || walls.cylinder === true) {
    return { x: 0, y: 0, z: 0 };
  }
  const a = finiteOr(walls.apothem) === null ? 0 : walls.apothem;
  if (!(a > 0)) {
    return { x: 0, y: 0, z: 0 };
  }
  const normals = Geometry.faceNormals(walls.sides, walls.azimuth0);
  let bn = null;
  let bd = -1e9;
  for (const nn of normals) {
    const d = fish.position.x * nn.x + fish.position.z * nn.z;
    if (d > bd) {
      bd = d;
      bn = nn;
    }
  }
  if (bn === null || bd <= a * 0.80) {
    return { x: 0, y: 0, z: 0 };
  }
  const vn = fish.velocity.x * bn.x + fish.velocity.z * bn.z;
  if (vn <= 0) {
    return { x: 0, y: 0, z: 0 };
  }
  const tx = fish.velocity.x - bn.x * vn;
  const tz = fish.velocity.z - bn.z * vn;
  const tl = Math.sqrt(tx * tx + tz * tz);
  if (tl <= 1e-6) {
    return { x: 0, y: 0, z: 0 };
  }
  const k = 0.3 * clamp((bd - a * 0.80) / (a * 0.15), 0, 1);
  const sp = Math.sqrt(fish.velocity.x * fish.velocity.x + fish.velocity.z * fish.velocity.z) || 1;
  return {
    x: tx / tl * sp * k,
    y: 0,
    z: tz / tl * sp * k
  };
}

// Safety containment (the steering above keeps fish off the walls normally).

// ------------------------------------------------------------------ grid ---



// ---------------------------------------------------------------- breach ---





// ------------------------------------------------------------------ step ---

function step(fish, others, walls, levelY, waterLevel, speedMultiplier, bodyLength, grid, dt) {
  const h = clamp(finiteOr(dt) === null ? 1 / 62.5 : dt, 0.001, 0.05);
  const ticks = h * 62.5;
  const spd = finiteOr(speedMultiplier) === null ? 1 : speedMultiplier;
  const body = finiteOr(bodyLength) === null ? 0 : bodyLength;
  const volHint = finiteOr(walls.perception);
  const perception = Math.max(PERCEPTION_RADIUS, body * 3, volHint === null ? 0 : volHint);
  const minDist = Math.max(MIN_DISTANCE, body * 1.4);

  if (fish.breach !== null && fish.breach !== undefined) {
    const surface = finiteOr(walls.surfaceY) === null ? 0 : walls.surfaceY;
    const top = finiteOr(walls.topY) === null ? surface + 200 : walls.topY;
    if (breachStep(fish, h, surface, top, walls, body)) {
      return { position: fish.position, velocity: fish.velocity, yaw: fish.yaw, pitch: fish.pitch, speed: fish.speed };
    }
  }

  const pool = grid ? gridNeighbors(grid, fish.position, perception) : others;
  const nf = neighborForces(fish, pool, perception, minDist);
  const vhat = unitOf(fish.velocity.x, fish.velocity.y, fish.velocity.z);
  const wall = wallForce(fish.position, walls, body);
  const steer = tangentialSteer(fish, walls);
  fish.clock += h;
  const wx = WANDER_ACCEL * Math.sin(2 * Math.PI * fish.wf[0] * fish.clock + fish.wph[0]);
  const wy = WANDER_ACCEL * 0.25 * Math.sin(2 * Math.PI * fish.wf[1] * fish.clock + fish.wph[1]);
  const wz = WANDER_ACCEL * Math.cos(2 * Math.PI * fish.wf[2] * fish.clock + fish.wph[2]);
  const yMin = finiteOr(walls.yMin);
  const yMax = finiteOr(walls.yMax);
  const midY = yMin !== null && yMax !== null && yMax > yMin ? (yMin + yMax) / 2 : null;
  const cy = midY === null ? 0 : clamp((midY - fish.position.y) * 0.0006, -WANDER_ACCEL, WANDER_ACCEL);
  // Vertical envelope: soft repulsion off the water surface and the floor so
  // no fish can pin itself against either plane.
  const surfaceY = finiteOr(walls.surfaceY);
  const floorY = finiteOr(walls.yMin);
  const marginY = Math.max(20, body * 1.5);
  let vy2 = 0;
  if (surfaceY !== null && surfaceY - fish.position.y < marginY) {
    vy2 -= (1 - Math.max(0, surfaceY - fish.position.y) / marginY) * WALL_ACCEL;
  }
  if (floorY !== null && fish.position.y - floorY < marginY) {
    vy2 += (1 - Math.max(0, fish.position.y - floorY) / marginY) * WALL_ACCEL;
  }

  // Bounded accelerations (px/tick^2): separation only acts while crowded,
  // alignment steers the heading, cohesion is a nudge (never a tractor beam).
  const sepGain = nf.crowd * SEP_ACCEL;
  let ax = nf.sep.x * sepGain + (nf.ali.x - vhat.x) * ALIGN_ACCEL + nf.coh.x * COH_ACCEL + wall.x + steer.x + wx;
  let ay = nf.sep.y * sepGain + (nf.ali.y - vhat.y) * ALIGN_ACCEL + nf.coh.y * COH_ACCEL + wall.y + wy + cy + vy2;
  let az = nf.sep.z * sepGain + (nf.ali.z - vhat.z) * ALIGN_ACCEL + nf.coh.z * COH_ACCEL + wall.z + steer.z + wz;
  const alen = Math.sqrt(ax * ax + ay * ay + az * az);
  if (alen > MAX_ACCEL) {
    const k = MAX_ACCEL / alen;
    ax *= k;
    ay *= k;
    az *= k;
  }
  fish.velocity.x += ax * ticks;
  fish.velocity.y += ay * ticks;
  fish.velocity.z += az * ticks;


  // Renormalise to cruise AFTER all forces: no fish can park at the centre.
  const vlen = Math.sqrt(fish.velocity.x * fish.velocity.x + fish.velocity.y * fish.velocity.y + fish.velocity.z * fish.velocity.z) || 1;
  const targetSpeed = clamp(fish.speed * spd, MIN_SPEED, MAX_SPEED);
  const scale = targetSpeed / vlen;
  fish.velocity.x *= scale;
  fish.velocity.y *= scale;
  fish.velocity.z *= scale;

  // Vertical share cap: the envelope above owns the sign, this keeps the
  // nose near horizontal (|pitch| <= ~10 deg) whatever the steering sums to.
  const vyMax = targetSpeed * 0.12;
  if (Math.abs(fish.velocity.y) > vyMax) {
    fish.velocity.y = fish.velocity.y > 0 ? vyMax : -vyMax;
    const hxz2 = Math.sqrt(Math.max(1e-6, targetSpeed * targetSpeed - fish.velocity.y * fish.velocity.y));
    const cxz2 = Math.sqrt(fish.velocity.x * fish.velocity.x + fish.velocity.z * fish.velocity.z) || 1;
    fish.velocity.x *= hxz2 / cxz2;
    fish.velocity.z *= hxz2 / cxz2;
  }

  const turn = TURN_RATE[fish.species] * h;
  const desiredYaw = Math.atan2(fish.velocity.z, fish.velocity.x);
  let dyaw = desiredYaw - fish.yaw;
  while (dyaw > Math.PI) dyaw -= 2 * Math.PI;
  while (dyaw < -Math.PI) dyaw += 2 * Math.PI;
  fish.yaw += clamp(dyaw, -turn, turn);
  const desiredPitch = -Math.asin(clamp(fish.velocity.y / targetSpeed, -1, 1));
  fish.pitch += clamp(desiredPitch - fish.pitch, -turn, turn);

  fish.position.x += fish.velocity.x * ticks;
  fish.position.y += fish.velocity.y * ticks;
  fish.position.z += fish.velocity.z * ticks;
  const preY = fish.position.y;
  fish.position = clampPosition(fish.position, walls, finiteOr(levelY) === null ? 0 : levelY, body);
  if (Math.abs(fish.position.y - preY) > 1e-6) {
    fish.velocity.y = 0;
  }
  return { position: fish.position, velocity: fish.velocity, yaw: fish.yaw, pitch: fish.pitch, speed: targetSpeed };
}
// Hard non-overlap pass over the whole school (positions only), run after
// every fish integrated: each pair closer than the body-scaled minimum is
// pushed apart by half the deficit, then re-contained in the solid. O(n^2)
// on <= MAX_FISH, deterministic (no RNG consumption).
function resolveOverlaps(pool, walls, bodies) {
  const n = pool ? pool.length : 0;
  let fixed = 0;
  for (let i = 0; i < n; i++) {
    const a = pool[i];
    for (let j = i + 1; j < n; j++) {
      const b = pool[j];
      const dx = b.position.x - a.position.x;
      const dy = b.position.y - a.position.y;
      const dz = b.position.z - a.position.z;
      const d2 = dx * dx + dy * dy + dz * dz;
      const bi = bodies && bodies[i] !== undefined ? finiteOr(bodies[i]) : 0;
      const bj = bodies && bodies[j] !== undefined ? finiteOr(bodies[j]) : 0;
      const minSep = Math.max(MIN_DISTANCE, (bi === null ? 0 : bi) * 1.4, (bj === null ? 0 : bj) * 1.4);
      if (!(d2 < minSep * minSep)) {
        continue;
      }
      const d = Math.sqrt(d2);
      const push = (minSep - d) / 2;
      let ux = 0;
      let uy = 0;
      let uz = 0;
      if (d > 1e-6) {
        ux = dx / d;
        uy = dy / d;
        uz = dz / d;
      } else {
        const ang = ((i * 31 + j * 17) % 360) * Math.PI / 180;
        ux = Math.cos(ang);
        uz = Math.sin(ang);
      }
      a.position = Qt.vector3d(a.position.x - ux * push, a.position.y - uy * push, a.position.z - uz * push);
      b.position = Qt.vector3d(b.position.x + ux * push, b.position.y + uy * push, b.position.z + uz * push);
      fixed++;
    }
  }
  if (fixed > 0) {
    for (let i = 0; i < n; i++) {
      pool[i].position = clampPosition(pool[i].position, walls, 0, 0);
    }
  }
  return fixed;
}
function spawnPoisson(a, b, c, d, e, f, g) { return World.spawnPoisson(a, b, c, d, e, f, g); }
function buildGrid(a, b, c, d, e, f, g) { return World.buildGrid(a, b, c, d, e, f, g); }
function gridNeighbors(a, b, c, d, e, f, g) { return World.gridNeighbors(a, b, c, d, e, f, g); }
function startBreach(a, b, c, d, e, f, g) { return World.startBreach(a, b, c, d, e, f, g); }
function breachStep(a, b, c, d, e, f, g) { return World.breachStep(a, b, c, d, e, f, g); }
function breachSchedulerTick(a, b, c, d, e, f, g) { return World.breachSchedulerTick(a, b, c, d, e, f, g); }
function splashPick(a, b, c, d, e, f, g) { return World.splashPick(a, b, c, d, e, f, g); }
function clampPosition(a, b, c, d, e, f, g) { return World.clampPosition(a, b, c, d, e, f, g); }
