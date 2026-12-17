/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Pure interior placement sizes in px, plain numbers in and out; the QML
// wrapper builds the Qt size values.

// Contain in the fit height with the native aspect, never wider than the
// volume span (2*halfX). A degenerate decoded size answers a square.
function imageFitSize(fit, halfX, imgW, imgH) {
  let w = Number(imgW);
  let h = Number(imgH);
  if (!Number.isFinite(w) || !Number.isFinite(h) || w <= 0 || h <= 0) {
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
