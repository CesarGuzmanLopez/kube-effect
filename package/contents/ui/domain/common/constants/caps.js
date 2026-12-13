/*
    SPDX-FileCopyrightText: 2023 Vlad Zahorodnii <vlad.zahorodnii@kde.org>
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: CC0-1.0
*/
.import "./helpers.js" as Helpers
// The cap image reuses the sphere's own equirect band (one slice rule for the
// polar pictures and the panorama).
.import "../../interior/globeGeometry.js" as GlobeGeo

const pick = Helpers.pick;
const percent01 = Helpers.percent01;
const localSource = Helpers.localSource;

// Cap sides: each cap is configured by its own keys. The content, gradient
// and fit tables share members and indexes across sides; check-schema
// mirrors every enum name in main.xml.
// Background (last, append-only) is OPTIONAL continuity, never a default:
// it paints the cap with the hull background (colour, gradient or the equirect
// panorama; Video falls back to the colour). A cap paints its own side.
const CapTopContent = {
  Color: 0,
  Gradient: 1,
  Image: 2,
  Background: 3
};

const CapBottomContent = {
  Color: 0,
  Gradient: 1,
  Image: 2,
  Background: 3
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

// Both sides default to their OWN flat colour: a fresh cap paints its side's
// color (or its side's image), never an invented background.
const DEFAULT_CAP_TOP_CONTENT = CapTopContent.Color;

const DEFAULT_CAP_BOTTOM_CONTENT = CapBottomContent.Color;

const DEFAULT_CAP_TOP_GRADIENT_TYPE = CapTopGradientType.LinearVertical;

const DEFAULT_CAP_TOP_IMAGE_FIT = CapTopImageFit.Cover;

// CapTopOpacity/CapBottomOpacity share 60 as their schema default: the caps
// close the solid without hiding the interior behind them.
const DEFAULT_CAP_OPACITY = 60;

// Opacity of either cap side: the entries are Int 0..100, the material
// needs 0..1. Unlike dimOpacity there is no enabled flag: 0 is a REAL
// transparent cap.
function capOpacity(value) {
  return percent01(value, DEFAULT_CAP_OPACITY);
}

// Content of either cap side (tables share indexes): known values pass;
// unknown -> Color, the schema default.
function capContent(value) {
  return pick(value, [CapTopContent.Color, CapTopContent.Gradient, CapTopContent.Image, CapTopContent.Background], DEFAULT_CAP_TOP_CONTENT);
}

// Gradient type of either cap side: unknown -> LinearVertical.
function capGradientType(value) {
  return pick(value, [CapTopGradientType.LinearVertical, CapTopGradientType.LinearHorizontal, CapTopGradientType.Radial], DEFAULT_CAP_TOP_GRADIENT_TYPE);
}

// Image fit of either cap side: unknown -> Cover.
function capImageFit(value) {
  return pick(value, [CapTopImageFit.Cover, CapTopImageFit.Contain, CapTopImageFit.Stretch], DEFAULT_CAP_TOP_IMAGE_FIT);
}

// One cap side draws only while its OWN switch is on, the solid closes and
// a cap mesh exists: the two switches are independent (no pair OR). On the
// globe a side that is off leaves its reserved polar area as a hole.
function capSideVisible(sideOn, volumeClosed, hasMesh) {
  return sideOn === true && volumeClosed === true && hasMesh === true;
}

// Cap image of either side: local resources only, the same filter as the
// background. The function reads ONE key, so a side can never paint the
// other side's file.
function capImageSource(value) {
  return localSource(value, ["file", "image"]);
}

// Which layer paints a cap side, from THAT side's own values (the other cap
// and the hull are never read): colour also covers an Image with no usable
// source, a Background with no picture/gradient and any unknown content.
function capPaint(content, imageReady, backgroundImagePainted, backgroundGradientPainted) {
  const image = content === CapTopContent.Image && imageReady === true;
  const gradient = content === CapTopContent.Gradient || (content === CapTopContent.Background && backgroundGradientPainted === true);
  const known = content === CapTopContent.Color || content === CapTopContent.Gradient || content === CapTopContent.Image || content === CapTopContent.Background;
  const color = !known || content === CapTopContent.Color || (content === CapTopContent.Image && !image) || (content === CapTopContent.Background && backgroundImagePainted !== true && !gradient);
  return {
    color: color,
    gradient: gradient,
    image: image
  };
}

// Source rectangle of ONE side's own cap picture: its equirect polar band on
// the globe (Cap.qml mirrors the 180 deg south mesh), nothing on the flat
// lids. Empty while the picture has no size.
function capImageSlice(imageWidth, imageHeight, capHalf, north, spherical) {
  if (spherical !== true) {
    return {
      x: 0,
      y: 0,
      width: 0,
      height: 0
    };
  }
  return GlobeGeo.globeCapImageSlice(imageWidth, imageHeight, capHalf, north);
}
