/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import "../../domain/common/keys.js" as ViewKeys

// qmllint: runtime owners are passed by ScreenView; effect is the KWin effect
// context. Their members are resolved dynamically.
// qmllint disable unqualified missing-property

// Keyboard dispatch for one ScreenView, extracted from ScreenView so the key
// table stays in keys.js and the root file stays small. Handles the Scale
// overview (keys go to ScaleView while open), the O toggle, expo, wall mode
// and the cube camera keys.
QtObject {
  id: keys

  property var screenView: null
  property var screenCube: null
  property var cameraController: null
  property var expoController: null
  property var wallInput: null
  property var scaleView: null

  function handlePress(key, modifiers, autoRepeat) {
    const shift = (modifiers & Qt.ShiftModifier) !== 0;
    const action = ViewKeys.actionFor(key, shift, autoRepeat);
    if ((modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) && !ViewKeys.allowsModifiedKey(key)) {
      return false;
    }
    if (keys.screenView === null || keys.screenView === undefined) {
      return false;
    }
    if (keys.screenView.scaleActive) {
      return keys.scaleView !== null && keys.scaleView !== undefined ? keys.scaleView.handleKey(key, shift, autoRepeat) : false;
    }
    if (action === ViewKeys.Action.Scale) {
      if (!autoRepeat) {
        keys.screenView.toggleScale();
      }
      return true;
    }
    if (keys.screenView.expoActive) {
      // Expo owns the keys: arrows/hjkl navigate the grid, Tab cycles,
      // Home/End focus extremes, Enter selects, E/Esc leave expo and digits
      // jump directly; the camera never rotates while the grid is open.
      return keys.expoController !== null && keys.expoController !== undefined ? keys.expoController.handleKey(key, shift, autoRepeat) : false;
    }
    if (keys.screenCube !== null && keys.screenCube !== undefined && keys.screenCube.wallMode) {
      return keys.wallInput !== null && keys.wallInput !== undefined ? keys.wallInput.handlePress(key, shift, autoRepeat) : false;
    }
    if (keys.cameraController === null || keys.cameraController === undefined) {
      return false;
    }
    switch (action) {
    case ViewKeys.Action.Escape:
      effect.deactivate();
      return true;
    case ViewKeys.Action.Left:
      keys.cameraController.rotateToLeft();
      return true;
    case ViewKeys.Action.Right:
      keys.cameraController.rotateToRight();
      return true;
    case ViewKeys.Action.Expo:
      if (!autoRepeat) {
        keys.screenView.toggleExpo();
      }
      return true;
    case ViewKeys.Action.TabNext:
    case ViewKeys.Action.TabPrev:
      // Tab/Shift+Tab walk faces; the expo branch above cycles the grid focus.
      if (action === ViewKeys.Action.TabNext) {
        keys.cameraController.rotateToRight();
      } else {
        keys.cameraController.rotateToLeft();
      }
      return true;
    case ViewKeys.Action.Home:
      keys.screenView.jumpToDesktopIndex(0);
      return true;
    case ViewKeys.Action.End:
      keys.screenView.jumpToDesktopIndex(keys.screenView.desktopList().length - 1);
      return true;
    case ViewKeys.Action.Select:
      keys.screenView.switchToSelected();
      return true;
    case ViewKeys.Action.Held:
      keys.cameraController.setKeyHeld(ViewKeys.heldKey(key), true);
      return true;
    case ViewKeys.Action.Digit:
      // 1..9 jump straight to that desktop (ignored when it does not exist).
      keys.screenView.jumpToDesktopIndex(ViewKeys.digitFor(key) - 1);
      return true;
    default:
      return false;
    }
  }

  function handleRelease(key, autoRepeat) {
    if (autoRepeat) {
      return false;
    }
    if (keys.screenView !== null && keys.screenView !== undefined && keys.screenView.scaleActive) {
      return true;
    }
    if (keys.screenCube !== null && keys.screenCube !== undefined && keys.screenCube.wallMode) {
      return keys.wallInput !== null && keys.wallInput !== undefined ? keys.wallInput.handleRelease(key) : false;
    }
    if (keys.cameraController === null || keys.cameraController === undefined) {
      return false;
    }
    const heldKey = ViewKeys.heldKey(key);
    if (heldKey !== 0) {
      keys.cameraController.setKeyHeld(heldKey, false);
      return true;
    }
    return false;
  }
}
