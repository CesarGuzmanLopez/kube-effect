/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: CC0-1.0
*/
.import "../common/geometry/layerGeometry.js" as LayerGeometry
.import "atlantisSwimWorld.js" as World
.import "atlantisSwimState.js" as State

const finiteOr = LayerGeometry.finiteOr;
const clamp = State.clamp;
const frandom = State.frandom;
const unit = State.unit;
const MIN_SPEED = State.MIN_SPEED;
const clampPosition = World.clampPosition;
// A resting fish drops to the sand (a third of the cruise, nose following
// the drop), holds until the clock runs out, then rejoins the school.
// True while the rest owns the fish: the caller skips the Boids pass.
const REST_ARRIVE = 6;

const REST_SPEED_SHARE = 0.35;

// Same dt cap as step(): stride ticks reach 66-132 ms, so a tighter clamp
// would stretch the descent and the hold proportionally.
const REST_DT_MAX = 0.2;

function restStep(fish, rest, walls, halfHeight, dt) {
  if (fish === null || fish === undefined || rest === null || rest === undefined || walls === null || walls === undefined) {
    return false;
  }
  const pos = fish.position;
  if (pos === null || pos === undefined) {
    return false;
  }
  // A garbage spot or position is not a rest: the caller drops it and the
  // fish resumes its normal swim.
  const px = finiteOr(pos.x);
  const py = finiteOr(pos.y);
  const pz = finiteOr(pos.z);
  const gx = finiteOr(rest.x);
  const gy = finiteOr(rest.y);
  const gz = finiteOr(rest.z);
  if (px === null || py === null || pz === null || gx === null || gy === null || gz === null) {
    return false;
  }
  const h = clamp(finiteOr(dt) === null ? 1 / 62.5 : dt, 0.001, REST_DT_MAX);
  const ticks = h * 62.5;
  // Aim at the reachable spot: a target outside the solid settles on the face
  // instead of pulling the body through it.
  const goal = clampPosition(Qt.vector3d(gx, gy, gz), walls, 0, 0, undefined, halfHeight);
  const tx = goal.x;
  const ty = goal.y;
  const tz = goal.z;

  if (rest.phase === "hold") {
    // Consume the hold in real time, still contained by the walls.
    const left = finiteOr(rest.holdLeft);
    rest.holdLeft = (left === null ? 0 : left) - h;
    fish.velocity = Qt.vector3d(0, 0, 0);
    fish.pitch = 0;
    const held = clampPosition(Qt.vector3d(px, py, pz), walls, 0, 0, undefined, halfHeight);
    fish.position = Qt.vector3d(held.x, py, held.z);
    return rest.holdLeft > 0;
  }

  const dx = tx - px;
  const dy = ty - py;
  const dz = tz - pz;
  const dist = Math.sqrt(dx * dx + dy * dy + dz * dz);
  // Arrived within REST_ARRIVE on every axis, or stalled: no progress
  // between ticks means the spot is blocked, so the fish settles there.
  const last = finiteOr(rest.lastDist);
  const stalled = last !== null && dist >= last - 1e-3;
  const stall = finiteOr(rest.stall);
  rest.stall = stalled ? (stall === null ? 1 : stall + 1) : 0;
  rest.lastDist = dist;
  const blocked = rest.stall >= 3;
  if (blocked || (Math.abs(dx) <= REST_ARRIVE && Math.abs(dy) <= REST_ARRIVE && Math.abs(dz) <= REST_ARRIVE)) {
    // Settle: keep the reached position (contained once) and start the
    // clock. sx/sy/sz record the SETTLED spot the push check uses.
    const hold = finiteOr(rest.hold);
    const settled = clampPosition(Qt.vector3d(px, py, pz), walls, 0, 0, undefined, halfHeight);
    rest.phase = "hold";
    rest.sx = settled.x;
    rest.sy = py;
    rest.sz = settled.z;
    if (finiteOr(rest.holdLeft) === null) {
      rest.holdLeft = hold === null ? 0 : hold;
    }
    fish.velocity = Qt.vector3d(0, 0, 0);
    fish.pitch = 0;
    return true;
  }

  const speed = finiteOr(fish.speed);
  const cruise = Math.max(MIN_SPEED, speed === null ? MIN_SPEED : speed);
  const move = Math.min(dist, cruise * REST_SPEED_SHARE * ticks);
  const ux = dx / dist;
  const uy = dy / dist;
  const uz = dz / dist;
  const contained = clampPosition(Qt.vector3d(px + ux * move, py + uy * move, pz + uz * move), walls, 0, 0, undefined, halfHeight);
  fish.position = contained;
  // Velocity stays in px/tick, the unit the swim integrator and the pose use.
  fish.velocity = Qt.vector3d(ux * move / ticks, uy * move / ticks, uz * move / ticks);
  // Negative climb -> positive (nose-down) pitch, the same sign as the pose.
  fish.pitch = -Math.asin(clamp(uy, -1, 1));
  return true;
}

