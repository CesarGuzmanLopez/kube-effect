/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Blinking pattern of the Christmas light string. Pure JS: given the bulb
// index, the string length, the clock phase and a mode, it answers whether the
// bulb is lit, so the QML delegate only swaps between two shared materials
// (on/off) and the pattern is testable without a scene.

// ChristmasLightMode: append-last order, mirrored in constants/config.
const MODE_STEADY = 0;
const MODE_BLINK = 1;
const MODE_CHASE = 2;
const MODE_TWINKLE = 3;
const MODE_DEFAULT = MODE_CHASE;

// Seconds per cycle: a slow blink, a chase that runs along the string and a
// twinkle that changes its pattern a few times per second.
const BLINK_PERIOD = 1.6;
const CHASE_STEP = 0.09;
const TWINKLE_RATE = 3;

function clampi(v, lo, hi, def) {
  if (v === undefined || v === null) {
    return def;
  }
  const n = Number(v);
  if (!Number.isFinite(n)) {
    return def;
  }
  return Math.min(hi, Math.max(lo, Math.round(n)));
}

function lightMode(value) {
  return clampi(value, MODE_STEADY, MODE_TWINKLE, MODE_DEFAULT);
}

// Deterministic 0..1 hash of one bulb (twinkle), so no RNG state is shared
// with the rest of the effect.
function bulbNoise(index, phase) {
  const x = Math.sin(index * 12.9898 + Math.floor(phase * TWINKLE_RATE) * 78.233) * 43758.5453;
  return x - Math.floor(x);
}

// Colour slot of one bulb (0..PALETTE_SIZE-1): a seeded mix so the string is
// multicoloured, the classic Christmas garland. The QML side owns the actual
// colours (one lit/dim material pair per slot).
const PALETTE_SIZE = 6;

function bulbPalette(index) {
  const i = Math.floor(Number.isFinite(index) ? index : 0);
  return Math.abs((i * 7 + 3) % PALETTE_SIZE);
}

function bulbLit(index, count, phase, mode) {
  const n = Math.max(1, Math.floor(Number.isFinite(count) ? count : 1));
  const i = Math.max(0, Math.floor(Number.isFinite(index) ? index : 0));
  const t = Number.isFinite(phase) ? phase : 0;
  switch (lightMode(mode)) {
  case MODE_STEADY:
    return true;
  case MODE_BLINK:
    return Math.sin(2 * Math.PI * t / BLINK_PERIOD) > 0;
  case MODE_TWINKLE:
    return bulbNoise(i, t) > 0.45;
  case MODE_CHASE:
  default: {
    // A lit band runs along the string; the rest stays dim.
    const head = Math.floor(t / CHASE_STEP) % n;
    const d = (i - head + n) % n;
    return d === 0 || d === 1 || d === 2;
  }
  }
}
