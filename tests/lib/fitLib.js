/* SPDX-FileCopyrightText: 2026 Cesar Guzman */
/* SPDX-License-Identifier: GPL-3.0-or-later */
.pragma library
.import "../../package/contents/ui/domain/common/constants/core.js" as Constants
.import "../../package/contents/ui/domain/interior/interiorGeometry.js" as Geometry
.import "../../package/contents/ui/domain/interior/interiorPlacement.js" as Placement

function makeVolume(shape, halfX, halfY, halfZ, facePlaneDistance, sheetGap, isSheet) {
  return {
    halfX: halfX,
    halfY: halfY,
    halfZ: halfZ,
    isSheet: isSheet === true,
    facePlaneDistance: facePlaneDistance,
    sheetGap: sheetGap,
    shape: shape
  };
}

function solidVolume(halfX, halfY, halfZ) {
  if (arguments.length === 0) {
    return makeVolume("polygon", 400, 225, 400, 400, 2, false);
  }
  return makeVolume("polygon", halfX, halfY, halfZ, halfX, 2, false);
}

function closeTo(t, actual, expected, tag) {
  t.verify(Number.isFinite(actual), tag + ": not finite (" + actual + ")");
  t.verify(Math.abs(actual - expected) <= 1e-9, tag + ": got " + actual + ", want " + expected);
}

// Qt.vector3d/Matrix4x4 are float32: compare with a 1e-3 tolerance.
function closeToQt(t, actual, expected, tag) {
  t.verify(Number.isFinite(actual), tag + ": not finite (" + actual + ")");
  t.verify(Math.abs(actual - expected) <= 1e-3, tag + ": got " + actual + ", want " + expected);
}

function verifyFinite(t, result, tag) {
  const values = [
    result.scale,
    result.fit,
    result.unitScale,
    result.rotationY,
    result.halfExtents.x,
    result.halfExtents.y,
    result.halfExtents.z,
    result.position.x,
    result.position.y,
    result.position.z
  ];
  for (let i = 0; i < values.length; ++i) {
    t.verify(Number.isFinite(values[i]), tag + " field " + i + " is " + values[i]);
  }
}

function checkExpected(t, result, expected, tag) {
  closeTo(t, result.scale, expected.scale, tag + " scale");
  closeTo(t, result.halfExtents.x, expected.hx, tag + " half.x");
  closeTo(t, result.halfExtents.y, expected.hy, tag + " half.y");
  closeTo(t, result.halfExtents.z, expected.hz, tag + " half.z");
  closeTo(t, result.position.x, expected.x, tag + " pos.x");
  closeTo(t, result.position.y, expected.y, tag + " pos.y");
  closeTo(t, result.position.z, expected.z, tag + " pos.z");
  closeTo(t, result.rotationY, expected.ry, tag + " rotationY");
  closeTo(t, result.fit, expected.fit, tag + " fit");
  closeTo(t, result.unitScale, expected.unit, tag + " unitScale");
}

