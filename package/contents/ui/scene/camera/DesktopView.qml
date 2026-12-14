/*
    SPDX-FileCopyrightText: 2022 Vlad Zahorodnii <vlad.zahorodnii@kde.org>
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import org.kde.kwin as KWinComponents

// qmllint: the Repeater delegate reads model roles through the view's
// creation context (unbound by KWin design). org.kde.kwin resolves via
// tools/kwin-stub.
// qmllint disable unqualified

// Flat grab of one desktop: one WindowThumbnail per row composited into
// the face's baseColorMap. Layered ids are released (wId = "") leaving
// holes; their quads live in WindowLayers, never in this grab.
Item {
  id: desktopView

  required property QtObject desktop
  // Screen identity passed down explicitly: dynamic scope would
  // break silently on hierarchy changes and qmllint cannot see it.
  required property string screenName
  required property rect screenGeometry
  // Shared global window list from Cube (via CubeFace); the filter below reads
  // it instead of owning a per-face WindowModel.
  property var windowModel: null
  // id -> true of layered windows (WindowLayers snapshot); with the map
  // empty (WindowLayering off) every window keeps its id in the grab.
  property var layeredIds: ({})
  // Grab resolution LOD (1, 0.5 or 0.25): item size, positions and thumbnail
  // sizes scale together, so the grab stays an exact copy of the face, only
  // smaller (the texture is stretched over the face plane).
  property real grabScale: 1
  // Diagnostic frames: blue desktop border here, green window borders on
  // the grab thumbnails below (and on LayerQuad for layered windows).
  property bool diagnosticFrame: false

  // Grab-space placement: one factor for every thumbnail, so nothing drifts
  // at a reduced resolution. Null rows guard x/y/size.
  function grabX(win) {
    return win !== null && win !== undefined ? (win.x - desktopView.screenGeometry.x) * desktopView.grabScale : 0;
  }
  function grabY(win) {
    return win !== null && win !== undefined ? (win.y - desktopView.screenGeometry.y) * desktopView.grabScale : 0;
  }
  function grabWidth(win) {
    return win !== null && win !== undefined ? win.width * desktopView.grabScale : 0;
  }
  function grabHeight(win) {
    return win !== null && win !== undefined ? win.height * desktopView.grabScale : 0;
  }

  Repeater {
    id: thumbRepeater

    model: KWinComponents.WindowFilterModel {
      activity: KWinComponents.Workspace.currentActivity // qmllint disable missing-property
      desktop: desktopView.desktop
      screenName: desktopView.screenName
      windowModel: desktopView.windowModel
    }

    Item {
      readonly property QtObject srcWindow: model.window
      // A layered window is released from the grab TWICE: wId "" detaches
      // the capture, visible false removes the row; detaching alone would
      // keep the last painted frame frozen inside the face texture.
      readonly property bool layered: model.window !== null && model.window !== undefined && desktopView.layeredIds[model.window.internalId] === true
      x: desktopView.grabX(srcWindow)
      y: desktopView.grabY(srcWindow)
      width: desktopView.grabWidth(srcWindow)
      height: desktopView.grabHeight(srcWindow)
      z: model.window !== null && model.window !== undefined ? model.window.stackingOrder : 0
      visible: model.window !== null && model.window !== undefined ? !model.window.minimized && !layered : false

      KWinComponents.WindowThumbnail {
        anchors.fill: parent
        // internalId is a QUuid in KWin 6: "" (null QUuid) detaches the
        // thumbnail and frees its capture; 0 is not a valid null wId. Layered
        // ids are released too: the quad behind carries the capture.
        wId: {
          const win = model.window;
          if (win === null || win === undefined) {
            return "";
          }
          const id = win.internalId;
          if (desktopView.layeredIds[id] === true) {
            return "";
          }
          return id;
        }
      }

      // Diagnostic: green window border and purple X, inside the grab so
      // they turn with the cube face.
      Rectangle {
        anchors.fill: parent
        color: "transparent"
        border.color: "#00ff00"
        border.width: Math.max(1, 2 * desktopView.grabScale)
        visible: desktopView.diagnosticFrame
        z: 1
      }

      Rectangle {
        anchors.centerIn: parent
        width: Math.sqrt(parent.width * parent.width + parent.height * parent.height)
        height: Math.max(1, 2 * desktopView.grabScale)
        color: "#800080"
        rotation: Math.atan2(parent.height, parent.width) * 180 / Math.PI
        visible: desktopView.diagnosticFrame
        z: 2
      }

      Rectangle {
        anchors.centerIn: parent
        width: Math.sqrt(parent.width * parent.width + parent.height * parent.height)
        height: Math.max(1, 2 * desktopView.grabScale)
        color: "#800080"
        rotation: -Math.atan2(parent.height, parent.width) * 180 / Math.PI
        visible: desktopView.diagnosticFrame
        z: 2
      }
    }
  }

  // Diagnostic: blue desktop border, last child so it paints over the grab
  // thumbnails; inside the grab texture, so it turns with the cube face.
  Rectangle {
    anchors.fill: parent
    color: "transparent"
    border.color: "#0000ff"
    border.width: Math.max(1, 2 * desktopView.grabScale)
    visible: desktopView.diagnosticFrame
    z: 9999
  }
}
