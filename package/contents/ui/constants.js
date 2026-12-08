.import "layerGeometry.js" as LayerGeometry

/*
    SPDX-FileCopyrightText: 2023 Vlad Zahorodnii <vlad.zahorodnii@kde.org>
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: CC0-1.0
*/

// Finite coercion lives in layerGeometry.js; these are call-site aliases.
const isFiniteNumber = LayerGeometry.isFiniteNumber;
const finiteOr = LayerGeometry.finiteOr;

// Pure Constants.* API (no KWin, no scene). Enum tables mirror
// config/main.xml (name, order, indexes 0..n; check-schema cross-checks);
// resolvers map a raw kwinrc entry to a safe value (else schema default).

// Background mirrors main.xml; Video is an image whose source is a clip.
const Background = {
  Color: 0,
  Image: 1,
  Gradient: 2,
  Video: 3
};
// BackgroundImageLayout: Equirect wraps the scene as a 360 panorama, Flat
// maps it plain. Shared by the image and the video.
const BackgroundImageLayout = {
  Equirect: 0,
  Flat: 1
};

const BackgroundImageFit = {
  Cover: 0,
  Contain: 1,
  Stretch: 2
};
// Schema defaults for a stored value that is not a usable number.
const DEFAULT_IMAGE_FIT = BackgroundImageFit.Cover;
const DEFAULT_DIM_AMOUNT = 40;
const DEFAULT_GRADIENT_STOP = 50;

