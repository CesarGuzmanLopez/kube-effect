/*
    SPDX-FileCopyrightText: 2023 Vlad Zahorodnii <vlad.zahorodnii@kde.org>
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/
.import "./helpers.js" as Helpers
.import "./camera/cameraKeys.js" as KeysMod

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
function drawOnScreen(cursorScreenOnly, cursorScreenName, sceneScreenName, multiScreen) {
  if (multiScreen === true || cursorScreenOnly !== true) {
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
// DesktopLabels (Bool, factory true): show each desktop's name on its face.
const DEFAULT_DESKTOP_LABELS = true;
// DesktopLabelPosition (append-last enum): where the label sits on its face.
const DesktopLabelPosition = {
  Top: 0,
  Center: 1,
  Bottom: 2
};
const DEFAULT_DESKTOP_LABEL_POSITION = DesktopLabelPosition.Top;
// Unknown/garbage -> Top (schema default); only real integers pass.
function desktopLabelPosition(value) {
  if (Number.isInteger(value) && value >= DesktopLabelPosition.Top && value <= DesktopLabelPosition.Bottom) {
    return value;
  }
  return DEFAULT_DESKTOP_LABEL_POSITION;
}
// DesktopLabelSize: percentage of the default label/font size (50..300,
// factory 100 = unchanged); garbage keeps the factory value.
const DESKTOP_LABEL_SIZE_MIN = 50;
const DESKTOP_LABEL_SIZE_MAX = 300;
const DEFAULT_DESKTOP_LABEL_SIZE = 100;
function desktopLabelSize(raw) {
  const value = finiteOr(raw);
  if (value === null) {
    return DEFAULT_DESKTOP_LABEL_SIZE;
  }
  return Math.min(DESKTOP_LABEL_SIZE_MAX, Math.max(DESKTOP_LABEL_SIZE_MIN, Math.floor(value)));
}
// DesktopLabelOpacity: label opacity percentage (0..100, factory 100);
// garbage keeps the factory value.
const DESKTOP_LABEL_OPACITY_MIN = 0;
const DESKTOP_LABEL_OPACITY_MAX = 100;
const DEFAULT_DESKTOP_LABEL_OPACITY = 100;
function desktopLabelOpacity(raw) {
  const value = finiteOr(raw);
  if (value === null) {
    return DEFAULT_DESKTOP_LABEL_OPACITY;
  }
  return Math.min(DESKTOP_LABEL_OPACITY_MAX, Math.max(DESKTOP_LABEL_OPACITY_MIN, Math.floor(value)));
}
// UnfoldOnOpen (Bool, factory false): open by unfolding the faces into a wall.
const DEFAULT_UNFOLD_ON_OPEN = false;
// Fisheye (Bool, factory false): wide-angle lens effect. Qt 6 ShaderEffect
// cannot inline GLSL (fragmentShader is a QUrl to a precompiled .qsb), so the
// scene uses the documented Plan B: widen the camera FOV and scale the pose
// radius by the tangent ratio to keep the framing (domain/common/fisheye.js).
const DEFAULT_FISHEYE = false;
const FISHEYE_BASE_FOV_DEG = 60;
const FISHEYE_FOV_DEG = 78;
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

// Sheet azimuth normalization and clamping live in camera/cameraKeys.js
// (shared with the key handlers); re-exported under the same names.
function normalizeSheetAzimuth(azimuth) { return KeysMod.normalizeSheetAzimuth(azimuth); }
function clampAzimuthRange(azimuth, min, max) { return KeysMod.clampAzimuthRange(azimuth, min, max); }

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

// ---- keyboard, pan and inertia (camera/cameraKeys.js) ------------------
const CAMERA_KEY_STEP_DEG = KeysMod.CAMERA_KEY_STEP_DEG;
const CAMERA_ZOOM_STEP = KeysMod.CAMERA_ZOOM_STEP;
const CAMERA_KEY_HOLD_HZ = KeysMod.CAMERA_KEY_HOLD_HZ;
const CAMERA_KEY_HOLD_DT_MAX = KeysMod.CAMERA_KEY_HOLD_DT_MAX;
function clampOptional(value, min, max) { return KeysMod.clampOptional(value, min, max); }
function positiveOr(raw, fallback) { return KeysMod.positiveOr(raw, fallback); }
function nudgeAzimuth(azimuth, direction, step, min, max) { return KeysMod.nudgeAzimuth(azimuth, direction, step, min, max); }
function stepElevation(elevation, direction, min, max, step) { return KeysMod.stepElevation(elevation, direction, min, max, step); }
function stepZoom(radius, direction, min, max, factor) { return KeysMod.stepZoom(radius, direction, min, max, factor); }
function holdSteps(dtSeconds, hz) { return KeysMod.holdSteps(dtSeconds, hz); }
const DEFAULT_PAN_LIMIT = KeysMod.DEFAULT_PAN_LIMIT;
function panAxis(value, delta, bound) { return KeysMod.panAxis(value, delta, bound); }
function panOffset(x, y, dx, dy, radius, limits) { return KeysMod.panOffset(x, y, dx, dy, radius, limits); }
const INERTIA_DECAY_SECONDS = KeysMod.INERTIA_DECAY_SECONDS;
const INERTIA_MAX_SPEED_DEG = KeysMod.INERTIA_MAX_SPEED_DEG;
const INERTIA_STOP_SPEED_DEG = KeysMod.INERTIA_STOP_SPEED_DEG;
const INERTIA_DT_MAX = KeysMod.INERTIA_DT_MAX;
function inertiaVelocity(raw) { return KeysMod.inertiaVelocity(raw); }
function inertiaStep(velocity, dt) { return KeysMod.inertiaStep(velocity, dt); }
function inertiaStopped(velocity) { return KeysMod.inertiaStopped(velocity); }
function angularDistance(a, b) { return KeysMod.angularDistance(a, b); }
function nearestFaceAngle(azimuth, faces, min, max) { return KeysMod.nearestFaceAngle(azimuth, faces, min, max); }
function zoomRadius(radius, factor, min, max) { return KeysMod.zoomRadius(radius, factor, min, max); }
