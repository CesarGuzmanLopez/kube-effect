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

// Globe default column count; Cube.qml shares it out over the lunes
// (segmentsU = clamp(2*floor(GLOBE_SEGMENTS_U / 2 / N), 8, 64)).
const GLOBE_SEGMENTS_U = 64;

// GlobeCapShare: percentage of the SPHERE'S AREA the two polar caps take
// together. The schema range and the factory value; the cap half-angle is
// acos(1 - share/100), so 0 closes the band at the poles and 90 leaves an
// 11 deg band. This key is the only knob of the reserved zone.
const DEFAULT_GLOBE_CAP_SHARE = 35;
const GLOBE_CAP_SHARE_MIN = 0;
const GLOBE_CAP_SHARE_MAX = 90;

// GlobeCapShare resolver: Int 0..90, garbage answers the factory share.
function globeCapSharePercent(raw) {
  const value = finiteOr(raw);
  if (value === null) {
    return DEFAULT_GLOBE_CAP_SHARE;
  }
  return Math.min(GLOBE_CAP_SHARE_MAX, Math.max(GLOBE_CAP_SHARE_MIN, Math.round(value)));
}

// Sphere of N lunes: the equatorial arc of one lune measures W + g, so
// R = N(W + g)/2pi and the N lunes close the ball. Unlike the drum the
// desktop count is NOT floored at 3: one desktop wraps the whole sphere
// (W/R = 2pi), two split it into hemispheres.
function globeRadius(count, faceWidth, gap) {
  const faces = Number(count);
  const width = Number(faceWidth);
  if (!isFiniteNumber(faces) || !isFiniteNumber(width) || faces < 1 || width <= 0) {
    return 0;
  }
  const value = finiteOr(gap);
  const effectiveGap = value === null ? 0 : Math.max(0, value);
  return (faces * (width + effectiveGap)) / (2 * Math.PI);
}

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

// Open-range answer on a full grid: the next REAL face in the requested
// direction. The caller's list carries every real face azimuth, so snapping
// to it never drifts off the layout. A face
// within the threshold counts as "already there" and is skipped. Null when no
// face lies ahead (the caller keeps the current azimuth).
function faceAheadAzimuth(faces, current, step, threshold) {
  let best = null;
  for (const face of faces) {
    const offset = normalizeSheetAzimuth(face - current);
    if (step > 0 ? offset <= threshold : offset >= -threshold) {
      continue;
    }
    if (best === null || Math.abs(offset) < Math.abs(best)) {
      best = offset;
    }
  }
  if (best === null) {
    return null;
  }
  const stop = current + best;
  // Keep the continuous angle so the slerp never takes the long way.
  return stop + 360 * Math.round((current - stop) / 360);
}

// The azimuth the arrows rotate to: limited -> bandedArrowAzimuth; open with
// holes (faces < 360/tick) -> ringArrowAzimuth; open full grid -> the real
// face list. Broken tick or empty list -> the raw tick walk from 0.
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
  if (faces.length > 0) {
    if (slots > 1 && faces.length < slots) {
      return ringArrowAzimuth(faces, current, normalizeSheetAzimuth(current), step, t * 0.05);
    }
    // Every slot holds a real face: snap to the azimuth the scene places the
    // panel at, never to a 0-based multiple of the tick.
    const faceStop = faceAheadAzimuth(faces, current, step, t * 0.05);
    return faceStop === null ? current : faceStop;
  }

  let next = step > 0 ? Math.ceil(current / t) * t : Math.floor(current / t) * t;
  if (Math.abs(next - current) < 0.05 * t) {
    next += step * t;
  }
  return next;
}
