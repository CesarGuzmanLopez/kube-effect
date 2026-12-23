/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick3D

import "../../domain/common/geometry/labelLayout.js" as LabelLayout

// Desktop label of one face: a small quad coplanar with the face, slightly in
// front (no Z-fight), at the chosen edge (Top/Center/Bottom), built from a
// Texture whose sourceItem is a live Text. pickable false keeps the face
// click target; opacity follows the face so it fades with RotationTransparency
// and multiplies the user opacity percent.
Node {
  id: labelRoot

  required property string text
  required property size faceSize
  required property real faceOpacity
  // LOD alpha multiplier (default 1: identical to faceOpacity alone).
  property real labelOpacity: 1
  // Placement (0 Top, 1 Center, 2 Bottom), size (50..300 %) and opacity
  // (0..100 %), resolved upstream in ScreenCube/Cube.
  property int labelPosition: 0
  property real sizePercent: 100
  property real opacityPercent: 100

  readonly property var labelLayout: LabelLayout.labelLayout(faceSize, sizePercent, labelPosition)
  readonly property real labelOpacityFactor: LabelLayout.opacityFactor(opacityPercent)
  readonly property real effectiveOpacity: labelRoot.faceOpacity * labelRoot.labelOpacity * labelRoot.labelOpacityFactor

  // Single visibility gate: text set, node shown and alpha above threshold.
  readonly property bool labelShown: labelRoot.visible && labelRoot.text.length > 0 && labelRoot.effectiveOpacity > 0.011
  // Offscreen capture item for the label texture, detached from the Texture
  // while hidden so no label capture stays alive when DesktopLabels is off,
  // LOD hides it or the face is not drawn.
  // Texture.sourceItem makes QtQuick3D force ItemIsFocusScope on the root
  // before it can hold children in a window: create the Text child only after
  // construction, on Component.onCompleted, so the capture root starts empty.
  property Item labelSource: Rectangle {
    width: Math.max(1, Math.round(labelRoot.labelWidth))
    height: Math.max(1, Math.round(labelRoot.labelHeight))
    radius: height * 0.25
    color: Qt.rgba(0, 0, 0, 0.6)
  }
  Component {
    id: labelTextComponent
    Text {
      anchors.fill: parent
      anchors.leftMargin: parent.height * 0.18
      anchors.rightMargin: parent.height * 0.18
      text: labelRoot.text
      color: "white"
      font.pixelSize: labelRoot.labelFontPixelSize
      font.bold: true
      horizontalAlignment: Text.AlignHCenter
      verticalAlignment: Text.AlignVCenter
      elide: Text.ElideRight
    }
  }
  Component.onCompleted: labelTextComponent.createObject(labelRoot.labelSource)

  readonly property real labelHeight: labelLayout.height
  readonly property real labelWidth: labelLayout.width
  readonly property real labelFontPixelSize: labelLayout.fontPixelSize
  readonly property real depthOffset: labelLayout.depthOffset

  Model {
    visible: labelRoot.labelShown
    source: "#Rectangle"
    pickable: false
    castsShadows: false
    receivesShadows: false
    scale: Qt.vector3d(labelRoot.labelWidth / 100, labelRoot.labelHeight / 100, 1)
    position: Qt.vector3d(0, labelRoot.labelLayout.y, labelRoot.depthOffset)
    materials: [
      PrincipledMaterial {
        lighting: PrincipledMaterial.NoLighting
        // Two-sided: the label must stay readable from behind/interior views.
        cullMode: Material.NoCulling
        alphaMode: PrincipledMaterial.Blend
        opacity: labelRoot.effectiveOpacity
        baseColorMap: Texture {
          sourceItem: labelRoot.labelShown ? labelRoot.labelSource : null
        }
      }
    ]
  }
}
