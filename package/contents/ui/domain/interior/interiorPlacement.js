/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: CC0-1.0
*/

// Pure interior placement sizes: plain numbers in and out (px), so the
// contain-fit and anchor half-extents stay testable without a scene. The
// QML wrapper builds the Qt size values.

// Contain in the fit height with the native aspect, never wider than the
// volume span (2*halfX). A degenerate decoded size answers a square.
function imageFitSize(fit, halfX, imgW, imgH) {
  let w = imgW;
  let h = imgH;
  if (w <= 0 || h <= 0) {
    w = 1;
    h = 1;
  }
  let fitH = fit;
  let fitW = fitH * w / h;
  const maxW = 2 * halfX;
  if (maxW > 0 && fitW > maxW) {
    fitW = maxW;
    fitH = maxW * h / w;
  }
  return { width: fitW, height: fitH };
}

// Half-extent the anchor inset subtracts: the preset spans the fit, the
// image its contain size and the file model its post-fit extent (0 while
// no bounds exist keeps the anchor centered).
function objHalf(presetActive, fit, imageActive, imageExtent, modelExtent) {
  if (presetActive) {
    return fit / 2;
  }
  if (imageActive) {
    return imageExtent / 2;
  }
  return modelExtent / 2;
}
