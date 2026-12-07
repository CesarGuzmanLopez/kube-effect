/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: CC0-1.0
*/

// Atlantis swim model. One idea per section:
//   state | neighbours | behaviours | steering | pose | overlap pass
//
// Every behaviour contributes a UNIT direction with a WEIGHT; the weighted
// sum is normalised, so no term can dominate by its magnitude.
//
// Travel is driven by a personal WANDER TARGET: a seeded point inside the
// tank's inscribed circle, redrawn every few seconds on the far side of the
// fish. Seeking it dominates the sum, so each fish crosses the whole tank on
// its own heading instead of orbiting a private patch; separation always
// applies, while cohesion and alignment are scaled down while the target is
// far, so the school never collapses into one blob. The target only changes
// every few seconds, which is what makes the stretches between turns straight.
//
// The speed knob scales the whole school: the per-fish cruise speed stays
// inside MIN..MAX (the seeded variety) and the multiplier is applied on top,
// so the slider changes the pace instead of pinning every fish to a clamp.
// The pose follows the velocity through a turn limit, and a hard pass
// guarantees that two fish never share the same space.
//
// Units: px/tick at a 62.5 Hz reference clock, integrated with real dt.

.import "layerGeometry.js" as LayerGeometry
.import "atlantisGeometry.js" as Geometry
.import "atlantisSwimWorld.js" as World

const finiteOr = LayerGeometry.finiteOr;

const MAX_FISH = 40;
const DEFAULT_SEED = 0;
const MIN_SPEED = 1.15;
const MAX_SPEED = 2.0;
const PERCEPTION_RADIUS = 140;
const MIN_DISTANCE = 30;
// rad/s by size class: small maneuverable, large calm.
const TURN_RATE = [2.2, 1.9, 1.6];
// Banking: a sharp turn rolls the body INTO the turn. The dead zone (deg/s)
// keeps a straight swim level, the gain maps the yaw rate to degrees and the
// limit keeps the roll readable; the species roll is composed on top.
const BANK_DEAD_ZONE = 10;
const BANK_GAIN = 0.25;
const BANK_LIMIT = 18;
// 1/s blend of the velocity toward the desired direction.
const STEER_RATE = 2.6;
// Behaviour weights (unit directions, so these are the only magnitudes).
const SEP_WEIGHT = 1.6;
const SEEK_WEIGHT = 2.2;
const ALI_WEIGHT = 0.12;
const COH_WEIGHT = 0.03;
// Same-species schooling (formation) once the tank holds more than
// SCHOOL_MIN_FISH: shared speed + shared heading, tighter group.
const SCHOOL_MIN_FISH = 20;
const SCHOOL_ALIGN_BOOST = 2.4;
const SCHOOL_COH_BOOST = 2.0;
const SCHOOL_SPEED_BLEND = 0.9;
const WALL_WEIGHT = 2.0;
const TANGENT_WEIGHT = 0.8;
// Wander target: a seeded point on the far side of the fish inside the
// inscribed circle at TARGET_RADIUS_MIN..MAX of it, so a fish always has a
// long straight leg ahead and crosses the tank instead of circling a patch.
// Decision times are exponential with this mean, clamped so a leg is long
// enough to read as straight and never outlives the test window.
const TARGET_MEAN_SECONDS = 6;
const TARGET_TTL_MIN = 2;
const TARGET_TTL_MAX = 14;
const TARGET_RADIUS_MIN = 0.55;
const TARGET_RADIUS_MAX = 0.95;
const TARGET_ARRIVE = 0.08;
// Vicsek heading noise (rad per tick) and the topological alignment bound.
// The noise keeps two fish from ever sharing a heading exactly; the bound
// averages over the nearest few neighbours, never the whole school.
const HEADING_NOISE = 0.008;
const TOP_K = 6;
// Per-fish variability (small, seeded): every weight and the turn limit get
// their own +/-20 % multiplier, so the school never acts as one oscillator.
const TRAIT_MIN = 0.8;
const TRAIT_MAX = 1.2;
// Angular spread around the exact opposite bearing: a small offset makes the
// straight leg pass NEAR the centre (so the two side quadrants are sampled)
// instead of through it, without letting the target land beside the fish.
const TARGET_SPREAD = 0.6;
// Cohesion/alignment fade out while the target is far: two fish seeking
// different legs must not drag each other into one blob.
const SCHOOL_FADE = 1.5;
// Cohesion only acts beyond this many body lengths: close fish never clump.
const COH_DEAD_ZONE = 2.5;
// Vertical share cap: the nose stays near horizontal (|pitch| <= ~7 deg).
const VERTICAL_SHARE = 0.12;
// Hard pitch limit while cruising (rad): the body never rocks up/down.
const PITCH_LIMIT = 5 * Math.PI / 180;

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

