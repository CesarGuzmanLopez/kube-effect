/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: CC0-1.0
*/

// Shared scalar helpers with an explicit default.
// finiteOrDef differs from layerGeometry.finiteOr (which answers null):
// null/undefined and non-finite input answer def here.

function finiteOrDef(value, def) {
  if (value === null || value === undefined) {
    return def;
  }
  const n = Number(value);
  return Number.isFinite(n) ? n : def;
}

// Number(value) when finite, else def. Unlike finiteOrDef, null answers
// Number(null) === 0: callers use def as the garbage sentinel (e.g. NaN).
function num(value, def) {
  const n = Number(value);
  return Number.isFinite(n) ? n : def;
}

function clamp(value, min, max) {
  return Math.min(max, Math.max(min, value));
}
