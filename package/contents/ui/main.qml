/*
    SPDX-FileCopyrightText: 2022 Vlad Zahorodnii <vlad.zahorodnii@kde.org>
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import org.kde.kwin as KWinComponents

import "domain/common/constants/core.js" as Constants
import "domain/common/shortcut.js" as ShortcutGate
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

  // Edge flip and gesture switches, resolved once here.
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
  // here because the global shared state is built before any ScreenView exists.
  readonly property bool multiScreen: Constants.flag(effect.configuration.MultiScreen, Constants.DEFAULT_MULTI_SCREEN)

  // SceneEffect resolves its delegate once, so one delegate covers every
  // desktop count: Cube switches to the flat sheet below 3.
  delegate: cubeComponent

  Component {
    id: cubeComponent
    ScreenView {
      sharedState: effect.sharedState
    }
  }

  KWinComponents.ShortcutHandler {
    name: "Kube Effect"
    text: i18nd("kwin_effect_kube_effect", "Toggle Kube Effect")
    // Meta+C, the same shortcut as KDE's classic cube effect.
    sequence: "Meta+C"
    onActivated: effect.shortcutActivated()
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

  // Short delay between the state flip and the show: the camera is already
  // at the close radius when the window appears.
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

  // KWin's ShortcutHandler auto-repeats a held global shortcut without
  // exposing isAutoRepeat. One physical press toggles once; only the fallback
  // timer (restarted on every activation) re-arms the gate. A release
  // delivered to the ScreenView is not an arming point: a scene stall can
  // queue it before a late Repeated from KGlobalAccel.
  property var shortcutGate: ShortcutGate.createGate()
  readonly property int shortcutFallbackMs: ShortcutGate.FALLBACK_MS
  Timer {
    id: shortcutHoldTimer
    interval: effect.shortcutFallbackMs
    onTriggered: ShortcutGate.expire(effect.shortcutGate)
  }

  function toggle() {
    if (ShortcutGate.allowToggle(effect.shortcutGate, Date.now())) {
      effect.applyToggle();
    }
  }

  function shortcutActivated() {
    const accept = ShortcutGate.press(effect.shortcutGate, Date.now());
    // Auto-repeat while held extends the fallback: a long hold never re-arms.
    shortcutHoldTimer.restart();
    if (accept) {
      effect.applyToggle();
    }
  }

  function shortcutReleased(key) {
    if (!ShortcutGate.isReleaseKey(key)) {
      return;
    }
    ShortcutGate.release(effect.shortcutGate);
  }

  function applyToggle() {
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
    // Stop a pending hide before reopening.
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
