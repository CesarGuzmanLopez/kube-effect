/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Pure transition math for open/close (no QML imports, all answers finite).
// Transition progress runs 0 = hidden/closed to 1 = fully open/visible.
// Glide moves and scales the solid; Slide slides it in diagonally from the
// left with a slight scale/opacity ease; Zoom scales the whole solid from 0.2
// to 1 with an opacity ease; Fold pitches every face around its own
// horizontal axis and pushes it outwards along its local +Z, so sectors never
// trade azimuths and the no-crossing contract of Star/Polygon is preserved.

.import "./constants/transitions.js" as Transitions

const Transition = Transitions.Transition;

// Largest fold pitch at progress 0 (degrees).
const FOLD_MAX_DEG = 55;
// Outward pull at progress 0 as a fraction of the face height.
const FOLD_OUTSET_RATIO = 0.16;

function finiteOr(value, fallback) {
  if (value === null || value === undefined || (typeof value === "string" && value.trim() === "")) {
    return fallback;
  }
  const number = Number(value);
  return Number.isFinite(number) ? number : fallback;
}

function clamp01(value) {
  return Math.min(1, Math.max(0, value));
}

// Ease-out cubic: fast start, soft landing. Garbage -> 0.
function easeOutCubic(progress) {
  const t = clamp01(finiteOr(progress, 0));
  const inv = 1 - t;
  return 1 - inv * inv * inv;
}

// Glide: returns the world offset, uniform scale and opacity at progress.
// At progress 1 the pose is the identity (0, 0, 1, 1); at 0 it is hidden.
function glidePose(progress, viewWidth, viewHeight) {
  const e = easeOutCubic(progress);
  const height = Math.max(0, finiteOr(viewHeight, 0));
  return {
    x: 0,
    y: -(1 - e) * 0.12 * height,
    scale: 0.86 + 0.14 * e,
    opacity: e
  };
}

// Slide: directional slide-in from the left edge with a subtle diagonal
// drift, scale-up and eased opacity. At progress 1 the pose is the identity
// (0, 0, 1, 1); at 0 the solid is off-screen and fully transparent. Garbage
// viewport/progress stays finite (bad progress behaves like 0).
function slidePose(progress, viewWidth, viewHeight) {
  const e = easeOutCubic(progress);
  const amount = 1 - e;
  const width = Math.max(0, finiteOr(viewWidth, 0));
  const height = Math.max(0, finiteOr(viewHeight, 0));
  return {
    x: -amount * width,
    y: amount * 0.08 * height,
    scale: 0.94 + 0.06 * e,
    opacity: e
  };
}

// Zoom: uniform scale from 0.2 to 1 plus an eased opacity. At progress 1 the
// pose is the identity (1, 1); at 0 it is hidden. Garbage falls back to 0.
function zoomPose(progress) {
  const e = easeOutCubic(progress);
  return {
    scale: 0.2 + 0.8 * e,
    opacity: e
  };
}

// Fold extra pose of one face: additive local X pitch (degrees) and outward
// offset along the face local +Z (px). At progress 1 both are exactly 0, so
// the resting solid is untouched. The index/count arguments keep the signature
// reusable and let the caller resolve a per-face phase if needed later; the
// fold itself is symmetric and never changes yaw.
function foldFacePose(index, count, progress, faceHeight) {
  const e = easeOutCubic(progress);
  const amount = 1 - e;
  const height = Math.max(0, finiteOr(faceHeight, 0));
  const safeIndex = Math.floor(finiteOr(index, 0));
  const safeCount = Math.max(0, Math.floor(finiteOr(count, 0)));
  // A small even/odd sign flip makes the fan read as a fold instead of a
  // rigid keel; it is 0 at progress 1 and never changes the face azimuth.
  const sign = safeCount > 1 && safeIndex % 2 === 1 ? -1 : 1;
  return {
    pitchDeg: sign * amount * FOLD_MAX_DEG,
    offsetZ: amount * height * FOLD_OUTSET_RATIO,
    yawDeg: 0
  };
}

// Guard used by the QML side: valid index bounds and a finite face height.
function foldAvailable(index, count) {
  const i = finiteOr(index, -1);
  const n = finiteOr(count, 0);
  return i >= 0 && n > 0 && i < n && Number.isFinite(i) && Number.isFinite(n);
}

// Whole-solid opacity multiplier for the transition. Glide, Slide and Zoom
// fade the complete solid (faces, caps, floor, mirror and interior together);
// Fold and Burn animate the faces themselves, and None stays opaque.
function transitionOpacityFor(transitionMode, transitionProgress) {
  const mode = Transitions.transition(transitionMode);
  if (mode !== Transition.Glide && mode !== Transition.Slide && mode !== Transition.Zoom) {
    return 1;
  }
  return easeOutCubic(transitionProgress);
}

// Non-face props (caps, floor, mirror, interior) are hidden while Fold/Burn
// run and while Unfold/Expo is active, so nothing floats around the moving
// faces. At progress 1 the Fold/Burn solid is whole again.
function propsHidden(transitionMode, transitionProgress, unfoldProgress, expoProgress, expoActive) {
  const mode = Transitions.transition(transitionMode);
  const progress = clamp01(finiteOr(transitionProgress, 1));
  const transitionHides = (mode === Transition.Fold || mode === Transition.Burn) && progress < 0.999;
  const unfoldHides = finiteOr(unfoldProgress, 0) > 0.001;
  const expoHides = expoActive === true || finiteOr(expoProgress, 0) > 0.001;
  return transitionHides || unfoldHides || expoHides;
}

// Window layers ride each face node, so Fold keeps them; Burn dissolves only
// the face texture and Unfold/Expo flattens the grid, so the layers step out
// there (Expo already did).
function layersHidden(transitionMode, transitionProgress, unfoldProgress, expoProgress, expoActive) {
  const mode = Transitions.transition(transitionMode);
  const progress = clamp01(finiteOr(transitionProgress, 1));
  const burnHides = mode === Transition.Burn && progress < 0.999;
  const unfoldHides = finiteOr(unfoldProgress, 0) > 0.001;
  const expoHides = expoActive === true || finiteOr(expoProgress, 0) > 0.001;
  return burnHides || unfoldHides || expoHides;
}

// Unfold/Expo flatten every face to #Rectangle in the grid layout, including
// Cylinder/Globe/Star whose curved meshes would stay bent on the wall.
function gridFlat(unfoldProgress, expoProgress, expoActive) {
  return finiteOr(unfoldProgress, 0) > 0.001 || expoActive === true || finiteOr(expoProgress, 0) > 0.001;
}
