/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import QtQuick3D

// qmllint: cameraController is the runtime owner passed by CubeCameraController;
// effect is the KWin effect context.
// qmllint disable unqualified missing-property

// Close-pose and opening move extracted from CubeCameraController (the camera
// open/close animation math).
QtObject {
  id: openPose

  property var cameraController: null

  function holdClosePose() {
    const camera = openPose.cameraController;
    if (camera === null || camera === undefined) {
      return;
    }
    // Set by hand: no state change fires at construction and a spin would
    // shake the aquarium.
    camera.inhibitTransition();
    camera.instantSnap = true;
    camera.radius = camera.closeRadius();
    if (camera.wallMode) {
      if (camera.wallController !== null && camera.wallController !== undefined) {
        camera.wallController.syncFromDesktop(false);
      }
      camera.rotation = Quaternion.fromEulerAngles(0, 0, 0);
    } else {
      camera.rotation = Quaternion.fromEulerAngles(0, camera.targetAzimuth(), 0);
    }
  }

  function holdFollowerClose() {
    const camera = openPose.cameraController;
    if (camera === null || camera === undefined) {
      return;
    }
    camera.applyingShared = true;
    openPose.holdClosePose();
    camera.applyingShared = false;
  }

  function openTransition() {
    if (!effect.activated) {
      return;
    }
    const camera = openPose.cameraController;
    if (camera === null || camera === undefined) {
      return;
    }
    if (camera.followShared) {
      openPose.holdFollowerClose();
      return;
    }
    openPose.holdClosePose();
    Qt.callLater(() => {
      // Re-arm the Behaviors in their own tick: assigning the target in the same
      // tick as `instantSnap = false` still reads the disabled flag.
      camera.instantSnap = false;
      Qt.callLater(() => {
        if (!effect.activated) {
          return; // closed again before the first frame landed
        }
        camera.radius = camera.openRadiusTarget();
        camera.rotation = camera.openRotationTarget();
      });
    });
  }
}