// ------------------------------------------------------------------ state ---

function Fish(index, seed, halfX, halfZ, levelY, waterLevel, species) {
  this.index = index;
  this.species = clamp(Math.floor(finiteOr(species) === null ? 1 : species), 0, 2);
  this.position = Qt.vector3d(0, finiteOr(levelY) === null ? 0 : levelY, 0);
  const ang = 2 * Math.PI * frandom();
  this.velocity = Qt.vector3d(Math.cos(ang), 0, Math.sin(ang));
  // Wider spread than uniform: a few fast fish, many medium ones, so they do
  // not travel as one wave. The per-fish speed trait adds its own +/-20 %.
  this.traits = fishTraits(index, seed);
  this.speed = (MIN_SPEED + (MAX_SPEED - MIN_SPEED) * Math.pow(frandom(), 1.6)) * this.traits.speed;
  this.yaw = ang;
  this.pitch = 0;
  // Seeded wander: an LCG owned by the fish, so its legs do not depend on
  // how many other fish happened to step first.
  this.wanderState = ((finiteOr(seed) === null ? 0 : Math.floor(seed)) + (Math.floor(finiteOr(index) === null ? 0 : index)) * 7919 + 104729) & 0x7fffffff;
  this.target = null;
  this.targetTtl = 0;
  // Alternates the side of the centre line on every leg, so consecutive
  // crossings sample both side quadrants instead of always the same one.
  this.wanderFlip = 1;
  this.breach = null;
  // Seconds left of "keep your line" after a breach re-entry: the fish holds
  // the heading it came in with instead of snapping to the school's.
  this.regain = 0;
  // Slow cruise variation: period in seconds and a phase offset.
  this.speedPeriod = 6 + 9 * frandom();
  this.speedPhase = 2 * Math.PI * frandom();
}

// Per-fish behaviour multipliers and turn limit, seeded (local LCG). Two fish
// start with different weights, turn limits and cruise speeds, so a change in
// the school's heading cannot drag every body through the same arc.
function fishTraits(index, seed) {
  const si = finiteOr(index);
  const ss = finiteOr(seed);
  let s = ((ss === null ? 0 : Math.floor(ss)) + (si === null ? 0 : Math.floor(si)) * 7919 + 65537) & 0x7fffffff;
  function draw() {
    s = (s * 1103515245 + 12345) & 0x7fffffff;
    return s / 0x80000000;
  }
  function spread() {
    return TRAIT_MIN + (TRAIT_MAX - TRAIT_MIN) * draw();
  }
  return { seek: spread(), sep: spread(), ali: spread(), coh: spread(), wall: spread(), turn: spread(), speed: spread() };
}

const DEFAULT_TRAITS = { seek: 1, sep: 1, ali: 1, coh: 1, wall: 1, turn: 1, speed: 1 };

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

// Roll (deg) from a yaw rate (deg/s): zero inside the dead zone, gain-scaled
// and clamped outside. Positive rate banks one way, negative the other; the
// caller adds the species' own roll.
function bankAngle(yawRateDeg) {
  const r = finiteOr(yawRateDeg);
  if (r === null || Math.abs(r) <= BANK_DEAD_ZONE) {
    return 0;
  }
  return clamp(r * BANK_GAIN, -BANK_LIMIT, BANK_LIMIT);
}

