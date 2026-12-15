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

// Idle orbit and post-drag inertia, extracted from CubeCameraController. Both
// write the pose frame by frame and keep their own FrameAnimation so a
// disabled feature runs no clock.
Item {
  id: motion
  width: 0
  height: 0

  property var controller: null

  // Retouches the idle clock on a pointer or key turn; a transition never does,
  // so the orbit waits Delay after the opening move.
  function touchIdle() {
    const c = motion.controller;
    if (c === null || c === undefined) {
      return;
    }
    c.lastInteractMs = Date.now();
    c.lastIdleMs = 0;
    c.idleDriving = false;
  }

  // Idle orbit: after autoRotateDelay seconds without input the camera drifts
  // at autoRotateSpeed, one step per tick (a disabled animation cannot pile up
  // a jump) and clamped to the turn range.
  function idleTick() {
    const c = motion.controller;
    if (c === null || c === undefined) {
      return;
    }
    const now = Date.now();
    if (!c.autoRotate || c.busy || c.inertiaDriving || c.expoActive || c.wallMode || c.scaleActive || c.followShared || !effect.activated || c.rotationAnimating) {
      // Keep the step base fresh across a blocked run.
      c.lastIdleMs = now;
      c.idleDriving = false;
      return;
    }
    if (c.lastInteractMs === 0) {
      c.lastInteractMs = now;
    }
    if ((now - c.lastInteractMs) / 1000 < Math.max(0, c.autoRotateDelay)) {
      c.lastIdleMs = now;
      c.idleDriving = false;
      return;
    }
    const dt = c.lastIdleMs > 0 ? Math.min(0.1, Math.max(0, (now - c.lastIdleMs) / 1000)) : 0;
    c.lastIdleMs = now;
    if (dt <= 0) {
      return;
    }
    const euler = c.rotation.toEulerAngles();
    // deg/s = turns per 10 s * 36.
    const next = Constants.clampAzimuthRange(euler.y + c.autoRotateSpeed * 36 * dt, c.azimuthMin, c.azimuthMax);
    c.idleDriving = true;
    c.rotation = Quaternion.fromEulerAngles(euler.x, next, euler.z);
  }

  // Soft snap to the nearest face azimuth; elevation is preserved (the same
  // convention as resyncToState). After an inertia frame the Behavior needs a
  // later tick to re-arm (same pattern as openTransition).
  function snapToNearestFace() {
    const c = motion.controller;
    if (c === null || c === undefined || c.expoActive || c.wallMode || c.scaleActive) {
      return;
    }
    const euler = c.rotation.toEulerAngles();
    const target = Constants.nearestFaceAngle(euler.y, c.faceAzimuthList(), c.azimuthMin, c.azimuthMax);
    const elevation = euler.x;
    c.inertiaDriving = false;
    // Defer one tick so the Behavior re-arms after inertiaDriving cleared.
    Qt.callLater(() => {
      if (!effect.activated || c.expoActive || c.busy || c.inertiaDriving) {
        return;
      }
      c.rotation = Quaternion.fromEulerAngles(elevation, target, 0);
    });
  }

  // One inertia frame: exact exponential decay + displacement, clamped to the
  // turn range; below the threshold it snaps to the nearest face.
  function inertiaTick(dt) {
    const c = motion.controller;
    if (c === null || c === undefined) {
      return;
    }
    if (c.expoActive || c.scaleActive || !c.dragInertia) {
      c.cancelInertia();
      return;
    }
    const step = Constants.inertiaStep(c.inertiaVelocity, dt);
    c.inertiaVelocity = step.velocity;
    const euler = c.rotation.toEulerAngles();
    let azimuth = euler.y + step.delta;
    if (c.azimuthMin != null && c.azimuthMax != null) {
      azimuth = Math.min(Number(c.azimuthMax), Math.max(Number(c.azimuthMin), azimuth));
    } else {
      azimuth = azimuth % 360;
    }
    c.inertiaDriving = true;
    if (step.delta !== 0) {
      c.rotation = Quaternion.fromEulerAngles(euler.x, azimuth, 0);
    }
    if (Constants.inertiaStopped(c.inertiaVelocity)) {
      c.inertiaVelocity = 0;
      motion.snapToNearestFace();
    }
  }

  // Frame-paced idle orbit: a 200 ms timer stepped the rotation at 5 Hz and
  // the drift looked stuck. One write per rendered frame keeps it smooth.
  FrameAnimation {
    running: motion.controller !== null && motion.controller !== undefined && motion.controller.autoRotate === true && effect.visible === true && effect.activated === true && motion.controller.drawOnThisScreen && !motion.controller.expoActive && !motion.controller.wallMode && !motion.controller.scaleActive && !motion.controller.followShared
    onTriggered: motion.idleTick()
  }

  // Drag inertia: runs only while the decayed velocity is above the stop
  // threshold; the last frame snaps to the nearest face.
  FrameAnimation {
    id: inertiaAnimation
    running: motion.controller !== null && motion.controller !== undefined && motion.controller.inertiaDriving && effect.visible === true && effect.activated === true && motion.controller.drawOnThisScreen && !motion.controller.expoActive && !motion.controller.scaleActive
    onTriggered: motion.inertiaTick(inertiaAnimation.frameTime)
  }
}
