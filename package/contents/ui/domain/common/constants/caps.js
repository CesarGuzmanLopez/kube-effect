/*
    SPDX-FileCopyrightText: 2023 Vlad Zahorodnii <vlad.zahorodnii@kde.org>
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: CC0-1.0
*/
.import "./helpers.js" as Helpers

const pick = Helpers.pick;
const percent01 = Helpers.percent01;
const localSource = Helpers.localSource;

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

const DEFAULT_CAP_TOP_CONTENT = CapTopContent.Color;

const DEFAULT_CAP_TOP_GRADIENT_TYPE = CapTopGradientType.LinearVertical;

const DEFAULT_CAP_TOP_IMAGE_FIT = CapTopImageFit.Cover;

// CapTopOpacity/CapBottomOpacity share 80 as their schema default.
const DEFAULT_CAP_OPACITY = 80;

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
