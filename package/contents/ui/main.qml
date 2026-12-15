/*
    SPDX-FileCopyrightText: 2022 Vlad Zahorodnii <vlad.zahorodnii@kde.org>
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtCore
import QtQuick
import org.kde.kwin as KWinComponents

import "domain/common/constants/core.js" as Constants
import "scene/camera"

// qmllint: modelData/i18nd/effect-qualified members come from the
// SceneEffect's KWin context; org.kde.kwin resolves via tools/kwin-stub.
// qmllint disable unqualified

KWinComponents.SceneEffect {
  id: effect

  property bool activated: false
  // Kirigami's long duration, inlined: importing Kirigami into an effect
  // would be a hard dependency.
  readonly property int animationDuration: 300

  // Global gesture signals emitted by main.qml, consumed by the painting
  // ScreenView (rotation delta in faces, radius multiplier for pinch).
  signal gestureRotate(int delta)
  signal gestureZoom(real factor)

  // Edge flip and gesture switches, resolved once here (main.qml is in the
  // raw-config allowlist for these three keys only).
  readonly property int edgeAction: Constants.edgeAction(effect.configuration.EdgeAction)
  readonly property int edgeSide: Constants.edgeSide(effect.configuration.EdgeSide)
  readonly property bool gesturesOn: Constants.flag(effect.configuration.GesturesOn, Constants.DEFAULT_GESTURES_ON)

  // Output under the pointer when the effect activates (CursorScreenOnly).
  property string cursorScreenName: ""
  // Leader output for MultiScreen sync: the pointer output, or the first
  // output when the compositor has no screenAt.
  property string leaderScreenName: ""

  // Shared navigation state across outputs (MultiScreen): pose, wall
  // selection and mode flags. Each ScreenView reads/writes it; the flags
  // stay untouched when MultiScreen is off.
  readonly property var sharedState: sharedStateObj
  SharedNavigationState {
    id: sharedStateObj
  }

  // Workspace/screen/edge helpers and global gesture handlers live in their
  // own components; main.qml keeps the public SceneEffect API and lifecycle.
  MainWorkspace {
    id: workspace
    host: effect
  }

  // MultiScreen: draw and sync the cube/overview on every output; takes
  // priority over CursorScreenOnly (drawOnThisScreen in ScreenView). Resolved
  // through the same user/factory/manual preset chain as ScreenCube because
  // the global shared state is built before any ScreenView exists.
  readonly property bool multiScreen: Constants.flag(Constants.resolvePreset(effect.userPresetValues, effect.configuration.Preset, "MultiScreen", effect.configuration.MultiScreen), Constants.DEFAULT_MULTI_SCREEN)

  // User preset overlay: ScreenCube resolves it ahead of the factory Preset.
  // One read for every output; null while no user file applies.
  readonly property var userPresetValues: userPreset.values

  // SceneEffect resolves its delegate once, so one delegate covers every
  // desktop count: Cube switches to the flat sheet below 3.
  delegate: cubeComponent

  Component {
    id: cubeComponent
    ScreenView {
      sharedState: effect.sharedState
    }
  }

  // ${XDG_DATA_HOME:-~/.local/share}/kwin/effects/kube-effect/presets/
  // <PresetName>.json; a missing or broken file logs once and falls back to
  // the factory Preset.
  UserPreset {
    id: userPreset
    presetName: effect.configuration.PresetName
    folder: StandardPaths.writableLocation(StandardPaths.GenericDataLocation) + "/kwin/effects/kube-effect/presets"
  }

  KWinComponents.ShortcutHandler {
    name: "Kube Effect"
    text: i18nd("kwin_effect_kube_effect", "Toggle Kube Effect")
    // Meta+C, the same shortcut as KDE's classic cube effect.
    sequence: "Meta+C"
    onActivated: effect.toggle()
  }

  // Optional edge action: enabled only when EdgeAction is not None, so the
  // default configuration reserves no edge.
  KWinComponents.ScreenEdgeHandler {
    enabled: effect.edgeAction !== Constants.EdgeAction.None
    edge: effect.edgeForSide(effect.edgeSide)
    onActivated: effect.triggerEdgeAction()
  }

  // Gestures are instantiated only while GesturesOn is on: an inactive
  // handler never registers a global gesture with KWin (no clash with the
  // compositor's native gestures). 3-finger swipes and pinch.
  MainGestures {
    host: effect
    gesturesOn: effect.gesturesOn
  }

  // One frame between the state flip and the show: the camera is already at
  // the close radius when the window appears.
  Timer {
    id: showTimer
    interval: 40
    onTriggered: effect.visible = true
  }

  Timer {
    id: deactivateTimer
    interval: effect.animationDuration
    onTriggered: effect.visible = false // qmllint disable missing-property
  }

  // A held key auto-repeats: accepted toggles are at least this far apart.
  // SceneEffect exposes only its own members, so an unqualified write
  // resolves to a JS global and throws.
  property double lastToggleTime: 0
  readonly property int minToggleGapMs: 300

  function toggle() {
    const now = Date.now();
    if (lastToggleTime > 0 && now - lastToggleTime < minToggleGapMs) {
      return;
    }
    lastToggleTime = now;
    if (activated) {
      deactivate();
    } else {
      activate();
    }
  }

  // Workspace, screen and edge helpers delegate to MainWorkspace.qml.
  function screenName(screen) {
    return workspace.screenName(screen);
  }
  function screenUnderCursor() {
    return workspace.screenUnderCursor();
  }
  function screenUnderCursorName() {
    return workspace.screenUnderCursorName();
  }
  function screenList() {
    return workspace.screenList();
  }
  function firstScreenName() {
    return workspace.firstScreenName();
  }
  function applyDesktopEverywhere(desktop) {
    workspace.applyDesktopEverywhere(desktop);
  }
  function desktopList() {
    return workspace.desktopList();
  }
  function currentWorkspaceDesktop(screen) {
    return workspace.currentWorkspaceDesktop(screen);
  }
  function desktopIndex(desktops, desktop) {
    return workspace.desktopIndex(desktops, desktop);
  }
  function setDesktopForScreen(desktop, screen) {
    workspace.setDesktopForScreen(desktop, screen);
  }
  function stepDesktop(delta) {
    workspace.stepDesktop(delta);
  }
  function edgeForSide(side) {
    return workspace.edgeForSide(side);
  }
  function triggerEdgeAction() {
    workspace.triggerEdgeAction();
  }

  function swipeLeft() {
    if (!effect.gesturesOn) {
      return;
    }
    if (effect.activated) {
      effect.gestureRotate(-1);
    } else {
      effect.stepDesktop(-1);
    }
  }

  function swipeRight() {
    if (!effect.gesturesOn) {
      return;
    }
    if (effect.activated) {
      effect.gestureRotate(1);
    } else {
      effect.stepDesktop(1);
    }
  }

  function swipeVertical() {
    if (effect.gesturesOn) {
      effect.toggle();
    }
  }

  function pinchGesture(expanding) {
    if (!effect.gesturesOn || !effect.activated) {
      return;
    }
    // Fingers apart zooms in (closer radius), together zooms out.
    effect.gestureZoom(expanding ? 0.9 : 1.1);
  }

  function activate() {
    if (activated) {
      return;
    }
    // Reopening during the closing animation must not strand the cube.
    if (deactivateTimer.running) {
      deactivateTimer.stop();
    }
    cursorScreenName = screenUnderCursorName();
    leaderScreenName = cursorScreenName.length > 0 ? cursorScreenName : firstScreenName();
    const shared = effect.sharedState;
    if (shared !== null && shared !== undefined) {
      shared.hasPose = false;
      shared.expoActive = false;
      shared.scaleActive = false;
      shared.scaleSelectedIndex = 0;
      shared.wallSelectedIndex = -1;
    }
    // Re-read the preset file: an edit needs no compositor restart.
    userPreset.reload();
    // State first, window second: showing the view in the same frame would
    // expose one frame of bare hull.
    activated = true;
    showTimer.restart();
  }

  function deactivate() {
    if (!activated) {
      return;
    }
    showTimer.stop();
    activated = false;
    deactivateTimer.start();
  }
}
