/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: CC0-1.0
*/

// Falling snow of the Christmas globe (pure JS, testable without a scene).
// A flake falls, rests on the floor a few seconds (the pool IS the pile),
// then respawns at the top; `disturbance` relaunches the pile and speeds up.

// Pool ceiling at density 100.
const MAX_FLAKES = 120;
// Schema default of ChristmasSnow (0..100).
const DEFAULT_DENSITY = 60;
// Above this disturbance the pile is thrown back into the air.
const SHAKE_THRESHOLD = 0.4;
// Six-arm crystal sprite (CC0), path relative to contents/.
const SPRITE = "backgrounds/snow-flake.png";

function finiteOr(value, def) {
  // null/undefined answer the default: Number(null) is 0, which would
  // turn a missing density into "no snow at all".
  if (value === null || value === undefined) {
    return def;
  }
  const n = Number(value);
  return Number.isFinite(n) ? n : def;
}

function clamp(v, lo, hi) {
  return Math.min(hi, Math.max(lo, v));
}

// Flakes for a 0..100 density.
function flakeCount(density) {
  return Math.round(clamp(finiteOr(density, 60), 0, 100) / 100 * MAX_FLAKES);
}

function lcg(seed) {
  let s = (Math.floor(seed) & 0x7fffffff) || 1;
  return function () {
    s = (s * 1103515245 + 12345) & 0x7fffffff;
    return s / 0x80000000;
  };
}

// Seeded spot inside the footprint.
function spot(draw, inradius) {
  const az = draw() * 2 * Math.PI;
  const radius = inradius * 0.92 * Math.sqrt(draw());
  return { x: Math.cos(az) * radius, z: Math.sin(az) * radius };
}

// One flake mid-air between top and floor: the first frames show a flurry.
function flakeAt(draw, inradius, top, floor) {
  const p = spot(draw, inradius);
  return {
    x: p.x,
    y: floor + (top - floor) * draw(),
    z: p.z,
    speed: 40 + 60 * draw(),
    phase: draw() * 2 * Math.PI,
    amp: 4 + 10 * draw(),
    // Billboard size in units: mixed sizes read more natural than uniform.
    size: 16 + 14 * draw(),
    rest: false,
    restLeft: 0
  };
}

function makeState(seed, count, inradius, top, floor) {
  const draw = lcg(seed);
  const list = [];
  for (let i = 0; i < count; ++i) {
    list.push(flakeAt(draw, inradius, top, floor));
  }
  return list;
}

// Respawn a flake at the top with fresh seeded fall parameters.
function relaunch(f, draw, inradius, top, floor) {
  const p = spot(draw, inradius);
  f.x = p.x;
  f.z = p.z;
  f.y = top;
  f.speed = 40 + 60 * draw();
  f.phase = draw() * 2 * Math.PI;
  f.amp = 4 + 10 * draw();
  f.size = 16 + 14 * draw();
  f.rest = false;
  f.restLeft = 0;
}

// One tick. Answers {landed, resting, shaken}: the caller drives the
// settled cap and knows whether the pile was thrown.
function step(state, dt, disturbance, inradius, top, floor, draw) {
  const h = clamp(finiteOr(dt, 0.016), 0.001, 0.2);
  const d = clamp(finiteOr(disturbance, 0), 0, 1);
  const speedK = 1 + 2.6 * d;
  const drawFn = typeof draw === "function" ? draw : lcg(Date.now() & 0x7fffffff);
  const shaken = d > SHAKE_THRESHOLD;
  let landed = 0;
  let resting = 0;
  for (const f of state) {
    if (f.rest) {
      if (shaken) {
        // The shake throws the pile up: an impulse near the floor, then
        // the normal fall resumes.
        relaunch(f, drawFn, inradius, top, floor);
        f.y = floor + (top - floor) * (0.25 + 0.35 * drawFn());
        continue;
      }
      f.restLeft -= h;
      resting += 1;
      if (f.restLeft <= 0) {
        relaunch(f, drawFn, inradius, top, floor);
      }
      continue;
    }
    f.phase += h * (2 + 3 * d);
    f.y -= f.speed * speedK * h;
    // Shake wind: the flurry drifts sideways while the cube spins.
    if (d > 0) {
      f.x += d * 30 * h;
    }
    if (f.y <= floor) {
      f.y = floor + 2;
      f.rest = true;
      f.restLeft = 2 + 4 * drawFn();
      landed += 1;
      resting += 1;
    }
  }
  // Reused result: the caller reads it immediately, per tick.
  STEP_RESULT.landed = landed;
  STEP_RESULT.resting = resting;
  STEP_RESULT.shaken = shaken;
  return STEP_RESULT;
}

// step()'s result object, never handed to a later tick.
const STEP_RESULT = { landed: 0, resting: 0, shaken: 0 };

// Horizontal position with the sway applied; the caller writes it to the node.
function swayX(f) {
  return f.x + Math.sin(f.phase) * f.amp;
}

function swayZ(f) {
  return f.z + Math.cos(f.phase * 0.7) * f.amp * 0.6;
}
