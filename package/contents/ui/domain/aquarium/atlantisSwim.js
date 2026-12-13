/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: CC0-1.0
*/
// Atlantis Boids model: neighbours | behaviours | steering | step | overlap.
// State (Fish/RNG) lives in atlantisSwimState.js, rest in atlantisSwimRest.js,
// world helpers in atlantisSwimWorld.js; this facade keeps the Swim.* API.

.import "../common/geometry/layerGeometry.js" as LayerGeometry
.import "../common/geometry/hullGeometry.js" as Hull
.import "atlantisSwimWorld.js" as World
.import "atlantisSwimState.js" as State
.import "atlantisSwimRest.js" as Rest

const finiteOr = LayerGeometry.finiteOr;
const MAX_FISH = State.MAX_FISH;
const DEFAULT_SEED = State.DEFAULT_SEED;
const MIN_SPEED = State.MIN_SPEED;
const MAX_SPEED = State.MAX_SPEED;
const PERCEPTION_RADIUS = State.PERCEPTION_RADIUS;
const MIN_DISTANCE = State.MIN_DISTANCE;
const TURN_RATE = State.TURN_RATE;
const BANK_DEAD_ZONE = State.BANK_DEAD_ZONE;
const BANK_GAIN = State.BANK_GAIN;
const BANK_LIMIT = State.BANK_LIMIT;
const STEER_RATE = State.STEER_RATE;
const SEP_WEIGHT = State.SEP_WEIGHT;
const SEEK_WEIGHT = State.SEEK_WEIGHT;
const ALI_WEIGHT = State.ALI_WEIGHT;
const COH_WEIGHT = State.COH_WEIGHT;
const SCHOOL_MIN_FISH = State.SCHOOL_MIN_FISH;
const SCHOOL_ALIGN_BOOST = State.SCHOOL_ALIGN_BOOST;
const SCHOOL_COH_BOOST = State.SCHOOL_COH_BOOST;
const SCHOOL_SPEED_BLEND = State.SCHOOL_SPEED_BLEND;
const WALL_WEIGHT = State.WALL_WEIGHT;
const TANGENT_WEIGHT = State.TANGENT_WEIGHT;
const TARGET_MEAN_SECONDS = State.TARGET_MEAN_SECONDS;
const TARGET_TTL_MIN = State.TARGET_TTL_MIN;
const TARGET_TTL_MAX = State.TARGET_TTL_MAX;
const TARGET_RADIUS_MIN = State.TARGET_RADIUS_MIN;
const TARGET_RADIUS_MAX = State.TARGET_RADIUS_MAX;
const TARGET_ARRIVE = State.TARGET_ARRIVE;
const HEADING_NOISE = State.HEADING_NOISE;
const TOP_K = State.TOP_K;
const TRAIT_MIN = State.TRAIT_MIN;
const TRAIT_MAX = State.TRAIT_MAX;
const TARGET_SPREAD = State.TARGET_SPREAD;
const SCHOOL_FADE = State.SCHOOL_FADE;
const COH_DEAD_ZONE = State.COH_DEAD_ZONE;
const VERTICAL_SHARE = State.VERTICAL_SHARE;
const PITCH_LIMIT = State.PITCH_LIMIT;
function setSeed(value) { return State.setSeed(value); }
function frandom() { return State.frandom(); }
function Fish(index, seed, halfX, halfZ, levelY, waterLevel, species) { return new State.Fish(index, seed, halfX, halfZ, levelY, waterLevel, species); }
function fishTraits(index, seed) { return State.fishTraits(index, seed); }
function fishProportions(index, seed) { return State.fishProportions(index, seed); }
function bankAngle(yawRateDeg) { return State.bankAngle(yawRateDeg); }
function headingToYawDeg(phiDeg, axis) { return State.headingToYawDeg(phiDeg, axis); }
function unit(x, y, z) { return State.unit(x, y, z); }
function add(a, b, w) { return State.add(a, b, w); }
const clamp = State.clamp;
const REST_ARRIVE = Rest.REST_ARRIVE;
const REST_SPEED_SHARE = Rest.REST_SPEED_SHARE;
const REST_DT_MAX = Rest.REST_DT_MAX;
function restStep(fish, rest, walls, halfHeight, dt) { return Rest.restStep(fish, rest, walls, halfHeight, dt); }
const REST_START_MAX_DISTURBANCE = Rest.REST_START_MAX_DISTURBANCE;
const REST_WAKE_DISTURBANCE = Rest.REST_WAKE_DISTURBANCE;
const REST_PUSH_LIMIT = Rest.REST_PUSH_LIMIT;
function restAllowed(disturbance) { return Rest.restAllowed(disturbance); }
function restDisturbed(disturbance) { return Rest.restDisturbed(disturbance); }
function restPushed(position, rest, limit) { return Rest.restPushed(position, rest, limit); }
function restSpotFree(x, z, pool, minSep, skipIndex) { return Rest.restSpotFree(x, z, pool, minSep, skipIndex); }