const BackgroundGradientType = {
  LinearVertical: 0,
  LinearHorizontal: 1,
  Radial: 2
};
// BackgroundGradientRotation: rotates the gradient hull only.
const BackgroundGradientRotation = {
  Fixed: 0,
  FollowCube: 1,
  FollowCubeInverse: 2
};
// Shape: Polygon puts flat faces on the N-gon; Cylinder bends the same
// faces into isometric arcs. Below 3 desktops the sheet/drum choice is Cube's.
const Shape = {
  Polygon: 0,
  Cylinder: 1
};
// CubeFaceDisplacement schema default: 10 px between faces; positive
// separates them, negative overlaps, 0 glues them together.
const DEFAULT_CUBE_FACE_DISPLACEMENT = 10;
// Cap sides: each cap is configured by its own keys. The content, gradient
// and fit tables share members and indexes across sides; check-schema
// mirrors every enum name in main.xml.
const CapTopContent = {
  Color: 0,
  Gradient: 1,
  Image: 2
};
const CapBottomContent = {
  Color: 0,
  Gradient: 1,
  Image: 2
};
const CapTopGradientType = {
  LinearVertical: 0,
  LinearHorizontal: 1,
  Radial: 2
};
const CapBottomGradientType = {
  LinearVertical: 0,
  LinearHorizontal: 1,
  Radial: 2
};
const CapTopImageFit = {
  Cover: 0,
  Contain: 1,
  Stretch: 2
};
const CapBottomImageFit = {
  Cover: 0,
  Contain: 1,
  Stretch: 2
};
// LowQuality ships ON: simple shapes, nothing extra installed (no assimp);
// off paints the bundled .glb models. The cap per-side defaults follow.
const DEFAULT_LOW_QUALITY = true;
const DEFAULT_CAP_TOP_CONTENT = CapTopContent.Color;
const DEFAULT_CAP_TOP_GRADIENT_TYPE = CapTopGradientType.LinearVertical;
const DEFAULT_CAP_TOP_IMAGE_FIT = CapTopImageFit.Cover;
// CapTopOpacity/CapBottomOpacity share 80 as their schema default.
const DEFAULT_CAP_OPACITY = 80;
// --- interior (file model, presets/image/positioning) ------
// InteriorObject (main.xml order): the Shape source paints ONE built-in
// preset, the torus (runtime geometry, no bundled assets).
const InteriorObject = {
  Off: 0,
  Torus: 1
};
// InteriorSource: exactly ONE source is active; the KCM combo and its
// stacked pages share these indexes. ChristmasLightMode: the light blink
// pattern, mirroring CHRISTMAS_LIGHT_MODES in christmasConstants.js.
const ChristmasLightMode = {
  Steady: 0,
  Blink: 1,
  Chase: 2,
  Twinkle: 3
};
const InteriorSource = {
  Off: 0,
  Model: 1,
  Image: 2,
  Shape: 3,
  Atlantis: 4,
  Christmas: 5
};
// InteriorSource ships Atlantis: a clean install paints the aquarium; Off
// stays an explicit choice and Model paints the example or the manual file.
const DEFAULT_INTERIOR_SOURCE = InteriorSource.Atlantis;
// InteriorFrame: Solid hangs off the cube node (the 2D image still
// billboards by default); View follows the camera orbit; Fixed welds to the
// solid's axes, nothing tracks the camera; only InteriorSpin turns.
const InteriorFrame = {
  Solid: 0,
  View: 1,
  Fixed: 2
};
// InteriorAnchorX/Y: the base point inside the inner volume (wall at
// halfX and the +/-H/2 cap planes).
const InteriorAnchorX = {
  Center: 0,
  Left: 1,
  Right: 2
};
const InteriorAnchorY = {
  Center: 0,
  Floor: 1,
  Ceiling: 2
};
// One table per axis entry: check-schema mirrors EVERY Enum name in main.xml.
const InteriorOffsetXUnits = {
  Percent: 0,
  Pixels: 1
};
const InteriorOffsetYUnits = {
  Percent: 0,
  Pixels: 1
};
// InteriorImageFacing: Billboard keeps the 2D plane facing the camera;
// Rigid keeps it in the frame.
const InteriorImageFacing = {
  Billboard: 0,
  Rigid: 1
};
// InteriorSide: Auto branches by shape: on the flat sheet (1-2 desktops)
// it stays behind the plane; on 3+ solids it centers the object in the
// volume, seen through the gaps. Front floats in front of the face.
const InteriorSide = {
  Auto: 0,
  Behind: 1,
  Front: 2
};
// ModelExample: an included example (contents/examples/) overrides the
// manual ModelFile; None keeps the user's file. Default Fox. Only .glb
// animates; .gltf/.obj stay supported through the manual ModelFile.
const ModelExample = {
  None: 0,
  Melatonin: 1,
  Clownfish: 2,
  Fox: 3
};
const DEFAULT_MODEL_EXAMPLE = ModelExample.Fox;
// Included example paths relative to contents/, indexes matching
// ModelExample (None -> ""); the ui/ caller resolves "../" + path.
const EXAMPLE_PATHS = ["", "examples/melatonin.glb", "examples/clownfish.glb", "examples/fox.glb"];
const DEFAULT_INTERIOR_OBJECT = InteriorObject.Off;
const DEFAULT_INTERIOR_FRAME = InteriorFrame.Solid;
const DEFAULT_INTERIOR_ANCHOR_X = InteriorAnchorX.Center;
const DEFAULT_INTERIOR_ANCHOR_Y = InteriorAnchorY.Center;
const DEFAULT_INTERIOR_OFFSET_UNITS = InteriorOffsetXUnits.Percent;
// Pixels|Percent share indexes across the two unit tables (mirror of main.xml).
const OFFSET_UNITS = [0, 1];
const DEFAULT_INTERIOR_IMAGE_FACING = InteriorImageFacing.Billboard;
const DEFAULT_INTERIOR_SIDE = InteriorSide.Auto;
const INTERIOR_COLOR_DEFAULT = "#7fd4ff";
// Auto-fit: the characteristic dimension is 60 % of the inner height
// before ModelScale multiplies it.
const INTERIOR_FIT = 0.6;
const INTERIOR_PERCENT_LIMIT = 100;
const INTERIOR_PIXEL_LIMIT = 500;
// Factory size: 20 % under the pure auto-fit (ModelScale multiplies the fit).
const MODEL_SCALE_DEFAULT = 0.8;
const MODEL_SCALE_MIN = 0.05;
const MODEL_SCALE_MAX = 50;
// ModelClip: 0-based glTF clip index (only binary .glb animates).
const DEFAULT_MODEL_CLIP = 0;
const MODEL_CLIP_MAX = 99;
// --- internal shared resolvers -------------------------------------------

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
// --- background / shape resolvers -----------------------------------------

// Unknown -> Image, the schema default: a hand-edited kwinrc paints the
// included panorama instead of a flat colour.
function backgroundMode(value) {
  return Number.isInteger(value) && value >= Background.Color && value <= Background.Video ? value : Background.Image;
}

