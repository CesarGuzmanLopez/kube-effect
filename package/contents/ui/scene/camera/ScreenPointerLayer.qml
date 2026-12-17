/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick

// qmllint: effect is the KWin effect context; cameraController/view are the
// runtime owners passed by ScreenView.
// qmllint disable unqualified missing-property

// Pointer interaction and focus-loss key release extracted from ScreenView.
// ScenePointer handles selection/expo/drag semantics; signals forward actions
// owned by ScreenView.
Item {
  id: layer

  property var view: null
  property var cameraController: null
  property var targetRoot: null
  property bool drawOnThisScreen: true
  property bool expoActive: false
  property bool scaleActive: false
  property bool dragMoveOn: false
  property bool requireCtrl: true
  property var windowModel: null
  property rect screenGeometry: Qt.rect(0, 0, 0, 0)
  property string screenName: ""
  property string activity: ""

  readonly property alias pointer: pointerNode
  readonly property int dropTargetNumber: pointerNode.dropTargetNumber

  signal faceClicked(var desktop)
  signal emptyClicked
  signal faceHovered(var desktop)
  signal exitRequested

  ScenePointer {
    id: pointerNode
    anchors.fill: parent
    visible: !(layer.scaleActive && layer.drawOnThisScreen)
    view: layer.view
    drawOnThisScreen: layer.drawOnThisScreen
    expoActive: layer.expoActive
    activeEffect: effect.activated === true
    dragMoveOn: layer.dragMoveOn
    requireCtrl: layer.requireCtrl
    windowModel: layer.windowModel
    screenGeometry: layer.screenGeometry
    screenName: layer.screenName
    activity: layer.activity
    onPressStarted: {
      if (layer.cameraController != null) {
        layer.cameraController.cancelInertia();
      }
    }
    onFaceClicked: desktop => layer.faceClicked(desktop)
    onEmptyClicked: layer.emptyClicked()
    onFaceHovered: desktop => layer.faceHovered(desktop)
    onExitRequested: layer.exitRequested()
  }

  // Focus loss must clear every axis. Item.activeFocus is unreliable here: a
  // child taking focus (the drag handler calls forceActiveFocus) steals it
  // permanently. Walk the activeFocusItem parent chain.
  function viewHasFocus() {
    const target = layer.targetRoot;
    if (target == null)
      return true;
    let item = layer.Window.window?.activeFocusItem ?? null;
    while (item != null) {
      if (item === target)
        return true;
      item = item.parent;
    }
    return false;
  }
  Connections {
    target: layer.Window.window
    function onActiveFocusItemChanged() {
      if (!layer.viewHasFocus() && layer.cameraController != null) {
        layer.cameraController.releaseKeys();
      }
    }
  }
}
