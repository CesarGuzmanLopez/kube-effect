/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import QtQuick3D

// Video 360 (Equirect + rotate): inside-out sphere centered on the camera
// position but not its rotation, so the camera turns inside the panorama.
// QtQuick3D refuses a Texture.sourceItem as light probe, hence the sphere.

// Scale 100 on a 50-unit sphere: inside clipFar, outside the cube. The dim
// sphere just inside (scale 99) is the 360 veil, alpha = 1 - exposure.
Node {
  id: domeRoot

  required property bool painted
  required property real veil
  required property Item probeItem
  required property Camera viewCamera
  // BackgroundSpin phase (turns 0..1): rotates the sphere around the camera.
  required property real spinPhase

  visible: painted

  Model {
    visible: domeRoot.painted
    source: "#Sphere"
    position: domeRoot.viewCamera.position
    eulerRotation.y: -domeRoot.spinPhase * 360
    scale: Qt.vector3d(100, 100, 100)
    materials: PrincipledMaterial {
      lighting: PrincipledMaterial.NoLighting
      cullMode: Material.FrontFaceCulling
      baseColorMap: Texture {
        sourceItem: domeRoot.probeItem
      }
    }
  }

  Model {
    visible: domeRoot.painted && domeRoot.veil > 0.001
    source: "#Sphere"
    position: domeRoot.viewCamera.position
    scale: Qt.vector3d(99, 99, 99)
    materials: PrincipledMaterial {
      lighting: PrincipledMaterial.NoLighting
      cullMode: Material.FrontFaceCulling
      baseColor: "black"
      opacity: domeRoot.veil
      alphaMode: PrincipledMaterial.Blend
    }
  }
}
