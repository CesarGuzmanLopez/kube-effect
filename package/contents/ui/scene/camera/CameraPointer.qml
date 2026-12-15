/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import QtQuick3D

import "../../domain/common/constants/core.js" as Constants

// qmllint: controller is the hosting CubeCameraController; effect is the KWin
// effect context. Their members are resolved dynamically.
// qmllint disable unqualified missing-property

// Pointer orbit, middle-drag pan, wheel zoom/rotate and the drag input clock,
// extracted from CubeCameraController. The DragHandlers/pan/wheel/tap cover
// the same viewport as the WallController sibling.
Item {
  id: pointer

  property var controller: null

  function processInput(dt) {
    const c = pointer.controller;
    if (c === null || c === undefined) {
      return;
    }
    const s = c.status;
    if (s.useMouse && !c.expoActive) {
      // Every drag frame retouches the idle clock, so a long drag never
      // leaves the orbit armed after release.
      c.touchIdle();
      const eulerRotation = c.rotation.toEulerAngles();
      const pixelDelta = Qt.vector2d(s.lastPos.x - s.currentPos.x, s.lastPos.y - s.currentPos.y);
      s.lastPos = s.currentPos;
      let azimuthDelta = pixelDelta.x * c.xSpeed * dt;
      if (c.xInvert) {
        azimuthDelta = -azimuthDelta;
      }
      if (pixelDelta.x !== 0 || pixelDelta.y !== 0) {
        s.dragMoved = true;
        s.lastAngularVelocity = dt > 0 ? azimuthDelta / dt : 0;
        s.lastMoveMs = Date.now();
      }

      let azimuth;
      // != null catches undefined too: a not-yet-evaluated binding reads as
      // no range.
      if (c.azimuthMin != null && c.azimuthMax != null) {
        // Limited shape: clamp the raw sum, the drag never wraps.
        const target = eulerRotation.y + azimuthDelta;
        azimuth = Math.min(Number(c.azimuthMax), Math.max(Number(c.azimuthMin), target));
      } else {
        // Free turn for the two-sided sheet, drum and polygon.
        azimuth = (eulerRotation.y + azimuthDelta) % 360;
      }
      let elevationDelta = pixelDelta.y * c.ySpeed * dt;
      if (c.yInvert) {
        elevationDelta = -elevationDelta;
      }

      let elevation = eulerRotation.x + elevationDelta;
      if (elevation < s.minElevation) {
        elevation = s.minElevation;
      } else if (elevation > s.maxElevation) {
        elevation = s.maxElevation;
      }
      c.rotation = Quaternion.fromEulerAngles(elevation, azimuth, 0);
    }
  }

  // Any new input cancels a running inertia; the pose stays where it is.
  function cancelInertia() {
    const c = pointer.controller;
    if (c === null || c === undefined) {
      return;
    }
    const s = c.status;
    c.inertiaVelocity = 0;
    c.inertiaDriving = false;
    s.dragMoved = false;
    s.lastAngularVelocity = 0;
    s.lastMoveMs = 0;
  }

  function mousePressed(newPos) {
    const c = pointer.controller;
    if (c === null || c === undefined || c.expoActive || c.scaleActive) {
      return;
    }
    pointer.cancelInertia();
    c.wheelAccum = 0;
    c.forceActiveFocus();
    c.status.currentPos = newPos;
    c.status.lastPos = newPos;
    c.status.useMouse = true;
  }

  function mouseReleased() {
    const c = pointer.controller;
    if (c === null || c === undefined) {
      return;
    }
    const s = c.status;
    const wasMouse = s.useMouse;
    s.useMouse = false;
    if (!wasMouse || c.expoActive) {
      pointer.cancelInertia();
      return;
    }
    if (!c.dragInertia) {
      s.dragMoved = false;
      return;
    }
    // A click (no movement) keeps the click selection path untouched.
    if (!s.dragMoved) {
      s.lastAngularVelocity = 0;
      return;
    }
    const now = Date.now();
    const fresh = s.lastMoveMs > 0 && now - s.lastMoveMs <= 150;
    const velocity = Constants.inertiaVelocity(fresh ? s.lastAngularVelocity : 0);
    s.dragMoved = false;
    s.lastAngularVelocity = 0;
    if (velocity !== 0 && !Constants.inertiaStopped(velocity)) {
      c.inertiaVelocity = velocity;
      c.inertiaDriving = true;
    } else {
      c.snapToNearestFace();
    }
  }

  function mouseMoved(newPos) {
    const c = pointer.controller;
    if (c !== null && c !== undefined) {
      c.status.currentPos = newPos;
    }
  }

  // Pinch gesture zoom: multiplicative factor clamped to the wheel bounds.
  function zoomBy(factor) {
    const c = pointer.controller;
    if (c === null || c === undefined) {
      return;
    }
    c.touchIdle();
    pointer.cancelInertia();
    if (c.expoActive || c.scaleActive) {
      return;
    }
    if (c.wallMode) {
      const minRadius = c.wallController.zoomMin();
      const maxRadius = c.wallController.zoomMax();
      c.radius = Constants.zoomRadius(c.radius, factor, minRadius, maxRadius);
      return;
    }
    c.radius = Constants.zoomRadius(c.radius, factor, c.minRadius, c.maxRadius);
  }

  // Middle-drag pan step: content follows the pointer (camera moves the
  // opposite way), clamped by Constants.panOffset to +/-0.5 * radius.
  function applyPanDelta(dxPixels, dyPixels) {
    const c = pointer.controller;
    if (c === null || c === undefined || c.expoActive || c.scaleActive) {
      return;
    }
    const scale = c.panScale();
    const next = Constants.panOffset(c.panX, c.panY, -dxPixels * scale, dyPixels * scale, c.radius, Constants.DEFAULT_PAN_LIMIT);
    c.panX = next.x;
    c.panY = next.y;
    c.touchIdle();
  }

  function resetPan() {
    const c = pointer.controller;
    if (c === null || c === undefined) {
      return;
    }
    c.panX = 0;
    c.panY = 0;
    c.savedExpoPanX = 0;
    c.savedExpoPanY = 0;
    c.hasSavedExpoPan = false;
  }

  DragHandler {
    id: dragHandler

    target: null
    acceptedButtons: Qt.LeftButton
    acceptedModifiers: Qt.NoModifier
    // Expo and WallMode own the frontal grid: the left orbit gesture does
    // nothing there (no busy, no face/background fade).
    enabled: pointer.controller !== null && pointer.controller !== undefined && !pointer.controller.expoActive && !pointer.controller.wallMode && !pointer.controller.scaleActive && !pointer.controller.followShared
    onCentroidChanged: {
      if (pointer.controller !== null && pointer.controller !== undefined && !pointer.controller.expoActive) {
        pointer.mouseMoved(Qt.vector2d(centroid.position.x, centroid.position.y));
      }
    }
    onActiveChanged: {
      if (pointer.controller === null || pointer.controller === undefined) {
        return;
      }
      if (dragHandler.active) {
        if (!pointer.controller.expoActive) {
          pointer.mousePressed(Qt.vector2d(centroid.position.x, centroid.position.y));
        }
      } else {
        pointer.mouseReleased();
      }
    }
  }

  DragHandler {
    id: panHandler

    target: null
    acceptedButtons: Qt.MiddleButton
    acceptedModifiers: Qt.NoModifier
    enabled: pointer.controller !== null && pointer.controller !== undefined && !pointer.controller.wallMode && !pointer.controller.scaleActive && !pointer.controller.followShared
    property vector2d lastPanPos: Qt.vector2d(0, 0)
    onActiveChanged: {
      if (pointer.controller === null || pointer.controller === undefined) {
        return;
      }
      if (panHandler.active) {
        pointer.cancelInertia();
        pointer.controller.wheelAccum = 0;
        panHandler.lastPanPos = Qt.vector2d(centroid.position.x, centroid.position.y);
        pointer.controller.forceActiveFocus();
        pointer.controller.touchIdle();
      }
    }
    onCentroidChanged: {
      if (!panHandler.active || pointer.controller === null || pointer.controller === undefined) {
        return;
      }
      const current = Qt.vector2d(centroid.position.x, centroid.position.y);
      pointer.applyPanDelta(current.x - panHandler.lastPanPos.x, current.y - panHandler.lastPanPos.y);
      panHandler.lastPanPos = current;
    }
  }

  WheelHandler {
    id: wheelHandler

    orientation: Qt.Vertical
    target: null
    enabled: pointer.controller !== null && pointer.controller !== undefined && !pointer.controller.wallMode && !pointer.controller.scaleActive && !pointer.controller.followShared
    onWheel: event => {
      const c = pointer.controller;
      if (c === null || c === undefined) {
        return;
      }
      c.touchIdle();
      pointer.cancelInertia();
      if (c.expoActive) {
        return;
      }
      const sign = event.inverted ? -1 : 1;
      if (c.wheelRotate) {
        // One face/desktop per 120-unit notch; positive (wheel up) turns right.
        c.wheelAccum += sign * event.angleDelta.y;
        while (c.wheelAccum >= 120) {
          c.wheelAccum -= 120;
          c.rotateToRight();
        }
        while (c.wheelAccum <= -120) {
          c.wheelAccum += 120;
          c.rotateToLeft();
        }
        return;
      }
      c.wheelAccum = 0;
      const delta = sign * event.angleDelta.y * 0.01;
      // Proportional step, clamped: a fast wheel would cross clipNear.
      c.radius = Math.max(c.minRadius, Math.min(c.maxRadius, c.radius + c.radius * 0.1 * delta));
    }
  }

  TapHandler {
    enabled: pointer.controller !== null && pointer.controller !== undefined && !pointer.controller.scaleActive
    onTapped: pointer.controller.forceActiveFocus()
  }

  FrameAnimation {
    id: inputAnimation
    running: pointer.controller !== null && pointer.controller !== undefined && pointer.controller.busy && effect.visible === true && effect.activated === true && pointer.controller.drawOnThisScreen && !pointer.controller.expoActive && !pointer.controller.scaleActive
    onTriggered: pointer.processInput(inputAnimation.frameTime)
  }
}
