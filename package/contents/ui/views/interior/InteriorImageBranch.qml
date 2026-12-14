/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Interior image branch: the 2D billboard card plus its aspect probe and GPU
// texture. Values arrive resolved; probe size, texture and spin angle expose
// outward for placement and readout.

import QtQuick
import QtQuick3D

import "../../domain/common/constants/core.js" as Constants
import "../../scene/debug"

Node {
  id: imageBranch

  // --- inputs (resolved; bound by Interior.qml) -------------------------
  property bool imageActive: false
  property bool screenVisible: true
  property string imageSource: ""
  property real fitWidth: 1
  property real fitHeight: 1
  property bool fixedFrame: false
  property int facing: 0
  property quaternion cameraRotation: Qt.quaternion(1, 0, 0, 0)
  property bool spin: false
  property real spinCopyAngle: -1
  property Material imageMaterial: null

  // --- outputs -------------------------------------------------------------
  readonly property bool probeReady: imageReader.status === Image.Ready
  readonly property real probeW: imageReader.implicitWidth
  readonly property real probeH: imageReader.implicitHeight
  readonly property Texture texture: imageTexture
  readonly property real spinY: imageSpin.eulerRotation.y

  // Unlit Blend #Rectangle (alpha PNGs stay see-through). Facing is absolute:
  // Billboard follows the camera, Rigid keeps the solid's +Z.
  Node {
    id: imagePivot
    visible: imageBranch.imageActive && imageBranch.screenVisible && imageBranch.fitWidth > 0
    // Fixed also turns the billboard off.
    rotation: !imageBranch.fixedFrame && imageBranch.facing === Constants.InteriorImageFacing.Billboard ? imageBranch.cameraRotation : Qt.quaternion(1, 0, 0, 0)
    // Spin sits on its own node inside the pose: Billboard turns about the
    // viewer's vertical axis, Rigid in the solid's axes.
    SpinNode {
      id: imageSpin
      spinning: imageBranch.imageActive && imageBranch.spin
      copyAngle: imageBranch.spinCopyAngle
      Model {
        source: "#Rectangle"
        scale: Qt.vector3d(imageBranch.fitWidth / 100, imageBranch.fitHeight / 100, 1)
        pickable: false
        materials: imageBranch.imageMaterial
      }
    }
  }

  // Aspect probe: decodes the source at 64 px wide; the controller reads the
  // ratio only. Probe and Texture load while the source is active.
  Image {
    id: imageReader
    // Hidden outputs decode nothing.
    source: imageBranch.imageActive && imageBranch.screenVisible ? imageBranch.imageSource : ""
    sourceSize.width: 64
    visible: false
    // Say so once per source: an undecodable image leaves the cube empty.
    onStatusChanged: {
      if (status === Image.Error && imageBranch.imageActive && !imageBranch.imageWarned) {
        imageBranch.imageWarned = true;
        console.warn("kube-effect: 2D interior image failed to decode (" + imageBranch.imageSource + "); the interior stays empty. Check the path in the KCM");
      }
    }
  }
  property bool imageWarned: false
  // A corrected path must be able to warn again.
  onImageSourceChanged: imageBranch.imageWarned = false

  Texture {
    id: imageTexture
    source: imageBranch.imageActive && imageBranch.screenVisible ? imageBranch.imageSource : ""
    minFilter: Texture.Linear
    magFilter: Texture.Linear
    mipFilter: Texture.Linear
    generateMipmaps: true
  }
}
