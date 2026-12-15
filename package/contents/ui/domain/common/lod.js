/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Pure LOD policy for the scene (no QML imports, all answers finite).
// Each knob has a rollback flag: flip it to false to disable that LOD step
// without touching callers. LOD only changes resolution, counts and
// visibility; it never touches alpha modes, alphaCutoff, OIT or the Star
// anti-sorting contract (opaque faces while turning).

// Rollback switches (true = LOD active): flip any flag to false to disable
// that LOD step without touching callers. They only change resolution, counts
// and visibility; never alpha modes, cutoffs or ordering.
const LOD_GRAB = true; // face grab resolution step (grabScaleFor)
const LOD_WATER = true; // Atlantis water quality auto-drop (waterQualityFor)
const LOD_SNOW = true; // snow pool size by screen area / LowQuality (snowCountFor)
const LOD_LAYERS = true; // window-layer face budget + distance cut (layerFacesFor)
const LOD_LABELS = true; // desktop label visibility/fade (labelVisibleFor/labelAlphaFor)
// Window wobble LOD: flip to false to keep wobble on at every distance/quality
// (the KCM WindowWobble switch still gates it).
const LOD_WOBBLE = true;

function finiteOr(value, fallback) {
  if (value === null || value === undefined || (typeof value === "string" && value.trim() === "")) {
    return fallback;
  }
  const number = Number(value);
  return Number.isFinite(number) ? number : fallback;
}

function clamp(value, minimum, maximum) {
  return Math.min(maximum, Math.max(minimum, value));
}

// Extra LOD step 0..2 from state and distance: 0 keeps the base look; moving,
// LowQuality and very far ratios each add one step (capped at 2). The base
// grab scale already comes from the distance ratio in layerGeometry.js, so a
// resting default view stays at step 0 (identical output).
function lodLevelFor(viewRatio, moving, lowQuality) {
  const ratio = Math.max(0, finiteOr(viewRatio, 1));
  let level = ratio > 6 ? 1 : 0;
  if (moving === true) {
    level = Math.min(2, level + 1);
  }
  if (lowQuality === true) {
    level = Math.min(2, level + 1);
  }
  return level;
}

// Grab scale after the extra LOD step: finite 0.125..1 (existing base scales
// go down to 0.25; the floor keeps the texture readable).
function grabScaleFor(baseScale, level) {
  const base = clamp(finiteOr(baseScale, 1), 0, 1);
  if (!LOD_GRAB) {
    return base;
  }
  const step = Math.round(clamp(finiteOr(level, 0), 0, 2));
  let factor = 1;
  if (step === 1) {
    factor = 0.8;
  } else if (step >= 2) {
    factor = 0.5;
  }
  return clamp(base * factor, 0.125, 1);
}

// Overlay snow flake count: requested 0..400, scaled by screen area relative
// to 1920x1080 (clamped 0.35..1) and halved on LowQuality; 0 stays 0.
function snowCountFor(requested, width, height, lowQuality) {
  const raw = Math.round(finiteOr(requested, 120));
  if (raw <= 0) {
    return 0;
  }
  const wanted = clamp(raw, 0, 400);
  if (!LOD_SNOW) {
    return wanted;
  }
  const w = Math.max(0, finiteOr(width, 0));
  const h = Math.max(0, finiteOr(height, 0));
  const area = w > 0 && h > 0 ? w * h : 1920 * 1080;
  const areaScale = clamp(Math.sqrt(area / (1920 * 1080)), 0.35, 1);
  const qualityScale = lowQuality === true ? 0.5 : 1;
  return Math.max(1, Math.min(400, Math.round(wanted * areaScale * qualityScale)));
}

// Labels: hidden only far away or on LowQuality at a far ratio; default
// resting distance keeps them visible.
function labelVisibleFor(showLabels, viewRatio, lowQuality) {
  if (showLabels !== true) {
    return false;
  }
  if (!LOD_LABELS) {
    return true;
  }
  const ratio = Math.max(0, finiteOr(viewRatio, 1));
  if (ratio > 8) {
    return false;
  }
  if (lowQuality === true && ratio > 6) {
    return false;
  }
  return true;
}

// Label alpha: full through ratio 5, linear fade to 0 at 8 (clamped 0..1);
// LowQuality keeps 80 % of the fade. Default resting ratio stays at 1.
function labelAlphaFor(baseOpacity, viewRatio, lowQuality) {
  const base = clamp(finiteOr(baseOpacity, 1), 0, 1);
  if (!LOD_LABELS) {
    return base;
  }
  const ratio = Math.max(0, finiteOr(viewRatio, 1));
  let fade = 1;
  if (ratio > 5) {
    fade = ratio >= 8 ? 0 : (8 - ratio) / 3;
  }
  if (lowQuality === true) {
    fade *= 0.8;
  }
  return clamp(base * fade, 0, 1);
}

// Window-layer faces: integrates WindowLayerLodFaces (0 = all, else that many
// neighbours around the current face) with the distance cut and LowQuality.
// Returns a plain array of active face indices (safe for .indexOf in QML).
function layerFacesFor(currentIndex, faceCount, lodFaces, viewRatio, lowQuality) {
  const count = Math.max(0, Math.floor(finiteOr(faceCount, 0)));
  if (count === 0) {
    return [];
  }
  const ratio = Math.max(0, finiteOr(viewRatio, 1));
  if (LOD_LAYERS && ratio > 5) {
    return [];
  }
  const rawBudget = finiteOr(lodFaces, 1);
  let budget = Math.round(clamp(rawBudget, 0, 8));
  if (LOD_LAYERS && lowQuality === true) {
    budget = budget === 0 ? 2 : Math.min(budget, 1);
  }
  const active = [];
  if (budget <= 0) {
    for (let i = 0; i < count; ++i) {
      active.push(i);
    }
    return active;
  }
  const cur = finiteOr(currentIndex, -1);
  if (cur < 0) {
    return active;
  }
  const center = Math.floor(cur) % count;
  const normalized = center < 0 ? center + count : center;
  for (let d = -budget; d <= budget; ++d) {
    const index = ((normalized + d) % count + count) % count;
    if (!active.includes(index)) {
      active.push(index);
    }
  }
  active.sort((a, b) => a - b);
  return active;
}

// Window wobble: off when requested off, far away (past 5 radii) or on
// LowQuality (the wobble shader is an extra GPU pass per window layer). The
// default resting ratio 1 stays on.
function wobbleActiveFor(enabled, viewRatio, lowQuality) {
  if (enabled !== true) {
    return false;
  }
  if (!LOD_WOBBLE) {
    return true;
  }
  const ratio = Math.max(0, finiteOr(viewRatio, 1));
  if (ratio > 5) {
    return false;
  }
  if (lowQuality === true) {
    return false;
  }
  return true;
}

// Atlantis water quality: requested 0 low / 1 auto / 2 fine. Auto drops to
// low past ratio 6 (and on LowQuality past 2.5); explicit values pass through.
function waterQualityFor(viewRatio, requested, lowQuality) {
  const raw = finiteOr(requested, 1);
  const requestedValue = Math.round(clamp(raw, 0, 2));
  if (!LOD_WATER) {
    return requestedValue;
  }
  if (requestedValue === 0) {
    return 0;
  }
  if (requestedValue === 2) {
    return 2;
  }
  const ratio = Math.max(0, finiteOr(viewRatio, 1));
  if (ratio > 6) {
    return 0;
  }
  if (lowQuality === true && ratio > 2.5) {
    return 0;
  }
  return 1;
}
