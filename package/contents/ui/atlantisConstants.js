/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Atlantis resolvers (Fuente = Atlantis: cardumen + pecera).
// Pure JS, no KWin, no scene. Imported as a separate namespace so
// constants.js stays under 1000 lines.

// Clamped like schema ranges; garbage/null answers the schema default.
const DEFAULT_ATLANTIS_FISH_COUNT = 6;
const DEFAULT_ATLANTIS_FISH_SPEED = 1;
const DEFAULT_ATLANTIS_WATER_LEVEL = 80;
const DEFAULT_ATLANTIS_WATER_OPACITY = 45;
const DEFAULT_ATLANTIS_SEED = 0;
const DEFAULT_ATLANTIS_FISH_SIZE = 9;
// Speed knob ends: the schema value is a SCALE around its own default, not a
// straight line, so the factory setting keeps the seeded cruise (1x) instead
// of silently slowing the school to 0.7x.
const FISH_SPEED_MIN_MULTIPLIER = 0.25;
const FISH_SPEED_MAX_MULTIPLIER = 2.5;
// Contain-fit box of every fish: height x (height * FISH_BODY_ASPECT), so the
// visible length of each species lands in the same band and the collision
// body derived from it is meaningful.
const FISH_BODY_ASPECT = 2.4;

// Fast-spin disturbance: the camera's angular speed (deg/s) agitates the tank
// only above SPIN_THRESHOLD_DEG, so a slow drag leaves the aquarium untouched.
// SPIN_FULL_DEG maps to a full disturbance (1); above it the value saturates.
const SPIN_THRESHOLD_DEG = 70;
const SPIN_FULL_DEG = 260;

// Angular speed (deg/s) between two camera orientations sampled dtMs apart:
// the delta is 2*acos(min(1, |dot|)). An orientation is {scalar, x, y, z} or
// the array [scalar, x, y, z]. Components (numbers) are deliberate: a QML
// value-type property read can alias the live rotation, and the "previous"
// sample then tracks the current value, making every delta zero. A
// non-finite, zero or sub-millisecond interval answers 0 (too short to
// measure), and a non-finite dot too. Pure and unit-tested; ScreenView feeds
// it the live camera quaternion.
function componentsOf(orientation) {
  if (Array.isArray(orientation)) {
    return orientation;
  }
  return [orientation.scalar, orientation.x, orientation.y, orientation.z];
}

function spinSpeedDeg(prev, cur, dtMs) {
  const ms = Number(dtMs);
  if (prev === null || prev === undefined || cur === null || cur === undefined || !Number.isFinite(ms) || ms < 1) {
    return 0;
  }
  const a = componentsOf(prev);
  const b = componentsOf(cur);
  const dot = Math.min(1, Math.abs(a[0] * b[0] + a[1] * b[1] + a[2] * b[2] + a[3] * b[3]));
  if (!Number.isFinite(dot)) {
    return 0;
  }
  return 2 * Math.acos(dot) * 180 / Math.PI / (ms / 1000);
}

function spinDisturbance(speedDeg) {
  const v = Number(speedDeg);
  if (!Number.isFinite(v) || v <= SPIN_THRESHOLD_DEG) {
    return 0;
  }
  const t = (v - SPIN_THRESHOLD_DEG) / (SPIN_FULL_DEG - SPIN_THRESHOLD_DEG);
  return Math.min(1, Math.max(0, t));
}

// Range check shared by the integer and floating resolvers: KConfig hands
// strings, so reject non-finite and out-of-range values (garbage -> default)
// and hand the number back untouched.
function clampNumber(value, min, max, def) {
  if (value === undefined || value === null) {
    return def;
  }
  const n = Number(value);
  if (!Number.isFinite(n) || n < min || n > max) {
    return def;
  }
  return n;
}

function atlantisFishCount(value) {
  return clampNumber(value, 1, 40, DEFAULT_ATLANTIS_FISH_COUNT);
}

