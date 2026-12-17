/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Interior source bounds and placement: one fitInto call for the active
// source (active = one of preset/image/model), driving scale, fit, unitScale,
// halfExtents, position, rotationY and imageFitSize. Pure math lives in
// domain/interior/fit.js.

import QtQuick

import "../../domain/interior/fit.js" as Fit
import "../../scene/cube"

// qmllint: volume is the solid port and the model item is a dynamic holder.
// qmllint disable missing-property

QtObject {
  id: placed

  required property VolumePort volume

  property bool presetActive: false
  property bool imageActive: false
  property bool modelActive: false
  property bool imageReady: false
  property real imageWidth: 1
  property real imageHeight: 1
  property var modelItem: null
  property real scaleMult: 1
  property var anchorXRaw: null
  property var anchorYRaw: null
  property var offsetXRaw: null
  property var offsetYRaw: null
  property var offsetXUnitsRaw: null
  property var offsetYUnitsRaw: null
  property var frameRaw: null
  property var sideRaw: null
  property bool ownsVolume: false
  property bool viewFrame: true

  // Placement azimuth of the current face (-1 mid-sync answers 0): every star
  // panel is symmetric about its aim azimuth, so a front-parked object rides
  // the panel node. The view frame needs no extra rotation.
  readonly property real frontAzimuth: Fit.frontAzimuth(placed.volume)

  // Bounds: preset 100-unit mesh, image probe size, model post-fit extents
  // (zero keeps the anchors centered).
  readonly property var sourceBounds: {
    if (placed.presetActive) {
      return {
        width: 100,
        height: 100,
        depth: 100
      };
    }
    if (placed.imageActive) {
      return {
        width: placed.imageReady ? placed.imageWidth : 1,
        height: placed.imageReady ? placed.imageHeight : 1,
        depth: 0
      };
    }
    if (placed.modelActive) {
      const item = placed.modelItem;
      return {
        width: item !== null ? item.xExtent : 0,
        height: item !== null ? item.yExtent : 0,
        depth: item !== null ? item.zExtent : 0
      };
    }
    return {
      width: 0,
      height: 0,
      depth: 0
    };
  }
  readonly property var fitResult: {
    const mode = placed.presetActive ? "preset" : placed.imageActive ? "image" : "contain";
    return Fit.fitInto(placed.sourceBounds, placed.volume, {
      scaleMult: placed.scaleMult,
      mode: mode,
      anchorX: placed.anchorXRaw,
      anchorY: placed.anchorYRaw,
      offsetX: placed.offsetXRaw,
      offsetY: placed.offsetYRaw,
      offsetUnitsX: placed.offsetXUnitsRaw,
      offsetUnitsY: placed.offsetYUnitsRaw,
      frame: placed.frameRaw,
      side: placed.sideRaw,
      park: placed.frontAzimuth
    });
  }
  readonly property real fit: placed.fitResult.fit
  readonly property real unitScale: placed.fitResult.unitScale
  readonly property real fitScale: placed.fitResult.scale
  readonly property var halfExtents: placed.fitResult.halfExtents
  // Reported only: the front-park turn is already baked into the position.
  readonly property real rotationY: placed.ownsVolume ? 0 : placed.fitResult.rotationY
  readonly property vector3d placement: {
    const p = Fit.positionFor(placed.fitResult, placed.ownsVolume);
    return Qt.vector3d(p.x, p.y, p.z);
  }
  // Image footprint from the fit answer (Contain in the fit height, never
  // wider than the volume); zero while another source paints.
  readonly property size imageFitSize: {
    if (!placed.imageActive) {
      return Qt.size(0, 0);
    }
    return Qt.size(placed.halfExtents.x * 2, placed.halfExtents.y * 2);
  }
  // View frame turns the placement by the camera quaternion (fixed on
  // screen); the fixed frame and the front-park turn already ride the fit
  // answer. Own-volume sources stay at the volume origin.
  readonly property vector3d nodePosition: {
    if (placed.ownsVolume) {
      return Qt.vector3d(0, 0, 0);
    }
    if (placed.viewFrame) {
      return placed.volume.interiorCameraRotation.times(placed.placement);
    }
    return placed.placement;
  }
}
