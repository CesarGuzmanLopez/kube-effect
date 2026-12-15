/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick

// qmllint: screenView/scaleView/sharedState are runtime owners passed by
// ScreenView; their members are resolved dynamically.
// qmllint disable unqualified missing-property

// MultiScreen mode/desktop/selection bridge: applies sharedState changes to
// this ScreenView/ScaleView and publishes the overview selection back.
Item {
  id: bridge

  visible: false
  property var sharedState: null
  property var screenView: null
  property var scaleView: null
  property bool multiScreen: false

  Connections {
    target: bridge.sharedState
    enabled: bridge.multiScreen && bridge.sharedState !== null && bridge.sharedState !== undefined && bridge.screenView !== null && bridge.screenView !== undefined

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
      if (bridge.screenView.scaleActive && bridge.scaleView !== null && bridge.scaleView !== undefined && bridge.scaleView.selectedIndex !== bridge.sharedState.scaleSelectedIndex) {
        bridge.scaleView.selectedIndex = bridge.sharedState.scaleSelectedIndex;
      }
    }
  }

  Connections {
    target: bridge.scaleView
    enabled: bridge.multiScreen && bridge.sharedState !== null && bridge.sharedState !== undefined && bridge.scaleView !== null && bridge.scaleView !== undefined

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
