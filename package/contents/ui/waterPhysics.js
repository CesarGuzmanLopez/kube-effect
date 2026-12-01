.import "layerGeometry.js" as LayerGeometry

/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Pure water physics behind Water.qml: the fill easing and the camera-driven
// slosh (a two-axis spring-damper), no KWin or scene imports so the model is
// testable offscreen. One responsibility per file like waterGeometry.js.
// The surface tilts against the camera's angular velocity with overshoot and
// settles back to horizontal in 1-2 visible oscillations; the tilt is clamped
// to +/-8 deg so the water never leaves the solid. dt is clamped so a stalled
// frame can never make the integrator explode.

const finiteOr = LayerGeometry.finiteOr;

const MAX_TILT_DEG = 8;
const FILL_DURATION = 1.5;
// Underdamped spring: omega = sqrt(90) ~= 9.5 rad/s (~1.5 Hz), zeta ~= 0.32.
const SPRING_STIFFNESS = 90;
const SPRING_DAMPING = 6;
// Semi-implicit Euler is stable for dt < 2/omega ~= 0.21 s; clamp well below.
const MAX_DT = 0.05;
// Tilt target per degree/second of camera rate at full slosh.
const SLOSH_GAIN = 0.02;
// Wave-agitation boost: spikes with camera speed, decays when motion stops.
const AGITATION_DECAY = 3.0;
const AGITATION_GAIN = 0.01;
const AGITATION_MAX = 1.5;
// Short time constant for smooth KCM level changes.
const LEVEL_TAU = 0.15;

function clamp01(value) {
  return Math.min(1, Math.max(0, value));
}

function num(value) {
  const v = finiteOr(value);
  return v === null ? 0 : v;
}

// Integration step clamped to [0, MAX_DT]; garbage answers 0 (no step).
function clampDt(dt) {
  const d = finiteOr(dt);
  return d === null ? 0 : Math.min(MAX_DT, Math.max(0, d));
}

// Tilt clamped to the +/-8 deg contract; garbage answers 0 (horizontal).
function clampTilt(deg) {
  const d = finiteOr(deg);
  return d === null ? 0 : Math.min(MAX_TILT_DEG, Math.max(-MAX_TILT_DEG, d));
}

// Shortest signed difference a - b in (-180, 180] (camera yaw wraps).
function angleDelta(a, b) {
  const x = finiteOr(a);
  const y = finiteOr(b);
  if (x === null || y === null) {
    return 0;
  }
  let d = (x - y) % 360;
  if (d > 180) {
    d -= 360;
  } else if (d <= -180) {
    d += 360;
  }
  return d;
}

// One semi-implicit Euler step of the spring-damper toward target:
// v += (k*(target - x) - c*v)*dt; x += v*dt. Tilt clamped, dt clamped.
function springStep(tilt, vel, target, dt) {
  const x = num(tilt);
  const v = num(vel);
  const tg = clampTilt(target);
  const d = clampDt(dt);
  const acc = SPRING_STIFFNESS * (tg - x) - SPRING_DAMPING * v;
  const nv = v + acc * d;
  return { tilt: clampTilt(x + nv * d), vel: nv };
}

// Tilt target from a camera angular rate (deg/s) scaled by slosh 0..1.
// slosh 0 answers 0: a rigid surface with no tilt and no boost.
function sloshTarget(rate, slosh01) {
  return clampTilt(SLOSH_GAIN * clamp01(num(slosh01)) * num(rate));
}

// OutCubic fill easing on a 0..1 progress: monotonic 0 -> 1.
function fillEase(progress) {
  const p = clamp01(num(progress));
  const inv = 1 - p;
  return 1 - inv * inv * inv;
}

// Advance the fill progress by dt/duration; duration <= 0 means instant (1).
function fillStep(progress, dt, duration) {
  const dur = num(duration);
  if (dur <= 0) {
    return 1;
  }
  return clamp01(clamp01(num(progress)) + clampDt(dt) / dur);
}

// The goal level: target scaled by the fill easing when animated, else the
// target verbatim (instant fill).
function fillLevel(target01, progress, fillOn) {
  const t = clamp01(num(target01));
  return fillOn === true ? t * fillEase(progress) : t;
}

// Exponential approach of current toward goal (smooth KCM level changes).
// tau <= 0 snaps to the goal; otherwise monotonic convergence.
function approach(current, goal, dt, tau) {
  const c = num(current);
  const g = num(goal);
  const t = num(tau);
  if (t <= 0) {
    return g;
  }
  const alpha = 1 - Math.exp(-clampDt(dt) / t);
  return c + (g - c) * alpha;
}

// Wave agitation: decays exponentially, re-driven by the camera speed;
// clamped to [0, AGITATION_MAX]. Speed 0 lets it settle to zero.
function agitationStep(agitation, speed, dt) {
  const d = clampDt(dt);
  const decayed = clamp01(num(agitation) / AGITATION_MAX) * AGITATION_MAX * Math.exp(-AGITATION_DECAY * d);
  const driven = AGITATION_GAIN * Math.abs(num(speed));
  return Math.min(AGITATION_MAX, Math.max(0, Math.max(decayed, driven)));
}

// Falling-jet alpha: a bounded shimmer synced to the fall phase, read by the
// jet material. Stays within [0.4*base, base]; base <= 0 answers 0.
function fallAlpha(phase, base) {
  const b = finiteOr(base);
  if (b === null || b <= 0) {
    return 0;
  }
  const p = finiteOr(phase) === null ? 0 : phase;
  return b * (0.7 + 0.3 * Math.sin(p * 7));
}

// Advance the fall phase monotonically by the clamped dt (a stalled frame
// never jumps the animation).
function advancePhase(phase, dt) {
  return num(phase) + clampDt(dt);
}
