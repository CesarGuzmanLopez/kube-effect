/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick

// Pointer interaction for one ScreenView: the exit click on non-drawing
// outputs, face selection/empty click, expo hover focus (throttled pick) and
// the WindowDragMove handler. Extracted from ScreenView to keep it small and
// to own the throttling/click-vs-drag rules in one place.
Item {
  id: pointer

  property var view: null
  property bool drawOnThisScreen: true
  property bool expoActive: false
  property bool activeEffect: false
  property bool dragMoveOn: false
  property bool requireCtrl: true
  property var windowModel: null
  property rect screenGeometry: Qt.rect(0, 0, 0, 0)
  property string screenName: ""
  property string activity: ""
  // Throttle for expo hover picks (ms): at most one pick per 50 ms while the
  // pointer moves over faces without pressing.
  property double lastHoverMs: 0
  readonly property bool windowDragEnabled: pointer.dragMoveOn === true && pointer.activeEffect === true && pointer.drawOnThisScreen === true
  readonly property int dropTargetNumber: dragItem.targetNumber
  readonly property bool dragActive: dragItem.active

  signal pressStarted
  signal faceClicked(var desktop)
  signal emptyClicked
  signal faceHovered(var desktop)
  signal exitRequested

  function clearDrag() {
    dragItem.clear();
  }
  function resetHover() {
    pointer.lastHoverMs = 0;
  }

  // Exit on the outputs that do not draw the cube: the desktop stays usable.
  MouseArea {
    anchors.fill: parent
    enabled: !pointer.drawOnThisScreen
    onClicked: pointer.exitRequested()
  }

  // Drag a window onto another face when WindowDragMove is on; it does not
  // require WindowLayering (geometry resolution covers flat face picks).
  WindowDragHandler {
    id: dragItem
    anchors.fill: parent
    z: 1
    view: pointer.view
    windowModel: pointer.windowModel
    screenGeometry: pointer.screenGeometry
    screenName: pointer.screenName
    activity: pointer.activity
    dragMoveOn: pointer.dragMoveOn
    screenGate: pointer.drawOnThisScreen
    activated: pointer.activeEffect
    requireCtrl: pointer.requireCtrl
  }

  // Selection is a click: a press that moves more than 8 px is a rotation
  // (a MouseArea still reports clicked after the DragHandler turned). Hover
  // only updates the expo focus and never steals a press/drag.
  MouseArea {
    id: selectorArea

    anchors.fill: pointer
    enabled: pointer.drawOnThisScreen
    hoverEnabled: pointer.expoActive
    property real pressX: 0
    property real pressY: 0
    property bool dragged: false

    onPressed: mouse => {
      pointer.pressStarted();
      selectorArea.pressX = mouse.x;
      selectorArea.pressY = mouse.y;
      selectorArea.dragged = false;
    }
    onPositionChanged: mouse => {
      if (selectorArea.pressed) {
        if (Math.abs(mouse.x - selectorArea.pressX) > 8 || Math.abs(mouse.y - selectorArea.pressY) > 8) {
          selectorArea.dragged = true;
        }
        return;
      }
      if (!pointer.expoActive || dragItem.active) {
        return;
      }
      const now = Date.now();
      if (now - pointer.lastHoverMs < 50) {
        return;
      }
      pointer.lastHoverMs = now;
      const hit = pointer.view !== null && pointer.view !== undefined ? pointer.view.pick(mouse.x, mouse.y) : null;
      if (hit !== null && hit !== undefined && hit.objectHit !== null && hit.objectHit !== undefined) {
        const desktop = hit.objectHit.desktop;
        if (desktop !== null && desktop !== undefined) {
          pointer.faceHovered(desktop);
        }
      }
    }
    onReleased: mouse => {
      if (selectorArea.dragged) {
        return;
      }
      // Ctrl+click/drag belongs to WindowDragMove in the cube while enabled;
      // expo drags use plain Left so a plain click still selects a face.
      if (pointer.windowDragEnabled && !pointer.expoActive && (mouse.modifiers & Qt.ControlModifier)) {
        return;
      }
      const hit = pointer.view !== null && pointer.view !== undefined ? pointer.view.pick(mouse.x, mouse.y) : null;
      if (hit !== null && hit !== undefined && hit.objectHit !== null && hit.objectHit !== undefined) {
        const desktop = hit.objectHit.desktop;
        if (desktop !== null && desktop !== undefined) {
          pointer.faceClicked(desktop);
          return;
        }
      }
      pointer.emptyClicked();
    }
  }
}
