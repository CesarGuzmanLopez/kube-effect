/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import org.kde.kwin as KWinComponents

// qmllint: cameraController/screenCube are runtime QML owners passed by
// ScreenView; effect is the KWin effect context.
// qmllint disable unqualified missing-property

// Per-output workspace state and desktop actions extracted from ScreenView:
// current desktop/activity, selection commit, direct jump and workspace
// desktop resync. No effect.configuration read lives here.
QtObject {
  id: workspace

  property var targetScreen: null
  property var cameraController: null
  property var screenCube: null
  property bool expoActive: false
  property bool followShared: false
  property QtObject currentDesktop: null
  readonly property string currentActivityName: {
    try {
      const activity = KWinComponents.Workspace.currentActivity;
      return typeof activity === "string" ? activity : "";
    } catch (error) {
      return "";
    }
  }

  function refreshCurrentDesktop() {
    try {
      workspace.currentDesktop = KWinComponents.Workspace.currentDesktopForScreen(workspace.targetScreen);
    } catch (error) {
      workspace.currentDesktop = KWinComponents.Workspace.currentDesktop;
    }
  }

  // MultiScreen: a desktop change resyncs the cube pose (the leader publishes
  // the shared pose; followers refresh their desktop/cube only).
  function handleWorkspaceDesktop() {
    workspace.refreshCurrentDesktop();
    if (effect.activated && !workspace.followShared && workspace.cameraController !== null && workspace.cameraController !== undefined) {
      workspace.cameraController.resyncToState();
    }
  }

  function handleSharedDesktop() {
    workspace.handleWorkspaceDesktop();
  }

  function switchTo(desktop) {
    // Null while the model is mid-sync; ignore clicks once deactivating.
    if (desktop === null || desktop === undefined || !effect.activated) {
      return;
    }
    if (effect.multiScreen) {
      effect.applyDesktopEverywhere(desktop);
    } else {
      try {
        KWinComponents.Workspace.setCurrentDesktopForScreen(desktop, workspace.targetScreen);
      } catch (error) {
        KWinComponents.Workspace.currentDesktop = desktop;
      }
    }
    effect.deactivate();
  }

  function switchToSelected() {
    const cube = workspace.screenCube;
    const camera = workspace.cameraController;
    if (cube === null || cube === undefined || camera === null || camera === undefined) {
      return;
    }
    const wallDesktop = cube.wallMode && !workspace.expoActive ? cube.wallCellDesktop(camera.wallSelectedIndex) : null;
    if (wallDesktop !== null && wallDesktop !== undefined) {
      workspace.switchTo(wallDesktop);
      return;
    }
    camera.resetPan();
    const eulerRotation = camera.rotation.toEulerAngles();
    workspace.switchTo(cube.desktopAt(eulerRotation.y));
  }

  // Workspace.desktops with a guard: a missing/broken model answers [].
  function desktopList() {
    try {
      const list = KWinComponents.Workspace.desktops;
      return list !== null && list !== undefined && typeof list.length === "number" ? list : [];
    } catch (error) {
      return [];
    }
  }

  // Direct desktop jump (digits, Home/End): ignored when that desktop does not
  // exist; switchTo sets it for this output and closes the effect.
  function jumpToDesktopIndex(index) {
    const desktops = workspace.desktopList();
    if (index < 0 || index >= desktops.length) {
      return false;
    }
    const desktop = desktops[index];
    if (desktop === null || desktop === undefined) {
      return false;
    }
    workspace.switchTo(desktop);
    return true;
  }
}
