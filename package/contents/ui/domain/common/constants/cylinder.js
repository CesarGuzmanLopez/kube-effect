/*
    SPDX-FileCopyrightText: 2023 Vlad Zahorodnii <vlad.zahorodnii@kde.org>
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: CC0-1.0
*/
.import "./camera.js" as CameraMod
.import "./helpers.js" as Helpers

const normalizeSheetAzimuth = CameraMod.normalizeSheetAzimuth;
const isFiniteNumber = Helpers.isFiniteNumber;
const finiteOr = Helpers.finiteOr;

// Fixed segment count per arc (64; the mesh rebuilds only on (W, H, R)).
const CYLINDER_SEGMENTS = 64;

// Circumradius of the closed N-arc drum: R = N*(W + g)/(2 PI) with
// g = max(0, gap): the gap is LINEAR on the surface (isometry), so
// negatives clamp to 0. Unusable inputs -> 0 (the caller pins the camera).
function cylinderRadius(count, faceWidth, gap) {
  const faces = Number(count);
  const width = Number(faceWidth);
  if (!isFiniteNumber(faces) || !isFiniteNumber(width) || faces < 1 || width <= 0) {
    return 0;
  }
  const value = finiteOr(gap);
  const effectiveGap = value === null ? 0 : Math.max(0, value);
  return (faces * (width + effectiveGap)) / (2 * Math.PI);
}

// Numeric-filtered face list.
function finiteFaces(list) {
  if (!Array.isArray(list)) {
    return [];
  }
  const out = [];
  for (const item of list) {
    const face = Number(item);
    if (isFiniteNumber(face)) {
      out.push(face);
    }
  }
  return out;
}

// The face the camera stands on (within the threshold), or null.
function standingFace(faces, norm, threshold) {
  for (const face of faces) {
    if (Math.abs(normalizeSheetAzimuth(norm - face)) < threshold) {
      return face;
    }
  }
  return null;
}

// Nearest face strictly in the requested direction of norm, or null.
function nextFaceInDirection(faces, norm, step) {
  let best = null;
  for (const face of faces) {
    if (step > 0 ? face > norm : face < norm) {
      if (best === null || (step > 0 ? face < best : face > best)) {
        best = face;
      }
    }
  }
  return best;
}

// Carousel wrap over ALL faces: lowest for right, highest for left.
function wrapFace(faces, step) {
  let best = null;
  for (const face of faces) {
    if (best === null || (step > 0 ? face < best : face > best)) {
      best = face;
    }
  }
  return best;
}

// Limited-range answer (the 1-desktop band): skip the standing face, take
// the nearest ahead, else wrap over the whole list. One face answers
// itself: the arrow holds.
function bandedArrowAzimuth(faces, norm, step, threshold, fallback) {
  const ahead = standingFace(faces, norm, threshold);
  const candidates = ahead === null ? faces : faces.filter(f => f !== ahead);
  const best = nextFaceInDirection(candidates, norm, step);
  if (best !== null) {
    return best;
  }
  const wrapped = wrapFace(faces, step);
  return wrapped === null ? fallback : wrapped;
}

// Open-range answer with holes in the grid (the three-slot drum at 1-2
// desktops): walk the REAL faces circularly so no arrow stop lands on an
// empty slot; a single real face returns the current verbatim.
function ringArrowAzimuth(faces, current, centre, step, threshold) {
  let ahead = null;
  let wrap = null;
  for (const face of faces) {
    const offset = normalizeSheetAzimuth(face - centre);
    if (Math.abs(offset) < threshold) {
      continue;
    }
    if (step > 0 ? offset > 0 : offset < 0) {
      if (ahead === null || Math.abs(offset) < Math.abs(ahead)) {
        ahead = offset;
      }
    } else if (wrap === null || Math.abs(offset) > Math.abs(wrap)) {
      wrap = offset;
    }
  }
// Plain Number.isFinite: null sentinels must not pass as 0.
  const offset = Number.isFinite(ahead) ? ahead : wrap;
  if (offset === null) {
    return current;
  }
  const stop = centre + offset;
  return stop + 360 * Math.round((current - stop) / 360);
}

// The azimuth the arrows rotate to: limited -> bandedArrowAzimuth;
// open with holes (faces < 360/tick) -> ringArrowAzimuth; open full grid
// -> tick walk. Broken tick or empty list -> current.
function arrowAzimuth(currentAzimuth, direction, tick, azimuthMin, azimuthMax, faceAzimuths) {
  const current = Number(currentAzimuth);
  if (!isFiniteNumber(current)) {
    return 0;
  }
  const step = Number(direction) < 0 ? -1 : 1;
  const faces = finiteFaces(faceAzimuths);
  const lo = Number(azimuthMin);
  const hi = Number(azimuthMax);
  const limited = azimuthMin !== null && azimuthMin !== undefined && isFiniteNumber(lo) && azimuthMax !== null && azimuthMax !== undefined && isFiniteNumber(hi);
  const t = Number(tick);

  if (limited) {
    if (faces.length === 0) {
      return current;
    }
    const threshold = (isFiniteNumber(t) && t > 0 ? t : 360) * 0.05;
    return bandedArrowAzimuth(faces, normalizeSheetAzimuth(current), step, threshold, current);
  }

  if (!isFiniteNumber(t) || t <= 0) {
    return current;
  }

  const slots = Math.round(360 / t);
  if (slots > 1 && faces.length > 0 && faces.length < slots) {
    return ringArrowAzimuth(faces, current, normalizeSheetAzimuth(current), step, t * 0.05);
  }

  let next = step > 0 ? Math.ceil(current / t) * t : Math.floor(current / t) * t;
  if (Math.abs(next - current) < 0.05 * t) {
    next += step * t;
  }
  return next;
}