// Fish size: % of the interior height used as the contain-fit budget.
// Small default keeps the school elegant inside the cube.
function atlantisFishSize(value) {
  return clampNumber(value, 4, 60, DEFAULT_ATLANTIS_FISH_SIZE);
}

// Fish speed: the schema value 0..5 maps LINEARLY onto a multiplier
// 0.25..2.5 (garbage/null -> the schema default's multiplier). The multiplier
// scales the whole school; each fish keeps its seeded cruise speed as the
// variety source.
function atlantisFishSpeed(value) {
  const v = clampNumber(value, 0, 5, DEFAULT_ATLANTIS_FISH_SPEED);
  const pivot = DEFAULT_ATLANTIS_FISH_SPEED;
  if (v <= pivot) {
    const t = pivot > 0 ? v / pivot : 1;
    return FISH_SPEED_MIN_MULTIPLIER + t * (1 - FISH_SPEED_MIN_MULTIPLIER);
  }
  const span = 5 - pivot;
  const t = span > 0 ? (v - pivot) / span : 1;
  return 1 + t * (FISH_SPEED_MAX_MULTIPLIER - 1);
}

function atlantisWaterLevel(value) {
  return clampNumber(value, 0, 100, DEFAULT_ATLANTIS_WATER_LEVEL);
}

function atlantisWaterOpacity(value) {
  return clampNumber(value, 0, 100, DEFAULT_ATLANTIS_WATER_OPACITY);
}

function atlantisFishOn(value) {
  return value === true;
}

function atlantisWaterOn(value) {
  return value === true;
}

function atlantisSeabedOn(value) {
  return value === true;
}

function atlantisBubblesOn(value) {
  return value === true;
}

// Seed for deterministic placement / wander / bubble emission: a new value
// re-rolls the school and the pool (schema range, garbage -> default).
function atlantisSeed(value) {
  return clampNumber(value, 0, 999999, DEFAULT_ATLANTIS_SEED);
}

// Wave knobs (KCM, append-last): height % of usable height, speed x,
// Gerstner sharpness Q (0 = pure sines), mesh quality 0 low / 1 auto / 2 high.
const DEFAULT_ATLANTIS_WAVE_AMPLITUDE = 0;
const DEFAULT_ATLANTIS_WAVE_SPEED = 0.65;
const DEFAULT_ATLANTIS_WATER_QUALITY = 1;

function atlantisWaveAmplitude(value) {
  return clampNumber(value, 0, 30, DEFAULT_ATLANTIS_WAVE_AMPLITUDE);
}

function atlantisWaveSpeed(value) {
  return clampNumber(value, 0, 2, DEFAULT_ATLANTIS_WAVE_SPEED);
}

function atlantisWaterQuality(value) {
  return clampNumber(value, 0, 2, DEFAULT_ATLANTIS_WATER_QUALITY);
}

// Breaching: seeded parabolic jumps out of the water (one fish at a time).
// Rate 0 = never, 30 ~ one event / 48 s, 100 ~ one / 20 s.
const DEFAULT_ATLANTIS_BREACH_RATE = 70;

function atlantisBreachOn(value) {
  return value === true;
}

function atlantisBreachRate(value) {
  return clampNumber(value, 0, 100, DEFAULT_ATLANTIS_BREACH_RATE);
}

// Volume gate: the aquarium fills any closed solid with 3 OR MORE desktops
// (triangle included, polygon or drum). Only the flat sheet (1-2 desktops)
// keeps the virgin-cube parity: nothing paints, even with the source stored
// as Atlantis. Garbage/null answers false.
function atlantisVolumeOk(faceCount, isSheet) {
  return Number.isFinite(faceCount) && faceCount >= 3 && isSheet !== true;
}