// Heading (deg) -> node euler Y (deg) for the model's measured forward axis
// (every shipped fish was measured facing +Z with its tail swaying about the
// world Y axis, so "+Zp" is the calibrated default).
function headingToYawDeg(phiDeg, axis) {
  if (axis === "Xp") return -phiDeg;
  if (axis === "Xm") return 180 - phiDeg;
  if (axis === "Zm") return 270 - phiDeg;
  return 90 - phiDeg; // Zp
}

// ------------------------------------------------------------- neighbours ---

function unit(x, y, z) {
  const len = Math.sqrt(x * x + y * y + z * z);
  if (!(len > 1e-9)) {
    return { x: 0, y: 0, z: 0 };
  }
  return { x: x / len, y: y / len, z: z / len };
}

function add(a, b, w) {
  a.x += b.x * w;
  a.y += b.y * w;
  a.z += b.z * w;
}

// ---------------------------------------------------------------- tick ---
// JACOBI UPDATE. Every fish of a tick reads the SAME pre-tick snapshot of its
// neighbours, and the caller walks the fish in a seeded shuffled order: no
// fish can see a turn another one made in the same tick, so a heading cannot
// propagate through the school inside one frame (the lockstep artifact of
// in-place Gauss-Seidel updates).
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
let tickCaptured = false;

// Capture the pool and return this tick's shuffled visit order (Fisher-Yates
// over the index array, seeded by the module RNG).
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

// One pool scan fills EVERY neighbour accumulator: separation, same-species
// school statistics, the centroid for cohesion and the TOP_K nearest headings for
// alignment. All are order-independent sums over the same list, so they share
// one loop, and the scratch record is module-level (no per-term vector).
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

// Neighbour values come from the tick snapshot when the caller passed one
// (the real update path); the legacy per-fish call reads live state.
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
    // Alignment is TOPOLOGICAL: keep the nearest TOP_K neighbours inside
    // reach (insertion sort over a tiny fixed list), never everyone within a
    // radius. A global average is what makes a whole school turn as one.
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

// ------------------------------------------------------------- behaviours ---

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

// New leg: a point near the far rim of the reachable circle on the opposite
// bearing (plus a small seeded offset, so the run passes NEAR the centre and
// samples the side quadrants instead of cutting exactly through it). Holding
// the leg for a few seconds is what makes the stretch straight.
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

