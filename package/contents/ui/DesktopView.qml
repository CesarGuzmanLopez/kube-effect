/*
    SPDX-FileCopyrightText: 2022 Vlad Zahorodnii <vlad.zahorodnii@kde.org>

    SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
*/

import QtQuick
import org.kde.kwin as KWinComponents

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
  // id -> true of layered windows (WindowLayers snapshot); with the map
  // empty (WindowLayering off) every window keeps its id in the grab.
  property var layeredIds: ({})

  Repeater {
    id: thumbRepeater

    model: KWinComponents.WindowFilterModel {
      activity: KWinComponents.Workspace.currentActivity
      desktop: desktopView.desktop
      screenName: desktopView.screenName
      windowModel: KWinComponents.WindowModel {}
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
      x: model.window !== null && model.window !== undefined ? model.window.x - desktopView.screenGeometry.x : 0
      y: model.window !== null && model.window !== undefined ? model.window.y - desktopView.screenGeometry.y : 0
      z: model.window !== null && model.window !== undefined ? model.window.stackingOrder : 0
      visible: model.window !== null && model.window !== undefined ? !model.window.minimized : false
    }
  }

  // --- live tree introspection: thumbnail count and rows -------------------
  readonly property int thumbnailCount: thumbRepeater.count
  // Repeater (2D) exposes itemAt, not objectAt (Repeater3D's API).
  function thumbnailAt(i) {
    return thumbRepeater.itemAt(i);
  }
}
