/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: CC0-1.0
*/

// Atlantis swim model, rebuilt clean-room. One idea per section:
//   state | neighbours | behaviours | steering | pose | overlap pass
//
// Every behaviour contributes a UNIT direction with a WEIGHT; the weighted
// sum is normalised, so no term can dominate by its magnitude. The old model
// added cohesion proportional to the distance to the centroid, which always
// beat the bounded separation and collapsed the school into a ball.
//
// The wander is a BEND applied to the summed direction, not another vector:
// each fish keeps its personal wiggle without fighting the school, and the
// bend never changes the speed. The speed knob scales the whole school: the
// per-fish cruise speed stays inside MIN..MAX (the seeded variety) and the
// multiplier is applied on top, so the slider changes the pace instead of
// pinning every fish to a clamp. The pose follows the velocity, and a hard
// pass guarantees that two fish never share the same space.
//
// Units: px/tick at a 62.5 Hz reference clock, integrated with real dt.

.import "layerGeometry.js" as LayerGeometry
.import "atlantisGeometry.js" as Geometry
.import "atlantisSwimWorld.js" as World

const finiteOr = LayerGeometry.finiteOr;

const MAX_FISH = 40;
const DEFAULT_SEED = 0;
const MIN_SPEED = 0.4;
const MAX_SPEED = 1.6;
const PERCEPTION_RADIUS = 140;
const MIN_DISTANCE = 30;
// rad/s by size class: small maneuverable, large calm.
const TURN_RATE = [2.6, 2.2, 1.8];
// Banking: a sharp turn rolls the body INTO the turn. The dead zone (deg/s)
// keeps a straight swim level, the gain maps the yaw rate to degrees and the
// limit keeps the roll readable; the species roll is composed on top.
const BANK_DEAD_ZONE = 10;
const BANK_GAIN = 0.25;
const BANK_LIMIT = 18;
// 1/s blend of the velocity toward the desired direction.
const STEER_RATE = 3.5;
// Behaviour weights (unit directions, so these are the only magnitudes).
const SEP_WEIGHT = 1.6;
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
// Max heading bend from the wander, in radians.
const WANDER_BEND = 0.3;
// Every fish keeps a personal territory: a weak pull back toward its own
// anchor once it strays. Without it the whole school sweeps the tank as one
// mass and turns at the same wall at the same time.
const ANCHOR_WEIGHT = 0.55;
const ANCHOR_DEAD = 0.30;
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
  // not travel as one wave.
  this.speed = MIN_SPEED + (MAX_SPEED - MIN_SPEED) * Math.pow(frandom(), 1.6);
  this.anchor = null;
  this.yaw = ang;
  this.pitch = 0;
  this.clock = 0;
  this.wph = [2 * Math.PI * frandom(), 2 * Math.PI * frandom(), 2 * Math.PI * frandom()];
  // Wander frequency in Hz: a slow bend makes every fish swim in a small
  // circle around the middle of the tank; a faster one reads as a wiggle
  // while the fish keeps travelling.
  this.wf = [0.30 + 1.10 * frandom(), 0.30 + 1.10 * frandom(), 0.30 + 1.10 * frandom()];
  this.breach = null;
  // Seconds left of "keep your line" after a breach re-entry: the fish holds
  // the heading it came in with instead of snapping to the school's.
  this.regain = 0;
  // Slow cruise variation: period in seconds and a phase offset.
  this.speedPeriod = 6 + 9 * frandom();
  this.speedPhase = 2 * Math.PI * frandom();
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

// One pool scan fills EVERY neighbour accumulator. The old step walked the
// pool four times (school stats, separation, alignment, cohesion) and repeated
// the cohesion walk only to renormalise it for the schooling boost; all four
// are order-independent sums over the same list, so they share one loop. The
// scratch record is module-level and reset per call, so a per-fish step
// allocates no per-term vector (unit() built one object per neighbour).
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

