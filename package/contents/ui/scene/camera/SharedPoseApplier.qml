/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import QtQuick3D

// qmllint: cameraController/wallController are runtime owners passed by the
// hosting CubeCameraController; their members are resolved dynamically.
// qmllint disable unqualified missing-property

// Programmatic MultiScreen pose/wall writes extracted from
// CubeCameraController: applied without Behavior easing and without echoing
// the values back into sharedState.
QtObject {
  id: applier

  property var cameraController: null
  property var wallController: null

  function applyPose(yawDeg, pitchDeg, radiusValue, panXValue, panYValue) {
    const camera = applier.cameraController;
    if (camera === null || camera === undefined) {
      return;
    }
    const euler = camera.rotation.toEulerAngles();
    const yaw = Number.isFinite(Number(yawDeg)) ? Number(yawDeg) : euler.y;
    const pitch = Number.isFinite(Number(pitchDeg)) ? Number(pitchDeg) : euler.x;
    const radius = Number(radiusValue);
    const panX = Number(panXValue);
    const panY = Number(panYValue);
    camera.applyingShared = true;
    if (Number.isFinite(radius)) {
      if (camera.wallMode && !camera.expoActive && applier.wallController !== null && applier.wallController !== undefined) {
        camera.radius = applier.wallController.clampRadius(radius);
      } else {
        camera.radius = Math.min(camera.maxRadius, Math.max(camera.minRadius, radius));
      }
    }
    if (camera.wallMode && !camera.expoActive) {
      camera.rotation = Quaternion.fromEulerAngles(0, 0, 0);
    } else {
      camera.rotation = Quaternion.fromEulerAngles(pitch, yaw, 0);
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
    if (camera === null || camera === undefined) {
      return;
    }
    camera.applyingShared = true;
    if (applier.wallController !== null && applier.wallController !== undefined) {
      applier.wallController.applySharedState(index, x, y);
    }
    camera.applyingShared = false;
  }
}
