/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick

// qmllint: screenView/scaleView/sharedState are runtime owners passed by ScreenView; members resolve dynamically.
// qmllint disable unqualified missing-property

// MultiScreen mode/desktop/selection bridge.
Item {
  id: bridge

  visible: false
  property var sharedState: null
  property var screenView: null
  property var scaleView: null
  property bool multiScreen: false

  Connections {
    target: bridge.sharedState
    enabled: bridge.multiScreen && bridge.sharedState != null && bridge.screenView != null

    function onDesktopRevisionChanged() {
      bridge.screenView.handleSharedDesktop();
    }
    function onExpoActiveChanged() {
      bridge.screenView.applySharedExpo(bridge.sharedState.expoActive);
    }
    function onScaleActiveChanged() {
      bridge.screenView.applySharedScale(bridge.sharedState.scaleActive);
    }
    function onScaleSelectedIndexChanged() {
      if (bridge.screenView.scaleActive && bridge.scaleView != null && bridge.scaleView.selectedIndex !== bridge.sharedState.scaleSelectedIndex) {
        bridge.scaleView.selectedIndex = bridge.sharedState.scaleSelectedIndex;
      }
    }
  }

  Connections {
    target: bridge.scaleView
    enabled: bridge.multiScreen && bridge.sharedState != null && bridge.scaleView != null

    function onSelectedIndexChanged() {
      if (!bridge.scaleView.active) {
        return;
      }
      const index = bridge.scaleView.selectedIndex;
      if (index >= 0 && bridge.sharedState.scaleSelectedIndex !== index) {
        bridge.sharedState.scaleSelectedIndex = index;
      }
    }
  }
}
