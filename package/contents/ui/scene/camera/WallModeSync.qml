/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import "../../domain/common/windowDrag.js" as WindowDrag

// qmllint: effect is the KWin effect context; the owners passed by ScreenView
// resolve dynamically.
// qmllint disable unqualified missing-property

// WallMode live desktop navigation: when the selected wall cell changes while
// the wall is open (not expo), switch the output's desktop to that cell
// without closing the effect. Arrows/hjkl, Tab, Home/End, wheel-rotate,
// gestures and drag-snap all end in WallController.selectIndex, so one signal
// covers every input.
Item {
  id: sync

  visible: false
  width: 0
  height: 0

  property var cameraController: null
  property var screenCube: null
  property var workspace: null
  property bool followShared: false
  // Root-object id is not visible inside Connections handlers on this Qt.
  property var self: sync

  function syncSelectedDesktop() {
    const camera = sync.cameraController;
    const cube = sync.screenCube;
    const space = sync.workspace;
    if (camera === null || camera === undefined || cube === null || cube === undefined || space === null || space === undefined) {
      return;
    }
    if (!effect.activated || sync.followShared || !cube.wallMode || cube.expoActive) {
      return;
    }
    const index = camera.wallSelectedIndex;
    if (index < 0 || cube.currentFaceIndex < 0) {
      return;
    }
    const desktop = cube.wallCellDesktop(index);
    if (desktop === null || desktop === undefined) {
      return;
    }
    if (space.currentDesktop === null || space.currentDesktop === undefined) {
      space.refreshCurrentDesktop();
    }
    if (WindowDrag.sameDesktop(desktop, space.currentDesktop)) {
      return;
    }
    space.setDesktopKeepOpen(desktop);
  }

  Connections {
    target: sync.cameraController
    enabled: sync.cameraController !== null && sync.cameraController !== undefined

    function onWallSelectedIndexChanged() {
      sync.syncSelectedDesktop();
    }
  }
}
