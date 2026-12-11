/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: CC0-1.0
*/
.import "../common/geometry/layerGeometry.js" as LayerGeometry
.import "../common/scalars.js" as Scalars

const finiteOr = LayerGeometry.finiteOr;
const clamp = Scalars.clamp;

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

// Same-species schooling (shared speed + heading, tighter group) once the
// tank holds more than SCHOOL_MIN_FISH.
const SCHOOL_MIN_FISH = 20;

const SCHOOL_ALIGN_BOOST = 2.4;

const SCHOOL_COH_BOOST = 2.0;

const SCHOOL_SPEED_BLEND = 0.9;

const WALL_WEIGHT = 2.0;

const TANGENT_WEIGHT = 0.8;

// Wander target: a seeded point inside the inscribed circle at
// TARGET_RADIUS_MIN..MAX of it, on the far side of the fish. Decision times
// are exponential (mean TARGET_MEAN_SECONDS) clamped to the TTL bounds.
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

function Fish(index, seed, halfX, halfZ, levelY, waterLevel, species) {
  this.index = index;
  this.species = clamp(Math.floor(finiteOr(species) === null ? 1 : species), 0, 2);
  this.position = Qt.vector3d(0, finiteOr(levelY) === null ? 0 : levelY, 0);
  const ang = 2 * Math.PI * frandom();
  this.velocity = Qt.vector3d(Math.cos(ang), 0, Math.sin(ang));
  // pow(...,1.6) skews the draw: a few fast fish, many medium, so the
  // school never travels as one wave; the speed trait adds +/-20 %.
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

// Per-fish behaviour multipliers and turn limit, seeded (local LCG): two
// fish start with different weights, so a change in the school's heading
// cannot drag every body through the same arc.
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

// Heading (deg) -> node euler Y (deg). Shipped fish models face +Z with
// their tail swaying about world Y, so "Zp" is the calibrated default.
function headingToYawDeg(phiDeg, axis) {
  if (axis === "Xp") return -phiDeg;
  if (axis === "Xm") return 180 - phiDeg;
  if (axis === "Zm") return 270 - phiDeg;
  return 90 - phiDeg; // Zp
}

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