const DEFAULT_TRAITS = { seek: 1, sep: 1, ali: 1, coh: 1, wall: 1, turn: 1, speed: 1 };

// JACOBI UPDATE: every fish of a tick reads the SAME pre-tick
// snapshot and the caller walks the pool in a seeded shuffled order, so
// no fish sees a turn another one made in the same tick.
const tickSnap = {
  count: 0,
  x: [],
  y: [],
  z: [],
  vx: [],
  vy: [],
  vz: [],
  yaw: [],
  speed: [],
  species: []
};

const tickOrder = [];

// Capture the pool and return this tick's shuffled visit order
// (Fisher-Yates over the index array, seeded by the module RNG).
let tickCaptured = false;

function beginTick(pool) {
  const n = pool ? pool.length : 0;
  tickSnap.count = n;
  tickSnap.x.length = n;
  tickSnap.y.length = n;
  tickSnap.z.length = n;
  tickSnap.vx.length = n;
  tickSnap.vy.length = n;
  tickSnap.vz.length = n;
  tickSnap.yaw.length = n;
  tickSnap.speed.length = n;
  tickSnap.species.length = n;
  for (let i = 0; i < n; i++) {
    const f = pool[i];
    tickSnap.x[i] = f.position.x;
    tickSnap.y[i] = f.position.y;
    tickSnap.z[i] = f.position.z;
    tickSnap.vx[i] = f.velocity.x;
    tickSnap.vy[i] = f.velocity.y;
    tickSnap.vz[i] = f.velocity.z;
    tickSnap.yaw[i] = f.yaw;
    tickSnap.speed[i] = f.speed;
    tickSnap.species[i] = f.species;
    tickOrder[i] = i;
  }
  for (let i = n - 1; i > 0; i--) {
    const j = Math.floor(frandom() * (i + 1)) % (i + 1);
    const tmp = tickOrder[i];
    tickOrder[i] = tickOrder[j];
    tickOrder[j] = tmp;
  }
  tickCaptured = true;
  return tickOrder;
}

// One pool scan fills EVERY neighbour accumulator: separation,
// same-species school statistics, the cohesion centroid and the TOP_K
// nearest headings for alignment. Same loop, order-independent sums.
const scan = {
  sx: 0,
  sy: 0,
  sz: 0,
  crowd: 0,
  ax: 0,
  ay: 0,
  az: 0,
  weight: 0,
  cx: 0,
  cy: 0,
  cz: 0,
  count: 0,
  species: 0,
  speedSum: 0,
  vxSum: 0,
  vzSum: 0
};

const nearD = [0, 0, 0, 0, 0, 0];

const nearVX = [0, 0, 0, 0, 0, 0];

const nearVY = [0, 0, 0, 0, 0, 0];

const nearVZ = [0, 0, 0, 0, 0, 0];

