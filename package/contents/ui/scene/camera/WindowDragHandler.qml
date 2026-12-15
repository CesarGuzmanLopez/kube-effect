/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import org.kde.kwin as KWinComponents

import "../../domain/common/windowDrag.js" as WindowDrag

// qmllint: view is the View3D pick source passed by ScreenView; pick result
// objects expose window/desktop dynamically (desktop/window properties set by
// LayerQuad/SlabWall/CubeFace).
// qmllint disable unqualified missing-property

// Drag a window onto another face (WindowDragMove), with or without
// WindowLayering. In the cube Ctrl+Left is required so it stays disjoint from
// the NoModifier orbit and wheel; in expo requireCtrl is false and a plain
// drag moves the window. A layered pick carries its window directly; a face
// pick maps uvPosition through the face screen rect and resolves the topmost
// window of that desktop/activity/screen from the shared WindowModel. The
// hovered face is highlighted through targetNumber; the drop calls
// Workspace.windowToDesktops inside try/catch and warns once with
// "kube-effect:" when the API is missing.
Item {
  id: dragRoot

  required property var view
  property bool dragMoveOn: false
  property bool screenGate: true
  property bool activated: true
  // Cube holds Ctrl (orbit uses NoModifier); expo uses plain drag.
  property bool requireCtrl: true
  // Shared Cube WindowModel and the face screen identity for geometry picks.
  property var windowModel: null
  property rect screenGeometry: Qt.rect(0, 0, 0, 0)
  property string screenName: ""
  property string activity: ""
  // Not named enabled: that would override Item.enabled (runtime warning).
  readonly property bool dragEnabled: WindowDrag.isEnabled(dragRoot.dragMoveOn, dragRoot.screenGate, dragRoot.activated)
  // Hovered target desktop number, -1 when none; Cube tints that face.
  property int targetNumber: -1
  property bool active: false
  // Set by DragHandler.canceled: a canceled gesture never drops, even when the
  // cancel signal arrives before activeChanged(false).
  property bool canceled: false
  property var dragWindow: null
  property QtObject sourceDesktop: null
  property QtObject targetDesktop: null
  property bool warned: false

  function pick(x, y) {
    if (dragRoot.view === null || dragRoot.view === undefined) {
      return null;
    }
    return dragRoot.view.pick(x, y);
  }

  // Live Windows of the shared model (the same rows WindowFilterModel sees).
  // Read at pick time, so moves/resizes/stacking changes are always current.
  function windowList() {
    const out = [];
    const count = Math.max(0, windowRepeater.count);
    for (let i = 0; i < count; ++i) {
      const row = windowRepeater.itemAt(i);
      if (row !== null && row !== undefined && row.win !== null && row.win !== undefined) {
        out.push(row.win);
      }
    }
    return out;
  }

  // Layered hit -> its window; face hit -> top window under the UV point.
  function resolveSource(hit) {
    return WindowDrag.resolveDragSource(hit, dragRoot.windowList(), {
      screenGeometry: dragRoot.screenGeometry,
      screenName: dragRoot.screenName,
      activity: dragRoot.activity
    });
  }

  function updateAt(x, y) {
    if (!dragRoot.active) {
      return;
    }
    const hit = dragRoot.pick(x, y);
    const target = WindowDrag.dropTarget(hit, dragRoot.sourceDesktop);
    dragRoot.targetDesktop = target;
    dragRoot.targetNumber = target !== null ? WindowDrag.desktopNumber(target) : -1;
  }

  function beginAt(x, y) {
    const hit = dragRoot.pick(x, y);
    const source = dragRoot.resolveSource(hit);
    if (source === null || source.win === null || source.win === undefined) {
      return;
    }
    dragRoot.canceled = false;
    dragRoot.active = true;
    dragRoot.dragWindow = source.win;
    dragRoot.sourceDesktop = source.desktop;
    dragRoot.updateAt(x, y);
  }

  function applyDrop() {
    const win = dragRoot.dragWindow;
    const target = dragRoot.targetDesktop;
    if (dragRoot.canceled || win === null || win === undefined || target === null || target === undefined) {
      return;
    }
    if (!WindowDrag.canMoveWindow(dragRoot.sourceDesktop, target)) {
      return;
    }
    try {
      const workspace = KWinComponents.Workspace; // qmllint disable missing-property
      if (typeof workspace.windowToDesktops !== "function") {
        throw new Error("windowToDesktops unavailable");
      }
      workspace.windowToDesktops(win, [target]);
    } catch (error) {
      if (!dragRoot.warned) {
        dragRoot.warned = true;
        console.warn("kube-effect: Workspace.windowToDesktops unavailable; cannot move the window between desktops");
      }
    }
  }

  function clear() {
    dragRoot.active = false;
    dragRoot.dragWindow = null;
    dragRoot.sourceDesktop = null;
    dragRoot.targetDesktop = null;
    dragRoot.targetNumber = -1;
  }
  onDragEnabledChanged: {
    if (!dragRoot.dragEnabled) {
      dragRoot.clear();
      dragRoot.canceled = false;
    }
  }
  // Entering/leaving expo changes the modifier contract mid-gesture: never
  // carry a press from one mode to the other.
  onRequireCtrlChanged: {
    if (dragRoot.active) {
      dragRoot.clear();
      dragRoot.canceled = false;
    }
  }

  // Hidden rows expose the shared WindowModel's windows to JS; no visual item
  // and no own model (the same one feeds the face grabs and layers).
  Item {
    visible: false
    width: 0
    height: 0

    Repeater {
      id: windowRepeater

      model: dragRoot.windowModel

      delegate: Item {
        property var win: model.window
        visible: false
      }
    }
  }

  DragHandler {
    id: handler
    target: null
    acceptedButtons: Qt.LeftButton
    // Ctrl+Left in the cube (disjoint from the NoModifier orbit); plain Left
    // in expo, where the orbit is disabled.
    acceptedModifiers: dragRoot.requireCtrl ? Qt.ControlModifier : Qt.NoModifier
    enabled: dragRoot.dragEnabled
    onActiveChanged: {
      if (handler.active) {
        const pos = centroid.position;
        dragRoot.beginAt(pos.x, pos.y);
      } else {
        if (WindowDrag.shouldApplyDrop(dragRoot.active, dragRoot.canceled)) {
          dragRoot.applyDrop();
        }
        dragRoot.clear();
        dragRoot.canceled = false;
      }
    }
    onCentroidChanged: {
      if (dragRoot.active) {
        const pos = centroid.position;
        dragRoot.updateAt(pos.x, pos.y);
      }
    }
    onCanceled: {
      dragRoot.canceled = true;
      dragRoot.clear();
    }
  }
}
