/*
    SPDX-FileCopyrightText: 2023 Vlad Zahorodnii <vlad.zahorodnii@kde.org>
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/
.import "./helpers.js" as Helpers

const isFiniteNumber = Helpers.isFiniteNumber;
const finiteOr = Helpers.finiteOr;
const pick = Helpers.pick;
const percent01 = Helpers.percent01;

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

// Included 360 HDRI (contents/backgrounds/default-360.exr), relative to
// contents/: Image mode with an empty SkyBox paints it.
const DEFAULT_PANORAMA_PATH = "backgrounds/default-360.exr";
// Pre-baked IBL cubemap (Balsam from the same HDRI): the 3D SkyBox lightProbe
// loads this .ktx instead of filtering the equirect EXR at runtime, which
// cost ~1.2 s per SceneView creation (QtQuick3D IBL preprocessing).
const DEFAULT_LIGHT_PROBE_PATH = "backgrounds/default-360.ktx";
// Tiny probe image for the default panorama: the 64 px readiness probe only
// needs a fast-decodable file; the JPG is ~340 KB vs the 1.9 MB EXR.
const DEFAULT_PANORAMA_PROBE_PATH = "backgrounds/default-360.jpg";

// BackgroundSpin (Double 0..5, factory 0.15): turns per 10 s; 0 = static.
const DEFAULT_BACKGROUND_SPIN = 0.15;
const BACKGROUND_SPIN_MIN = 0;
const BACKGROUND_SPIN_MAX = 5;

// BackgroundSpin resolver: unset/garbage -> schema default, finite values
// clamp to the KCM range; 0 is a real "no animation" value.
function backgroundSpin(raw) {
  const value = finiteOr(raw);
  if (value === null) {
    return DEFAULT_BACKGROUND_SPIN;
  }
  return Math.min(BACKGROUND_SPIN_MAX, Math.max(BACKGROUND_SPIN_MIN, value));
}

// SnowOverlay (Bool, factory off): 2D fullscreen snow layer on top of the
// cube and background. SnowOverlayAmount (Int 16..400, factory 120): the
// requested flake count; the overlay LOD scales it for the screen size and
// LowQuality.
const DEFAULT_SNOW_OVERLAY = false;
const DEFAULT_SNOW_OVERLAY_AMOUNT = 120;
const SNOW_OVERLAY_AMOUNT_MIN = 16;
const SNOW_OVERLAY_AMOUNT_MAX = 400;

function snowOverlayAmount(raw) {
  const value = finiteOr(raw);
  if (value === null) {
    return DEFAULT_SNOW_OVERLAY_AMOUNT;
  }
  return Math.min(SNOW_OVERLAY_AMOUNT_MAX, Math.max(SNOW_OVERLAY_AMOUNT_MIN, Math.round(value)));
}

// Unknown -> Image, the schema default: a hand-edited kwinrc paints the
// included panorama instead of a flat colour.
function backgroundMode(value) {
  return Number.isInteger(value) && value >= Background.Color && value <= Background.Video ? value : Background.Image;
}

// Debug-overlay name: never "undefined" where a name belongs.
function backgroundName(value) {
  return Number.isInteger(value) && value >= Background.Color && value <= Background.Video ? ["Color", "Image", "Gradient", "Video"][value] : "Unknown";
}

// Equirect unless the layout is Flat: the mapping alone decides.
function usesEquirectMapping(mapping) {
  return mapping !== BackgroundImageLayout.Flat;
}

// Flat-image fit: unknown -> Cover, the schema default.
function imageFit(value) {
  return pick(value, [BackgroundImageFit.Cover, BackgroundImageFit.Contain, BackgroundImageFit.Stretch], DEFAULT_IMAGE_FIT);
}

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

// Half the unpainted margin per side of the visible band (0..0.5): the layer
// is the screen diagonal and the stops remap into [m, 1-m]. Degenerate -> 0.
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

// What a cap paints with its "Background" content: the hull panorama on the
// polar band or the flat cap, else the hull colour/gradient (Video included).
const CapBackgroundPaint = {
  Color: 0,
  Gradient: 1,
  Image: 2
};

// The panorama wins only on an equirect Image or on a flat cap; otherwise the
// hull colour or gradient.
function capBackgroundPaint(mode, equirect, hasImage, spherical) {
  if (mode === Background.Image && hasImage === true && (spherical !== true || equirect === true)) {
    return CapBackgroundPaint.Image;
  }
  return mode === Background.Gradient ? CapBackgroundPaint.Gradient : CapBackgroundPaint.Color;
}

// Image the cap paints, or "" when it falls back to colour or gradient.
function capBackgroundSource(mode, equirect, imageSource, spherical) {
  const source = typeof imageSource === "string" ? imageSource : "";
  return capBackgroundPaint(mode, equirect, source.length > 0, spherical) === CapBackgroundPaint.Image ? source : "";
}
