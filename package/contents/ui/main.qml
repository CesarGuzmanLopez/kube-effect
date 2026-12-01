/*
    SPDX-FileCopyrightText: 2022 Vlad Zahorodnii <vlad.zahorodnii@kde.org>

    SPDX-License-Identifier: GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL
*/

import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.kwin as KWinComponents

KWinComponents.SceneEffect {
  id: effect

  property bool activated: false
  readonly property int animationDuration: Kirigami.Units.longDuration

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
  // Screen edges are stored as a comma-separated string ("1,7") so the generic
  // KCM (QLineEdit) can edit them; a list value is also accepted.
  function toEdges(value) {
    if (value === undefined || value === null || value === "")
      return [];
    if (typeof value === "string")
      return value.split(",").map(part => parseInt(part.trim(), 10)).filter(n => !isNaN(n) && n >= 1 && n <= 8);
    return Array.from(value).map(n => Number(n)).filter(n => !isNaN(n) && n >= 1 && n <= 8);
  }

  Instantiator {
    model: effect.toEdges(effect.configuration.BorderActivate)
    KWinComponents.ScreenEdgeHandler {
      mode: KWinComponents.ScreenEdgeHandler.Pointer // qmllint disable missing-property
      edge: modelData
      onActivated: toggle()
    }
  }

  Instantiator {
    model: effect.toEdges(effect.configuration.TouchBorderActivate)
    KWinComponents.ScreenEdgeHandler {
      mode: KWinComponents.ScreenEdgeHandler.Touch // qmllint disable missing-property
      edge: modelData
      onActivated: toggle()
    }
  }

  KWinComponents.ShortcutHandler {
    name: "Kube Effect"
    text: i18nd("kwin_effect_kube_effect", "Toggle Kube Effect")
    sequence: "Meta+K"
    onActivated: toggle()
  }

  Timer {
    id: deactivateTimer
    interval: effect.animationDuration
    onTriggered: effect.visible = false // qmllint disable missing-property
  }

  function toggle() {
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
    visible = true;
    activated = true;
  }

  function deactivate() {
    if (!activated) {
      return;
    }
    activated = false;
    deactivateTimer.start();
  }
}
