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

// Held camera keys (h/l/j/k, Up/Down) and their tap/hold step math, extracted
// from CubeCameraController. One clock drives every held axis so combinations
// land in a single quaternion.
Item {
  id: keys
  width: 0
  height: 0

  property var controller: null

  // --- held keys --------------------------------------------------------
  // h/l/k/j and Up/Down are held state, never discrete presses: the tick
  // below drives every held axis from one clock, so a held key moves smoothly
  // and the axes combine (turn and tilt in the same frame, h+l cancelling,
  // a turn plus a zoom).
  QtObject {
    id: keyState

    property bool left: false
    property bool right: false
    property bool up: false
    property bool down: false
    property bool zoomIn: false
    property bool zoomOut: false
    readonly property bool any: left || right || up || down || zoomIn || zoomOut
  }

  // Effect closed, key lost, controller torn down: no axis may stay held.
  function releaseKeys() {
    const c = keys.controller;
    if (c === null || c === undefined) {
      return;
    }
    keyState.left = false;
    keyState.right = false;
    keyState.up = false;
    keyState.down = false;
    keyState.zoomIn = false;
    keyState.zoomOut = false;
    c.keyDriving = false;
    c.lastKeyMs = 0;
    c.cancelInertia();
  }

  // One write for every axis. A tap passes the 5 deg step and the zoom factor;
  // the tick passes both scaled by the same step count, so a turn, a tilt and
  // a zoom land in a single quaternion.
  function keyApply(stepDeg, zoomFactor) {
    const c = keys.controller;
    if (c === null || c === undefined || c.expoActive || c.scaleActive) {
      return;
    }
    const zoom = (keyState.zoomIn ? 1 : 0) - (keyState.zoomOut ? 1 : 0);
    if (c.wallMode) {
      if (zoom !== 0) {
        const minRadius = c.wallController.zoomMin();
        const maxRadius = c.wallController.zoomMax();
        c.radius = Constants.stepZoom(c.radius, zoom, minRadius, maxRadius, zoomFactor);
      }
      return;
    }
    const euler = c.rotation.toEulerAngles();
    const horizontal = (keyState.right ? 1 : 0) - (keyState.left ? 1 : 0);
    const vertical = (keyState.up ? 1 : 0) - (keyState.down ? 1 : 0);
    const azimuth = Constants.nudgeAzimuth(euler.y, horizontal, stepDeg, c.azimuthMin, c.azimuthMax);
    const elevation = Constants.stepElevation(euler.x, vertical, c.status.minElevation, c.status.maxElevation, stepDeg);
    c.rotation = Quaternion.fromEulerAngles(elevation, azimuth, 0);
    // A rotation key leaves the radius alone: stepZoom with direction 0 would
    // re-clamp it to minRadius and snap a small distanceFactor in.
    if (zoom !== 0) {
      c.radius = Constants.stepZoom(c.radius, zoom, c.minRadius, c.maxRadius, zoomFactor);
    }
  }

  // Per frame: CAMERA_KEY_HOLD_HZ steps per second, dt clamped by holdSteps so
  // a stalled frame cannot jump. The zoom shares that count as a fractional
  // exponent (0.85^0.128), which is what lets both axes run at once.
  function keyTick() {
    const c = keys.controller;
    if (c === null || c === undefined) {
      return;
    }
    // A drag owns the pose: keys resume when it ends, from a fresh clock so a
    // long drag never lands as one big step.
    if (c.busy || c.expoActive || c.scaleActive) {
      c.lastKeyMs = Date.now();
      c.keyDriving = false;
      return;
    }
    if (!keyState.any) {
      return;
    }
    // Wall clock, not the frame time: the first tick covers only the time since
    // the press, so the down-edge step is not integrated a second time.
    const now = Date.now();
    const dt = c.lastKeyMs > 0 ? (now - c.lastKeyMs) / 1000 : 0;
    c.lastKeyMs = now;
    // Held keys keep the idle orbit armed even when opposite axes cancel.
    c.touchIdle();
    // Opposite keys cancel: write nothing this frame and stop counting as
    // turning, so the faces return opaque.
    if (keyState.left === keyState.right && keyState.up === keyState.down && keyState.zoomIn === keyState.zoomOut) {
      c.keyDriving = false;
      return;
    }
    const steps = Constants.holdSteps(dt, Constants.CAMERA_KEY_HOLD_HZ);
    // A zero/garbage frame is a no-op: the step helpers fall back to the tap
    // step, which would jump instead of doing nothing.
    if (steps <= 0) {
      c.keyDriving = false;
      return;
    }
    // Before the write: the Behaviors must not ease it.
    c.keyDriving = true;
    keys.keyApply(Constants.CAMERA_KEY_STEP_DEG * steps, Math.pow(Constants.CAMERA_ZOOM_STEP, steps));
  }

  // Down edge with nothing else held: one immediate step (5 deg / one zoom
  // step) and no animation; holding then continues at CAMERA_KEY_HOLD_HZ.
  function setKeyHeld(keyCode, down) {
    const c = keys.controller;
    if (c === null || c === undefined || c.scaleActive) {
      return;
    }
    const held = down === true;
    if (held) {
      c.cancelInertia();
      c.wheelAccum = 0;
    }
    const wasAny = keyState.any;
    switch (keyCode) {
    case Qt.Key_H:
      keyState.left = held;
      break;
    case Qt.Key_L:
      keyState.right = held;
      break;
    case Qt.Key_K:
      keyState.up = held;
      break;
    case Qt.Key_J:
      keyState.down = held;
      break;
    case Qt.Key_Up:
      keyState.zoomIn = held;
      break;
    case Qt.Key_Down:
      keyState.zoomOut = held;
      break;
    default:
      return;
    }
    c.touchIdle();
    if (!keyState.any) {
      c.keyDriving = false;
      return;
    }
    if (!held) {
      return;
    }
    // Each press restarts the hold clock for the next tick.
    c.lastKeyMs = Date.now();
    // A drag owns the pose: the step waits for the next activation.
    if (!wasAny && !c.busy) {
      c.keyDriving = true;
      keys.keyApply(Constants.CAMERA_KEY_STEP_DEG, Constants.CAMERA_ZOOM_STEP);
    }
  }

  // Held keys: runs only while an axis is down and the effect is open. The
  // tick, not the key repeat rate, decides both speed and smoothness.
  FrameAnimation {
    running: keyState.any && effect.visible === true && effect.activated === true && keys.controller !== null && keys.controller !== undefined && keys.controller.drawOnThisScreen && !keys.controller.expoActive && !keys.controller.scaleActive
    onTriggered: keys.keyTick()
  }
}
