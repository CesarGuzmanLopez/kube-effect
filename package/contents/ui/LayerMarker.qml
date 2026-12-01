/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
*/

import QtQuick
import QtQuick3D
import "layerGeometry.js" as LayerGeometry

// Diagnostic dot (WindowLayerMarker): unlit red MARKER_SIZE px
// square at the row centre (face.rowCenterX/Y), MARKER_Z in front of the
// ladder depth (face.depthOf). Opaque: it writes depth like real geometry,
// nearer layers occlude it. Own Repeater3D delegate: a quad child would
// inherit the row scale.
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
  source: "#Rectangle"
  position: Qt.vector3d(face.rowCenterX(win), face.rowCenterY(win), depth + LayerGeometry.MARKER_Z) // qmllint disable missing-property
  scale: Qt.vector3d(LayerGeometry.MARKER_SIZE / 100, LayerGeometry.MARKER_SIZE / 100, 1)
  materials: [
    PrincipledMaterial {
      lighting: PrincipledMaterial.NoLighting
      cullMode: Material.NoCulling
      alphaMode: PrincipledMaterial.Opaque
      baseColor: "#ff2222"
    }
  ]
}