// Rest gates: a calm tank starts a rest, a hard shake wakes the fish, and
// a fish pushed off its settled spot wakes too (the non-overlap pass never
// touches a resting pair, so this is the safety net).
const REST_START_MAX_DISTURBANCE = 0.2;

const REST_WAKE_DISTURBANCE = 0.6;

const REST_PUSH_LIMIT = 12;

function restAllowed(disturbance) {
  const d = finiteOr(disturbance);
  return d === null || d <= REST_START_MAX_DISTURBANCE;
}

function restDisturbed(disturbance) {
  const d = finiteOr(disturbance);
  return d !== null && d > REST_WAKE_DISTURBANCE;
}

// Was the fish pushed off its settled spot? Only the hold phase sits ON
// the target (the descent travels on purpose), so only it can be pushed.
function restPushed(position, rest, limit) {
  if (position === null || position === undefined || rest === null || rest === undefined) {
    return false;
  }
  if (rest.phase !== "hold") {
    return false;
  }
  // Compare against the SETTLED spot (sx/sy/sz), not the requested one: a
  // short or blocked descent settles elsewhere and would wake every tick.
  const tx = finiteOr(rest.sx) === null ? rest.x : rest.sx;
  const ty = finiteOr(rest.sy) === null ? rest.y : rest.sy;
  const tz = finiteOr(rest.sz) === null ? rest.z : rest.sz;
  const dx = (finiteOr(position.x) === null ? 0 : position.x) - (finiteOr(tx) === null ? 0 : tx);
  const dy = (finiteOr(position.y) === null ? 0 : position.y) - (finiteOr(ty) === null ? 0 : ty);
  const dz = (finiteOr(position.z) === null ? 0 : position.z) - (finiteOr(tz) === null ? 0 : tz);
  const lim = finiteOr(limit) === null ? REST_PUSH_LIMIT : limit;
  return dx * dx + dy * dy + dz * dz > lim * lim;
}

// A sand spot keeps minSep (horizontal) from every OTHER resting fish, so two
// bodies never share a spot. skipIndex is the fish asking (it is not resting).
function restSpotFree(x, z, pool, minSep, skipIndex) {
  const px = finiteOr(x) === null ? 0 : x;
  const pz = finiteOr(z) === null ? 0 : z;
  const sep = finiteOr(minSep) === null ? 0 : minSep;
  if (pool === null || pool === undefined) {
    return true;
  }
  for (let i = 0; i < pool.length; i++) {
    if (i === skipIndex) {
      continue;
    }
    const o = pool[i];
    if (o === null || o === undefined || o.rest === null || o.rest === undefined) {
      continue;
    }
    const dx = px - (finiteOr(o.rest.x) === null ? 0 : o.rest.x);
    const dz = pz - (finiteOr(o.rest.z) === null ? 0 : o.rest.z);
    if (dx * dx + dz * dz < sep * sep) {
      return false;
    }
  }
  return true;
}
