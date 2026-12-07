/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Falling snow of the Christmas snow globe. Pure JS: the state is plain
// numbers and the QML delegates only read it, so the fall (and the shake
// boost) is testable without a scene. A flake falls from `top` to `floor`
// with a seeded horizontal sway; on landing it respawns at the top and the
// caller adds it to the settled snow cap.

// Pool ceiling at density 100 (each flake is a tiny unlit sphere).
const MAX_FLAKES = 80;
// Schema default of ChristmasSnow (0..100).
const DEFAULT_DENSITY = 60;

function finiteOr(value, def) {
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

// One flake at a seeded spot inside the footprint, somewhere between top and
// floor so the first frames already show a flurry instead of an empty globe.
function flakeAt(draw, inradius, top, floor) {
  const az = draw() * 2 * Math.PI;
  const radius = inradius * 0.92 * Math.sqrt(draw());
  return {
    x: Math.cos(az) * radius,
    y: floor + (top - floor) * draw(),
    z: Math.sin(az) * radius,
    speed: 40 + 60 * draw(),
    phase: draw() * 2 * Math.PI,
    amp: 4 + 10 * draw()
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

// One tick: every flake falls, sways and respawns on landing. `disturbance`
// (the fast cube spin) makes the whole flurry faster and wider, the "shake the
// snow globe" effect. Answers how many flakes landed this tick.
function step(state, dt, disturbance, inradius, top, floor, draw) {
  const h = clamp(finiteOr(dt, 0.016), 0.001, 0.2);
  const d = clamp(finiteOr(disturbance, 0), 0, 1);
  const speedK = 1 + 2.6 * d;
  const respawn = typeof draw === "function" ? draw : null;
  let landed = 0;
  for (const f of state) {
    f.phase += h * (2 + 3 * d);
    f.y -= f.speed * speedK * h;
    if (f.y <= floor) {
      landed += 1;
      const drawFn = respawn === null ? lcg(Date.now() & 0x7fffffff) : respawn;
      const next = flakeAt(drawFn, inradius, top, floor);
      f.x = next.x;
      f.z = next.z;
      f.y = top;
      f.speed = next.speed;
      f.phase = next.phase;
      f.amp = next.amp;
    }
  }
  return landed;
}

// Horizontal position with the sway applied; the caller writes it to the node.
function swayX(f) {
  return f.x + Math.sin(f.phase) * f.amp;
}

function swayZ(f) {
  return f.z + Math.cos(f.phase * 0.7) * f.amp * 0.6;
}
