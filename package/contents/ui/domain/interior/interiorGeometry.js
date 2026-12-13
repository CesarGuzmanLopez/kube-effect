/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Pure contain-fit scale behind InteriorModel.qml (finiteOr lives in
// layerGeometry.js).

.import "../common/geometry/layerGeometry.js" as LayerGeometry

const finiteOr = LayerGeometry.finiteOr;

// Largest uniform scale keeping the post-fit bounds inside the box. Height
// is mandatory (bad sizeY/fitHeight answers 0 and the node stays invisible);
// X/Z drop out when their size or limit is not positive. ModelScale
// multiplies outside, through the fit* arguments.
function containFitScale(sizeX, sizeY, sizeZ, fitWidth, fitHeight, fitDepth) {
  const sy = finiteOr(sizeY);
  const fh = finiteOr(fitHeight);
  if (sy === null || sy <= 0 || fh === null || fh <= 0) {
    return 0;
  }
  let scale = fh / sy;
  const sx = finiteOr(sizeX);
  const fw = finiteOr(fitWidth);
  if (sx !== null && sx > 0 && fw !== null && fw > 0) {
    scale = Math.min(scale, fw / sx);
  }
  const sz = finiteOr(sizeZ);
  const fd = finiteOr(fitDepth);
  if (sz !== null && sz > 0 && fd !== null && fd > 0) {
    scale = Math.min(scale, fd / sz);
  }
  return scale;
}
