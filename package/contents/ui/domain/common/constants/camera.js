/*
    SPDX-FileCopyrightText: 2023 Vlad Zahorodnii <vlad.zahorodnii@kde.org>
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: CC0-1.0
*/
.import "./helpers.js" as Helpers

const isFiniteNumber = Helpers.isFiniteNumber;
const finiteOr = Helpers.finiteOr;

// Shape: Polygon puts flat faces on the N-gon; Cylinder bends the same
// faces into isometric arcs. Below 3 desktops the sheet/drum choice is Cube's.
const Shape = {
  Polygon: 0,
  Cylinder: 1
};

// CubeFaceDisplacement schema default: 10 px between faces; positive
// separates them, negative overlaps, 0 glues them together.
const DEFAULT_CUBE_FACE_DISPLACEMENT = 10;

// Unknown -> Polygon: a bad entry still paints the plain N-gon.
function shape(value) {
  return value === Shape.Cylinder ? Shape.Cylinder : Shape.Polygon;
}

// Short overlay form ("shape=poly|cyl").
function shapeName(value) {
  if (value === Shape.Cylinder) {
    return "cyl";
  }
  if (value === Shape.Polygon) {
    return "poly";
  }
  return "Unknown";
}

const DEFAULT_FACE_OPACITY = 1;

const DEFAULT_FACE_ROTATION_OPACITY = 0.3;

const MIN_FACE_OPACITY = 0.1;

// Per-screen gate: with the flag on, only the output whose name matches
// the one captured at activation draws; an empty capture (KWin without
// screenAt) falls back to every output, never to none.
function drawOnScreen(cursorScreenOnly, cursorScreenName, sceneScreenName) {
  if (cursorScreenOnly !== true) {
    return true;
  }
  const captured = typeof cursorScreenName === "string" ? cursorScreenName : "";
  return captured === "" || captured === sceneScreenName;
}

// Face opacity at rest / while rotating. Applied to the MATERIAL, so the
// cylinder mesh inherits it. Floor 0.1: a fully invisible face cannot be
// clicked. Result in [0.1, 1].
function faceOpacity(restOpacity, rotationOpacity, rotating) {
  let value = finiteOr(rotating === true ? rotationOpacity : restOpacity);
  if (value === null) {
    value = rotating === true ? DEFAULT_FACE_ROTATION_OPACITY : DEFAULT_FACE_OPACITY;
  }
  return Math.min(1, Math.max(MIN_FACE_OPACITY, value));
}

// rest<->rotation fade duration (FaceFadeMs, 0..1000; default 120 ms).
function faceFadeDuration(value) {
  const ms = finiteOr(value);
  return Math.min(1000, Math.max(0, ms === null ? 120 : ms));
}

const DISTANCE_FACTOR_DEFAULT = 1.75;

const DISTANCE_FACTOR_MIN = 0.5;

const DISTANCE_FACTOR_MAX = 5.0;

// DistanceFactor multiplies safeViewRadius for the distant state:
// unset/garbage -> the schema default, finite values clamp to the KCM range.
function distanceFactor(raw) {
  const value = finiteOr(raw);
  if (value === null) {
    return DISTANCE_FACTOR_DEFAULT;
  }
  return Math.min(DISTANCE_FACTOR_MAX, Math.max(DISTANCE_FACTOR_MIN, value));
}

// Fixed on purpose: no config key exposes the limit.
const SHEET_AZIMUTH_LIMIT_DEG = 80;

// 1 desktop -> +/-80 deg (the mirrored back must never face the camera);
// anything else -> 360 = "no limit" (same unit for every caller).
function sheetAzimuthLimit(count) {
  return count === 1 ? SHEET_AZIMUTH_LIMIT_DEG : 360;
}

// Sheet yaw in (-180, 180]; non-finite input is 0 (front view).
function normalizeSheetAzimuth(azimuth) {
  const angle = Number(azimuth);
  if (!isFiniteNumber(angle)) {
    return 0;
  }
  let norm = angle % 360;
  if (norm > 180) {
    norm -= 360;
  } else if (norm <= -180) {
    norm += 360;
  }
  return norm;
}

// Clamp for paths that SET a target (arrows, states). A null/garbage bound
// returns the angle VERBATIM: normalizing would flip 288 to -72 and the
// slerp could go the long way. The drag path never uses this.
function clampAzimuthRange(azimuth, min, max) {
  const angle = Number(azimuth);
  if (!isFiniteNumber(angle)) {
    return 0;
  }
// Check null BEFORE Number: Number(null) is 0, so coercing first would
// turn the open range into the degenerate [0, 0].
  if (min === null || min === undefined || max === null || max === undefined) {
    return angle;
  }
  const lo = Number(min);
  const hi = Number(max);
  if (!isFiniteNumber(lo) || !isFiniteNumber(hi)) {
    return angle;
  }
  return Math.min(hi, Math.max(lo, normalizeSheetAzimuth(angle)));
}

// Which sheet face looks at the camera: 0 front, 1 back (2 desktops
// only); -1 = no sheet or a non-finite azimuth (callers map to null).
function sheetDesktopAt(azimuth, count) {
  if (count !== 1 && count !== 2) {
    return -1;
  }
  const angle = Number(azimuth);
  if (!isFiniteNumber(angle)) {
    return -1;
  }
  if (count === 1) {
    return 0;
  }
  return Math.abs(normalizeSheetAzimuth(angle)) <= 90 ? 0 : 1;
}

// The flat sheet's clamp as the [min, max] every limited form uses:
// 1 desktop -> [-80, 80]; 2 / >=3 / garbage -> open [null, null].
function flatAzimuthRange(count) {
  const limit = sheetAzimuthLimit(count);
  return limit >= 360 ? [null, null] : [-limit, limit];
}

// The turn range the camera obeys, routed by shape: cylinder + arc mesh
// (any count, three-slot drum included) -> open; everything else -> the
// flat-sheet range. Strict enum ints only.
function azimuthRangeFor(shape, count, hasArcMesh) {
  if (shape === Shape.Cylinder && hasArcMesh === true) {
    return [null, null];
  }
  return flatAzimuthRange(count);
}
