/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import "../../domain/aquarium/atlantisConstants.js" as Atlantis

// Fast-spin disturbance sampler extracted from ScreenView: a 16 ms clock
// measures the angular speed of the live camera rotation and feeds a decaying
// tank-disturbance amount. Programmatic rotations idle at 0; only a fast
// user-driven spin shakes the aquarium. Outputs that do not draw never run it
// and expo (which hides the interior) pauses it.
Item {
  id: sampler
  visible: false
  width: 0
  height: 0

  // QML camera controller (CubeCameraController); property var keeps qmllint
  // from treating it as a plain QtObject without its live members.
  property var cameraController: null
  property bool running: false
  property real disturbance: 0

  // Previous quaternion sample and wall time (ms): the delta is an angular
  // speed (components, see spinSpeedDeg).
  property real spinPrevScalar: 1
  property real spinPrevX: 0
  property real spinPrevY: 0
  property real spinPrevZ: 0
  property real spinLastMs: 0
  // Scratch pair for spinSpeedDeg, mutated in place: no allocation per tick at
  // 62.5 Hz.
  property var spinPrevScratch: ({
      scalar: 1,
      x: 0,
      y: 0,
      z: 0
    })
  property var spinCurScratch: ({
      scalar: 1,
      x: 0,
      y: 0,
      z: 0
    })
  // Component arrays for spinSpeedDeg (same no-allocation rule).
  property var spinPrevArr: []
  property var spinCurArr: []

  function sampleSpin() {
    if (sampler.cameraController === null || sampler.cameraController === undefined) {
      return;
    }
    const now = Date.now();
    const q = sampler.cameraController.rotation;
    // Idle: refresh the baseline so the next gesture measures from now.
    if (!sampler.cameraController.turning && sampler.disturbance <= 0.001) {
      sampler.disturbance = 0;
      sampler.spinLastMs = now;
      sampler.spinPrevScalar = q.scalar;
      sampler.spinPrevX = q.x;
      sampler.spinPrevY = q.y;
      sampler.spinPrevZ = q.z;
      return;
    }
    const dtMs = sampler.spinLastMs > 0 ? now - sampler.spinLastMs : 0;
    const elapsed = dtMs > 0 ? Math.max(1, dtMs) / 1000 : 0;
    const prev = sampler.spinPrevScratch;
    prev.scalar = sampler.spinPrevScalar;
    prev.x = sampler.spinPrevX;
    prev.y = sampler.spinPrevY;
    prev.z = sampler.spinPrevZ;
    const cur = sampler.spinCurScratch;
    cur.scalar = q.scalar;
    cur.x = q.x;
    cur.y = q.y;
    cur.z = q.z;
    const speed = Atlantis.spinSpeedDeg(prev, cur, dtMs, sampler.spinPrevArr, sampler.spinCurArr);
    sampler.spinLastMs = now;
    sampler.spinPrevScalar = q.scalar;
    sampler.spinPrevX = q.x;
    sampler.spinPrevY = q.y;
    sampler.spinPrevZ = q.z;
    if (elapsed <= 0) {
      return;
    }
    const target = sampler.cameraController.turning && !sampler.cameraController.idleDriving ? Atlantis.spinDisturbance(speed) : 0;
    // Only the target is gated, so the decay always runs.
    sampler.disturbance = Math.max(sampler.disturbance * Math.exp(-elapsed / 0.9), target);
  }

  Timer {
    interval: 16
    repeat: true
    running: sampler.running
    onTriggered: sampler.sampleSpin()
  }
}
