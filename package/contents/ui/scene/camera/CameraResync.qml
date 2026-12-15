/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import QtQuick3D

// qmllint: cameraController is the runtime owner passed by the hosting
// CubeCameraController; its members are resolved dynamically.
// qmllint disable unqualified missing-property

// Re-applies the live state's yaw and radius after a shape change: the
// PropertyChanges bindings die on the first interaction.
QtObject {
  id: resync

  property var cameraController: null

  function resyncToState() {
    const camera = resync.cameraController;
    if (camera === null || camera === undefined) {
      return;
    }
    // Unarmed, a resync would jump to the distant radius unseen.
    if (!camera.animationArmed) {
      return;
    }
    // Expo owns the frontal grid pose until the user leaves it.
    if (camera.expoActive) {
      camera.rotation = Quaternion.fromEulerAngles(0, 0, 0);
      camera.radius = camera.expoRadius();
      return;
    }
    if (camera.wallMode) {
      camera.rotation = Quaternion.fromEulerAngles(0, 0, 0);
      if (camera.wallController !== null && camera.wallController !== undefined) {
        camera.wallController.syncFromDesktop(false);
      }
      camera.radius = camera.closeRadius();
      return;
    }
    const euler = camera.rotation.toEulerAngles();
    // Keep the current elevation (the distant pitch is already in euler.x);
    // re-aim the yaw. Unfold keeps the frontal wall pose.
    if (camera.unfoldOnOpen) {
      camera.rotation = camera.openRotationTarget();
    } else {
      camera.rotation = Quaternion.fromEulerAngles(euler.x, camera.targetAzimuth(), 0);
    }
    camera.radius = camera.state === "distant" ? camera.openRadiusTarget() : camera.closeRadius();
  }
}