// Neighbours read the tick snapshot when the caller passed one, else live state.
function scanNeighbors(fish, pool, minDist, reach, snap) {
  scan.sx = 0;
  scan.sy = 0;
  scan.sz = 0;
  scan.crowd = 0;
  scan.ax = 0;
  scan.ay = 0;
  scan.az = 0;
  scan.weight = 0;
  scan.cx = 0;
  scan.cy = 0;
  scan.cz = 0;
  scan.count = 0;
  scan.species = 0;
  scan.speedSum = 0;
  scan.vxSum = 0;
  scan.vzSum = 0;
  for (let q = 0; q < TOP_K; q++) {
    nearD[q] = Infinity;
    nearVX[q] = 0;
    nearVY[q] = 0;
    nearVZ[q] = 0;
  }
  const min2 = minDist * minDist;
  for (let k = 0; k < pool.length; k++) {
    const o = pool[k];
    if (o.index === fish.index) {
      continue;
    }
    // Topological neighbour data: previous tick's pose when snapshotting.
    const use = snap !== null && snap !== undefined && o.index >= 0 && o.index < snap.count;
    const ox = use ? snap.x[o.index] : o.position.x;
    const oy = use ? snap.y[o.index] : o.position.y;
    const oz = use ? snap.z[o.index] : o.position.z;
    const ovx = use ? snap.vx[o.index] : o.velocity.x;
    const ovy = use ? snap.vy[o.index] : o.velocity.y;
    const ovz = use ? snap.vz[o.index] : o.velocity.z;
    const oyaw = use ? snap.yaw[o.index] : o.yaw;
    const ospecies = use ? snap.species[o.index] : o.species;
    const ospeed = use ? snap.speed[o.index] : o.speed;
    const dx = fish.position.x - ox;
    const dy = fish.position.y - oy;
    const dz = fish.position.z - oz;
    const d2 = dx * dx + dy * dy + dz * dz;
    const d = Math.sqrt(d2);
    // Separation: away from every neighbour closer than minDist, weighted by
    // how crowded the fish is (d == 0 has no direction and only crowds).
    if (d2 < min2) {
      const w = (minDist - d) / minDist;
      if (d > 1e-9) {
        scan.sx += dx / d * w;
        scan.sy += dy / d * w;
        scan.sz += dz / d * w;
      }
      scan.crowd += w;
    }
    // Alignment is TOPOLOGICAL: the nearest TOP_K neighbours inside reach
    // (insertion sort over a tiny fixed list), never everyone in a radius;
    // a global average makes a whole school turn as one.
    if (d <= reach) {
      let slot = TOP_K;
      for (let q = 0; q < TOP_K; q++) {
        if (d < nearD[q]) {
          slot = q;
          break;
        }
      }
      if (slot < TOP_K) {
        for (let q = TOP_K - 1; q > slot; q--) {
          nearD[q] = nearD[q - 1];
          nearVX[q] = nearVX[q - 1];
          nearVY[q] = nearVY[q - 1];
          nearVZ[q] = nearVZ[q - 1];
        }
        nearD[slot] = d;
        nearVX[slot] = ovx;
        nearVY[slot] = ovy;
        nearVZ[slot] = ovz;
      }
    }
    scan.cx += ox;
    scan.cy += oy;
    scan.cz += oz;
    scan.count++;
    if (ospecies === fish.species) {
      scan.species++;
      scan.speedSum += ospeed;
      // The school heading comes from the velocity; a stationary neighbour
      // contributes its snapshot yaw instead of a zero vector.
      const still = Math.abs(ovx) + Math.abs(ovz) < 1e-9;
      scan.vxSum += still ? Math.cos(oyaw) : ovx;
      scan.vzSum += still ? Math.sin(oyaw) : ovz;
    }
  }
  // Equal-weight heading average of the selected nearest neighbours.
  for (let q = 0; q < TOP_K; q++) {
    if (nearD[q] < Infinity) {
      scan.ax += nearVX[q];
      scan.ay += nearVY[q];
      scan.az += nearVZ[q];
      scan.weight++;
    }
  }
}

// add(out, unit(x, y, z), weight) without the temporary vector.
function addNormalized(out, x, y, z, weight) {
  const len = Math.sqrt(x * x + y * y + z * z);
  if (!(len > 1e-9)) {
    return;
  }
  out.x += x / len * weight;
  out.y += y / len * weight;
  out.z += z / len * weight;
}

// Seeded draw owned by the fish: retargeting is deterministic and unrelated
// to how many other fish stepped first.
function wanderDraw(fish) {
  fish.wanderState = (fish.wanderState * 1103515245 + 12345) & 0x7fffffff;
  return fish.wanderState / 0x80000000;
}

// Reachable radius inside the tank footprint at a body margin: the same
// limit clampPosition enforces, so a target is never behind the glass.
function targetLimit(walls, margin) {
  if (walls.halfX !== undefined) {
    const hx = finiteOr(walls.halfX) === null ? 100 : walls.halfX;
    const hz = finiteOr(walls.halfZ) === null ? 100 : walls.halfZ;
    return Math.max(0, Math.min(hx - Math.max(hx * 0.1, margin), hz - Math.max(hz * 0.1, margin)));
  }
  const outer = finiteOr(walls.cylinder === true ? walls.radius : walls.apothem);
  return Math.max(0, (outer === null ? 0 : outer) - margin);
}

// New leg: a point near the far rim of the reachable circle on the
// opposite bearing plus a small seeded offset, so the run passes near
// the centre and samples the side quadrants instead of cutting it.
function retarget(fish, walls, limit) {
  const px = fish.position.x;
  const pz = fish.position.z;
  const rho = Math.sqrt(px * px + pz * pz);
  const bearing = rho > 1e-3 ? Math.atan2(pz, px) : 2 * Math.PI * wanderDraw(fish);
  const side = -(fish.wanderFlip === undefined ? 1 : fish.wanderFlip);
  fish.wanderFlip = side;
  const ang = bearing + Math.PI + side * (0.1 + (TARGET_SPREAD - 0.1) * wanderDraw(fish));
  const rad = limit * (TARGET_RADIUS_MIN + (TARGET_RADIUS_MAX - TARGET_RADIUS_MIN) * wanderDraw(fish));
  fish.target = { x: Math.cos(ang) * rad, z: Math.sin(ang) * rad };
  // Exponential inter-decision time with its own seeded draw: no two fish
  // share a schedule, so the legs never expire together.
  fish.targetTtl = clamp(-Math.log(1 - wanderDraw(fish)) * TARGET_MEAN_SECONDS, TARGET_TTL_MIN, TARGET_TTL_MAX);
}