// Debug-overlay name: never "undefined" where a name belongs.
function backgroundName(value) {
  return Number.isInteger(value) && value >= Background.Color && value <= Background.Video ? ["Color", "Image", "Gradient", "Video"][value] : "Unknown";
}

// Unknown -> Polygon: a bad entry still paints the plain N-gon.
function shape(value) {
  return value === Shape.Cylinder ? Shape.Cylinder : Shape.Polygon;
}

// Short overlay form ("shape=poly|cyl").
function shapeName(value) {
  if (value === Shape.Cylinder) {
    return "cyl";
  }
  if (value === Shape.Polygon) {
    return "poly";
  }
  return "Unknown";
}

// Equirect unless the layout is Flat. hasImage stays in the signature for
// callers; the result depends only on the mapping.
function usesEquirectMapping(mapping, hasImage) {
  return mapping !== BackgroundImageLayout.Flat;
}

// Flat-image fit: unknown -> Cover, the schema default.
function imageFit(value) {
  return pick(value, [BackgroundImageFit.Cover, BackgroundImageFit.Contain, BackgroundImageFit.Stretch], DEFAULT_IMAGE_FIT);
}
// --- dimming / gradient values --------------------------------------------

// Black-veil alpha over the hull while the cube rotates: 0 when off,
// otherwise amount/100 clamped (default 40 %).
function dimOpacity(enabled, amount) {
  return enabled === true ? percent01(amount, DEFAULT_DIM_AMOUNT) : 0;
}

// SkyBox light-probe exposure: 1 untouched, otherwise 1 minus the veil
// opacity, so the 360 background darkens exactly as much as the hull.
function skyBoxExposure(enabled, rotating, amount) {
  if (enabled !== true || rotating !== true) {
    return 1;
  }
  return Math.max(0, 1 - dimOpacity(enabled, amount));
}

// Second gradient stop in 0..1 (BackgroundGradientStop is a 0..100 Int;
// non-finite -> 50 %).
function gradientStopPosition(value) {
  return percent01(value, DEFAULT_GRADIENT_STOP);
}

// Gradient layer angle: Fixed and garbage -> 0; Follow copies the yaw,
// Inverse mirrors it; a non-finite yaw -> 0.
function gradientRotationAngle(mode, yawDegrees) {
  if (mode !== BackgroundGradientRotation.FollowCube && mode !== BackgroundGradientRotation.FollowCubeInverse) {
    return 0;
  }
  const yaw = Number(yawDegrees);
  if (!isFiniteNumber(yaw)) {
    return 0;
  }
  if (mode === BackgroundGradientRotation.FollowCube) {
    return yaw;
  }
  return -yaw;
}

// Visible span of a w x h area along the gradient axis turned by angleDeg.
// Horizontal measures X, vertical Y; garbage -> 0.
function gradientVisibleSpan(w, h, angleDeg, horizontal) {
  const width = Number(w);
  const height = Number(h);
  const radians = (Number(angleDeg) * Math.PI) / 180;
  if (!isFiniteNumber(width) || !isFiniteNumber(height) || !isFiniteNumber(radians)) {
    return 0;
  }
  const cosine = Math.abs(Math.cos(radians));
  const sine = Math.abs(Math.sin(radians));
  return horizontal ? width * cosine + height * sine : width * sine + height * cosine;
}

// Half the unpainted margin per side of the visible band (0..0.5): the
// layer is the screen diagonal, the stops remap into [m, 1-m] so the
// Fixed look survives the turn. Degenerate area -> 0.
function gradientStopMargin(w, h, angleDeg, horizontal) {
  const width = Number(w);
  const height = Number(h);
  const radians = (Number(angleDeg) * Math.PI) / 180;
  if (!isFiniteNumber(width) || !isFiniteNumber(height) || !isFiniteNumber(radians) || width <= 0 || height <= 0) {
    return 0;
  }
  const diagonal = Math.hypot(width, height);
  const span = gradientVisibleSpan(width, height, angleDeg, horizontal);
  return 0.5 - 0.5 * Math.min(1, span / diagonal);
}

function gradientFollows(mode) {
  return mode === BackgroundGradientRotation.FollowCube || mode === BackgroundGradientRotation.FollowCubeInverse;
}
// --- face / layer opacity ---------------------------------------

