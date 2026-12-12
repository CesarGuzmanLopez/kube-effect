/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: CC0-1.0
*/

// Interior image branch: 2D billboard card plus its aspect probe and GPU
// texture. Single responsibility: the Image source nodes. Values arrive
// resolved (the controller stays in Interior.qml); the probe size, the
// texture and the card spin angle expose outward for placement and readout.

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

  // Interior 2D image: an unlit Blend #Rectangle (alpha PNGs stay
  // see-through). Facing is absolute, not frame-relative: Billboard =
  // normal to the camera; Rigid = the solid's own front (+Z at azimuth 0).
  Node {
    id: imagePivot
    visible: imageBranch.imageActive && imageBranch.screenVisible && imageBranch.fitWidth > 0
    // Fixed forces the billboard off too: nothing in the subtree ever
    // tracks the camera.
    rotation: !imageBranch.fixedFrame && imageBranch.facing === Constants.InteriorImageFacing.Billboard ? imageBranch.cameraRotation : Qt.quaternion(1, 0, 0, 0)
    // Spin rides every source: its own node inside the pose. Billboard
    // turns the card about the viewer's vertical axis (it faces away at
    // 90 deg, that IS the spin); Rigid spins in the solid's axes.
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

  // Aspect probe: decodes the filtered source at 64 px wide; the controller
  // reads only the ratio (the full-size Texture below is the visible map).
  // Probe and Texture load only while the Image source is active.
  Image {
    id: imageReader
    // Hidden outputs decode nothing: the probe follows the screen gate.
    source: imageBranch.imageActive && imageBranch.screenVisible ? imageBranch.imageSource : ""
    sourceSize.width: 64
    visible: false
    // A 2D image that cannot be decoded leaves the cube empty with no clue;
    // say so once per source instead.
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
  }
}