// The school alignment rule on its own, as a single-term helper. minDist
// 0 turns the separation arm off; the heading is local, never the whole
// pool, which would make every fish turn together.
function alignment(fish, pool, out, perception) {
  const p = finiteOr(perception);
  const reach = p === null || p <= 0 ? 1e9 : p;
  scanNeighbors(fish, pool, 0, reach);
  if (scan.weight > 0) {
    addNormalized(out, scan.ax, scan.ay, scan.az, ALI_WEIGHT);
  }
}

// Wall repulsion inside a 15 % band of the limit (box / N-gon / drum).
function wallRepulsion(fish, walls, body, out, radius, weight) {
  const x = finiteOr(fish.position.x) === null ? 0 : fish.position.x;
  const z = finiteOr(fish.position.z) === null ? 0 : fish.position.z;
  // Start turning away one body radius before the face, so the visible body
  // (not just the centre) never crosses it.
  const r = finiteOr(radius);
  const margin = Math.max(6, r !== null ? r : (finiteOr(body) === null ? 0 : body) * 0.55);
  let px = 0;
  let pz = 0;
  let push = 0;
  if (walls.halfX !== undefined) {
    const hx = finiteOr(walls.halfX) === null ? 100 : walls.halfX;
    const hz = finiteOr(walls.halfZ) === null ? 100 : walls.halfZ;
    const near = Math.min(1 - Math.abs(x) / hx, 1 - Math.abs(z) / hz);
    if (near <= 0.15) {
      push = (0.15 - near) / 0.15;
      px = -Math.sign(x) * push;
      pz = -Math.sign(z) * push;
    }
  } else {
    // Polygon and drum steer on the SAME boundary the containment uses:
    // the inscribed circle (apothem/radius - margin). Per-face distance
    // leaves the diagonals uncovered: fish freeze there with push 0.
    const outer = finiteOr(walls.cylinder === true ? walls.radius : walls.apothem);
    const limit = outer - margin;
    if (limit > 0) {
      const band = outer * 0.15;
      const rho = Math.sqrt(x * x + z * z);
      if (rho > limit - band && rho > 0) {
        push = clamp((rho - (limit - band)) / band, 0, 1);
        px = -x / rho * push;
        pz = -z / rho * push;
      }
    }
  }
  const w = finiteOr(weight) === null ? WALL_WEIGHT : weight;
  addNormalized(out, px, 0, pz, w * push);
}

// Tangential steering: near a face, turn parallel to it while keeping the
// speed. Returns the module scratch vector: the caller must CONSUME it
// before the next fish steps, like the neighbour scratch in gridNeighbors.
const tangentScratch = Qt.vector3d(0, 0, 0);

function tangentialSteer(fish, walls) {
  tangentScratch.x = 0;
  tangentScratch.y = 0;
  tangentScratch.z = 0;
  if (walls.halfX !== undefined || walls.cylinder === true) {
    return tangentScratch;
  }
  const a = finiteOr(walls.apothem) === null ? 0 : walls.apothem;
  if (!(a > 0)) {
    return tangentScratch;
  }
  let bn = null;
  let bd = -1e9;
  for (const nn of Hull.faceNormals(walls.sides, walls.azimuth0)) {
    const d = fish.position.x * nn.x + fish.position.z * nn.z;
    if (d > bd) {
      bd = d;
      bn = nn;
    }
  }
  if (bn === null || bd <= a * 0.80) {
    return tangentScratch;
  }
  const vn = fish.velocity.x * bn.x + fish.velocity.z * bn.z;
  if (vn <= 0) {
    return tangentScratch;
  }
  const tx = fish.velocity.x - bn.x * vn;
  const tz = fish.velocity.z - bn.z * vn;
  const tl = Math.sqrt(tx * tx + tz * tz);
  if (tl <= 1e-6) {
    return tangentScratch;
  }
  const k = 0.3 * clamp((bd - a * 0.80) / (a * 0.15), 0, 1);
  const sp = Math.sqrt(fish.velocity.x * fish.velocity.x + fish.velocity.z * fish.velocity.z) || 1;
  tangentScratch.x = tx / tl * sp * k;
  tangentScratch.z = tz / tl * sp * k;
  return tangentScratch;
}

function tangentBehaviour(fish, walls, out, weight) {
  const t = tangentialSteer(fish, walls);
  const w = finiteOr(weight) === null ? TANGENT_WEIGHT : weight;
  addNormalized(out, t.x, 0, t.z, w);
}

