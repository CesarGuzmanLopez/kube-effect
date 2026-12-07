/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: CC0-1.0
*/

// Falling snow of the Christmas snow globe. Pure JS: the state is plain
// numbers and the QML delegates only read it, so the fall, the pile and the
// shake are testable without a scene.
//
// Life of a flake: it falls from `top` with a seeded sway, LANDS on the floor
// and RESTS there for a few seconds (that is the visible accumulation: the
// pool itself is the pile), then respawns at the top. A fast cube spin
// (`disturbance`) relaunches every resting flake with an upward impulse and
// speeds the fall up: shaking the snow globe.

// Pool ceiling at density 100 (each flake is a small unlit sphere).
const MAX_FLAKES = 120;
// Schema default of ChristmasSnow (0..100).
const DEFAULT_DENSITY = 60;
// Below this disturbance the globe is calm; above it the pile is thrown back
// into the air.
const SHAKE_THRESHOLD = 0.4;
// Six-arm crystal sprite (own work, CC0), relative to contents/.
const SPRITE = "backgrounds/snow-flake.png";

function finiteOr(value, def) {
  // null/undefined answer the default: Number(null) is 0, which would turn a
  // missing density into "no snow at all".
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

// One flake in the air, somewhere between top and floor, so the first frames
// already show a flurry instead of an empty globe.
function flakeAt(draw, inradius, top, floor) {
  const p = spot(draw, inradius);
  return {
    x: p.x,
    y: floor + (top - floor) * draw(),
    z: p.z,
    speed: 40 + 60 * draw(),
    phase: draw() * 2 * Math.PI,
    amp: 4 + 10 * draw(),
    // Billboard size in units: a mix of small and larger crystals reads far
    // more natural than one uniform size.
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

// Put a landed flake on the floor for a while (the pile) or send it back up.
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

// One tick. Answers {landed, resting, shaken} so the caller can drive the
// settled cap and know whether the pile was thrown back into the air.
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
        // The shake throws the pile back into the water column: an upward
        // impulse from the floor, then the normal fall resumes.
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
    // Shake wind: the flurry drifts sideways while the cube spins, the
    // sideways motion of a shaken globe.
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
  // Reused result object: step() runs at the clock rate and the caller reads
  // it immediately, so a fresh literal per tick is pure garbage.
  STEP_RESULT.landed = landed;
  STEP_RESULT.resting = resting;
  STEP_RESULT.shaken = shaken;
  return STEP_RESULT;
}

// Reused by step(): the flake result, never handed to a later tick.
const STEP_RESULT = { landed: 0, resting: 0, shaken: 0 };

// Horizontal position with the sway applied; the caller writes it to the node.
function swayX(f) {
  return f.x + Math.sin(f.phase) * f.amp;
}

function swayZ(f) {
  return f.z + Math.cos(f.phase * 0.7) * f.amp * 0.6;
}
