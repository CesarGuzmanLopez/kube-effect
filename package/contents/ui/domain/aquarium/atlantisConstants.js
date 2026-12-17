/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Atlantis resolvers: pure JS, no KWin, no scene.

// Schema defaults: every resolver answers one of these for null, garbage or
// out-of-range values.
const DEFAULT_ATLANTIS_FISH_COUNT = 7;
const DEFAULT_ATLANTIS_FISH_SPEED = 1;
const DEFAULT_ATLANTIS_WATER_LEVEL = 80;
const DEFAULT_ATLANTIS_WATER_OPACITY = 45;
const DEFAULT_ATLANTIS_SEED = 0;
const DEFAULT_ATLANTIS_FISH_SIZE = 9;
// Speed knob ends (piecewise around the default, so the factory value is 1x).
const FISH_SPEED_MIN_MULTIPLIER = 0.25;
const FISH_SPEED_MAX_MULTIPLIER = 2.5;
// Contain-fit box of every fish: height x (height * FISH_BODY_ASPECT), so every
// species lands in one visible-length band and their collision bodies compare.
const FISH_BODY_ASPECT = 2.4;

// Fast-spin disturbance: camera angular speed (deg/s) agitates the tank only
// above SPIN_THRESHOLD_DEG; SPIN_FULL_DEG is a full disturbance (1) and above
// it the value saturates.
const SPIN_THRESHOLD_DEG = 70;
const SPIN_FULL_DEG = 260;

// Scalar components of a quaternion (reuses out when it is an array).
function componentsOf(orientation, out) {
  if (Array.isArray(orientation)) {
    return orientation;
  }
  const target = Array.isArray(out) ? out : [];
  target.length = 4;
  target[0] = orientation.scalar;
  target[1] = orientation.x;
  target[2] = orientation.y;
  target[3] = orientation.z;
  return target;
}

// deg/s between two orientations (quaternion or [scalar, x, y, z] numbers)
// dtMs apart: 2*acos(min(1, |dot|)), from plain number arrays on purpose: a QML
// value-type read aliases the live rotation, so every delta would read 0.
// Non-finite input and intervals under 1 ms answer 0.
function spinSpeedDeg(prev, cur, dtMs, prevOut, curOut) {
  const ms = Number(dtMs);
  if (prev === null || prev === undefined || cur === null || cur === undefined || !Number.isFinite(ms) || ms < 1) {
    return 0;
  }
  const a = componentsOf(prev, prevOut);
  const b = componentsOf(cur, curOut);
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

// Range check shared by every resolver: KConfig hands strings, so non-finite
// and out-of-range values answer the schema default.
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

// Fish size: % of the interior height, used as the contain-fit budget.
function atlantisFishSize(value) {
  return clampNumber(value, 4, 60, DEFAULT_ATLANTIS_FISH_SIZE);
}

// Fish speed: the schema value 0..5 maps piecewise-linearly onto a multiplier
// 0.25..2.5, with the pivot at the default (1x). It scales the whole school;
// each fish keeps its seeded cruise speed as the variety source.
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
  return value !== false;
}

function atlantisWaterOn(value) {
  return value !== false;
}

function atlantisSeabedOn(value) {
  return value !== false;
}

function atlantisBubblesOn(value) {
  return value !== false;
}

// Seed for placement, wander and bubble emission: a new value re-rolls the
// school and the pool.
function atlantisSeed(value) {
  return clampNumber(value, 0, 999999, DEFAULT_ATLANTIS_SEED);
}

// Wave knobs: amplitude % of usable height, speed multiplier, mesh quality
// 0 low / 1 auto / 2 high. Factory amplitude 15 gives a visible swell with
// the factory water level.
const DEFAULT_ATLANTIS_WAVE_AMPLITUDE = 15;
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
// Rate 0 = never. The gap is base x (0.5..1) with base = 60 - 0.4 x rate,
// mean 0.75 x base: 30 draws 24-48 s (mean 36), 100 draws 10-20 s (mean 15).
const DEFAULT_ATLANTIS_BREACH_RATE = 70;

function atlantisBreachOn(value) {
  return value !== false;
}

function atlantisBreachRate(value) {
  return clampNumber(value, 0, 100, DEFAULT_ATLANTIS_BREACH_RATE);
}

// Volume gate: the interior (aquarium or snow globe) paints only where the
// solid closes at the current desktop count; Cube.volumeClosed is the single
// source (the flat sheet and the 1-2 desktop star are open; the drum, the
// globe and a 3+ desktop star close). Anything but true answers false.
function atlantisVolumeOk(volumeClosed) {
  return volumeClosed === true;
}

// Fish species pool: 9 models, wrapped past the pool length. Skinned except the
// three Vinish models; jump: false marks species that never breach; attack: ""
// disables the proximity attack. Paths are relative to contents/: the Vinish
// clownfish doubles as a ModelExample choice (contents/models/), the other
// eight swim in contents/assets/aquarium/ (see assets/README.js).
//
// The shipped .glb files are RuntimeLoader-readable: float32 rotations, PNG
// textures, no meshopt or KTX2, and no stray scene nodes (Qt paints every
// node). Licences and provenance live in REUSE.toml.
const FISH_POOL = [
  { path: "models/clownfish.glb", axis: "Zp", size: 0, clips: ["Swim", "Idle"], attack: "", roll: 0, pitchOff: 0 },
  { path: "assets/aquarium/clownfish-vuena.glb", axis: "Zp", size: 0, clips: ["swim", "swim_fast"], attack: "", roll: 0, pitchOff: 0, skinned: true },
  { path: "assets/aquarium/reef-fish.glb", axis: "Zp", size: 0, clips: ["swim", "swim_fast"], attack: "", roll: 0, pitchOff: 0, skinned: true },
  { path: "assets/aquarium/reef-shark.glb", axis: "Zp", size: 2, clips: ["swim", "swim_fast"], attack: "", roll: 0, pitchOff: 0, skinned: true, jump: false },
  { path: "assets/aquarium/seahorse.glb", axis: "Zp", size: 0, clips: ["Swim"], attack: "", roll: 0, pitchOff: 0 },
  { path: "assets/aquarium/manta-ray.glb", axis: "Zp", size: 2, clips: ["swim", "glide"], attack: "", roll: 0, pitchOff: 0, skinned: true },
  { path: "assets/aquarium/sea-turtle.glb", axis: "Zp", size: 2, clips: ["swim", "glide"], attack: "", roll: 0, pitchOff: 0, skinned: true, jump: false },
  { path: "assets/aquarium/sea-turtle-vuena.glb", axis: "Zp", size: 1, clips: ["swim", "swim_fast"], attack: "", roll: 0, pitchOff: 0, skinned: true, jump: false },
  { path: "assets/aquarium/reef-fish-vinish.glb", axis: "Zp", size: 0, clips: ["Swim"], attack: "", roll: 0, pitchOff: 0 }
];

