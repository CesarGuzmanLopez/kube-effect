/*
    SPDX-FileCopyrightText: 2022 Vlad Zahorodnii <vlad.zahorodnii@kde.org>
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: CC0-1.0
*/

import QtQuick
import org.kde.kwin as KWinComponents

import "edges.js" as Edges

// qmllint: modelData/i18nd/effect-qualified members come from the KWin
// context of the SceneEffect (unbound by KWin design). org.kde.kwin itself
// resolves via tools/kwin-stub (qmllint -I / qmlls importPaths).
// qmllint disable unqualified

KWinComponents.SceneEffect {
  id: effect

  property bool activated: false
  // Kirigami's long duration, INLINE: importing org.kde.kirigami in a
  // compositor effect is a hard dependency a minimal Plasma install may not
  // satisfy, and the open/close animation only needs this one number.
  readonly property int animationDuration: 300

  // Output under the pointer AT ACTIVATION (CursorScreenOnly):
  // captured once per activation, not "wherever the pointer is now".
  // Falls back to the active window's output without Workspace.screenAt.
  property string cursorScreenName: ""

  // SceneEffect evaluates its delegate ONCE (KWin never re-resolves it on
  // desktop count changes), so it stays an inline Component. One delegate
  // covers every count: Cube switches to the sheet below 3.
  delegate: cubeComponent

  Component {
    id: cubeComponent
    ScreenView {}
  }
  // KCM convention 1..8 (1=Top .. 8=TopLeft); Edges.edgeIndex maps it onto
  // the 0-based ScreenEdgeHandler.Edge enum (TopEdge=0 .. TopLeftEdge=7).
  Instantiator {
    model: Edges.parseEdges(effect.configuration.BorderActivate)
    KWinComponents.ScreenEdgeHandler {
      mode: KWinComponents.ScreenEdgeHandler.Pointer // qmllint disable missing-property
      edge: Edges.edgeIndex(modelData)
      onActivated: effect.toggle()
    }
  }

  Instantiator {
    model: Edges.parseEdges(effect.configuration.TouchBorderActivate)
    KWinComponents.ScreenEdgeHandler {
      mode: KWinComponents.ScreenEdgeHandler.Touch // qmllint disable missing-property
      edge: Edges.edgeIndex(modelData)
      onActivated: effect.toggle()
    }
  }

  KWinComponents.ShortcutHandler {
    name: "Kube Effect"
    text: i18nd("kwin_effect_kube_effect", "Toggle Kube Effect")
    // Meta+C, the same shortcut as KDE's classic cube: this effect replaces
    // it, so the muscle memory keeps working.
    sequence: "Meta+C"
    onActivated: effect.toggle()
  }

  // One frame (plus a little) between the state flip and the first painted
  // frame: enough for the camera to sit at the close radius, short enough to
  // read as "the desktop unfolds".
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

  // A held key auto-repeats and every repeat used to toggle the cube: two
  // accepted toggles never sit closer than this gap. The SceneEffect exposes
  // ONLY its own members (visible, activated, delegate...), never QQuickItem
  // ones: an unqualified write to e.g. `opacity` resolves to the JS global
  // object and throws "Invalid write to global property".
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

  // Empty = unknown → draw on every screen, never on none; only a real
  // non-empty string name is accepted.
  function screenName(screen) {
    if (screen === null || screen === undefined) {
      return "";
    }
    const name = screen.name;
    return typeof name === "string" && name.length > 0 ? name : "";
  }

  // Name of the output under the pointer (or of the active window's output
  // when Workspace.screenAt is unavailable).
  function screenUnderCursorName() {
    try {
      return screenName(KWinComponents.Workspace.screenAt(KWinComponents.Workspace.cursorPos)); // qmllint disable missing-property
    } catch (error) {
      // KWin without screenAt: fall through to activeScreen.
    }
    return screenName(KWinComponents.Workspace.activeScreen); // qmllint disable missing-property
  }

  function activate() {
    if (activated) {
      return;
    }
    // Reopening during the closing animation must not strand the cube:
    // stop the pending hide, then activate.
    if (deactivateTimer.running) {
      deactivateTimer.stop();
    }
    cursorScreenName = screenUnderCursorName();
    // State first, window second: `activated` builds the SceneView and starts
    // the camera at the close radius while the desktop still paints normally.
    // Showing the view in the same frame instead exposed one frame of the
    // bare hull (the wallpaper filling the screen) before the cube appeared.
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
