/*
    SPDX-FileCopyrightText: 2023 Vlad Zahorodnii <vlad.zahorodnii@kde.org>
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/
// Camera input helpers: sheet azimuth normalization, keyboard steps, pan
// offset and drag inertia. Pure JS; constants are re-exported by camera.js.
.import "../helpers.js" as Helpers

const isFiniteNumber = Helpers.isFiniteNumber;
const finiteOr = Helpers.finiteOr;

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

// Middle-button pan: pure offset update in world px. x/y are the current pan,
// dx/dy the requested screen-pixel drag converted by the caller, radius the
// camera distance and limits the fraction of radius (default 0.5, capped at 1).
// Garbage answers the unchanged clamped pan; non-finite radius falls back to 1.
const DEFAULT_PAN_LIMIT = 0.5;
function panAxis(value, delta, bound) {
  const current = finiteOr(value);
  const step = finiteOr(delta);
  const sum = (current === null ? 0 : current) + (step === null ? 0 : step);
  return Math.min(bound, Math.max(-bound, sum));
}
function panOffset(x, y, dx, dy, radius, limits) {
  const r = finiteOr(radius);
  const baseRadius = r === null ? 1 : Math.max(0, r);
  const rawLimit = finiteOr(limits);
  const fraction = rawLimit === null ? DEFAULT_PAN_LIMIT : Math.min(1, Math.max(0, rawLimit));
  const bound = baseRadius * fraction;
  return {
    x: panAxis(x, dx, bound),
    y: panAxis(y, dy, bound)
  };
}

// Drag inertia: exponential angular-velocity decay (deg/s) after release.
// The step integrates the exact exponential displacement over dt so the
// frame rate does not change the travel distance; velocity is capped and dt
// is clamped so a stalled frame cannot jump the camera.
const INERTIA_DECAY_SECONDS = 0.25;
const INERTIA_MAX_SPEED_DEG = 720;
const INERTIA_STOP_SPEED_DEG = 15;
const INERTIA_DT_MAX = 0.1;

// Clamp a raw sample to the inertia speed cap; garbage -> 0 (no inertia).
function inertiaVelocity(raw) {
  const value = finiteOr(raw);
  if (value === null) {
    return 0;
  }
  return Math.min(INERTIA_MAX_SPEED_DEG, Math.max(-INERTIA_MAX_SPEED_DEG, value));
}

// One frame of inertia: returns { velocity, delta } where delta is the yaw
// displacement in degrees and velocity is the decayed angular speed.
function inertiaStep(velocity, dt) {
  const v = inertiaVelocity(velocity);
  const t = finiteOr(dt);
  if (v === 0 || t === null || t <= 0) {
    return {
      velocity: v,
      delta: 0
    };
  }
  const elapsed = Math.min(INERTIA_DT_MAX, t);
  const decay = Math.exp(-elapsed / INERTIA_DECAY_SECONDS);
  return {
    velocity: v * decay,
    delta: v * INERTIA_DECAY_SECONDS * (1 - decay)
  };
}

// Below the stop threshold the controller snaps to the nearest face.
function inertiaStopped(velocity) {
  return Math.abs(inertiaVelocity(velocity)) < INERTIA_STOP_SPEED_DEG;
}

// Shortest angular difference in degrees, 0..180.
function angularDistance(a, b) {
  let diff = Math.abs(a - b) % 360;
  if (diff > 180) {
    diff = 360 - diff;
  }
  return diff;
}

// Nearest face azimuth to the current yaw, respecting the turn range. Free
// ranges pick the face's equivalent closest to the current angle (continuous
// snap, never a 359 deg spin); limited ranges clamp the result. Garbage
// answers the current angle clamped (or 0).
function nearestFaceAngle(azimuth, faces, min, max) {
  const angle = finiteOr(azimuth);
  const current = angle === null ? 0 : angle;
  let best = clampAzimuthRange(current, min, max);
  let bestDistance = Infinity;
  if (Array.isArray(faces)) {
    for (let i = 0; i < faces.length; ++i) {
      const rawFace = finiteOr(faces[i]);
      if (rawFace === null) {
        continue;
      }
      let candidate = rawFace;
      if (angle !== null) {
        candidate = rawFace + 360 * Math.round((current - rawFace) / 360);
      }
      candidate = clampAzimuthRange(candidate, min, max);
      const distance = angularDistance(candidate, current);
      if (distance < bestDistance) {
        bestDistance = distance;
        best = candidate;
      }
    }
  }
  return best;
}

// Zoom by a multiplicative factor (pinch gestures) clamped to the wheel
// bounds. Garbage keeps the clamped current radius; a non-positive factor is
// rejected too (it would invert or cross clipNear).
function zoomRadius(radius, factor, min, max) {
  const current = finiteOr(radius);
  const scale = finiteOr(factor);
  const base = current === null ? 0 : current;
  if (scale === null || scale <= 0) {
    return clampOptional(base, min, max);
  }
  return clampOptional(base * scale, min, max);
}
