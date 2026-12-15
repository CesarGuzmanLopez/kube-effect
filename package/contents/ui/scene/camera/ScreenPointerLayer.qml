/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick

// qmllint: effect is the KWin effect context; cameraController/view are the
// runtime owners passed by ScreenView.
// qmllint disable unqualified missing-property

// Pointer interaction and focus-loss key release of one ScreenView, extracted
// from ScreenView. The ScenePointer child keeps selection/expo/drag semantics;
// signals forward the ScreenView-owned actions.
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
      if (layer.cameraController !== null && layer.cameraController !== undefined) {
        layer.cameraController.cancelInertia();
      }
    }
    onFaceClicked: desktop => layer.faceClicked(desktop)
    onEmptyClicked: layer.emptyClicked()
    onFaceHovered: desktop => layer.faceHovered(desktop)
    onExitRequested: layer.exitRequested()
  }

  // A lost key must not leave the view turning: focus loss clears every axis.
  // Item.activeFocus is not enough: a child taking focus (the drag handler
  // calls forceActiveFocus) clears it and it never comes back, so the guard
  // reads the window's focus item and counts anything inside the view.
  function viewHasFocus() {
    const target = layer.targetRoot;
    if (target === null || target === undefined) {
      return true;
    }
    let item = layer.Window.window !== null && layer.Window.window !== undefined ? layer.Window.window.activeFocusItem : null;
    while (item !== null && item !== undefined) {
      if (item === target) {
        return true;
      }
      item = item.parent;
    }
    return false;
  }
  Connections {
    target: layer.Window.window
    function onActiveFocusItemChanged() {
      if (!layer.viewHasFocus() && layer.cameraController !== null && layer.cameraController !== undefined) {
        layer.cameraController.releaseKeys();
      }
    }
  }
}
