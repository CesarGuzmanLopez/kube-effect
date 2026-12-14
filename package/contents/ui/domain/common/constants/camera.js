/*
    SPDX-FileCopyrightText: 2023 Vlad Zahorodnii <vlad.zahorodnii@kde.org>
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/
.import "./helpers.js" as Helpers

const isFiniteNumber = Helpers.isFiniteNumber;
const finiteOr = Helpers.finiteOr;

// Shape: Polygon spreads flat faces on the N-gon, Cylinder bends them into
// isometric arcs, Globe curves them over the sphere of radius R (band plus
// spherical caps) and Star folds one panel per point at even counts 6+, an
// inverted V otherwise. Below 3 desktops the sheet/drum choice is Cube's.
const Shape = {
  Polygon: 0,
  Cylinder: 1,
  Globe: 2,
  Star: 3
};

// Star: 3-4 desktops and every odd count fold each panel into an inverted V
// (crease towards the axis, node on the apothem so the outer corners meet);
// even counts from 6 up fold ONE panel over each star point. This caps the
// fold at 20 deg and starGeometry.js lowers it further (N=3 ~9.8 deg,
// N=4 ~16.7 deg).
const STAR_TENT_DEG = 20;

// Star even counts: inner/outer point ratio of the 2N-point outline, in
// percent (lower = sharper points). The outer radius is solved from it so
// every side stays exactly half a face wide; only the point-per-panel branch
// reads it.
const DEFAULT_STAR_POINT_DEPTH = 70;
const STAR_POINT_DEPTH_MIN = 40;
const STAR_POINT_DEPTH_MAX = 95;

// StarPointDepth resolver: unset/garbage answers the factory 70, finite
// values clamp to the schema range and floor to a whole percent.
function starPointDepth(raw) {
  const value = finiteOr(raw);
  if (value === null) {
    return DEFAULT_STAR_POINT_DEPTH;
  }
  return Math.min(STAR_POINT_DEPTH_MAX, Math.max(STAR_POINT_DEPTH_MIN, Math.floor(value)));
}

// CubeFaceDisplacement default: 0 px between faces (glued); positive
// separates them, negative overlaps.
const DEFAULT_CUBE_FACE_DISPLACEMENT = 0;

// Unknown -> Polygon: a bad entry still paints the plain N-gon.
function shape(value) {
  if (value === Shape.Star) {
    return Shape.Star;
  }
  if (value === Shape.Globe) {
    return Shape.Globe;
  }
  return value === Shape.Cylinder ? Shape.Cylinder : Shape.Polygon;
}

// Short overlay form ("shape=poly|cyl|globe|star").
function shapeName(value) {
  if (value === Shape.Star) {
    return "star";
  }
  if (value === Shape.Globe) {
    return "globe";
  }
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

// RotationTransparency: while the cube turns the faces and window layers fade
// to their rotation opacities; off keeps the rest opacity during the turn.
const DEFAULT_ROTATION_TRANSPARENCY = true;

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

// Face opacity at rest or while rotating, applied to the MATERIAL so the
// cylinder mesh inherits it. Floor 0.1 keeps an invisible face clickable.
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

// Idle camera turn (AutoRotate): off by default; the delay counts the
// seconds without drag, wheel or arrow input before the slow orbit starts.
const DEFAULT_AUTO_ROTATE = false;
const DEFAULT_AUTO_ROTATE_DELAY = 5;
// Turns per 10 s: 0.15 = slow drift (5.4 deg/s), 1 = one lap every 10 s.
const DEFAULT_AUTO_ROTATE_SPEED = 0.15;

// AutoRotateSpeed schema clamp (0.01..5 turns per 10 s, default 0.15).
function autoRotateSpeed(raw) {
  const value = finiteOr(raw);
  if (value === null) {
    return DEFAULT_AUTO_ROTATE_SPEED;
  }
  return Math.min(5, Math.max(0.01, value));
}

// AutoRotateDelay schema clamp (0..120 s, default 5); garbage -> default.
function autoRotateDelay(raw) {
  const value = finiteOr(raw);
  if (value === null) {
    return DEFAULT_AUTO_ROTATE_DELAY;
  }
  return Math.min(120, Math.max(0, Math.floor(value)));
}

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
  // Check null BEFORE Number: Number(null) is 0, so coercing first would turn
  // the open range into the degenerate [0, 0].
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

// The turn range the camera obeys, routed by shape: cylinder/globe + mesh
// (any count, three-slot drum included) -> open; everything else -> the
// flat-sheet range. Strict enum ints only.
function azimuthRangeFor(shape, count, hasArcMesh) {
  if ((shape === Shape.Cylinder || shape === Shape.Globe) && hasArcMesh === true) {
    return [null, null];
  }
  return flatAzimuthRange(count);
}

// Keyboard: one hjkl press nudges the camera 5 deg (no face snap, no desktop
// change); one zoom press scales the radius by CAMERA_ZOOM_STEP towards the
// solid (out divides by it).
const CAMERA_KEY_STEP_DEG = 5;
const CAMERA_ZOOM_STEP = 0.85;

// A held key does not wait for the compositor's key rate: the controller ticks
// it CAMERA_KEY_HOLD_HZ times per second (8 * 5 deg = 40 deg/s). The down edge
// applies one immediate CAMERA_KEY_STEP_DEG step first, then the tick continues
// from the press clock, so only the time after the press is integrated.
const CAMERA_KEY_HOLD_HZ = 8;
// Longest frame the hold tick integrates: a stalled frame cannot jump.
const CAMERA_KEY_HOLD_DT_MAX = 0.1;

// Clamp against bounds that may be missing: an unset/garbage side stays open
// (same convention as clampAzimuthRange).
function clampOptional(value, min, max) {
  const lo = finiteOr(min);
  const hi = finiteOr(max);
  let out = value;
  if (lo !== null) {
    out = Math.max(lo, out);
  }
  if (hi !== null) {
    out = Math.min(hi, out);
  }
  return out;
}

// Positive step/factor from the caller, else the key constant; a zero or
// negative value would freeze or invert the key.
function positiveOr(raw, fallback) {
  const value = finiteOr(raw);
  return value === null || value <= 0 ? fallback : value;
}

// Yaw nudge (h/l): the drag formula one step at a time, so the cube moves
// just `step` deg. Limited shape (both bounds set) clamps the sum, an open
// range wraps modulo 360; direction > 0 = right.
function nudgeAzimuth(azimuth, direction, step, min, max) {
  const current = finiteOr(azimuth);
  const dir = finiteOr(direction);
  const size = positiveOr(step, CAMERA_KEY_STEP_DEG);
  const base = current === null ? 0 : current;
  const next = dir === null || dir === 0 ? base : base + (dir > 0 ? size : -size);
  const lo = finiteOr(min);
  const hi = finiteOr(max);
  // A missing/garbage bound reads as "no range" (the drag's != null test).
  if (lo === null || hi === null) {
    return next % 360;
  }
  return Math.min(hi, Math.max(lo, next));
}

// Pitch nudge (j/k): one step of `step` deg inside [min, max], direction > 0
// = up. Garbage elevation starts at the bound it travels from (a bad pose must
// not poison every later press); garbage bounds keep that side open.
function stepElevation(elevation, direction, min, max, step) {
  const current = finiteOr(elevation);
  const dir = finiteOr(direction);
  const size = positiveOr(step, CAMERA_KEY_STEP_DEG);
  let base = current;
  if (base === null) {
    base = dir !== null && dir > 0 ? finiteOr(min) : finiteOr(max);
  }
  if (base === null) {
    return 0;
  }
  const next = dir === null || dir === 0 ? base : base + (dir > 0 ? size : -size);
  return clampOptional(next, min, max);
}

// Zoom key: one press scales the radius by `factor`, direction > 0 = closer
// (multiply), out divides. Bounds are the wheel's, so the animation lands on
// the same radius either way.
function stepZoom(radius, direction, min, max, factor) {
  const current = finiteOr(radius);
  const dir = finiteOr(direction);
  const scale = positiveOr(factor, CAMERA_ZOOM_STEP);
  let base = current;
  if (base === null) {
    // Closer shrinks from the far bound, out grows from the near one.
    base = dir !== null && dir > 0 ? finiteOr(max) : finiteOr(min);
  }
  if (base === null) {
    return 0;
  }
  const next = dir === null || dir === 0 ? base : base * (dir > 0 ? scale : 1 / scale);
  return clampOptional(next, min, max);
}

// Held-key steps for one frame: dt clamps to [0, CAMERA_KEY_HOLD_DT_MAX] so a
// stalled frame cannot jump the camera, and a garbage dt answers 0 (a key that
// never moved) instead of NaN. hz falls back to the factory hold rate.
function holdSteps(dtSeconds, hz) {
  const dt = finiteOr(dtSeconds);
  if (dt === null || dt <= 0) {
    return 0;
  }
  return Math.min(CAMERA_KEY_HOLD_DT_MAX, dt) * positiveOr(hz, CAMERA_KEY_HOLD_HZ);
}
