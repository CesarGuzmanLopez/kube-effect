/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import QtQuick3D

// qmllint: cameraController/wallController are runtime owners passed by CubeCameraController; members resolve dynamically.
// qmllint disable unqualified missing-property

// Programmatic MultiScreen pose/wall writes. No Behavior easing; no echo to sharedState.
QtObject {
  id: applier

  property var cameraController: null
  property var wallController: null

  function applyPose(yawDeg, pitchDeg, radiusValue, panXValue, panYValue) {
    const camera = applier.cameraController;
    if (camera == null)
      return;
    const euler = camera.orbitRotation.toEulerAngles();
    const yaw = Number.isFinite(Number(yawDeg)) ? Number(yawDeg) : euler.y;
    const pitch = Number.isFinite(Number(pitchDeg)) ? Number(pitchDeg) : euler.x;
    const radius = Number(radiusValue);
    const panX = Number(panXValue);
    const panY = Number(panYValue);
    camera.applyingShared = true;
    if (Number.isFinite(radius)) {
      if (camera.wallMode && !camera.expoActive && applier.wallController != null) {
        camera.radius = applier.wallController.clampRadius(radius);
      } else {
        camera.radius = Math.min(camera.maxRadius, Math.max(camera.minRadius, radius));
      }
    }
    if (camera.wallMode && !camera.expoActive) {
      camera.orbitRotation = Quaternion.fromEulerAngles(0, 0, 0);
    } else {
      camera.orbitRotation = Quaternion.fromEulerAngles(pitch, yaw, 0);
    }
    if (!camera.wallMode) {
      if (Number.isFinite(panX)) {
        camera.panX = panX;
      }
      if (Number.isFinite(panY)) {
        camera.panY = panY;
      }
    }
    camera.applyingShared = false;
  }

  function applyWall(index, x, y) {
    const camera = applier.cameraController;
    if (camera == null)
      return;
    camera.applyingShared = true;
    if (applier.wallController != null) {
      applier.wallController.applySharedState(index, x, y);
    }
    camera.applyingShared = false;
  }
}
