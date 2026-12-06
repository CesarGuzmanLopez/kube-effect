/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Atlantis resolvers (Fuente = Atlantis: cardumen + pecera).
// Pure JS, no KWin, no scene. Imported as a separate namespace so
// constants.js stays under 1000 lines.

// Clamped like schema ranges; garbage/null answers the schema default.
const DEFAULT_ATLANTIS_FISH_COUNT = 10;
const DEFAULT_ATLANTIS_FISH_SPEED = 1.0;
const DEFAULT_ATLANTIS_WATER_LEVEL = 80;
const DEFAULT_ATLANTIS_WATER_OPACITY = 45;
const DEFAULT_ATLANTIS_SEED = 0;
const DEFAULT_ATLANTIS_FISH_SIZE = 14;

function clampInt(value, min, max, def) {
  if (value === undefined || value === null) {
    return def;
  }
  const n = Number(value);
  if (!Number.isFinite(n) || n < min || n > max) {
    return def;
  }
  return n;
}

function clampDouble(value, min, max, def) {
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
  return clampInt(value, 1, 40, DEFAULT_ATLANTIS_FISH_COUNT);
}

// Fish size: % of the interior height used as the contain-fit budget.
// Small default keeps the school elegant inside the cube.
function atlantisFishSize(value) {
  return clampInt(value, 4, 60, DEFAULT_ATLANTIS_FISH_SIZE);
}

function atlantisFishSpeed(value) {
  return clampDouble(value, 0.0, 5.0, DEFAULT_ATLANTIS_FISH_SPEED);
}

function atlantisWaterLevel(value) {
  return clampInt(value, 0, 100, DEFAULT_ATLANTIS_WATER_LEVEL);
}

function atlantisWaterOpacity(value) {
  return clampInt(value, 0, 100, DEFAULT_ATLANTIS_WATER_OPACITY);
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
  return clampInt(value, 0, 999999, DEFAULT_ATLANTIS_SEED);
}

// Wave knobs (KCM, append-last): height % of usable height, speed x,
// Gerstner sharpness Q (0 = pure sines), mesh quality 0 low / 1 auto / 2 high.
const DEFAULT_ATLANTIS_WAVE_AMPLITUDE = 0;
const DEFAULT_ATLANTIS_WAVE_SPEED = 0.65;
const DEFAULT_ATLANTIS_WATER_QUALITY = 1;

function atlantisWaveAmplitude(value) {
  return clampInt(value, 0, 30, DEFAULT_ATLANTIS_WAVE_AMPLITUDE);
}

function atlantisWaveSpeed(value) {
  return clampDouble(value, 0.0, 2.0, DEFAULT_ATLANTIS_WAVE_SPEED);
}

function atlantisWaterQuality(value) {
  return clampInt(value, 0, 2, DEFAULT_ATLANTIS_WATER_QUALITY);
}

// Breaching: seeded parabolic jumps out of the water (one fish at a time).
// Rate 0 = never, 30 ~ one event / 48 s, 100 ~ one / 20 s.
const DEFAULT_ATLANTIS_BREACH_RATE = 30;

function atlantisBreachOn(value) {
  return value === true;
}

function atlantisBreachRate(value) {
  return clampInt(value, 0, 100, DEFAULT_ATLANTIS_BREACH_RATE);
}

// Volume gate: the aquarium fills any closed solid with 3 OR MORE desktops
// (triangle included, polygon or drum). Only the flat sheet (1-2 desktops)
// keeps the virgin-cube parity: nothing paints, even with the source stored
// as Atlantis. Garbage/null answers false.
function atlantisVolumeOk(faceCount, isSheet) {
  return Number.isFinite(faceCount) && faceCount >= 3 && isSheet !== true;
}

// Fish species pool: 30 distinct species (> the 24-fish schema cap), so a
// full school never repeats a species. The 24 Quaternius low-poly fish are
// CC0 (pack "Lowpoly Animated Fish", https://quaternius.itch.io/lowpoly-animated-fish
// dataset https://huggingface.co/datasets/codepawl/quaternius-glb); their swim
// clip is "Swimming_Normal". The six curated aquatic .glb (Vinish.dev CC BY 4.0
// and the Khronos-style samples) swim with "Swim". Order interleaves old/new
// so small schools already read diverse.
const FISH_POOL = [
  { path: "examples/clownfish.glb", axis: "Zp", size: 0, clip: "Swim", roll: 0, pitchOff: 0 },
  { path: "examples/blue-tang.glb", axis: "Zp", size: 1, clip: "Swimming_Normal", roll: 0, pitchOff: 0 },
  { path: "examples/koi.glb", axis: "Zp", size: 1, clip: "Swimming_Normal", roll: 0, pitchOff: 0 },
  { path: "examples/reef-fish.glb", axis: "Zp", size: 0, clip: "Swim", roll: 0, pitchOff: 0 },
  { path: "examples/yellow-tang.glb", axis: "Zp", size: 1, clip: "Swimming_Normal", roll: 0, pitchOff: 0 },
  { path: "examples/betta.glb", axis: "Zp", size: 0, clip: "Swimming_Normal", roll: 0, pitchOff: 0 },
  { path: "examples/seahorse.glb", axis: "Zp", size: 0, clip: "Swim", roll: 0, pitchOff: 0 },
  { path: "examples/lionfish.glb", axis: "Zp", size: 1, clip: "Swimming_Normal", roll: 0, pitchOff: 0 }, // spikyFins: long fin rays are model anatomy (poseRatio 1.00, channel map clean), not a broken pose
  { path: "examples/puffer.glb", axis: "Zp", size: 1, clip: "Swimming_Normal", roll: 0, pitchOff: 0 }, // spikyFins: spine nodes are model anatomy (poseRatio 1.00), not a broken pose
  { path: "examples/swordfish.glb", axis: "Zp", size: 2, clip: "Swimming_Normal", roll: 0, pitchOff: 0 }
];

// Species for one fish index: DISTINCT while index < pool length (the schema
// cap 24 never reaches it); past the pool, wrap and let the per-fish scale
// variants tell the repeats apart. Garbage index answers the first species.
function fishPoolEntry(index) {
  const n = Number(index);
  const i = Number.isFinite(n) ? Math.max(0, Math.floor(n)) : 0;
  return FISH_POOL[i % FISH_POOL.length];
}
