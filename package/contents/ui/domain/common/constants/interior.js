/*
    SPDX-FileCopyrightText: 2023 Vlad Zahorodnii <vlad.zahorodnii@kde.org>
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/
.import "./helpers.js" as Helpers

const finiteOr = Helpers.finiteOr;
const pick = Helpers.pick;
const hexColorOr = Helpers.hexColorOr;

// LowQuality ships OFF: the bundled .glb models paint. Without assimp (or
// with an unreadable file) lowQualityEffective() flips the scene to its
// sprite/simple variant at runtime, so the factory can stay high quality.
const DEFAULT_LOW_QUALITY = false;

// --- interior (file model, presets/image/positioning) ------
// InteriorObject (main.xml order): the Shape source paints ONE built-in
// preset, the torus (runtime geometry, no bundled assets).
const InteriorObject = {
  Off: 0,
  Torus: 1
};

// ChristmasLightMode: the light blink pattern, mirroring CHRISTMAS_LIGHT_MODES
// in christmasConstants.js.
const ChristmasLightMode = {
  Steady: 0,
  Blink: 1,
  Chase: 2,
  Twinkle: 3
};

// InteriorSource: exactly ONE source is active; the KCM combo and its stacked
// pages share these indexes.
const InteriorSource = {
  Off: 0,
  Model: 1,
  Image: 2,
  Shape: 3,
  Atlantis: 4,
  Christmas: 5
};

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

// ModelExample: an included model (contents/models/) overrides the
// manual ModelFile; None keeps the user's file. Default Fox. Only .glb
// animates; .gltf/.obj stay supported through the manual ModelFile.
// Scene assets live apart: the aquarium reads contents/assets/aquarium/
// and the snow globe contents/assets/christmas/ (see assets/README.js).
const ModelExample = {
  None: 0,
  Melatonin: 1,
  Clownfish: 2,
  Fox: 3
};

// InteriorSource ships Atlantis: a clean install paints the aquarium; Model
// paints the example or the manual file.
const DEFAULT_INTERIOR_SOURCE = InteriorSource.Atlantis;

const DEFAULT_MODEL_EXAMPLE = ModelExample.Fox;

// Included model paths relative to contents/, indexes matching
// ModelExample (None -> ""); the QML caller resolves them against contents/.
const EXAMPLE_PATHS = ["", "models/melatonin.glb", "models/clownfish.glb", "models/fox.glb"];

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

// Unknown/null -> the schema default (Atlantis).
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
// range, unset/garbage -> 0. An index past the file's clip count is the
// player's business (it keeps the static pose).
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

// One offset in px: Pixels clamps to +/-500, Percent clamps to +/-100 and maps
// +/-100 to the inner wall (+/-halfSpan) of that axis. Unusable -> 0.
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

// LowQuality switch: both booleans are real values (false is the factory
// answer, not "unset"); anything else falls back to the schema default.
function lowQuality(requested) {
  if (requested === true || requested === false) {
    return requested;
  }
  return DEFAULT_LOW_QUALITY;
}

// Effective variant: an explicit low quality request OR a model load that
// failed (assimp missing, undecodable file). The caller keeps the failure
// flag sticky, so the .glb is attempted once per activation, never in a loop.
function lowQualityEffective(requested, modelFailed) {
  return lowQuality(requested) || modelFailed === true;
}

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
