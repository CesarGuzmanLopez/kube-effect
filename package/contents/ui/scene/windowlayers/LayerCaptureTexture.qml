/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// One WindowThumbnail capture per window layer, shared by the front material,
// the slab walls and the optional wobble material. The crop transform follows
// the calibrated visible-body box (texUv) and the diagnostic border/X ride
// inside the source item so they bend with the quad.

import QtQuick
import QtQuick3D
import org.kde.kwin as KWinComponents

// qmllint: win is a KWin Window and its members are resolved dynamically.
// qmllint disable missing-property

Texture {
  id: capture

  property var win: null
  property bool showLayer: false
  property bool cropped: false
  property var texUv: null
  property bool diagnosticFrame: false
  signal resized

  // Crop normalised to the Texture transform (identity while
  // pending/failed/full); bboxToUv flips V for the bottom-left origin.
  positionU: capture.cropped ? capture.texUv.u0 : 0
  scaleU: capture.cropped ? capture.texUv.su : 1
  positionV: capture.cropped ? capture.texUv.v0 : 0
  scaleV: capture.cropped ? capture.texUv.sv : 1
  // HUD item size and implicit size of the thumbnail item.
  readonly property size itemSize: Qt.size(thumbItem.width, thumbItem.height)
  readonly property size implicitSize: Qt.size(thumbItem.implicitWidth, thumbItem.implicitHeight)

  sourceItem: Item {
    id: thumbWrap
    width: capture.win !== null && capture.win.width > 0 ? capture.win.width : 1
    height: capture.win !== null && capture.win.height > 0 ? capture.win.height : 1

    KWinComponents.WindowThumbnail {
      id: thumbItem
      anchors.fill: parent
      wId: capture.showLayer && capture.win !== null ? capture.win.internalId : ""
    }

    Rectangle {
      anchors.fill: parent
      color: "transparent"
      border.color: "#00ff00"
      border.width: 2
      visible: capture.diagnosticFrame
      z: 1
    }

    Rectangle {
      anchors.centerIn: parent
      width: Math.sqrt(parent.width * parent.width + parent.height * parent.height)
      height: 2
      color: "#800080"
      rotation: Math.atan2(parent.height, parent.width) * 180 / Math.PI
      visible: capture.diagnosticFrame
      z: 2
    }

    Rectangle {
      anchors.centerIn: parent
      width: Math.sqrt(parent.width * parent.width + parent.height * parent.height)
      height: 2
      color: "#800080"
      rotation: -Math.atan2(parent.height, parent.width) * 180 / Math.PI
      visible: capture.diagnosticFrame
      z: 2
    }
  }

  Connections {
    target: thumbItem
    function onWidthChanged() {
      capture.resized();
    }
    function onHeightChanged() {
      capture.resized();
    }
  }
}
