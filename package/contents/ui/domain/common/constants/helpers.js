/*
    SPDX-FileCopyrightText: 2023 Vlad Zahorodnii <vlad.zahorodnii@kde.org>
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: CC0-1.0
*/
.import "../geometry/layerGeometry.js" as LayerGeometry

// Finite coercion lives in layerGeometry.js; these are call-site aliases isFiniteNumber/finiteOr (null on garbage).
const isFiniteNumber = LayerGeometry.isFiniteNumber;
const finiteOr = LayerGeometry.finiteOr;

// Strict enum guard: includes is SameValueZero, so a string "1" never
// passes; unknown/garbage input falls back to the schema default.
function pick(value, known, fallback) {
  return known.includes(value) ? value : fallback;
}

function clamp01(value) {
  return Math.min(1, Math.max(0, value));
}

// A 0..100 entry as a 0..1 fraction; schema default when unset.
function percent01(value, fallback) {
  const percent = finiteOr(value);
  return clamp01((percent === null ? fallback : percent) / 100);
}

// Hex guard for Color entries the KCM may hand as a STRING (hand-edited
// kwinrc): 3/6/8-digit hex, else the fallback; KConfig writes
// "#AARRGGBB", so the 8-digit form drops its alpha pair.
function hexColorOr(rawColor, fallback) {
  if (typeof rawColor !== "string") {
    return fallback;
  }
  const value = rawColor.trim().toLowerCase();
  if (/^#[0-9a-f]{6}$/.test(value)) {
    return value;
  }
  if (/^#[0-9a-f]{8}$/.test(value)) {
    return "#" + value.slice(3);
  }
  if (/^#[0-9a-f]{3}$/.test(value)) {
    const digits = value.slice(1);
    return "#" + digits[0] + digits[0] + digits[1] + digits[1] + digits[2] + digits[2];
  }
  return fallback;
}

// Shared scheme filter: a bare path is kept only when absolute; ".." as a
// whole segment is rejected (a hand-edited-kwinrc guard, NOT a security
// boundary). Documented KDE providers like "image://" keep working.
function localSource(value, schemes) {
  if (value === undefined || value === null) {
    return "";
  }
  const source = String(value);
  if (source.length === 0) {
    return "";
  }
  const scheme = /^([a-zA-Z][a-zA-Z0-9+.-]*):/.exec(source);
  if (scheme !== null && !schemes.includes(scheme[1])) {
    return "";
  }
  // ".." as a whole segment on "/" only: a backslash is a legal character
  // on Linux, not a separator.
  if (/(^|\/)\.\.(\/|$)/.test(source)) {
    return "";
  }
  if (scheme === null && !source.startsWith("/")) {
    return "";
  }
  return source;
}
