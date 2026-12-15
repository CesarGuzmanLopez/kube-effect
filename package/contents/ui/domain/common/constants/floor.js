/*
    SPDX-FileCopyrightText: 2023 Vlad Zahorodnii <vlad.zahorodnii@kde.org>
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/
.import "./helpers.js" as Helpers

const finiteOr = Helpers.finiteOr;
const percent01 = Helpers.percent01;
const hexColorOr = Helpers.hexColorOr;

// Floor ships ON (Bool, default true).
const DEFAULT_FLOOR = true;

const FLOOR_DISTANCE_DEFAULT = 120;

const FLOOR_SIZE_DEFAULT = 150;

const FLOOR_IOR_DEFAULT = 1.5;

const FLOOR_OPACITY_DEFAULT = 0;

const FLOOR_COLOR_DEFAULT = "#101418";

// FloorDistance px: the gap from the bottom cap plane (-H/2) to the ground.
function floorDistance(raw) {
  const value = finiteOr(raw);
  if (value === null) {
    return FLOOR_DISTANCE_DEFAULT;
  }
  return Math.min(500, Math.max(0, value));
}

// FloorSize as a percent of the face width (the plane's side).
function floorSizePercent(raw) {
  const value = finiteOr(raw);
  if (value === null) {
    return FLOOR_SIZE_DEFAULT;
  }
  return Math.min(600, Math.max(100, value));
}

// Index of refraction (1.0 air .. 3.0; no real material exceeds it).
function floorIor(raw) {
  const value = finiteOr(raw);
  if (value === null) {
    return FLOOR_IOR_DEFAULT;
  }
  return Math.min(3.0, Math.max(1.0, value));
}

// FloorOpacity is Int 0..100; the material wants 0..1 (0 = a pure window
// onto the mirror below, 100 = solid mat). Factory 0: pure mirror, no mat.
function floorOpacity(raw) {
  return percent01(raw, FLOOR_OPACITY_DEFAULT);
}

// Mirror strength from the index of refraction, linear: ior 1 (air) -> 0,
// 3 (diamond) -> 1 (full mirror).
function floorStrength(ior) {
  const value = finiteOr(ior);
  if (value === null) {
    return 0;
  }
  return Math.min(1, Math.max(0, (value - 1) / 2));
}

function floorColor(rawColor) {
  return hexColorOr(rawColor, FLOOR_COLOR_DEFAULT);
}

// ReflectHull (Bool, factory off): a fake exterior environment reflection
// (no render-to-texture) driven by the scene's HDRI light probe. Off keeps
// the current NoLighting materials and props untouched.
const DEFAULT_REFLECT_HULL = false;

// Metalness/roughness derived from FloorIOR (already clamped 1..3): a mirror
// gets a stronger, glossier environment reflection; clamp to safe ranges so
// the fake probe sheen never turns into a chrome ball or a blurry smear.
function reflectHullMetalness(rawIor) {
  const strength = floorStrength(rawIor);
  return Math.min(0.85, Math.max(0, strength * 0.9));
}

function reflectHullRoughness(rawIor) {
  const strength = floorStrength(rawIor);
  return Math.min(0.45, Math.max(0.08, 0.45 - 0.35 * strength));
}

// Floor master switch: only an explicit false drops it (unset stays on).
function floorEnabled(raw) {
  return raw !== false;
}

// Reflection selectors: only an explicit false drops that part, so a
// hand-edited kwinrc never disables the reflection.
function floorReflectWindows(raw) {
  return raw !== false;
}

function floorReflectInterior(raw) {
  return raw !== false;
}