const DEFAULT_FACE_OPACITY = 1;
const DEFAULT_FACE_ROTATION_OPACITY = 0.3;
const MIN_FACE_OPACITY = 0.1;

// Per-screen gate: with the flag on, only the output whose name matches
// the one captured at activation draws; an empty capture (KWin without
// screenAt) falls back to every output, never to none.
function drawOnScreen(cursorScreenOnly, cursorScreenName, sceneScreenName) {
  if (cursorScreenOnly !== true) {
    return true;
  }
  const captured = typeof cursorScreenName === "string" ? cursorScreenName : "";
  return captured === "" || captured === sceneScreenName;
}

// Face opacity at rest / while rotating. Applied to the MATERIAL, so the
// cylinder mesh inherits it. Floor 0.1: a fully invisible face cannot be
// clicked. Result in [0.1, 1].
function faceOpacity(restOpacity, rotationOpacity, rotating) {
  let value = finiteOr(rotating === true ? rotationOpacity : restOpacity);
  if (value === null) {
    value = rotating === true ? DEFAULT_FACE_ROTATION_OPACITY : DEFAULT_FACE_OPACITY;
  }
  return Math.min(1, Math.max(MIN_FACE_OPACITY, value));
}

// rest<->rotation fade duration (FaceFadeMs, 0..1000; default 120 ms).
function faceFadeDuration(value) {
  const ms = finiteOr(value);
  return Math.min(1000, Math.max(0, ms === null ? 120 : ms));
}
// --- camera distance ----------------------------------------------------

const DISTANCE_FACTOR_DEFAULT = 1.75;
const DISTANCE_FACTOR_MIN = 0.5;
const DISTANCE_FACTOR_MAX = 5.0;

// DistanceFactor multiplies safeViewRadius for the distant state:
// unset/garbage -> the schema default, finite values clamp to the KCM range.
function distanceFactor(raw) {
  const value = finiteOr(raw);
  if (value === null) {
    return DISTANCE_FACTOR_DEFAULT;
  }
  return Math.min(DISTANCE_FACTOR_MAX, Math.max(DISTANCE_FACTOR_MIN, value));
}
// --- sheet / azimuth rules ------------------------------

// Fixed on purpose: no config key exposes the limit.
const SHEET_AZIMUTH_LIMIT_DEG = 80;

// 1 desktop -> +/-80 deg (the mirrored back must never face the camera);
// anything else -> 360 = "no limit" (same unit for every caller).
function sheetAzimuthLimit(count) {
  return count === 1 ? SHEET_AZIMUTH_LIMIT_DEG : 360;
}

// Sheet yaw in (-180, 180]; non-finite input is 0 (front view).
function normalizeSheetAzimuth(azimuth) {
  const angle = Number(azimuth);
  if (!isFiniteNumber(angle)) {
    return 0;
  }
  let norm = angle % 360;
  if (norm > 180) {
    norm -= 360;
  } else if (norm <= -180) {
    norm += 360;
  }
  return norm;
}

// Clamp for paths that SET a target (arrows, states). A null/garbage bound
// returns the angle VERBATIM: normalizing would flip 288 to -72 and the
// slerp could go the long way. The drag path never uses this.
function clampAzimuthRange(azimuth, min, max) {
  const angle = Number(azimuth);
  if (!isFiniteNumber(angle)) {
    return 0;
  }
// Check null BEFORE Number: Number(null) is 0, so coercing first would
// turn the open range into the degenerate [0, 0].
  if (min === null || min === undefined || max === null || max === undefined) {
    return angle;
  }
  const lo = Number(min);
  const hi = Number(max);
  if (!isFiniteNumber(lo) || !isFiniteNumber(hi)) {
    return angle;
  }
  return Math.min(hi, Math.max(lo, normalizeSheetAzimuth(angle)));
}

// Which sheet face looks at the camera: 0 front, 1 back (2 desktops
// only); -1 = no sheet or a non-finite azimuth (callers map to null).
function sheetDesktopAt(azimuth, count) {
  if (count !== 1 && count !== 2) {
    return -1;
  }
  const angle = Number(azimuth);
  if (!isFiniteNumber(angle)) {
    return -1;
  }
  if (count === 1) {
    return 0;
  }
  return Math.abs(normalizeSheetAzimuth(angle)) <= 90 ? 0 : 1;
}

