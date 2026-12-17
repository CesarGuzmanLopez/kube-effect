/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import org.kde.kwin as KWinComponents

// qmllint: sceneView/targetScreen are runtime owners passed by ScreenView.
// qmllint disable unqualified missing-property

// Workspace desktop change listener for one output. KWin 6.7+ appends the
// output argument; older signatures leave it undefined and the refresh falls
// back to the global desktop. MultiScreen ignores the output filter so every
// synced output refreshes.
Connections {
  id: workspaceSync

  property var sceneView: null
  property var targetScreen: null
  property bool multiScreen: false
  // Root-object id is not visible inside Connections handlers on this Qt.
  property var self: workspaceSync
  target: KWinComponents.Workspace

  // Screen wrappers are recreated per query: match by output name, not by
  // object identity.
  function sameScreen(a, b) {
    if (a === b) {
      return true;
    }
    if (a == null || b == null) {
      return false;
    }
    const aName = a.name;
    return typeof aName === "string" && aName.length > 0 && aName === b.name;
  }

  function onCurrentDesktopChanged(previous, current, screen) {
    if (!self.multiScreen && screen !== undefined && !self.sameScreen(screen, self.targetScreen)) {
      return;
    }
    if (self.sceneView != null) {
      self.sceneView.handleWorkspaceDesktop();
    }
  }
}
