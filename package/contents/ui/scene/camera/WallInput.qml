/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import "../../domain/common/keys.js" as ViewKeys

// WallMode keyboard dispatch (pure mapping in keys.js): moves the selected
// cell, cycles reading order, zooms with W/S, switches on Enter/Space and
// emits the ScreenView-owned actions (exit, expo, switch, direct jump).
QtObject {
  id: input

  property var cameraController: null
  signal exitRequested
  signal expoRequested
  signal switchRequested
  signal jumpRequested(int index)

  // A MultiScreen follower mirrors the leader: wall navigation keys must not
  // move its selection, target or zoom locally.
  function changesWallLocally(action) {
    switch (action) {
    case ViewKeys.WallAction.Left:
    case ViewKeys.WallAction.Right:
    case ViewKeys.WallAction.Up:
    case ViewKeys.WallAction.Down:
    case ViewKeys.WallAction.ZoomIn:
    case ViewKeys.WallAction.ZoomOut:
    case ViewKeys.WallAction.Next:
    case ViewKeys.WallAction.Prev:
    case ViewKeys.WallAction.First:
    case ViewKeys.WallAction.Last:
      return true;
    default:
      return false;
    }
  }

  function handlePress(key, shift, autoRepeat) {
    if (input.cameraController == null) {
      return false;
    }
    const action = ViewKeys.wallActionFor(key, shift, autoRepeat);
    if (action === ViewKeys.WallAction.None) {
      return false;
    }
    if (input.cameraController.followShared && input.changesWallLocally(action)) {
      return true;
    }
    switch (action) {
    case ViewKeys.WallAction.Escape:
      input.exitRequested();
      return true;
    case ViewKeys.WallAction.Expo:
      if (!autoRepeat) {
        input.expoRequested();
      }
      return true;
    case ViewKeys.WallAction.Left:
      input.cameraController.wallController.step(-1, 0);
      return true;
    case ViewKeys.WallAction.Right:
      input.cameraController.wallController.step(1, 0);
      return true;
    case ViewKeys.WallAction.Up:
      input.cameraController.wallController.step(0, -1);
      return true;
    case ViewKeys.WallAction.Down:
      input.cameraController.wallController.step(0, 1);
      return true;
    case ViewKeys.WallAction.ZoomIn:
      if (!autoRepeat) {
        input.cameraController.setKeyHeld(Qt.Key_Up, true);
      }
      return true;
    case ViewKeys.WallAction.ZoomOut:
      if (!autoRepeat) {
        input.cameraController.setKeyHeld(Qt.Key_Down, true);
      }
      return true;
    case ViewKeys.WallAction.Next:
      input.cameraController.wallController.cycle(1);
      return true;
    case ViewKeys.WallAction.Prev:
      input.cameraController.wallController.cycle(-1);
      return true;
    case ViewKeys.WallAction.First:
      input.cameraController.wallController.first();
      return true;
    case ViewKeys.WallAction.Last:
      input.cameraController.wallController.last();
      return true;
    case ViewKeys.WallAction.Select:
      input.switchRequested();
      return true;
    case ViewKeys.WallAction.Digit:
      input.jumpRequested(ViewKeys.digitFor(key) - 1);
      return true;
    default:
      return false;
    }
  }

  function handleRelease(key) {
    if (input.cameraController == null) {
      return false;
    }
    const action = ViewKeys.wallActionFor(key, false, false);
    if (action === ViewKeys.WallAction.ZoomIn) {
      input.cameraController.setKeyHeld(Qt.Key_Up, false);
      return true;
    }
    if (action === ViewKeys.WallAction.ZoomOut) {
      input.cameraController.setKeyHeld(Qt.Key_Down, false);
      return true;
    }
    return false;
  }
}