// Vertical envelope: soft repulsion off the water surface and the floor, plus
// a mild pull toward the middle of the water column.
function verticalEnvelope(fish, walls, body, out) {
  const surfaceY = finiteOr(walls.surfaceY);
  const floorY = finiteOr(walls.yMin);
  const topY = finiteOr(walls.yMax);
  const margin = Math.max(20, (finiteOr(body) === null ? 0 : body) * 1.5);
  let vy = 0;
  if (surfaceY !== null && surfaceY - fish.position.y < margin) {
    vy -= (1 - Math.max(0, surfaceY - fish.position.y) / margin) * WALL_WEIGHT;
  }
  if (floorY !== null && fish.position.y - floorY < margin) {
    vy += (1 - Math.max(0, fish.position.y - floorY) / margin) * WALL_WEIGHT;
  }
  // Centre on the WATER COLUMN (floor..surface), never on the solid's height:
  // walls.yMax is the tank top, above the surface, and centring there pins the
  // whole school against the surface in one band.
  const top = surfaceY !== null ? surfaceY : topY;
  if (floorY !== null && top !== null && top > floorY) {
    vy += clamp(((floorY + top) / 2 - fish.position.y) / Math.max(1, top - floorY), -0.5, 0.5) * 0.3;
  }
  out.y += vy;
}

// Fill a caller-owned pose object: Aquarium.step reuses one per fish and
// reads it in the same tick, so the integrator allocates no pose there.
function poseInto(pose, fish, speed) {
  pose.position = fish.position;
  pose.velocity = fish.velocity;
  pose.yaw = fish.yaw;
  pose.pitch = fish.pitch;
  pose.speed = speed;
  return pose;
}

