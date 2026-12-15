/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// glTF channel sampling: slerp for rotations, STEP/LINEAR in-between.

// Rotation interpolation: unit-quaternion slerp in glTF [x, y, z, w] order,
// shortest arc (a negative dot flips b) and normalized lerp for nearly
// identical keys, where sin(theta) ~ 0.
function slerp(a, b, u, out) {
  let dot = a[0] * b[0] + a[1] * b[1] + a[2] * b[2] + a[3] * b[3];
  const sign = dot < 0 ? -1 : 1;
  dot = Math.abs(dot);
  const target = Array.isArray(out) ? out : [];
  target.length = 4;
  if (dot > 0.9995) {
    for (let k = 0; k < 4; ++k) {
      target[k] = a[k] + (sign * b[k] - a[k]) * u;
    }
    const n = Math.hypot(target[0], target[1], target[2], target[3]);
    for (let k = 0; k < 4; ++k) {
      target[k] = n > 0 ? target[k] / n : a[k];
    }
    return target;
  }
  const th = Math.acos(Math.min(1, dot));
  const s = Math.sin(th);
  const wa = Math.sin((1 - u) * th) / s;
  const wb = Math.sin(u * th) / s;
  for (let k = 0; k < 4; ++k) {
    target[k] = a[k] * wa + sign * b[k] * wb;
  }
  return target;
}

// One value row into the caller's reusable buffer (out), or a fresh copy
// without it; a malformed row answers null (no throw).
function emitRow(row, out) {
  if (!Array.isArray(row)) {
    return null;
  }
  if (!Array.isArray(out)) {
    return row.slice();
  }
  out.length = row.length;
  for (let k = 0; k < row.length; ++k) {
    out[k] = row[k];
  }
  return out;
}

// Value at time t: clamped at both ends, STEP holds the previous key, LINEAR
// lerps (slerp for rotation); garbage answers null. The optional out array
// avoids per-frame allocation; callers never mutate the clip.
function sampleChannel(channel, t, out) {
  if (!channel || !Array.isArray(channel.times) || !Array.isArray(channel.values)) {
    return null;
  }
  const times = channel.times;
  const values = channel.values;
  if (times.length === 0 || values.length === 0 || times.length !== values.length || !Number.isFinite(t)) {
    return null;
  }
  if (t <= times[0]) {
    return emitRow(values[0], out);
  }
  const last = times.length - 1;
  if (t >= times[last]) {
    return emitRow(values[last], out);
  }
  // Binary search for the last key <= t (keys are time-ascending). <= keeps
  // glTF semantics: at a key time the next interval starts, so STEP holds
  // values[i] on [times[i], times[i+1]) and LINEAR lands on u = 0 there.
  let lo = 0;
  let hi = last;
  while (lo < hi) {
    const mid = (lo + hi + 1) >> 1;
    if (times[mid] <= t) {
      lo = mid;
    } else {
      hi = mid - 1;
    }
  }
  const i = Math.min(lo, last - 1);
  if (channel.interp === "STEP") {
    return emitRow(values[i], out);
  }
  const span = times[i + 1] - times[i];
  if (span <= 0 || !Number.isFinite(span)) {
    return emitRow(values[i], out);
  }
  const u = (t - times[i]) / span;
  const a = values[i];
  const b = values[i + 1];
  if (!Array.isArray(a) || !Array.isArray(b)) {
    return null;
  }
  if (channel.path === "rotation") {
    return slerp(a, b, u, out);
  }
  const target = Array.isArray(out) ? out : [];
  target.length = a.length;
  for (let k = 0; k < a.length; ++k) {
    target[k] = a[k] + (b[k] - a[k]) * u;
  }
  return target;
}