// Accumulate, in one pass over the POOL (grid neighbours or the whole school):
// the separation push below minDist, the school statistics of the same species
// (mean cruise speed + mean heading), the distance-weighted alignment inside
// reach, and the raw centroid every other fish contributes to cohesion.
function scanNeighbors(fish, pool, minDist, reach) {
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
  const min2 = minDist * minDist;
  for (let k = 0; k < pool.length; k++) {
    const o = pool[k];
    if (o.index === fish.index) {
      continue;
    }
    const dx = fish.position.x - o.position.x;
    const dy = fish.position.y - o.position.y;
    const dz = fish.position.z - o.position.z;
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
    // Alignment: the neighbour's velocity, weighted by distance.
    if (d <= reach) {
      const w = 1 - d / reach;
      scan.ax += o.velocity.x * w;
      scan.ay += o.velocity.y * w;
      scan.az += o.velocity.z * w;
      scan.weight += w;
    }
    scan.cx += o.position.x;
    scan.cy += o.position.y;
    scan.cz += o.position.z;
    scan.count++;
    if (o.species === fish.species) {
      scan.species++;
      scan.speedSum += o.speed;
      scan.vxSum += o.velocity.x;
      scan.vzSum += o.velocity.z;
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
function wallRepulsion(fish, walls, body, out, radius) {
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
  add(out, unit(px, 0, pz), WALL_WEIGHT * push);
}

// Tangential steering: near a face, turn parallel to it while keeping the
// speed. Returns a Qt vector (also the unit-tested public helper).
function tangentialSteer(fish, walls) {
  if (walls.halfX !== undefined || walls.cylinder === true) {
    return Qt.vector3d(0, 0, 0);
  }
  const a = finiteOr(walls.apothem) === null ? 0 : walls.apothem;
  if (!(a > 0)) {
    return Qt.vector3d(0, 0, 0);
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
    return Qt.vector3d(0, 0, 0);
  }
  const vn = fish.velocity.x * bn.x + fish.velocity.z * bn.z;
  if (vn <= 0) {
    return Qt.vector3d(0, 0, 0);
  }
  const tx = fish.velocity.x - bn.x * vn;
  const tz = fish.velocity.z - bn.z * vn;
  const tl = Math.sqrt(tx * tx + tz * tz);
  if (tl <= 1e-6) {
    return Qt.vector3d(0, 0, 0);
  }
  const k = 0.3 * clamp((bd - a * 0.80) / (a * 0.15), 0, 1);
  const sp = Math.sqrt(fish.velocity.x * fish.velocity.x + fish.velocity.z * fish.velocity.z) || 1;
  return Qt.vector3d(tx / tl * sp * k, 0, tz / tl * sp * k);
}

function tangentBehaviour(fish, walls, out) {
  const t = tangentialSteer(fish, walls);
  const u = unit(t.x, 0, t.z);
  add(out, u, TANGENT_WEIGHT);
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

function step(fish, others, walls, levelY, waterLevel, speedMultiplier, bodyLength, grid, dt, radius, halfHeight, out) {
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
  const cruise = clamp(fish.speed, MIN_SPEED, MAX_SPEED) * spd;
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

  // 1. Neighbours: ONE pool scan fills every accumulator below.
  const pool = grid ? gridNeighbors(grid, fish.position, perception) : (others === null || others === undefined ? [] : others);
  scanNeighbors(fish, pool, minDist, perception);

  // 2. Weighted behaviours -> one desired direction.
  const dir = { x: 0, y: 0, z: 0 };
  // Separation: away from every close neighbour, scaled by the crowd factor.
  const crowd = clamp(scan.crowd, 0, 1);
  addNormalized(dir, scan.sx, scan.sy, scan.sz, SEP_WEIGHT * crowd);
  // School mode: with more than SCHOOL_MIN_FISH swimming, members of the
  // same species share speed and heading (formation) and group tighter,
  // instead of ten independent fish drifting apart.
  const total = others !== null && others !== undefined ? others.length : 0;
  const schooling = total > SCHOOL_MIN_FISH;
  if (schooling && scan.species > 0 && (scan.vxSum !== 0 || scan.vzSum !== 0)) {
    const heading = Math.sqrt(scan.vxSum * scan.vxSum + scan.vzSum * scan.vzSum);
    dir.x += scan.vxSum / heading * ALI_WEIGHT * SCHOOL_ALIGN_BOOST;
    dir.z += scan.vzSum / heading * ALI_WEIGHT * SCHOOL_ALIGN_BOOST;
    const blend = 1 - Math.exp(-SCHOOL_SPEED_BLEND * h);
    fish.speed += (scan.speedSum / scan.species - fish.speed) * blend;
  }
  // Alignment: the weighted heading of the neighbours inside perception.
  if (scan.weight > 0) {
    addNormalized(dir, scan.ax, scan.ay, scan.az, ALI_WEIGHT);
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
      addNormalized(dir, cx, cy, cz, COH_WEIGHT * w);
      // The schooling boost adds the SAME direction again (the old code walked
      // the pool a second time only to renormalise it back).
      if (schooling) {
        addNormalized(dir, cx, cy, cz, COH_WEIGHT * (SCHOOL_COH_BOOST - 1));
      }
    }
  }
  // Personal territory: pull back toward the fish's own anchor once it
  // strays past ANCHOR_DEAD of the tank radius.
  if (fish.anchor !== null && fish.anchor !== undefined) {
    const ax = fish.anchor.x - fish.position.x;
    const ay = fish.anchor.y - fish.position.y;
    const az = fish.anchor.z - fish.position.z;
    const ad = Math.sqrt(ax * ax + ay * ay + az * az);
    const tank = finiteOr(walls.perception);
    const far = tank === null ? 0 : tank * 2 * ANCHOR_DEAD;
    if (ad > far && far > 0) {
      add(dir, unit(ax, ay, az), ANCHOR_WEIGHT * clamp((ad - far) / Math.max(1, far), 0, 1));
    }
  }
  wallRepulsion(fish, walls, body, dir, rad);
  tangentBehaviour(fish, walls, dir);
  verticalEnvelope(fish, walls, body, dir);

  // 3. Wander BEND: rotate the desired direction in the horizontal plane and
  // bob it vertically. Never changes the speed, never cancels the school.
  fish.clock += h;
  const bend = WANDER_BEND * Math.sin(2 * Math.PI * fish.wf[0] * fish.clock + fish.wph[0]);
  const cosB = Math.cos(bend);
  const sinB = Math.sin(bend);
  let dx = dir.x * cosB - dir.z * sinB;
  let dz = dir.x * sinB + dir.z * cosB;
  let dy = dir.y + 0.25 * Math.sin(2 * Math.PI * fish.wf[1] * fish.clock + fish.wph[1]);
  const dlen = Math.sqrt(dx * dx + dy * dy + dz * dz);
  if (dlen > 1e-9) {
    dx /= dlen;
    dy /= dlen;
    dz /= dlen;
  } else {
    // No behaviour and no bend: keep the current heading (never a zero
    // direction, never a parked fish).
    const v = unit(fish.velocity.x, fish.velocity.y, fish.velocity.z);
    const hasV = v.x !== 0 || v.y !== 0 || v.z !== 0;
    dx = hasV ? v.x : Math.cos(fish.yaw);
    dy = hasV ? v.y : 0;
    dz = hasV ? v.z : Math.sin(fish.yaw);
  }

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

  // 5. Pose: turn-limited yaw/pitch chase of the velocity.
  const turn = TURN_RATE[fish.species] * h;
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
  fish.position = clampPosition(fish.position, walls, finiteOr(levelY) === null ? 0 : levelY, body, rad, halfHeight);
  if (Math.abs(fish.position.y - preY) > 1e-6) {
    fish.velocity.y = 0;
  }
  return poseInto(pose, fish, cruise);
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
        moved++;
      }
    }
    if (moved === 0) {
      break;
    }
    // Contain with the fish's own body margin: clamping with body 0 lets the
    // wall press two pushed fish back together.
    for (let i = 0; i < n; i++) {
      const bi = bodies && bodies[i] !== undefined ? finiteOr(bodies[i]) : 0;
      const ri = radii && radii[i] !== undefined ? finiteOr(radii[i]) : null;
      const hi = halfHeights && halfHeights[i] !== undefined ? finiteOr(halfHeights[i]) : null;
      const fish = pool[i];
      const contained = clampPosition(fish.position, walls, 0, bi === null ? 0 : bi, ri === null ? undefined : ri, hi === null ? undefined : hi);
      // A breaching fish keeps its own height: only x/z are contained.
      pool[i].position = fish.breach ? Qt.vector3d(contained.x, fish.position.y, contained.z) : contained;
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