function step(fish, others, walls, levelY, waterLevel, speedMultiplier, bodyLength, grid, dt, radius, halfHeight, out, useSnapshot) {
  // dt is capped at 0.2 s: real stride ticks (Interior passes them between
  // swim passes) stay below; the clamp guards a suspended compositor.
  const h = clamp(finiteOr(dt) === null ? 1 / 62.5 : dt, 0.001, 0.2);
  const ticks = h * 62.5;
  const pose = out === null || out === undefined ? {} : out;
  const spd = finiteOr(speedMultiplier) === null ? 1 : speedMultiplier;
  const body = finiteOr(bodyLength) === null ? 0 : bodyLength;
  // Optional real extents: the horizontal radius drives the wall margin and
  // the half height the vertical clamp (undefined keeps the body-only rule).
  const rad = finiteOr(radius);
  const traits = fish.traits === null || fish.traits === undefined ? DEFAULT_TRAITS : fish.traits;
  // The per-fish speed trait widens the band by its own +/-20 %; the clamp
  // keeps that spread instead of flattening the extremes back to the base.
  const cruise = clamp(fish.speed, MIN_SPEED * TRAIT_MIN, MAX_SPEED * TRAIT_MAX) * spd;
  // Neighbour range in BODY lengths, never a fraction of the tank: a
  // tank-wide perception collapses the school into one drifting blob.
  const perception = Math.max(PERCEPTION_RADIUS, body * 2.5);
  const minDist = Math.max(MIN_DISTANCE, body * 1.4);

  // Breach owns the trajectory while it lasts.
  if (fish.breach !== null && fish.breach !== undefined) {
    const surface = finiteOr(walls.surfaceY) === null ? 0 : walls.surfaceY;
    const top = finiteOr(walls.topY) === null ? surface + 200 : walls.topY;
    if (breachStep(fish, h, surface, top, walls, body, rad, halfHeight)) {
      return poseInto(pose, fish, cruise);
    }
  }

  // 1. Neighbours: ONE pool scan fills every accumulator. With
  // useSnapshot after beginTick(), every fish reads the PREVIOUS tick's
  // poses (Jacobi update), not a neighbour that already turned this frame.
  const pool = grid ? gridNeighbors(grid, fish.position, perception) : (others === null || others === undefined ? [] : others);
  scanNeighbors(fish, pool, minDist, perception, useSnapshot === true && tickCaptured ? tickSnap : null);

  // 2. Wander target: redrawn when its clock runs out or the fish reaches
  // it; between redraws the seek term points the same way for seconds,
  // which is what makes the leg read as a straight run.
  const margin = Math.max(6, rad !== null ? rad : body * 0.55);
  const limit = targetLimit(walls, margin);
  let seekX = 0;
  let seekZ = 0;
  let targetDist = 0;
  if (limit > 0) {
    if (fish.target === null || fish.target === undefined) {
      retarget(fish, walls, limit);
    }
    fish.targetTtl -= h;
    seekX = fish.target.x - fish.position.x;
    seekZ = fish.target.z - fish.position.z;
    targetDist = Math.sqrt(seekX * seekX + seekZ * seekZ);
    if (!(fish.targetTtl > 0) || targetDist < TARGET_ARRIVE * limit) {
      retarget(fish, walls, limit);
      seekX = fish.target.x - fish.position.x;
      seekZ = fish.target.z - fish.position.z;
      targetDist = Math.sqrt(seekX * seekX + seekZ * seekZ);
    }
  }
  // School terms fade while the leg is long, so fish seeking different legs
  // never drag each other into a blob; they stay mild near the target.
  const schoolGain = clamp(1 - targetDist / (SCHOOL_FADE * Math.max(1, limit)), 0, 1);

  // 3. Weighted behaviours -> one desired direction.
  const dir = { x: 0, y: 0, z: 0 };
  // Separation: away from every close neighbour, scaled by the crowd factor.
  const crowd = clamp(scan.crowd, 0, 1);
  addNormalized(dir, scan.sx, scan.sy, scan.sz, SEP_WEIGHT * traits.sep * crowd);
  // Seek: the dominant term. One persistent heading is what turns a fish from
  // milling around into a swimmer that crosses the tank.
  if (targetDist > 1e-6) {
    addNormalized(dir, seekX, 0, seekZ, SEEK_WEIGHT * traits.seek);
  }
  // School mode (more than SCHOOL_MIN_FISH swimming): same-species
  // members share speed and heading (formation) and group tighter.
  const total = others !== null && others !== undefined ? others.length : 0;
  const schooling = total > SCHOOL_MIN_FISH;
  if (schooling && scan.species > 0 && (scan.vxSum !== 0 || scan.vzSum !== 0)) {
    const heading = Math.sqrt(scan.vxSum * scan.vxSum + scan.vzSum * scan.vzSum);
    dir.x += scan.vxSum / heading * ALI_WEIGHT * traits.ali * SCHOOL_ALIGN_BOOST * schoolGain;
    dir.z += scan.vzSum / heading * ALI_WEIGHT * traits.ali * SCHOOL_ALIGN_BOOST * schoolGain;
    const blend = 1 - Math.exp(-SCHOOL_SPEED_BLEND * h);
    fish.speed += (scan.speedSum / scan.species - fish.speed) * blend;
  }
  // Alignment: the heading of the nearest TOP_K neighbours inside perception.
  if (scan.weight > 0) {
    addNormalized(dir, scan.ax, scan.ay, scan.az, ALI_WEIGHT * traits.ali * schoolGain);
  }
  // Cohesion: a nudge toward the centroid ONLY when the school is sparse
  // (beyond COH_DEAD_ZONE body lengths), so neighbours never collapse.
  if (crowd < 0.5 && scan.count > 0) {
    const cx = scan.cx / scan.count - fish.position.x;
    const cy = scan.cy / scan.count - fish.position.y;
    const cz = scan.cz / scan.count - fish.position.z;
    const d = Math.sqrt(cx * cx + cy * cy + cz * cz);
    const dead = COH_DEAD_ZONE * Math.max(1, body);
    if (d > dead) {
      const w = clamp((d - dead) / Math.max(1, perception - dead), 0, 1);
      addNormalized(dir, cx, cy, cz, COH_WEIGHT * traits.coh * w * schoolGain);
      if (schooling) {
        addNormalized(dir, cx, cy, cz, COH_WEIGHT * traits.coh * (SCHOOL_COH_BOOST - 1) * schoolGain);
      }
    }
  }
  wallRepulsion(fish, walls, body, dir, rad, WALL_WEIGHT * traits.wall);
  tangentBehaviour(fish, walls, dir, TANGENT_WEIGHT * traits.wall);
  verticalEnvelope(fish, walls, body, dir);

  // 4. One unit direction. The seek is horizontal, so the leg is a level
  // straight run; the velocity clamp below keeps the vertical share small.
  let dx = dir.x;
  let dy = dir.y;
  let dz = dir.z;
  const dlen = Math.sqrt(dx * dx + dy * dy + dz * dz);
  if (dlen > 1e-9) {
    dx /= dlen;
    dy /= dlen;
    dz /= dlen;
  } else {
    // No behaviour: keep the current heading (never a zero direction, never
    // a parked fish).
    const v = unit(fish.velocity.x, fish.velocity.y, fish.velocity.z);
    const hasV = v.x !== 0 || v.y !== 0 || v.z !== 0;
    dx = hasV ? v.x : Math.cos(fish.yaw);
    dy = hasV ? v.y : 0;
    dz = hasV ? v.z : Math.sin(fish.yaw);
  }
  // Vicsek noise: a tiny seeded angular kick (radians) on the desired
  // heading. Two fish never share an exact heading, and the school cannot
  // settle into one direction.
  const noise = (wanderDraw(fish) - 0.5) * 2 * HEADING_NOISE;
  const noiseCos = Math.cos(noise);
  const noiseSin = Math.sin(noise);
  const noiseX = dx * noiseCos - dz * noiseSin;
  dz = dx * noiseSin + dz * noiseCos;
  dx = noiseX;

  // Post-jump line: a re-entry must not look like a vertical dive plus an
  // instant turn, so for a couple of seconds the fish keeps the heading it
  // came in with (the containment clamp still applies below).
  const regain = finiteOr(fish.regain);
  if (regain !== null && regain > 0) {
    fish.regain = Math.max(0, regain - h);
    const line = unit(fish.velocity.x, fish.velocity.y, fish.velocity.z);
    if (line.x !== 0 || line.y !== 0 || line.z !== 0) {
      dx = line.x;
      dy = line.y;
      dz = line.z;
    }
  }

  // 5. Steer the velocity toward the desired direction, then pin the speed.
  const k = 1 - Math.exp(-STEER_RATE * h);
  fish.velocity.x += (dx * cruise - fish.velocity.x) * k;
  fish.velocity.y += (dy * cruise - fish.velocity.y) * k;
  fish.velocity.z += (dz * cruise - fish.velocity.z) * k;
  const vlen = Math.sqrt(fish.velocity.x * fish.velocity.x + fish.velocity.y * fish.velocity.y + fish.velocity.z * fish.velocity.z);
  if (vlen > 1e-9) {
    fish.velocity.x *= cruise / vlen;
    fish.velocity.y *= cruise / vlen;
    fish.velocity.z *= cruise / vlen;
  } else {
    fish.velocity = Qt.vector3d(dx * cruise, dy * cruise, dz * cruise);
  }
  // Vertical share cap: |pitch| <= ~7 deg, xz rescaled to keep the speed.
  const vyMax = cruise * VERTICAL_SHARE;
  if (Math.abs(fish.velocity.y) > vyMax) {
    // Rebuild the vector at the same speed with the vertical part capped:
    // a purely vertical velocity has no xz to rescale, so it takes the
    // fish's own heading instead of collapsing to the cap.
    const sign = fish.velocity.y > 0 ? 1 : -1;
    const horiz = Math.sqrt(Math.max(0, cruise * cruise - vyMax * vyMax));
    const xz = Math.sqrt(fish.velocity.x * fish.velocity.x + fish.velocity.z * fish.velocity.z);
    if (xz < 1e-6) {
      fish.velocity.x = Math.cos(fish.yaw) * horiz;
      fish.velocity.z = Math.sin(fish.yaw) * horiz;
    } else {
      fish.velocity.x *= horiz / xz;
      fish.velocity.z *= horiz / xz;
    }
    fish.velocity.y = sign * vyMax;
  }

  // 6. Pose: turn-limited yaw/pitch chase of the velocity. The per-fish
  // turn trait makes equal headings rotate over slightly different arcs.
  const turn = TURN_RATE[fish.species] * traits.turn * h;
  const desiredYaw = Math.atan2(fish.velocity.z, fish.velocity.x);
  let dyaw = desiredYaw - fish.yaw;
  while (dyaw > Math.PI) dyaw -= 2 * Math.PI;
  while (dyaw < -Math.PI) dyaw += 2 * Math.PI;
  fish.yaw += clamp(dyaw, -turn, turn);
  // Nose near horizontal: the tail animation is horizontal and must read
  // as such; the dead zone kills per-tick jitter and PITCH_LIMIT caps
  // cruising. During regain the limit opens so the re-entry glide shows.
  const pitchLimit = regain !== null && regain > 0 ? PITCH_LIMIT * 4 : PITCH_LIMIT;
  const climb = -Math.asin(clamp(fish.velocity.y / cruise, -1, 1));
  const desiredPitch = Math.abs(climb) < 0.035 ? 0 : clamp(climb, -pitchLimit, pitchLimit);
  const pitchBlend = 1 - Math.exp(-2.0 * h);
  fish.pitch += clamp((desiredPitch - fish.pitch) * pitchBlend, -turn, turn);
  fish.pitch = clamp(fish.pitch, -pitchLimit, pitchLimit);

  // 7. Integrate and contain.
  fish.position.x += fish.velocity.x * ticks;
  fish.position.y += fish.velocity.y * ticks;
  fish.position.z += fish.velocity.z * ticks;
  const preY = fish.position.y;
  clampPositionInPlace(fish.position, walls, finiteOr(levelY) === null ? 0 : levelY, body, rad, halfHeight);
  if (Math.abs(fish.position.y - preY) > 1e-6) {
    fish.velocity.y = 0;
  }
  return poseInto(pose, fish, cruise);
}

