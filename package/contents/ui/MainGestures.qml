/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Global gesture handlers (3-finger swipes and pinch), instantiated only
// while GesturesOn is on: an inactive handler never registers a gesture with
// KWin (no clash with the compositor's native gestures).
import QtQuick
import org.kde.kwin as KWinComponents

// qmllint: host is the hosting SceneEffect; its members resolve dynamically.
// qmllint disable unqualified missing-property

Item {
  id: gestures
  visible: false
  width: 0
  height: 0

  property var host: null
  property bool gesturesOn: false

  Loader {
    active: gestures.gesturesOn
    sourceComponent: Component {
      KWinComponents.SwipeGestureHandler {
        direction: KWinComponents.SwipeGestureHandler.Direction.Left
        fingerCount: 3
        onActivated: gestures.host.swipeLeft()
      }
    }
  }
  Loader {
    active: gestures.gesturesOn
    sourceComponent: Component {
      KWinComponents.SwipeGestureHandler {
        direction: KWinComponents.SwipeGestureHandler.Direction.Right
        fingerCount: 3
        onActivated: gestures.host.swipeRight()
      }
    }
  }
  Loader {
    active: gestures.gesturesOn
    sourceComponent: Component {
      KWinComponents.SwipeGestureHandler {
        direction: KWinComponents.SwipeGestureHandler.Direction.Up
        fingerCount: 3
        onActivated: gestures.host.swipeVertical()
      }
    }
  }
  Loader {
    active: gestures.gesturesOn
    sourceComponent: Component {
      KWinComponents.SwipeGestureHandler {
        direction: KWinComponents.SwipeGestureHandler.Direction.Down
        fingerCount: 3
        onActivated: gestures.host.swipeVertical()
      }
    }
  }
  Loader {
    active: gestures.gesturesOn
    sourceComponent: Component {
      KWinComponents.PinchGestureHandler {
        direction: KWinComponents.PinchGestureHandler.Direction.Expanding
        fingerCount: 3
        onActivated: gestures.host.pinchGesture(true)
      }
    }
  }
  Loader {
    active: gestures.gesturesOn
    sourceComponent: Component {
      KWinComponents.PinchGestureHandler {
        direction: KWinComponents.PinchGestureHandler.Direction.Contracting
        fingerCount: 3
        onActivated: gestures.host.pinchGesture(false)
      }
    }
  }
}
