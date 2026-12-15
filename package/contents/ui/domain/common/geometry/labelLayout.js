/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Pure desktop-label layout for one face (no QML imports, all answers
// finite). Defaults (Top, 100 %, 100 %) reproduce the original geometry
// exactly: height clamp(0.1 * faceHeight, 18, 72), width 2..8 heights capped
// at 55 % of the face width, top margin 3.5 % of the face height.

.import "../scalars.js" as Scalars
.import "../constants/camera.js" as CameraMod

const POSITION_TOP = CameraMod.DesktopLabelPosition.Top;
const POSITION_CENTER = CameraMod.DesktopLabelPosition.Center;
const POSITION_BOTTOM = CameraMod.DesktopLabelPosition.Bottom;
const SIZE_MIN = CameraMod.DESKTOP_LABEL_SIZE_MIN;
const SIZE_MAX = CameraMod.DESKTOP_LABEL_SIZE_MAX;
const SIZE_DEFAULT = CameraMod.DEFAULT_DESKTOP_LABEL_SIZE;
const MIN_FONT_PX = 10;

function clampSizePercent(raw) {
  return CameraMod.desktopLabelSize(raw);
}

function clampPosition(raw) {
  return CameraMod.desktopLabelPosition(raw);
}

// Label geometry for faceSize (px) at sizePercent (50..300) and position
// (0 Top, 1 Center, 2 Bottom). width/height in px, y in face-local px,
// fontPixelSize at least MIN_FONT_PX and bounded by the face.
function labelLayout(faceSize, sizePercent, position) {
  const source = faceSize !== null && faceSize !== undefined ? faceSize : {};
  const width = Math.max(0, Scalars.finiteOrDef(source.width, 0));
  const height = Math.max(0, Scalars.finiteOrDef(source.height, 0));
  const scale = clampSizePercent(sizePercent) / 100;
  const baseHeight = Math.max(18, Math.min(72, height * 0.1));
  // Scale never shrinks below half the base; growth stops at half the face
  // height (never below the base itself, so 100 % is always unchanged).
  const minHeight = baseHeight * 0.5;
  const maxHeight = Math.max(baseHeight, height * 0.5);
  const labelHeight = Scalars.clamp(baseHeight * scale, minHeight, maxHeight);
  const labelWidth = Math.max(labelHeight * 2, Math.min(width * 0.55, labelHeight * 8));
  const margin = height * 0.035;
  const topY = height / 2 - labelHeight / 2 - margin;
  const resolvedPosition = clampPosition(position);
  let y = topY;
  if (resolvedPosition === POSITION_CENTER) {
    y = 0;
  } else if (resolvedPosition === POSITION_BOTTOM) {
    y = -topY;
  }
  const roundedHeight = Math.max(1, Math.round(labelHeight));
  const fontPixelSize = Math.max(MIN_FONT_PX, Math.round(roundedHeight * 0.6));
  return {
    width: labelWidth,
    height: labelHeight,
    y: y,
    depthOffset: Math.max(1.5, width * 0.00125),
    fontPixelSize: fontPixelSize,
    position: resolvedPosition,
    sizePercent: clampSizePercent(sizePercent)
  };
}

// 0..100 percent to a 0..1 alpha factor; garbage keeps full opacity.
function opacityFactor(raw) {
  return Scalars.clamp(Scalars.finiteOrDef(raw, 100), 0, 100) / 100;
}
