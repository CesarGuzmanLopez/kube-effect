/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Pure wide-angle camera math for Fisheye (Plan B in Qt 6: ShaderEffect has no
// inline GLSL, its fragmentShader is a URL to a precompiled .qsb). The scene
// widens the camera field of view and pulls the camera radius closer by the
// tangent ratio tan(base/2) / tan(wide/2), so the projected framing stays the
// same while perspective at the screen edges becomes wide-angle. All answers
// are finite; garbage base/wide values fall back to 60 degrees.

.import "./constants/camera.js" as CameraMod

function finiteOr(value, fallback) {
  if (value === null || value === undefined || (typeof value === "string" && value.trim() === "")) {
    return fallback;
  }
  const number = Number(value);
  return Number.isFinite(number) ? number : fallback;
}

function safeFov(value, fallback) {
  const fov = finiteOr(value, fallback);
  if (fov <= 1 || fov >= 179) {
    return fallback;
  }
  return fov;
}

// Effective vertical FOV: base when off, at least FISHEYE_FOV_DEG when on
// (capped at 170 deg so the tangent stays finite).
function fisheyeFov(enabled, baseFov) {
  const base = safeFov(baseFov, CameraMod.FISHEYE_BASE_FOV_DEG);
  if (enabled !== true) {
    return base;
  }
  return Math.min(170, Math.max(base, CameraMod.FISHEYE_FOV_DEG));
}

// Radius multiplier that preserves the projected size when the FOV widens:
// 1 when off (or when the wide FOV is not actually wider), else
// tan(base/2) / tan(wide/2) clamped to a finite (0, 1] range.
function fisheyeRadiusScale(enabled, baseFov, wideFov) {
  if (enabled !== true) {
    return 1;
  }
  const base = safeFov(baseFov, CameraMod.FISHEYE_BASE_FOV_DEG);
  const wide = safeFov(wideFov, CameraMod.FISHEYE_FOV_DEG);
  if (wide <= base) {
    return 1;
  }
  const halfBase = base * Math.PI / 360;
  const halfWide = wide * Math.PI / 360;
  const scale = Math.tan(halfBase) / Math.tan(halfWide);
  if (!Number.isFinite(scale) || scale <= 0 || scale > 1) {
    return 1;
  }
  return scale;
}
