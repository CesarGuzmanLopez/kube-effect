/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
*/

import QtQuick
import QtQuick3D

// Video 360 (Background == Video, Equirect + rotate): inside-out sphere on
// the camera POSITION but not its rotation, so the panorama turns with the
// view. QtQuick3D refuses a Texture.sourceItem as light probe, hence the
// sphere. Radius 50*100 = 5000 (inside clipFar, outside the cube); the dim
// sphere at scale 99 is the 360 veil (alpha = 1 - exposure, depth-tested).
Node {
  id: domeRoot

  required property bool painted
  required property real veil
  required property Item probeItem
  required property Camera viewCamera

  visible: painted

  Model {
    id: videoDome
    visible: domeRoot.painted
    source: "#Sphere"
    position: domeRoot.viewCamera.position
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
    id: videoDomeDim
    visible: domeRoot.painted && domeRoot.veil > 0.001
    source: "#Sphere"
    position: domeRoot.viewCamera.position
    scale: Qt.vector3d(99, 99, 99)
    materials: PrincipledMaterial {
      lighting: PrincipledMaterial.NoLighting
      cullMode: Material.FrontFaceCulling
      baseColor: "black"
      opacity: domeRoot.veil
    }
  }
}
