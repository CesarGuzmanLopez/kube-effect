/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Face-grab resolution LOD and the bbox crop mapping.
.import "./layerCoerce.js" as Coerce

// Face-grab resolution LOD: ratio = camera distance / safeViewRadius; a grab
// scaled at these thresholds stays about 1:1 with the pixels actually drawn.
// Only the texture shrinks: picking, window layers and caps keep faceSize.
const GRAB_HALF_RATIO = 2;
// Absolute ceiling of one face grab, in px (see grabScale).
const GRAB_MAX_PX = 2048;
const GRAB_QUARTER_RATIO = 4;

function grabScale(viewRatio, faceWidth, faceHeight) {
  const ratio = Coerce.finiteOr(viewRatio);
  let scale = 1;
  if (ratio !== null) {
    if (ratio >= GRAB_QUARTER_RATIO) {
      scale = 0.25;
    } else if (ratio >= GRAB_HALF_RATIO) {
      scale = 0.5;
    }
  }
  // Hard pixel cap, independent of the ratio: a 4K RGBA8 grab is ~32 MiB,
  // and several faces would exhaust an integrated GPU's compositor budget.
  const w = Coerce.finiteOr(faceWidth);
  const h = Coerce.finiteOr(faceHeight);
  const longest = Math.max(w === null ? 0 : w, h === null ? 0 : h);
  if (longest > GRAB_MAX_PX) {
    scale = Math.min(scale, GRAB_MAX_PX / longest);
  }
  return scale;
}

// Calibration seam only: runtime geometry uses visibleSubRect and never
// grabToImage (probes are test seams).

// A sub-rect within this tolerance of the item IS the whole item (frameless,
// extra 0): identity crop, quad == frame rect.
const BBOX_IDENTITY_TOL = 1;

// Derived visible sub-rect of the capture (item px, y down): extra = row -
// frame per axis, half of it on each side regardless of the L/R split. Null
// on degenerate input.
function visibleSubRect(rowWidth, rowHeight, frameWidth, frameHeight) {
  const iw = Coerce.finiteOr(rowWidth);
  const ih = Coerce.finiteOr(rowHeight);
  const fw = Coerce.finiteOr(frameWidth);
  const fh = Coerce.finiteOr(frameHeight);
  if (iw === null || ih === null || fw === null || fh === null || iw <= 0 || ih <= 0 || fw <= 0 || fh <= 0) {
    return null;
  }
  const ex = Math.max(0, iw - fw);
  const ey = Math.max(0, ih - fh);
  const box = {
    x: ex / 2,
    y: ey / 2,
    w: Math.min(fw, iw),
    h: Math.min(fh, ih)
  };
  return box;
}

// Normalise a measured bbox (item px, y DOWN) to the Texture's coordinate transform
// (uv = position + meshUV * scale, origin BOTTOM-LEFT): the V axis flips. Clamped to
// the item's rect; a degenerate result is null (the caller keeps the identity crop).
function bboxToUv(bbox, itemWidth, itemHeight) {
  const iw = Coerce.finiteOr(itemWidth);
  const ih = Coerce.finiteOr(itemHeight);
  if (bbox === null || bbox === undefined || iw === null || ih === null || iw <= 0 || ih <= 0) {
    return null;
  }
  const x0 = Math.max(0, Math.min(iw, bbox.x));
  const x1 = Math.max(0, Math.min(iw, bbox.x + bbox.w));
  const y0 = Math.max(0, Math.min(ih, bbox.y));
  const y1 = Math.max(0, Math.min(ih, bbox.y + bbox.h));
  if (x1 - x0 <= 0 || y1 - y0 <= 0) {
    return null;
  }
  return {
    u0: x0 / iw,
    su: (x1 - x0) / iw,
    v0: (ih - y1) / ih,
    sv: (y1 - y0) / ih
  };
}

// True when the measured body covers the item (frameless, no shadow): the
// identity state (crop identity, the quad covers the frame rect).
function bboxIsFull(bbox, itemWidth, itemHeight) {
  const iw = Coerce.finiteOr(itemWidth);
  const ih = Coerce.finiteOr(itemHeight);
  if (bbox === null || bbox === undefined || iw === null || ih === null) {
    return false;
  }
  return Math.abs(bbox.x) <= BBOX_IDENTITY_TOL && Math.abs(bbox.y) <= BBOX_IDENTITY_TOL && Math.abs(bbox.w - iw) <= BBOX_IDENTITY_TOL && Math.abs(bbox.h - ih) <= BBOX_IDENTITY_TOL;
}