// Single-term helper (the school alignment rule on its own, unit-tested): the
// step() pass runs the same scan, so both read the same sums. minDist 0 turns
// the separation arm off; the heading is local, never the whole pool, which
// would make every fish share one rumbo and turn together.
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
    // Polygon and drum steer on the SAME boundary the containment uses: the
    // inscribed circle (apothem/radius - margin). Steering on the per-face
    // distance left the diagonals uncovered: there the circle is far inside
    // the faces, so a fish reached it with push 0, the clamp froze its
    // position and it kept its outward heading for ever — the "frozen against
    // the glass" fish. At a face centre both distances agree, so only the
    // uncovered diagonals change.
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
// speed. Returns the module scratch vector (also the unit-tested public
// helper): the caller must CONSUME it before the next fish steps, exactly
// like the neighbour scratch in gridNeighbors.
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
  for (const nn of Geometry.faceNormals(walls.sides, walls.azimuth0)) {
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

// ------------------------------------------------------------------ step ---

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
  // 0.2 s matches the caller's authoritative clock (Interior passes the
  // elapsed time between swim passes, 66-132 ms at 13+ fish / LOD 2): the old
  // 50 ms clamp silently slowed those strides. The clamp only guards a
  // suspended compositor.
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
  // tank-wide perception turns the whole school into one blob that drifts as
  // a single mass (the "collapsed in the centre" look).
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

  // 1. Neighbours: ONE pool scan fills every accumulator below. On the real
  // path the caller passes useSnapshot after beginTick(), so every fish reads
  // the PREVIOUS tick's poses (Jacobi update) instead of a neighbour that
  // already turned this frame.
  const pool = grid ? gridNeighbors(grid, fish.position, perception) : (others === null || others === undefined ? [] : others);
  scanNeighbors(fish, pool, minDist, perception, useSnapshot === true && tickCaptured ? tickSnap : null);

  // 2. Wander target. The leg is redrawn when its clock runs out or when the
  // fish has reached it; between redraws the seek term points the same way
  // for seconds, which is exactly the straight run the school was missing.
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
  // School mode: with more than SCHOOL_MIN_FISH swimming, members of the
  // same species share speed and heading (formation) and group tighter,
  // instead of ten independent fish drifting apart.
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

  // 4. Steer the velocity toward the desired direction, then pin the speed.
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

  // 5. Pose: turn-limited yaw/pitch chase of the velocity. The per-fish turn
  // trait means equal headings still rotate over slightly different arcs.
  const turn = TURN_RATE[fish.species] * traits.turn * h;
  const desiredYaw = Math.atan2(fish.velocity.z, fish.velocity.x);
  let dyaw = desiredYaw - fish.yaw;
  while (dyaw > Math.PI) dyaw -= 2 * Math.PI;
  while (dyaw < -Math.PI) dyaw += 2 * Math.PI;
  fish.yaw += clamp(dyaw, -turn, turn);
  // Nose near horizontal: the tail animation is horizontal and must read as
  // such. Dead zone kills the per-tick vertical jitter, and the pitch is
  // hard-limited so the body never rocks up/down while cruising.
  // A breach re-entry keeps its diagonal: while the regain window lasts the
  // limit opens so the glide into the water is visible instead of snapping
  // level the moment the fish lands.
  const pitchLimit = regain !== null && regain > 0 ? PITCH_LIMIT * 4 : PITCH_LIMIT;
  const climb = -Math.asin(clamp(fish.velocity.y / cruise, -1, 1));
  const desiredPitch = Math.abs(climb) < 0.035 ? 0 : clamp(climb, -pitchLimit, pitchLimit);
  const pitchBlend = 1 - Math.exp(-2.0 * h);
  fish.pitch += clamp((desiredPitch - fish.pitch) * pitchBlend, -turn, turn);
  fish.pitch = clamp(fish.pitch, -pitchLimit, pitchLimit);

  // 6. Integrate and contain.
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

// Whole-school tick for the pure tests: capture the pre-tick snapshot,
// shuffle the visit order, then step every fish against that same snapshot.
// Aquarium uses beginTick() + step(..., true) directly so it can interleave
// the rest/breach branches. Positions are still committed in place
// (resolveOverlaps runs afterwards), but no fish READS a fresh turn.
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

// ----------------------------------------------------------------- rest ---

// A resting fish drops to the sand, holds there for a few seconds and then
// rejoins the school. The descent is deliberate: a third of the cruise along a
// straight line toward the spot, with the nose following the drop. The hold
// keeps the position (only the walls contain it) until the hold time runs out.
// Answers true while the rest owns the fish: the caller skips the Boids pass.
const REST_ARRIVE = 6;
const REST_SPEED_SHARE = 0.35;
// Same authoritative-clock cap as step(): a stride tick can pass 66-132 ms,
// and a 50 ms clamp made the descent and the hold take proportionally longer.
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
  // Arrived (within REST_ARRIVE on every axis), or as close as the walls and
  // the school allow: no progress between ticks means the spot is blocked and
  // the descent would never end, so the fish settles where it got to.
  const last = finiteOr(rest.lastDist);
  const stalled = last !== null && dist >= last - 1e-3;
  const stall = finiteOr(rest.stall);
  rest.stall = stalled ? (stall === null ? 1 : stall + 1) : 0;
  rest.lastDist = dist;
  const blocked = rest.stall >= 3;
  if (blocked || (Math.abs(dx) <= REST_ARRIVE && Math.abs(dy) <= REST_ARRIVE && Math.abs(dz) <= REST_ARRIVE)) {
    // Settle: the fish keeps the position it reached (contained once, the
    // same clamp the hold applies) and the clock starts. sx/sy/sz are the
    // SETTLED spot the push check compares against.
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

// Rest gates (pure, unit-tested): a calm tank starts a rest, a hard shake
// wakes the fish, and a fish pushed off its settled spot wakes too (the hard
// non-overlap pass never touches a resting pair, so this is a safety net).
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

// Was the fish pushed off its settled spot? Only the hold phase sits ON the
// target (the descent is a deliberate travel), so only it can be pushed.
function restPushed(position, rest, limit) {
  if (position === null || position === undefined || rest === null || rest === undefined) {
    return false;
  }
  if (rest.phase !== "hold") {
    return false;
  }
  // Compare against the SETTLED spot (sx/sy/sz), not the requested one: a
  // short or blocked descent settles somewhere else and would otherwise wake
  // on every hold tick. Old rest objects without sx keep the old field.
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

// ------------------------------------------------------- hard non-overlap ---

// After every fish integrated: each pair closer than the body-scaled minimum
// is pushed apart by half the deficit, then re-contained. A breaching fish is
// exempt: its arc owns the space and no push may drag it back under water, so
// pairs touching one are skipped and its own clamp keeps x/z only. A resting
// fish is exempt too: the sand spot owns it and a push would shove it off.
// O(n^2) on <= MAX_FISH, deterministic (no RNG consumption).
const MAX_OVERLAP_PASSES = 6;

function resolveOverlaps(pool, walls, bodies, radii, halfHeights) {
  const n = pool ? pool.length : 0;
  let fixed = 0;
  // Per-fish scalars resolved ONCE per call: the pair loop and every
  // containment pass would otherwise re-run finiteOr per fish, the hot cost
  // of the pass.
  const sep = new Array(n);
  const bb = new Array(n);
  const rr = new Array(n);
  const hh = new Array(n);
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
  // wall clamp runs INSIDE every pass (with each fish's own body margin): a
  // late clamp would press two already-separated fish back together along a
  // face. Stops early as soon as a full pass moves nothing, so the steady
  // state pays one pass, not six.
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
        // Push in place: no Qt.vector3d per overlapping pair. The three
        // components are independent, so the sequential writes equal the old
        // build-a-vector replacement (same float32 round on each axis).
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
      // A breaching fish keeps its own height: only x/z are contained, so its
      // pre-clamp y is captured and restored (the in-place clamp writes all
      // three axes).
      const py = fish.position.y;
      clampPositionInPlace(fish.position, walls, 0, bb[i], rr[i], hh[i]);
      if (fish.breach) {
        fish.position.y = py;
      }
    }
  }
  return fixed;
}

// ---------------------------------------------------------------- world ---

function spawnPoisson(a, b, c, d, e, f, g) { return World.spawnPoisson(a, b, c, d, e, f, g); }
function buildGrid(a, b, c, d, e, f, g) { return World.buildGrid(a, b, c, d, e, f, g); }
function gridNeighbors(a, b, c, d, e, f, g) { return World.gridNeighbors(a, b, c, d, e, f, g); }
function startBreach(a, b, c, d, e, f, g) { return World.startBreach(a, b, c, d, e, f, g); }
function breachStep(a, b, c, d, e, f, g, h) { return World.breachStep(a, b, c, d, e, f, g, h); }
function breachSchedulerTick(a, b, c, d, e, f, g) { return World.breachSchedulerTick(a, b, c, d, e, f, g); }
function splashPick(a, b, c, d, e, f, g) { return World.splashPick(a, b, c, d, e, f, g); }
function bubbleTop(a, b) { return World.bubbleTop(a, b); }
function clampPosition(a, b, c, d, e, f, g) { return World.clampPosition(a, b, c, d, e, f, g); }
function clampPositionInPlace(a, b, c, d, e, f, g) { return World.clampPositionInPlace(a, b, c, d, e, f, g); }
