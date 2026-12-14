/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Pure interior fit and placement port: resolves source bounds inside a
// resolved inner volume and anchors/offsets the result in the selected frame.
// rotationY is in degrees (Cube.faceAzimuth and Qt Matrix4x4.rotate unit).
// The view-frame camera quaternion is a caller render transform; the port
// suppresses the front-park turn for View/Fixed as Interior.qml does today.

.import "../common/geometry/layerGeometry.js" as LayerGeometry
.import "../common/constants/interior.js" as InteriorConstants
.import "./interiorGeometry.js" as InteriorGeometry
.import "./interiorPlacement.js" as Placement

// bounds {width, height, depth}: measured source size in source units.
// volume {halfX, halfY, halfZ, isSheet, facePlaneDistance, sheetGap, shape}:
// resolved inner box; halfZ defaults to halfX (today's adapter keeps
// halfZ = halfX for the 2*halfX depth cap).
// options {heightRatio, scaleMult, mode, anchorX, anchorY, offsetX, offsetY,
// offsetUnitsX, offsetUnitsY, frame, side, park}: raw or resolved values from
// Interior.qml; mode is "contain" (default), "image" or "preset"; park is the
// front-park azimuth in degrees.
// Answer {scale, halfExtents, position, rotationY, fit, unitScale}; every
// number is finite (garbage answers 0 or the schema default, never NaN).
function fitInto(bounds, volume, options) {
  const finiteOr = LayerGeometry.finiteOr;
  const safe = value => {
    const number = finiteOr(value);
    return number === null ? 0 : number;
  };
  const b = bounds !== null && bounds !== undefined ? bounds : {};
  const v = volume !== null && volume !== undefined ? volume : {};
  const o = options !== null && options !== undefined ? options : {};

  const halfX = finiteOr(v.halfX);
  const halfY = finiteOr(v.halfY);
  const halfZInput = finiteOr(v.halfZ);
  const halfZ = halfZInput === null ? halfX : halfZInput;
  const isSheet = v.isSheet === true;
  const facePlaneDistance = finiteOr(v.facePlaneDistance);
  const sheetGap = finiteOr(v.sheetGap);
  const halfXValue = safe(halfX);
  const halfYValue = safe(halfY);

  const ratio = finiteOr(o.heightRatio);
  const heightRatio = ratio === null ? InteriorConstants.INTERIOR_FIT : ratio;
  const scaleMult = InteriorConstants.modelScale(o.scaleMult);
  const fitRaw = heightRatio * halfYValue * 2 * scaleMult;
  const fit = halfY !== null && halfY > 0 && fitRaw > 0 && Number.isFinite(fitRaw) ? fitRaw : 0;
  const unitScale = fit / 100;

  const mode = o.mode === "image" || o.mode === "preset" ? o.mode : "contain";
  let scale = 0;
  let spanX = 0;
  let spanY = 0;
  let spanZ = 0;
  if (mode === "preset") {
    // Built-in 100-unit mesh: fit/100, never capped by the wall span.
    scale = unitScale;
    spanX = fit / 2;
    spanY = fit / 2;
    spanZ = fit / 2;
  } else if (mode === "image") {
    let imgW = finiteOr(b.width);
    let imgH = finiteOr(b.height);
    if (imgW === null || imgH === null || imgW <= 0 || imgH <= 0) {
      imgW = 1;
      imgH = 1;
    }
    const widthLimit = halfX === null ? 0 : 2 * halfX;
    const size = Placement.imageFitSize(fit, halfXValue, imgW, imgH);
    scale = safe(InteriorGeometry.containFitScale(imgW, imgH, 0, widthLimit, fit, 0));
    spanX = safe(size.width / 2);
    spanY = safe(size.height / 2);
    spanZ = fit / 2;
  } else {
    const boundsW = Math.max(0, safe(b.width));
    const boundsH = Math.max(0, safe(b.height));
    const boundsD = Math.max(0, safe(b.depth));
    const widthLimit = halfX === null ? 0 : 2 * halfX;
    const depthLimit = halfZ === null ? 0 : 2 * halfZ;
    scale = safe(InteriorGeometry.containFitScale(boundsW, boundsH, boundsD, widthLimit, fit, depthLimit));
    spanX = safe(scale * boundsW / 2);
    spanY = safe(scale * boundsH / 2);
    spanZ = safe(scale * boundsD / 2);
  }

  const unitsX = InteriorConstants.interiorOffsetUnits(o.offsetUnitsX);
  const unitsY = InteriorConstants.interiorOffsetUnits(o.offsetUnitsY);
  const offX = safe(InteriorConstants.interiorOffsetPx(o.offsetX, unitsX, halfXValue));
  const offY = safe(InteriorConstants.interiorOffsetPx(o.offsetY, unitsY, halfYValue));
  const anchorX = InteriorConstants.interiorAnchorX(o.anchorX);
  const anchorY = InteriorConstants.interiorAnchorY(o.anchorY);
  const baseX = safe(InteriorConstants.interiorAnchorXOffset(anchorX, halfXValue, spanX) + offX);
  const baseY = safe(InteriorConstants.interiorAnchorYOffset(anchorY, halfYValue, spanY) + offY);
  const side = InteriorConstants.interiorSide(o.side);
  const baseZ = safe(InteriorConstants.interiorZ(side, isSheet, facePlaneDistance, sheetGap, spanZ));

  const frame = InteriorConstants.interiorFrame(o.frame);
  const viewFrame = frame === InteriorConstants.InteriorFrame.View;
  const fixedFrame = frame === InteriorConstants.InteriorFrame.Fixed;
  let rotationY = 0;
  let positionX = baseX;
  let positionY = baseY;
  let positionZ = baseZ;
  if (!viewFrame && !fixedFrame && !isSheet && side === InteriorConstants.InteriorSide.Front) {
    const park = finiteOr(o.park);
    rotationY = park === null ? 0 : park;
    if (rotationY !== 0) {
      const radians = rotationY * Math.PI / 180;
      const sine = safe(Math.sin(radians));
      const cosine = safe(Math.cos(radians));
      positionX = safe(cosine * baseX + sine * baseZ);
      positionZ = safe(-sine * baseX + cosine * baseZ);
    }
  }

  return {
    scale: scale,
    halfExtents: {
      x: spanX,
      y: spanY,
      z: spanZ
    },
    position: {
      x: positionX,
      y: positionY,
      z: positionZ
    },
    rotationY: rotationY,
    fit: fit,
    unitScale: unitScale
  };
}

// Front-park azimuth of the current face: -1 mid-sync (or garbage/missing
// data) answers 0, matching Interior.qml's pre-port binding.
function frontAzimuth(volume) {
  if (volume === null || volume === undefined) {
    return 0;
  }
  if (!Number.isInteger(volume.currentFaceIndex) || volume.currentFaceIndex < 0) {
    return 0;
  }
  if (typeof volume.faceAzimuth !== "function") {
    return 0;
  }
  const az = LayerGeometry.finiteOr(volume.faceAzimuth(volume.currentFaceIndex));
  return az === null ? 0 : az;
}

// Solid-frame position: own-volume sources (Atlantis and Christmas) anchor at
// the volume origin and ignore the fit answer; every other source takes the
// fit position. The view-frame camera quaternion stays a caller transform.
function positionFor(result, ownsVolume) {
  if (ownsVolume === true) {
    return {
      x: 0,
      y: 0,
      z: 0
    };
  }
  const safe = value => {
    const number = LayerGeometry.finiteOr(value);
    return number === null ? 0 : number;
  };
  const p = result !== null && result !== undefined && result.position !== null && result.position !== undefined ? result.position : {};
  return {
    x: safe(p.x),
    y: safe(p.y),
    z: safe(p.z)
  };
}
