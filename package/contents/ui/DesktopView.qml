/*
    SPDX-FileCopyrightText: 2022 Vlad Zahorodnii <vlad.zahorodnii@kde.org>
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
*/

import QtQuick
import org.kde.kwin as KWinComponents

// qmllint: the Repeater delegate reads model roles through the view's
// creation context (unbound by KWin design). org.kde.kwin resolves via
// tools/kwin-stub.
// qmllint disable unqualified

// Flat grab of one desktop: one WindowThumbnail per row composited into
// the face's baseColorMap. layeredIds are released (wId = "")
// leaving transparent holes; the quads behind them live in WindowLayers,
// fed from the same window model, never from this grab.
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
  // Grab resolution LOD: the whole composite renders at this factor (1, 0.5
  // or 0.25). Item size, thumbnail positions and thumbnail sizes scale
  // together, so the face texture is still an exact copy of the face, only
  // smaller (the texture is stretched over the face plane).
  property real grabScale: 1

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

    KWinComponents.WindowThumbnail {
      readonly property QtObject srcWindow: model.window
      // internalId is a QUuid in KWin 6: the release value is "" (null
      // QUuid), which detaches the thumbnail and frees its capture; 0 is
      // not a valid null wId. Layered ids are released too (hole):
      // the quad behind carries the capture. Null rows guard x/y/z/visible.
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
      x: desktopView.grabX(srcWindow)
      y: desktopView.grabY(srcWindow)
      width: desktopView.grabWidth(srcWindow)
      height: desktopView.grabHeight(srcWindow)
      z: model.window !== null && model.window !== undefined ? model.window.stackingOrder : 0
      // A layered window is released from the grab TWICE: wId "" detaches the
      // capture and visible false removes the row from the composited face.
      // Detaching alone left the last painted frame in the face texture (the
      // window showed twice: frozen flat plus its 3D box).
      readonly property bool layered: model.window !== null && model.window !== undefined && desktopView.layeredIds[model.window.internalId] === true
      visible: model.window !== null && model.window !== undefined ? !model.window.minimized && !layered : false
    }
  }
}