// The flat sheet's clamp as the [min, max] every limited form uses:
// 1 desktop -> [-80, 80]; 2 / >=3 / garbage -> open [null, null].
function flatAzimuthRange(count) {
  const limit = sheetAzimuthLimit(count);
  return limit >= 360 ? [null, null] : [-limit, limit];
}

// The turn range the camera obeys, routed by shape: cylinder + arc mesh
// (any count, three-slot drum included) -> open; everything else -> the
// flat-sheet range. Strict enum ints only.
function azimuthRangeFor(shape, count, hasArcMesh) {
  if (shape === Shape.Cylinder && hasArcMesh === true) {
    return [null, null];
  }
  return flatAzimuthRange(count);
}
// --- cylinder geometry ---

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
// --- arrow walking ------------------------------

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
// --- caps --------------------------------------------------------

// Opacity of either cap side: the entries are Int 0..100, the material
// needs 0..1. Unlike dimOpacity there is no enabled flag: 0 is a REAL
// transparent cap.
function capOpacity(value) {
  return percent01(value, DEFAULT_CAP_OPACITY);
}

// Content of either cap side (tables share indexes): known values pass;
// unknown -> Color, the schema default.
function capContent(value) {
  return pick(value, [CapTopContent.Color, CapTopContent.Gradient, CapTopContent.Image], DEFAULT_CAP_TOP_CONTENT);
}

// Gradient type of either cap side: unknown -> LinearVertical.
function capGradientType(value) {
  return pick(value, [CapTopGradientType.LinearVertical, CapTopGradientType.LinearHorizontal, CapTopGradientType.Radial], DEFAULT_CAP_TOP_GRADIENT_TYPE);
}

// Image fit of either cap side: unknown -> Cover.
function capImageFit(value) {
  return pick(value, [CapTopImageFit.Cover, CapTopImageFit.Contain, CapTopImageFit.Stretch], DEFAULT_CAP_TOP_IMAGE_FIT);
}

// Cap image of either side: local resources only, the same filter as the
// background.
function capImageSource(value) {
  return localSource(value, ["file", "image"]);
}
// --- interior (file, presets/image/positioning) ------------

// Unknown/null -> the schema default (Atlantis): a clean install paints
// the aquarium; Off stays an explicit choice.
function interiorSource(value) {
  return pick(value, [InteriorSource.Off, InteriorSource.Model, InteriorSource.Image, InteriorSource.Shape, InteriorSource.Atlantis, InteriorSource.Christmas], DEFAULT_INTERIOR_SOURCE);
}

// Unknown/null -> the schema default (Fox): a hand-edited kwinrc always
// answers a valid example choice.
function modelExample(value) {
  return pick(value, [ModelExample.None, ModelExample.Melatonin, ModelExample.Clownfish, ModelExample.Fox], DEFAULT_MODEL_EXAMPLE);
}

// The included example path for a resolved index; None and out-of-range
// answer "" so the manual ModelFile fallback stays in charge.
function examplePath(index) {
  return Number.isInteger(index) && index >= 0 && index < EXAMPLE_PATHS.length ? EXAMPLE_PATHS[index] : "";
}

// Unknown -> Off: a hand-edited index never conjures a shape.
function interiorObject(value) {
  return pick(value, [InteriorObject.Off, InteriorObject.Torus], DEFAULT_INTERIOR_OBJECT);
}

// View/Fixed only on their exact index; anything else is the Solid default.
function interiorFrame(value) {
  return pick(value, [InteriorFrame.Solid, InteriorFrame.View, InteriorFrame.Fixed], DEFAULT_INTERIOR_FRAME);
}

function interiorAnchorX(value) {
  return pick(value, [InteriorAnchorX.Center, InteriorAnchorX.Left, InteriorAnchorX.Right], DEFAULT_INTERIOR_ANCHOR_X);
}

function interiorAnchorY(value) {
  return pick(value, [InteriorAnchorY.Center, InteriorAnchorY.Floor, InteriorAnchorY.Ceiling], DEFAULT_INTERIOR_ANCHOR_Y);
}

// The two unit tables share indexes (both Percent=0, Pixels=1), so one
// resolver answers for the pair.
function interiorOffsetUnits(value) {
  return pick(value, OFFSET_UNITS, DEFAULT_INTERIOR_OFFSET_UNITS);
}