// Breaching (jumping out of the water) is per species: the shark and both
// turtles carry `jump: false` (a shark does not leap, a turtle does not
// leave the water like that), every other species may jump at random.
// Proximity attacks are DISABLED: a dense school crossed the 1.2-body range
// constantly, so every fish spent its time in the attack clip and the aquarium
// read as a brawl. The behaviour code stays (attack: "") for a future opt-in.
// Fish species pool: 9 distinct models. With 9 fish or fewer no species
// repeats; past that the pool wraps. Every model is skinned except the three
// Vinish ones (clownfish, seahorse, reef-fish-vinish: verified no skin).
//
// Licences: all allow redistribution.
//  - Vuena "Cute Pets & Wildlife: Ocean & Sea Life", CC0 1.0 (explicit waiver
//    in the pack LICENSE): clownfish-vuena, sea-turtle-vuena.
//  - tevy / Iñaki Ruiz Salinas, CC0 1.0: reef-fish, reef-shark, manta-ray,
//    sea-turtle.
//  - Vinish.dev, CC BY 4.0: clownfish, seahorse, reef-fish-vinish.
//
// Assets were re-exported to what Qt's RuntimeLoader reads: the tevy files
// carried EXT_meshopt_compression + KHR_texture_basisu (unsupported), so the
// meshopt buffers were decoded, KTX2 textures converted to PNG and the
// quantized animation rotations rewritten as float32; the Vuena LOD1 scene
// node was dropped (Qt paints every scene node) and their albedo downsized to
// 512. Large tevy textures were capped at 256 because the models render at
// ~100-200 px, keeping every file under 600 KB.
//
// axis/roll/pitchOff were measured with isolated renders from +Z and +X: the
// tevy reef-fish needs a 90-degree roll and faces -Z; the tevy sea-turtle
// faces -Z; everything else faces +Z, upright and level. turn_L is unused by
// design (turns stay out of the random swim rotation).
const FISH_POOL = [
  { path: "examples/clownfish.glb", axis: "Zp", size: 0, clips: ["Swim", "Idle"], attack: "", roll: 0, pitchOff: 0 },
  { path: "examples/clownfish-vuena.glb", axis: "Zp", size: 0, clips: ["swim", "swim_fast"], attack: "", roll: 0, pitchOff: 0, skinned: true },
  { path: "examples/reef-fish.glb", axis: "Zp", size: 0, clips: ["swim", "swim_fast"], attack: "", roll: 0, pitchOff: 0, skinned: true },
  { path: "examples/reef-shark.glb", axis: "Zp", size: 2, clips: ["swim", "swim_fast"], attack: "", roll: 0, pitchOff: 0, skinned: true, jump: false },
  { path: "examples/seahorse.glb", axis: "Zp", size: 0, clips: ["Swim"], attack: "", roll: 0, pitchOff: 0 },
  { path: "examples/manta-ray.glb", axis: "Zp", size: 2, clips: ["swim", "glide"], attack: "", roll: 0, pitchOff: 0, skinned: true },
  { path: "examples/sea-turtle.glb", axis: "Zp", size: 2, clips: ["swim", "glide"], attack: "", roll: 0, pitchOff: 0, skinned: true, jump: false },
  { path: "examples/sea-turtle-vuena.glb", axis: "Zp", size: 1, clips: ["swim", "swim_fast"], attack: "", roll: 0, pitchOff: 0, skinned: true, jump: false },
  { path: "examples/reef-fish-vinish.glb", axis: "Zp", size: 0, clips: ["Swim"], attack: "", roll: 0, pitchOff: 0 }
];

// Species for one fish index: DISTINCT while index < pool length (the schema
// cap 40 never reaches it); past the pool, wrap and let the per-fish scale
// variants tell the repeats apart. Garbage index answers the first species.
function fishPoolEntry(index) {
  const n = Number(index);
  const i = Number.isFinite(n) ? Math.max(0, Math.floor(n)) : 0;
  return FISH_POOL[i % FISH_POOL.length];
}