// Reference fit math: the Interior.qml path, containFitScale and
// imageFitSize. Park rotation is modeled; the view-frame camera rotation is
// left to the caller as a render transform.
function legacy(bounds, volume, options) {
  const fit = Constants.INTERIOR_FIT * volume.halfY * 2 * Constants.modelScale(options.scaleMult);
  const unitScale = fit / 100;
  const mode = options.mode === "image" || options.mode === "preset" ? options.mode : "contain";
  let scale = 0;
  let halfX = 0;
  let halfY = 0;
  let halfZ = 0;
  if (mode === "preset") {
    scale = unitScale;
    halfX = fit / 2;
    halfY = fit / 2;
    halfZ = fit / 2;
  } else if (mode === "image") {
    const s = Placement.imageFitSize(fit, volume.halfX, bounds.width, bounds.height);
    const degenerate = bounds.width <= 0 || bounds.height <= 0;
    const w = degenerate ? 1 : bounds.width;
    const h = degenerate ? 1 : bounds.height;
    scale = Geometry.containFitScale(w, h, 0, 2 * volume.halfX, fit, 0);
    halfX = s.width / 2;
    halfY = s.height / 2;
    halfZ = fit / 2;
  } else {
    scale = Geometry.containFitScale(bounds.width, bounds.height, bounds.depth, 2 * volume.halfX, fit, 2 * volume.halfX);
    halfX = scale * bounds.width / 2;
    halfY = scale * bounds.height / 2;
    halfZ = scale * bounds.depth / 2;
  }
  const unitsX = Constants.interiorOffsetUnits(options.offsetUnitsX);
  const unitsY = Constants.interiorOffsetUnits(options.offsetUnitsY);
  const offX = Constants.interiorOffsetPx(options.offsetX, unitsX, volume.halfX);
  const offY = Constants.interiorOffsetPx(options.offsetY, unitsY, volume.halfY);
  const anchorX = Constants.interiorAnchorX(options.anchorX);
  const anchorY = Constants.interiorAnchorY(options.anchorY);
  const side = Constants.interiorSide(options.side);
  const baseX = Constants.interiorAnchorXOffset(anchorX, volume.halfX, halfX) + offX;
  const baseY = Constants.interiorAnchorYOffset(anchorY, volume.halfY, halfY) + offY;
  const baseZ = Constants.interiorZ(side, volume.isSheet, volume.facePlaneDistance, volume.sheetGap, halfZ);
  let position = {
    x: baseX,
    y: baseY,
    z: baseZ
  };
  let rotationY = 0;
  const frame = Constants.interiorFrame(options.frame);
  if (frame === Constants.InteriorFrame.Solid && !volume.isSheet && side === Constants.InteriorSide.Front) {
    const park = options.park === undefined || options.park === null ? 0 : Number(options.park);
    rotationY = Number.isFinite(park) ? park : 0;
    if (rotationY !== 0) {
      const radians = rotationY * Math.PI / 180;
      const sine = Math.sin(radians);
      const cosine = Math.cos(radians);
      position = {
        x: cosine * baseX + sine * baseZ,
        y: baseY,
        z: -sine * baseX + cosine * baseZ
      };
    }
  }
  return {
    scale: scale,
    halfExtents: {
      x: halfX,
      y: halfY,
      z: halfZ
    },
    position: position,
    rotationY: rotationY,
    fit: fit,
    unitScale: unitScale
  };
}

function verifyParity(t, actual, before, tag) {
  closeTo(t, actual.scale, before.scale, tag + " parity scale");
  closeTo(t, actual.halfExtents.x, before.halfExtents.x, tag + " parity half.x");
  closeTo(t, actual.halfExtents.y, before.halfExtents.y, tag + " parity half.y");
  closeTo(t, actual.halfExtents.z, before.halfExtents.z, tag + " parity half.z");
  closeTo(t, actual.position.x, before.position.x, tag + " parity pos.x");
  closeTo(t, actual.position.y, before.position.y, tag + " parity pos.y");
  closeTo(t, actual.position.z, before.position.z, tag + " parity pos.z");
  closeTo(t, actual.rotationY, before.rotationY, tag + " parity rotationY");
  closeTo(t, actual.fit, before.fit, tag + " parity fit");
  closeTo(t, actual.unitScale, before.unitScale, tag + " parity unitScale");
}

function frontOptions(park, frame, side, anchorX) {
  return {
    mode: "preset",
    scaleMult: 0.8,
    anchorX: anchorX === undefined ? 0 : anchorX,
    anchorY: 0,
    offsetX: 0,
    offsetY: 0,
    offsetUnitsX: 0,
    offsetUnitsY: 0,
    frame: frame === undefined ? 0 : frame,
    side: side === undefined ? 2 : side,
    park: park
  };
}
