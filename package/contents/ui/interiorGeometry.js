/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Pure interior fit geometry behind InteriorModel.qml: the contain-fit
// scale that keeps a file model inside the inner volume on ALL three axes.
// One responsibility per file (the arcGeometry.js / capGeometry.js pattern),
// no KWin or scene imports. The finite coercion is the single source in
// layerGeometry.js, aliased here like constants.js does.

.import "layerGeometry.js" as LayerGeometry

const finiteOr = LayerGeometry.finiteOr;

// Contain-fit scale for the file model: the LARGEST uniform scale whose
// post-fit bounds stay inside the available box on every axis, i.e.
//   min(fitHeight/sizeY, fitWidth/sizeX, fitDepth/sizeZ)
// restricted to the axes that actually constrain. The height axis is
// mandatory: a non-positive/non-finite sizeY or fitHeight answers 0 (the
// holder keeps the node invisible, never a half-scaled flash). The X and Z
// axes are optional: a non-positive limit leaves that axis unconstrained
// (the imageFitSize maxW convention) and a non-positive/non-finite size
// drops it (a flat model still fits by height). ModelScale is applied by
// the caller through fitHeight/fitWidth/fitDepth, never here.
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
