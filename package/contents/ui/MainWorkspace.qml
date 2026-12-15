/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Workspace, screen and edge helpers for main.qml. All KWin calls guard their
// optional APIs (per-screen KWin 6.7+ methods fall back to the global
// desktop). The hosting SceneEffect is passed as a runtime owner so this file
// never reads effect.configuration.
import QtQuick
import org.kde.kwin as KWinComponents

import "domain/common/constants/core.js" as Constants

// qmllint: host is the SceneEffect instance; its members resolve dynamically.
// qmllint disable unqualified missing-property

QtObject {
  id: workspace

  property var host: null

  function screenName(screen) {
    if (screen === null || screen === undefined) {
      return "";
    }
    const name = screen.name;
    return typeof name === "string" && name.length > 0 ? name : "";
  }

  // Output under the pointer, falling back to the active screen when KWin has
  // no screenAt (pre-6.7).
  function screenUnderCursor() {
    try {
      const screen = KWinComponents.Workspace.screenAt(KWinComponents.Workspace.cursorPos);
      if (screen !== null && screen !== undefined) {
        return screen;
      }
    } catch (error) {
      // No screenAt: use the active screen.
    }
    try {
      return KWinComponents.Workspace.activeScreen;
    } catch (error) {
      return null;
    }
  }

  function screenUnderCursorName() {
    return workspace.screenName(workspace.screenUnderCursor());
  }

  // Workspace.screens with a guard: a missing/broken list answers [].
  function screenList() {
    try {
      const list = KWinComponents.Workspace.screens;
      return list !== null && list !== undefined && typeof list.length === "number" ? list : [];
    } catch (error) {
      return [];
    }
  }

  function firstScreenName() {
    const screens = workspace.screenList();
    for (let i = 0; i < screens.length; ++i) {
      const name = workspace.screenName(screens[i]);
      if (name.length > 0) {
        return name;
      }
    }
    return "";
  }

  // MultiScreen desktop switch: apply to every output, falling back to the
  // global desktop when the per-screen API is missing. The revision counter
  // refreshes every ScreenView even if currentDesktopForScreen does not emit.
  function applyDesktopEverywhere(desktop) {
    if (desktop === null || desktop === undefined) {
      return;
    }
    const screens = workspace.screenList();
    let applied = false;
    for (let i = 0; i < screens.length; ++i) {
      try {
        KWinComponents.Workspace.setCurrentDesktopForScreen(desktop, screens[i]);
        applied = true;
      } catch (error) {
        // Keep trying the remaining outputs.
      }
    }
    if (!applied) {
      try {
        KWinComponents.Workspace.currentDesktop = desktop;
      } catch (error) {
        // No Workspace method available: nothing else to try.
      }
    }
    const host = workspace.host;
    const shared = host !== null && host !== undefined ? host.sharedState : null;
    if (shared !== null && shared !== undefined) {
      shared.desktopRevision = shared.desktopRevision + 1;
    }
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

  // Current desktop on one output, with the global fallback on older KWin.
  function currentWorkspaceDesktop(screen) {
    try {
      if (screen !== null && screen !== undefined) {
        const current = KWinComponents.Workspace.currentDesktopForScreen(screen);
        if (current !== null && current !== undefined) {
          return current;
        }
      }
    } catch (error) {
      // Per-screen API missing: use the global desktop.
    }
    try {
      return KWinComponents.Workspace.currentDesktop;
    } catch (error) {
      return null;
    }
  }

  function desktopIndex(desktops, desktop) {
    if (desktop === null || desktop === undefined) {
      return -1;
    }
    const direct = desktops.indexOf(desktop);
    if (direct >= 0) {
      return direct;
    }
    // Distinct wrappers for the same desktop: match the stable number.
    const number = desktop.x11DesktopNumber;
    if (number === undefined) {
      return -1;
    }
    for (let i = 0; i < desktops.length; ++i) {
      const item = desktops[i];
      if (item !== null && item !== undefined && item.x11DesktopNumber === number) {
        return i;
      }
    }
    return -1;
  }

  function setDesktopForScreen(desktop, screen) {
    try {
      if (screen !== null && screen !== undefined) {
        KWinComponents.Workspace.setCurrentDesktopForScreen(desktop, screen);
        return;
      }
    } catch (error) {
      // Per-screen API missing: fall back to the global desktop.
    }
    KWinComponents.Workspace.currentDesktop = desktop;
  }

  // Cyclic desktop step shared by the screen edge and swipe gestures.
  function stepDesktop(delta) {
    const host = workspace.host;
    if (host === null || host === undefined) {
      return;
    }
    const desktops = workspace.desktopList();
    if (desktops.length === 0) {
      return;
    }
    const screen = workspace.screenUnderCursor();
    const current = workspace.currentWorkspaceDesktop(screen);
    const found = workspace.desktopIndex(desktops, current);
    const base = found < 0 ? 0 : found;
    const next = Constants.neighborDesktopIndex(base, desktops.length, delta);
    if (next < 0) {
      return;
    }
    if (host.multiScreen) {
      workspace.applyDesktopEverywhere(desktops[next]);
      return;
    }
    workspace.setDesktopForScreen(desktops[next], screen);
  }

  function edgeForSide(side) {
    switch (side) {
    case Constants.EdgeSide.Top:
      return KWinComponents.ScreenEdgeHandler.TopEdge;
    case Constants.EdgeSide.Bottom:
      return KWinComponents.ScreenEdgeHandler.BottomEdge;
    case Constants.EdgeSide.Left:
      return KWinComponents.ScreenEdgeHandler.LeftEdge;
    case Constants.EdgeSide.Right:
      return KWinComponents.ScreenEdgeHandler.RightEdge;
    default:
      return KWinComponents.ScreenEdgeHandler.NoEdge;
    }
  }

  function triggerEdgeAction() {
    const host = workspace.host;
    if (host === null || host === undefined) {
      return;
    }
    switch (host.edgeAction) {
    case Constants.EdgeAction.ToggleCube:
      host.toggle();
      break;
    case Constants.EdgeAction.PreviousDesktop:
    case Constants.EdgeAction.NextDesktop:
      // Close before switching so the cube never stays open on another desktop.
      if (host.activated) {
        host.deactivate();
      }
      workspace.stepDesktop(host.edgeAction === Constants.EdgeAction.NextDesktop ? 1 : -1);
      break;
    default:
      break;
    }
  }
}
