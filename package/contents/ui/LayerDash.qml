/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
*/

import QtQuick
import QtQuick3D
import "layerGeometry.js" as LayerGeometry

// Diagnostic diagonals (WindowLayerMarker): dotted lines from the
// row centre to the four row corners; a rim that misses the X reads as a
// different rect. The unit-square line mesh (face.dashMesh) scales with the
// window; DASH_Z keeps it in front of the dot (no z-fight). Unlit
// DefaultMaterial: its colour is diffuseColor — baseColor belongs to
// PrincipledMaterial, and a wrong property name fails the whole load.
Model {
  required property var model
  required property QtObject face
  readonly property QtObject win: model.window !== null && model.window !== undefined ? model.window : null
  // discards and ladder depth, shared with the quad.
  readonly property bool showLayer: LayerGeometry.layerVisible(win)
  readonly property real depth: face.depthOf(win) // qmllint disable missing-property

  visible: showLayer
  pickable: false
  castsShadows: false
  receivesShadows: false
  source: ""
  geometry: face.dashMesh // qmllint disable missing-property
  position: Qt.vector3d(face.rowCenterX(win), face.rowCenterY(win), depth + LayerGeometry.DASH_Z) // qmllint disable missing-property
  scale: Qt.vector3d(win !== null && win.width > 0 ? win.width / 100 : 1, win !== null && win.height > 0 ? win.height / 100 : 1, 1) // qmllint disable missing-property
  materials: [
    DefaultMaterial {
      lighting: DefaultMaterial.NoLighting
      diffuseColor: "#ffee00"
    }
  ]
}