function interiorImageFacing(value) {
  return pick(value, [InteriorImageFacing.Billboard, InteriorImageFacing.Rigid], DEFAULT_INTERIOR_IMAGE_FACING);
}

function interiorSide(value) {
  return pick(value, [InteriorSide.Auto, InteriorSide.Behind, InteriorSide.Front], DEFAULT_INTERIOR_SIDE);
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

function interiorColor(rawColor) {
  return hexColorOr(rawColor, INTERIOR_COLOR_DEFAULT);
}

// ModelScale is the MULTIPLIER of the auto-fit, clamped to the schema range;
// unset/garbage -> the schema default (0.8, the factory size).
function modelScale(raw) {
  const value = finiteOr(raw);
  if (value === null) {
    return MODEL_SCALE_DEFAULT;
  }
  return Math.min(MODEL_SCALE_MAX, Math.max(MODEL_SCALE_MIN, value));
}

// ModelClip is the 0-based glTF clip index: round + clamp to the schema
// range; unset/garbage -> 0 (the first clip). An index past the file's clip
// count is the player's business (it keeps the static pose).
function modelClip(raw) {
  const value = finiteOr(raw);
  if (value === null) {
    return DEFAULT_MODEL_CLIP;
  }
  return Math.min(MODEL_CLIP_MAX, Math.max(0, Math.round(value)));
}

// Interior light angle (degrees): finite values clamp to the axis range,
// unset/garbage answer the schema default (the light never aims by NaN).
function interiorLightAngle(raw, fallback, min, max) {
  const value = finiteOr(raw);
  if (value === null) {
    return fallback;
  }
  return Math.min(max, Math.max(min, value));
}

// One offset in px. Pixels clamps to +/-500; Percent clamps to +/-100 and
// maps +/-100 to the inner wall (+/-halfSpan) of that axis. Unusable input
// answers 0 (the anchor stands where it stands).
function interiorOffsetPx(raw, units, halfSpan) {
  const value = finiteOr(raw);
  if (value === null) {
    return 0;
  }
  if (units === InteriorOffsetXUnits.Pixels) {
    return Math.min(INTERIOR_PIXEL_LIMIT, Math.max(-INTERIOR_PIXEL_LIMIT, value));
  }
  const span = finiteOr(halfSpan);
  if (span === null || span <= 0) {
    return 0;
  }
  const percent = Math.min(INTERIOR_PERCENT_LIMIT, Math.max(-INTERIOR_PERCENT_LIMIT, value));
  return (percent / 100) * span;
}

// X anchor base in px: the walls sit at +/-halfX; an object wider than the
// volume stays centered rather than buried through a wall.
function interiorAnchorXOffset(anchor, halfX, objHalfX) {
  const wall = finiteOr(halfX);
  const body = finiteOr(objHalfX);
  if (wall === null || wall <= 0) {
    return 0;
  }
  const inset = wall - (body === null || body < 0 ? 0 : body);
  if (inset <= 0) {
    return 0;
  }
  if (anchor === InteriorAnchorX.Left) {
    return -inset;
  }
  if (anchor === InteriorAnchorX.Right) {
    return inset;
  }
  return 0;
}

// Y anchor base in px: floor/ceiling are the +/-halfY cap planes, so the
// object rests HANGING from the plane by its own half-height.
function interiorAnchorYOffset(anchor, halfY, objHalfY) {
  const wall = finiteOr(halfY);
  const body = finiteOr(objHalfY);
  if (wall === null || wall <= 0) {
    return 0;
  }
  const inset = wall - (body === null || body < 0 ? 0 : body);
  if (inset <= 0) {
    return 0;
  }
  if (anchor === InteriorAnchorY.Floor) {
    return -inset;
  }
  if (anchor === InteriorAnchorY.Ceiling) {
    return inset;
  }
  return 0;
}

// Built-in mesh centers: #Cube/#Sphere/#Cylinder/#Rectangle are centered
// at the origin; #Cone has its base AT the origin, 100 tall along +Y.

// Depth of the interior node along the front axis. Flat sheet: the node
// rides one gap past its face (never coplanar, no z-fight); Auto =
// Behind. Solid (3+): Auto/Behind center it; Front floats past the face.
function interiorZ(side, isSheet, faceDistance, sheetGap, halfDepth) {
  const gap = finiteOr(sheetGap);
  const pad = Math.max(2, gap === null || gap <= 0 ? 1 : gap);
  if (isSheet) {
    return side === InteriorSide.Front ? 2 * pad : -2 * pad;
  }
  if (side !== InteriorSide.Front) {
    return 0;
  }
  const fd = finiteOr(faceDistance);
  const base = fd === null || fd <= 0 ? 0 : fd;
  const half = finiteOr(halfDepth);
  return base + (half === null || half < 0 ? 0 : half) + pad;
}
// --- floor ---------------------------------------------------------

// Floor ships ON (Bool, default true): only an explicit false turns the
// mirror floor off.
const DEFAULT_FLOOR = true;
const FLOOR_DISTANCE_DEFAULT = 120;
const FLOOR_SIZE_DEFAULT = 150;
const FLOOR_IOR_DEFAULT = 1.5;
const FLOOR_OPACITY_DEFAULT = 0;
const FLOOR_COLOR_DEFAULT = "#101418";

// FloorDistance px: the gap from the bottom cap plane (-H/2) to the ground.
function floorDistance(raw) {
  const value = finiteOr(raw);
  if (value === null) {
    return FLOOR_DISTANCE_DEFAULT;
  }
  return Math.min(500, Math.max(0, value));
}

// FloorSize as a percent of the face width (the plane's side).
function floorSizePercent(raw) {
  const value = finiteOr(raw);
  if (value === null) {
    return FLOOR_SIZE_DEFAULT;
  }
  return Math.min(600, Math.max(100, value));
}

// Index of refraction (1.0 air .. 3.0; no real material exceeds it).
function floorIor(raw) {
  const value = finiteOr(raw);
  if (value === null) {
    return FLOOR_IOR_DEFAULT;
  }
  return Math.min(3.0, Math.max(1.0, value));
}

// FloorOpacity is Int 0..100; the material wants 0..1 (0 = a pure window
// onto the mirror below, 100 = solid mat). Factory 0: pure mirror, no mat.
function floorOpacity(raw) {
  return percent01(raw, FLOOR_OPACITY_DEFAULT);
}

// Mirror strength from the index of refraction, linear: ior 1 (air) -> 0,
// 3 (diamond) -> 1 (full mirror).
function floorStrength(ior) {
  const value = finiteOr(ior);
  if (value === null) {
    return 0;
  }
  return Math.min(1, Math.max(0, (value - 1) / 2));
}

function floorColor(rawColor) {
  return hexColorOr(rawColor, FLOOR_COLOR_DEFAULT);
}

// Floor master switch (Bool, default true): unset/garbage keeps the floor
// on; only an explicit false drops it.
function floorEnabled(raw) {
  return raw !== false;
}

// Floor reflection selectors (Bool, default true): only an explicit false
// drops that part, so a hand-edited kwinrc never disables the reflection.
function floorReflectWindows(raw) {
  return raw !== false;
}

function floorReflectInterior(raw) {
  return raw !== false;
}
// --- source filters ---------------------------------------------------------

// Included 360 HDRI (contents/backgrounds/default-360.exr), relative to
// the installed ui directory: Image mode with an empty SkyBox paints it.
const DEFAULT_PANORAMA_PATH = "../backgrounds/default-360.exr";

// Background image: local resources only (file:/image: schemes, bare
// absolute paths kept): the compositor must not fetch anything on
// activation. Empty in Image mode means DEFAULT_PANORAMA_PATH.
function backgroundImageSource(value) {
  return capImageSource(value);
}

// Video: same rules but file: only ("image:" has no video provider).
function videoSource(value) {
  return localSource(value, ["file"]);
}

// Interior model file: file: only (glb/gltf/obj on disk; "image:" is a KDE
// theme provider, never a 3D asset).
function modelSource(value) {
  return localSource(value, ["file"]);
}

// Interior 2D image: same filter as the background and the cap image.
function interiorImageSource(value) {
  const source = localSource(value, ["file", "image"]);
// A percent-encoded path from a KCM picker must reach QImage decoded;
// anything else passes untouched.
  if (source.indexOf("%") >= 0) {
    try {
      return decodeURIComponent(source);
    } catch (error) {
      return source;
    }
  }
  return source;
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
