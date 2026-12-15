/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import org.kde.kwin as KWinComponents

import "../../domain/common/geometry/scaleLayout.js" as ScaleLayout
import "../../domain/common/keys.js" as ViewKeys

// qmllint: model.window is the dynamic WindowFilterModel role read through
// the Repeater's creation context; org.kde.kwin resolves via tools/kwin-stub.
// qmllint disable unqualified missing-property

// Scale window switcher: a 2D overview over the View3D listing every window
// of the current desktop/activity (filtered by screen unless MultiScreen asks
// for all outputs). Pure layout in domain/common/geometry/scaleLayout.js;
// activation/deactivation belongs to ScreenView.
Item {
  id: overlay

  property bool active: false
  property var desktop: null
  property string activity: ""
  property string screenName: ""
  property var windowModel: null
  property int selectedIndex: 0
  property real tileGap: 16
  property real margin: 40
  property var winAspects: []
  property var layoutData: ScaleLayout.scaleLayout(0, 0, 0, [], tileGap, margin)
  readonly property var rects: layoutData.rects
  readonly property int cols: layoutData.cols
  readonly property int rows: layoutData.rows
  readonly property int count: tileRepeater.count
  property double lastHoverMs: 0
  property string lastAspectKey: ""

  signal closeRequested
  signal windowActivated(var win)

  visible: active
  enabled: active
  z: 500

  function aspectOf(win) {
    if (win === null || win === undefined) {
      return 0;
    }
    const w = Number(win.width);
    const h = Number(win.height);
    return Number.isFinite(w) && Number.isFinite(h) && w > 0 && h > 0 ? w / h : 0;
  }

  function captionOf(win) {
    if (win === null || win === undefined) {
      return "";
    }
    const caption = win.caption;
    if (typeof caption === "string" && caption.length > 0) {
      return caption;
    }
    const resource = win.resourceClass;
    return typeof resource === "string" ? resource : "";
  }

  function rebuildLayout() {
    layoutData = ScaleLayout.scaleLayout(tileRepeater.count, width, height, winAspects, tileGap, margin);
  }

  function scheduleSync() {
    if (overlay.active) {
      syncTimer.restart();
    }
  }

  function syncTiles() {
    if (!overlay.active) {
      return;
    }
    const total = tileRepeater.count;
    const aspects = [];
    for (let i = 0; i < total; ++i) {
      const tile = tileRepeater.itemAt(i);
      aspects.push(tile !== null && tile !== undefined ? aspectOf(tile.srcWindow) : 0);
    }
    const key = String(total) + ":" + aspects.join(",");
    if (key !== overlay.lastAspectKey) {
      overlay.lastAspectKey = key;
      overlay.winAspects = aspects;
      overlay.rebuildLayout();
    }
    const safe = ScaleLayout.clampIndex(overlay.selectedIndex, total);
    if (overlay.selectedIndex !== safe) {
      overlay.selectedIndex = safe;
    }
  }

  function setSelected(index) {
    const safe = ScaleLayout.clampIndex(index, tileRepeater.count);
    if (safe >= 0 && safe !== overlay.selectedIndex) {
      overlay.selectedIndex = safe;
    }
  }

  function selectedWindow() {
    if (overlay.selectedIndex < 0 || overlay.selectedIndex >= tileRepeater.count) {
      return null;
    }
    const tile = tileRepeater.itemAt(overlay.selectedIndex);
    return tile !== null && tile !== undefined ? tile.srcWindow : null;
  }

  function activateSelected() {
    const win = overlay.selectedWindow();
    if (win !== null && win !== undefined) {
      overlay.windowActivated(win);
    }
  }

  // Key dispatch while the overview is open (keys.js scaleActionFor):
  // arrows/hjkl move on the grid, Tab cycles, Home/End jump, Enter activates
  // and Esc/O close the overview leaving the previous state intact.
  function handleKey(key, shift, autoRepeat) {
    const action = ViewKeys.scaleActionFor(key, shift, autoRepeat);
    if (action === ViewKeys.ScaleAction.None) {
      return false;
    }
    const total = overlay.count;
    switch (action) {
    case ViewKeys.ScaleAction.Close:
    case ViewKeys.ScaleAction.Toggle:
      if (!autoRepeat) {
        overlay.closeRequested();
      }
      return true;
    case ViewKeys.ScaleAction.Left:
      overlay.setSelected(ScaleLayout.stepIndex(overlay.selectedIndex, total, overlay.cols, overlay.rows, -1, 0));
      return true;
    case ViewKeys.ScaleAction.Right:
      overlay.setSelected(ScaleLayout.stepIndex(overlay.selectedIndex, total, overlay.cols, overlay.rows, 1, 0));
      return true;
    case ViewKeys.ScaleAction.Up:
      overlay.setSelected(ScaleLayout.stepIndex(overlay.selectedIndex, total, overlay.cols, overlay.rows, 0, -1));
      return true;
    case ViewKeys.ScaleAction.Down:
      overlay.setSelected(ScaleLayout.stepIndex(overlay.selectedIndex, total, overlay.cols, overlay.rows, 0, 1));
      return true;
    case ViewKeys.ScaleAction.Next:
      overlay.setSelected(ScaleLayout.cycleIndex(overlay.selectedIndex, total, 1));
      return true;
    case ViewKeys.ScaleAction.Prev:
      overlay.setSelected(ScaleLayout.cycleIndex(overlay.selectedIndex, total, -1));
      return true;
    case ViewKeys.ScaleAction.First:
      overlay.setSelected(ScaleLayout.firstIndex(total));
      return true;
    case ViewKeys.ScaleAction.Last:
      overlay.setSelected(ScaleLayout.lastIndex(total));
      return true;
    case ViewKeys.ScaleAction.Activate:
      overlay.activateSelected();
      return true;
    default:
      return false;
    }
  }

  onActiveChanged: {
    if (active) {
      lastHoverMs = 0;
      lastAspectKey = "";
      syncTimer.restart();
    }
  }
  onWidthChanged: overlay.rebuildLayout()
  onHeightChanged: overlay.rebuildLayout()

  // Dim veil over the cube behind: the 3D scene stays visible but subdued.
  Rectangle {
    anchors.fill: parent
    color: "#cc101010"
  }

  ListModel {
    id: emptyTiles
  }

  KWinComponents.WindowFilterModel {
    id: windowFilter
    activity: overlay.activity
    desktop: overlay.desktop
    screenName: overlay.screenName
    minimizedWindows: false
    windowModel: overlay.windowModel
  }

  Repeater {
    id: tileRepeater

    model: overlay.active && overlay.desktop !== null && overlay.desktop !== undefined && overlay.windowModel !== null && overlay.windowModel !== undefined ? windowFilter : emptyTiles

    Item {
      id: tile

      readonly property QtObject srcWindow: model.window
      property int tileIndex: index
      readonly property var tileRect: {
        const rects = overlay.rects;
        const i = tile.tileIndex;
        return i >= 0 && i < rects.length ? rects[i] : null;
      }
      visible: tile.srcWindow !== null && tile.srcWindow !== undefined
      x: tile.tileRect !== null ? tile.tileRect.x : 0
      y: tile.tileRect !== null ? tile.tileRect.y : 0
      width: tile.tileRect !== null ? tile.tileRect.width : 0
      height: tile.tileRect !== null ? tile.tileRect.height : 0
      z: overlay.selectedIndex === tile.tileIndex ? 1 : 0

      Component.onCompleted: overlay.scheduleSync()
      Component.onDestruction: overlay.scheduleSync()

      Rectangle {
        anchors.fill: parent
        radius: 4
        color: overlay.selectedIndex === tile.tileIndex ? "#263c4a" : "#1b1b1b"
        border.width: overlay.selectedIndex === tile.tileIndex ? 3 : 1
        border.color: overlay.selectedIndex === tile.tileIndex ? "#4fc3f7" : "#3a3a3a"

        KWinComponents.WindowThumbnail {
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: parent.top
          anchors.bottom: captionBar.top
          anchors.margins: 4
          wId: tile.srcWindow !== null && tile.srcWindow !== undefined ? tile.srcWindow.internalId : ""
        }

        Rectangle {
          id: captionBar

          anchors.left: parent.left
          anchors.right: parent.right
          anchors.bottom: parent.bottom
          height: Math.min(30, Math.max(18, parent.height * 0.18))
          color: "#dd000000"
          radius: 3

          Text {
            anchors.fill: parent
            anchors.leftMargin: 6
            anchors.rightMargin: 6
            text: overlay.captionOf(tile.srcWindow)
            color: "white"
            elide: Text.ElideRight
            verticalAlignment: Text.AlignVCenter
            font.pixelSize: Math.max(10, Math.min(16, Math.round(captionBar.height * 0.55)))
          }
        }
      }
    }
  }

  Connections {
    target: tileRepeater

    function onCountChanged() {
      overlay.scheduleSync();
    }
  }

  // Periodic resync catches window size/caption changes while the overview
  // is open (aspects feed the pure layout).
  Timer {
    id: syncTimer
    interval: 0
    onTriggered: overlay.syncTiles()
  }
  Timer {
    interval: 400
    running: overlay.active
    repeat: true
    onTriggered: overlay.syncTiles()
  }

  MouseArea {
    anchors.fill: parent
    z: 10
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton

    onPositionChanged: mouse => {
      const now = Date.now();
      if (now - overlay.lastHoverMs < 50) {
        return;
      }
      overlay.lastHoverMs = now;
      const index = ScaleLayout.indexAt(mouse.x, mouse.y, overlay.rects);
      if (index >= 0) {
        overlay.setSelected(index);
      }
    }
    onClicked: mouse => {
      const index = ScaleLayout.indexAt(mouse.x, mouse.y, overlay.rects);
      if (index >= 0) {
        overlay.setSelected(index);
        overlay.activateSelected();
      }
    }
  }
}
