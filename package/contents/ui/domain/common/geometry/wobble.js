/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Window wobble constants and pure reference offset (no QML imports). The
// vertex shader wobble.vert mirrors wobbleOffset() with the same constants;
// the amplitude is in local Z, which is world px for flat quads (scale z = 1)
// and for bent patches (meshes already built in px).

const WOBBLE_AMPLITUDE_PX = 4;
const WOBBLE_FREQ_U = 1;
const WOBBLE_FREQ_V = 1.75;
const WOBBLE_SPEED = 5;

function finiteOr(value, fallback) {
  if (value === null || value === undefined || (typeof value === "string" && value.trim() === "")) {
    return fallback;
  }
  const number = Number(value);
  return Number.isFinite(number) ? number : fallback;
}

// Signed local-Z offset in px for texture coordinate (u, v) at time seconds.
function wobbleOffset(u, v, time, amplitude) {
  const x = finiteOr(u, 0);
  const y = finiteOr(v, 0);
  const t = finiteOr(time, 0);
  const amp = Math.max(0, finiteOr(amplitude, WOBBLE_AMPLITUDE_PX));
  if (amp <= 0) {
    return 0;
  }
  const phase = (x * WOBBLE_FREQ_U + y * WOBBLE_FREQ_V) * Math.PI * 2 + t * WOBBLE_SPEED;
  return amp * Math.sin(phase);
}

// Peak offset for a time window (LOD/amplitude sanity; finite and bounded).
function wobblePeak(amplitude) {
  return Math.max(0, finiteOr(amplitude, WOBBLE_AMPLITUDE_PX));
}
