/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick

import "../../domain/common/constants/core.js" as Constants
import "../../domain/common/geometry/layerGeometry.js" as LayerGeometry

// Animated opacities of one output (faces, window layers, sky dim), extracted
// from ScreenView. Raw config values arrive as properties so ScreenView stays
// the single effect.configuration reader.
Item {
  id: opacities
  width: 0
  height: 0

  property int shape: Constants.Shape.Polygon
  property bool cubeMoving: false
  property bool rotationTransparency: true
  property var faceOpacityValue: 1
  property var faceRotationOpacityValue: Constants.DEFAULT_FACE_ROTATION_OPACITY
  property var windowLayerRotationOpacityValue: Constants.DEFAULT_FACE_ROTATION_OPACITY
  property var faceFadeMsValue: 120
  property bool dimWhileRotating: false
  property var dimWhileRotatingAmount: Constants.DEFAULT_DIM_AMOUNT

  // Rest key, or rotation key while the cube moves (wheel zoom is not a turn).
  // Star panels overlap only in projection, but a transparent fade would still
  // make QtQuick3D sort per object and pop while turning: the star feeds 100
  // regardless of RotationTransparency.
  readonly property real faceRotationOpacity: opacities.shape === Constants.Shape.Star ? 100 : opacities.rotationTransparency ? opacities.faceRotationOpacityValue : opacities.faceOpacityValue
  property real faceOpacity: Constants.faceOpacity(opacities.faceOpacityValue, opacities.faceRotationOpacity, opacities.cubeMoving)
  Behavior on faceOpacity {
    NumberAnimation {
      duration: Constants.faceFadeDuration(opacities.faceFadeMsValue)
      easing.type: Easing.OutQuad
    }
  }
  // Own key (WindowLayerRotationOpacity); rest is 1, and the Mask threshold in
  // WindowLayers reads this value. RotationTransparency off keeps layers at 1.
  readonly property real layerRotationOpacity: opacities.rotationTransparency ? LayerGeometry.rotationOpacity(opacities.windowLayerRotationOpacityValue) : 1
  property real layerOpacity: Constants.faceOpacity(1, opacities.layerRotationOpacity, opacities.cubeMoving)
  Behavior on layerOpacity {
    NumberAnimation {
      duration: Constants.faceFadeDuration(opacities.faceFadeMsValue)
      easing.type: Easing.OutQuad
    }
  }
  // One dim amount for every path: hull veil, SkyBox probeExposure and the
  // video dome (1 - exposure), same 120 ms ramp.
  property real skyBoxExposure: Constants.skyBoxExposure(opacities.dimWhileRotating, opacities.cubeMoving, opacities.dimWhileRotatingAmount)
  Behavior on skyBoxExposure {
    NumberAnimation {
      duration: 120
      easing.type: Easing.OutQuad
    }
  }
  readonly property real videoDomeVeil: 1 - opacities.skyBoxExposure
}
