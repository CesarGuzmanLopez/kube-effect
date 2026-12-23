/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import QtQuick3D

// qmllint: cameraController is the runtime owner passed by CubeCameraController;
// effect is the KWin effect context.
// qmllint disable unqualified missing-property

// Close pose and opening move of the camera.
QtObject {
  id: openPose

  property var cameraController: null

  function holdClosePose() {
    const camera = openPose.cameraController;
    if (camera == null) {
      return;
    }
    // Set by hand: no state change fires at construction.
    camera.inhibitTransition();
    camera.instantSnap = true;
    camera.radius = camera.closeRadius();
    if (camera.wallMode) {
      if (camera.wallController != null) {
        camera.wallController.syncFromDesktop(false);
      }
      camera.orbitRotation = Quaternion.fromEulerAngles(0, 0, 0);
    } else {
      camera.orbitRotation = Quaternion.fromEulerAngles(0, camera.targetAzimuth(), 0);
    }
  }

  function holdFollowerClose() {
    const camera = openPose.cameraController;
    if (camera == null) {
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
    if (camera == null) {
      return;
    }
    if (camera.followShared) {
      const shared = effect.sharedState;
      if (shared == null || !shared.hasPose) {
        openPose.holdFollowerClose();
      }
      // A follower has no opening move of its own (the leader's pose drives
      // it): clear the snap flag so its Behaviors re-arm. A shared pose is
      // already final, so the close pose is not forced over it.
      camera.instantSnap = false;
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
        camera.orbitRotation = camera.openRotationTarget();
      });
    });
  }
}