// Whole-school tick: snapshot the pool, shuffle the visit order, then
// step every fish against that same snapshot. Aquarium uses
// beginTick() + step(..., true) directly to interleave rest/breach.
function stepAll(pool, walls, levelY, waterLevel, speedMultiplier, bodies, grid, dt, radii, halfHeights, poses) {
  const order = beginTick(pool);
  const n = pool ? pool.length : 0;
  for (let k = 0; k < n; k++) {
    const i = order[k];
    step(pool[i], pool, walls, levelY, waterLevel, speedMultiplier,
         bodies ? bodies[i] : 0, grid, dt,
         radii ? radii[i] : undefined,
         halfHeights ? halfHeights[i] : undefined,
         poses ? poses[i] : undefined, true);
  }
  return order;
}

// After every fish is integrated: each pair closer than the body-scaled
// minimum is pushed apart by half the deficit, then re-contained. A
// breaching or resting fish is exempt. O(n^2) on <= MAX_FISH.
const MAX_OVERLAP_PASSES = 6;

// Reused per-call scalars: JS is single-threaded and this pass never recurses.
const _overlapSep = [];
const _overlapBb = [];
const _overlapRr = [];
const _overlapHh = [];

function resolveOverlaps(pool, walls, bodies, radii, halfHeights) {
  const n = pool ? pool.length : 0;
  let fixed = 0;
  // Per-fish scalars resolved ONCE per call: the pair loop and every
  // containment pass would otherwise re-run finiteOr per fish.
  const sep = _overlapSep;
  const bb = _overlapBb;
  const rr = _overlapRr;
  const hh = _overlapHh;
  sep.length = n;
  bb.length = n;
  rr.length = n;
  hh.length = n;
  for (let i = 0; i < n; i++) {
    const bi = bodies && bodies[i] !== undefined ? finiteOr(bodies[i]) : 0;
    const b = bi === null ? 0 : bi;
    const ri = radii && radii[i] !== undefined ? finiteOr(radii[i]) : null;
    const hi = halfHeights && halfHeights[i] !== undefined ? finiteOr(halfHeights[i]) : null;
    sep[i] = Math.max(MIN_DISTANCE, b * 1.4);
    bb[i] = b;
    rr[i] = ri === null ? undefined : ri;
    hh[i] = hi === null ? undefined : hi;
  }
  // Relaxation passes: pushing one pair apart can crowd a third fish. The
  // wall clamp runs INSIDE every pass with each fish's own margin; a late
  // clamp would press separated fish back together along a face.
  for (let pass = 0; pass < MAX_OVERLAP_PASSES; pass++) {
    let moved = 0;
    for (let i = 0; i < n; i++) {
      const a = pool[i];
      for (let j = i + 1; j < n; j++) {
        const b = pool[j];
        // A jump owns its arc (a push would teleport it back under the
        // surface) and a rest owns its sand spot (a push would shove it off).
        if (a.breach || b.breach || a.rest || b.rest) {
          continue;
        }
        const dx = b.position.x - a.position.x;
        const dy = b.position.y - a.position.y;
        const dz = b.position.z - a.position.z;
        const d2 = dx * dx + dy * dy + dz * dz;
        const minSep = Math.max(sep[i], sep[j]);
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
        // Push in place: no Qt.vector3d per overlapping pair; the axes are
        // independent, so the sequential writes match a vector rebuild.
        a.position.x -= ux * push;
        a.position.y -= uy * push;
        a.position.z -= uz * push;
        b.position.x += ux * push;
        b.position.y += uy * push;
        b.position.z += uz * push;
        fixed++;
        moved++;
      }
    }
    if (moved === 0) {
      break;
    }
    // Contain with the fish's own body margin: clamping with body 0 lets the
    // wall press two pushed fish back together.
    for (let i = 0; i < n; i++) {
      const fish = pool[i];
      // A breaching fish keeps its own height: only x/z are contained, so
      // its pre-clamp y is captured and restored (the clamp writes all axes).
      const py = fish.position.y;
      clampPositionInPlace(fish.position, walls, 0, bb[i], rr[i], hh[i]);
      if (fish.breach) {
        fish.position.y = py;
      }
    }
  }
  return fixed;
}

function spawnPoisson(walls, count, bodyLen, draw) { return World.spawnPoisson(walls, count, bodyLen, draw); }

function buildGrid(fishes, cellSize) { return World.buildGrid(fishes, cellSize); }

function gridNeighbors(grid, position, radius) { return World.gridNeighbors(grid, position, radius); }

function startBreach(fish, surfaceY, usableHeight, draw, walls) { return World.startBreach(fish, surfaceY, usableHeight, draw, walls); }

function breachStep(fish, dt, surfaceY, topY, walls, body, radius, halfHeight) { return World.breachStep(fish, dt, surfaceY, topY, walls, body, radius, halfHeight); }


function splashPick(states, n) { return World.splashPick(states, n); }

function bubbleTop(state, fallbackTop) { return World.bubbleTop(state, fallbackTop); }

function clampPosition(position, walls, levelY, body, radius, halfHeight) { return World.clampPosition(position, walls, levelY, body, radius, halfHeight); }

function clampPositionInPlace(position, walls, levelY, body, radius, halfHeight) { return World.clampPositionInPlace(position, walls, levelY, body, radius, halfHeight); }
