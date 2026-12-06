/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick

import "constants.js" as Constants

// Hull gradient layer (Background == Gradient). Linear = Rectangle+Gradient
// (no shader); radial = HullRadial.qml behind a Loader because QtQuick.Shapes
// is OPTIONAL: without it only that Loader errors and the linear
// gradient paints instead, warning once. Shapes over ShaderEffect:
// a shipped QML module, no .qsb compile step and no GL context of our own.
// Rotation: Fixed still, FollowCube/Inverse turn the linear layer
// with a Rotation transform over a diagonal-sized Rectangle; a centred radial
// cannot show turning, so it orbits its FOCAL point instead (focalDistance).
Item {
  id: root

  property color firstColor: "#000000"
  property color secondColor: "#000000"
  property int gradientStop: 50
  property int gradientType: Constants.BackgroundGradientType.LinearVertical
  property int gradientRotation: Constants.BackgroundGradientRotation.Fixed
  // Camera yaw in degrees, pushed by ScreenView as a plain property: the
  // layer must not walk up the scene graph itself (no expensive bindings).
  property real yaw: 0

  // Turn angle; 0 = still. A yaw jump +180 -> -180 is harmless:
  // the pattern is invariant under 360°.
  readonly property real rotationAngle: Constants.gradientRotationAngle(root.gradientRotation, root.yaw)
  readonly property real rotationRadians: root.rotationAngle * Math.PI / 180

  // One warning per session is enough: Loader.Error sticks anyway.
  property bool radialWarned: false

  // Linear layer: diagonal-sized and centred so turning never exposes
  // corners; the oversizing costs fill rate at non-zero angles.
  readonly property real diagonal: Math.hypot(root.width, root.height)
  readonly property bool horizontalGradient: root.gradientType === Constants.BackgroundGradientType.LinearHorizontal
  // Stop margin from the visible span of the turned layer (constants.js):
  // keeps Fixed's look instead of showing only the middle band.
  readonly property real stopMargin: Constants.gradientStopMargin(root.width, root.height, root.rotationAngle, root.horizontalGradient)

  // Radial focal orbit: 0.25 * max(w, h) while following; Fixed and unknown
  // modes (hand-edited kwinrc) leave the focal point dead centre.
  readonly property bool gradientFollows: Constants.gradientFollows(root.gradientRotation)
  readonly property real focalDistance: root.gradientFollows ? 0.25 * Math.max(root.width, root.height) : 0

  // Stop clamped 0..100 by constants.js (both gradients share it): garbage
  // falls back to the schema default 50, never NaN.
  readonly property real stopPosition: Constants.gradientStopPosition(root.gradientStop)

  Rectangle {
    id: linearBackground
    anchors.centerIn: parent
    width: root.diagonal
    height: root.diagonal
    // Also the fallback while/after a failed HullRadial load (no Shapes).
    visible: root.gradientType !== Constants.BackgroundGradientType.Radial || radialLoader.status === Loader.Error
    gradient: Gradient {
      orientation: root.horizontalGradient ? Gradient.Horizontal : Gradient.Vertical
      // Stops live in 0..1 of the oversized rectangle: the visible area is
      // the middle band [stopMargin, 1 - stopMargin], so the three stops
      // are mapped into it (outside the band the first/last colour stays).
      GradientStop {
        position: root.stopMargin
        color: root.firstColor
      }
      GradientStop {
        position: root.stopMargin + (1 - 2 * root.stopMargin) * root.stopPosition
        color: root.secondColor
      }
      GradientStop {
        position: 1 - root.stopMargin
        color: root.secondColor
      }
    }
    transform: Rotation {
      origin.x: linearBackground.width / 2
      origin.y: linearBackground.height / 2
      angle: root.rotationAngle
    }
  }

  Loader {
    id: radialLoader
    anchors.fill: parent
    // Only Shapes consumer: lazy Loader, never a top-level import.
    // On Error linearBackground paints the linear gradient, warning once.
    active: root.gradientType === Constants.BackgroundGradientType.Radial
    source: "HullRadial.qml"
    onStatusChanged: {
      if (status === Loader.Error && !root.radialWarned) {
        root.radialWarned = true;
        console.warn("kube-effect: QtQuick.Shapes unavailable; painting the linear gradient instead of the radial one");
      }
    }
    onLoaded: {
      // Bind, not assign: the KCM can change colours/rotation while loaded.
      item.firstColor = Qt.binding(() => root.firstColor); // qmllint disable missing-property
      item.secondColor = Qt.binding(() => root.secondColor); // qmllint disable missing-property
      item.stopPosition = Qt.binding(() => root.stopPosition); // qmllint disable missing-property
      item.focalDistance = Qt.binding(() => root.focalDistance); // qmllint disable missing-property
      item.rotationRadians = Qt.binding(() => root.rotationRadians); // qmllint disable missing-property
    }
  }
}
