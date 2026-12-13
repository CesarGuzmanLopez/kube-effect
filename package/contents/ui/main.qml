/*
    SPDX-FileCopyrightText: 2022 Vlad Zahorodnii <vlad.zahorodnii@kde.org>
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtCore
import QtQuick
import org.kde.kwin as KWinComponents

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

  // Output under the pointer when the effect activates (CursorScreenOnly).
  property string cursorScreenName: ""

  // User preset overlay: ScreenCube resolves it ahead of the factory Preset.
  // One read for every output; null while no user file applies.
  readonly property var userPresetValues: userPreset.values

  // SceneEffect resolves its delegate once, so one delegate covers every
  // desktop count: Cube switches to the flat sheet below 3.
  delegate: cubeComponent

  Component {
    id: cubeComponent
    ScreenView {}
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

  // Empty = unknown, which draws on every screen.
  function screenName(screen) {
    if (screen === null || screen === undefined) {
      return "";
    }
    const name = screen.name;
    return typeof name === "string" && name.length > 0 ? name : "";
  }

  // Falls back to the active window's output when KWin has no screenAt.
  function screenUnderCursorName() {
    try {
      return screenName(KWinComponents.Workspace.screenAt(KWinComponents.Workspace.cursorPos)); // qmllint disable missing-property
    } catch (error) {
      // No screenAt: use the active screen.
    }
    return screenName(KWinComponents.Workspace.activeScreen); // qmllint disable missing-property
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
