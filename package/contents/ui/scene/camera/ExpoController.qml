/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick

import "../../domain/common/expoNav.js" as ExpoNav
import "../../domain/common/keys.js" as ViewKeys

// Expo focus and keyboard navigation extracted from ScreenView. focusIndex is
// the face index highlighted in the grid (-1 outside expo); navigation uses
// the face count and the expo grid columns/rows exposed by Cube. Switching
// desktops and leaving expo are emitted so ScreenView keeps the effect/workspace
// ownership (no effect.configuration read here).
QtObject {
  id: controller

  property var screenCube: null
  property var cameraController: null
  property bool active: false
  property int focusIndex: -1
  readonly property int count: controller.screenCube !== null && controller.screenCube !== undefined ? controller.screenCube.faceCount : 0
  readonly property int columns: controller.screenCube !== null && controller.screenCube !== undefined ? controller.screenCube.expoColumns : 0
  readonly property int rows: controller.screenCube !== null && controller.screenCube !== undefined ? controller.screenCube.expoRows : 0

  signal switchToDesktop(var desktop)
  signal jumpToIndex(int index)
  signal exitExpo

  function setFocus(index) {
    controller.focusIndex = ExpoNav.clampIndex(index, controller.count);
  }

  // Enter expo: in WallMode focus the selected wall cell, otherwise the
  // current face; fall back to the first face when the index is invalid.
  // The wall selection comes from the camera's WallController because Cube
  // masks wallSelectedIndex to -1 while expo is active.
  function enter() {
    const total = controller.count;
    const cube = controller.screenCube;
    let current = -1;
    if (cube !== null && cube !== undefined) {
      if (cube.wallMode) {
        const wallSelected = controller.cameraController !== null && controller.cameraController !== undefined ? controller.cameraController.wallSelectedIndex : cube.wallSelectedIndex;
        const fallbackSelected = wallSelected >= 0 ? wallSelected : cube.wallSelectedIndex;
        if (fallbackSelected >= 0 && fallbackSelected < total) {
          current = fallbackSelected;
        } else {
          current = cube.currentFaceIndex;
        }
      } else {
        current = cube.currentFaceIndex;
      }
    }
    controller.focusIndex = current >= 0 && current < total ? current : ExpoNav.firstIndex(total);
  }

  // Leaving expo clears only the highlight; WallMode keeps wallSelectedIndex.
  function reset() {
    controller.focusIndex = -1;
  }

  // Pointer hover over a face in expo moves the focus highlight.
  function hover(desktop) {
    if (!controller.active || desktop === null || desktop === undefined) {
      return;
    }
    const index = controller.screenCube !== null && controller.screenCube !== undefined ? controller.screenCube.faceIndexForDesktop(desktop) : -1;
    if (index >= 0) {
      controller.setFocus(index);
    }
  }

  function activateFocused() {
    if (controller.screenCube === null || controller.screenCube === undefined) {
      return;
    }
    const desktop = controller.screenCube.faceDesktop(controller.focusIndex);
    if (desktop !== null && desktop !== undefined) {
      controller.switchToDesktop(desktop);
    }
  }

  // Key dispatch while expo is open (keys.js expoActionFor): arrows/hjkl
  // navigate the grid, Tab cycles, Home/End focus first/last, Enter selects
  // and closes, E/Esc leave expo, digits jump directly. Returns true when the
  // key was consumed.
  function handleKey(key, shift, autoRepeat) {
    const action = ViewKeys.expoActionFor(key, shift, autoRepeat);
    if (action === ViewKeys.ExpoAction.None) {
      return false;
    }
    const total = controller.count;
    switch (action) {
    case ViewKeys.ExpoAction.Exit:
      controller.exitExpo();
      return true;
    case ViewKeys.ExpoAction.CloseExpo:
      if (!autoRepeat) {
        controller.exitExpo();
      }
      return true;
    case ViewKeys.ExpoAction.Left:
      controller.setFocus(ExpoNav.gridStep(controller.focusIndex, total, controller.columns, controller.rows, -1, 0));
      return true;
    case ViewKeys.ExpoAction.Right:
      controller.setFocus(ExpoNav.gridStep(controller.focusIndex, total, controller.columns, controller.rows, 1, 0));
      return true;
    case ViewKeys.ExpoAction.Up:
      controller.setFocus(ExpoNav.gridStep(controller.focusIndex, total, controller.columns, controller.rows, 0, -1));
      return true;
    case ViewKeys.ExpoAction.Down:
      controller.setFocus(ExpoNav.gridStep(controller.focusIndex, total, controller.columns, controller.rows, 0, 1));
      return true;
    case ViewKeys.ExpoAction.Next:
      controller.setFocus(ExpoNav.cycleIndex(controller.focusIndex, total, 1));
      return true;
    case ViewKeys.ExpoAction.Prev:
      controller.setFocus(ExpoNav.cycleIndex(controller.focusIndex, total, -1));
      return true;
    case ViewKeys.ExpoAction.First:
      controller.setFocus(ExpoNav.firstIndex(total));
      return true;
    case ViewKeys.ExpoAction.Last:
      controller.setFocus(ExpoNav.lastIndex(total));
      return true;
    case ViewKeys.ExpoAction.Activate:
      controller.activateFocused();
      return true;
    case ViewKeys.ExpoAction.Digit:
      controller.jumpToIndex(ViewKeys.digitFor(key) - 1);
      return true;
    default:
      return false;
    }
  }
}
