/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import "../../domain/common/lod.js" as Lod

// qmllint: cameraController/screenCube are runtime owners passed by ScreenView.
// qmllint disable unqualified missing-property

// Imperative camera-ratio/LOD state for one ScreenView: plain properties
// updated from Connections instead of reactive bindings, so the radius ->
// viewRatio -> lodLevel -> grabScale chain cannot loop on WallMode
// activation. Connections cover the few real inputs.
Item {
  id: sync

  visible: false
  width: 0
  height: 0

  property var cameraController: null
  property var screenCube: null
  property real viewRatio: 1
  property int lodLevel: 0

  function updateViewRatio() {
    const cube = sync.screenCube;
    const camera = sync.cameraController;
    if (cube === null || cube === undefined || camera === null || camera === undefined) {
      return;
    }
    const ratio = Number(camera.radius) / Number(cube.safeViewRadius);
    if (Number.isFinite(ratio) && ratio !== sync.viewRatio) {
      sync.viewRatio = ratio;
      sync.updateLodLevel();
    }
  }

  function updateLodLevel() {
    const cube = sync.screenCube;
    const camera = sync.cameraController;
    if (cube === null || cube === undefined || camera === null || camera === undefined) {
      return;
    }
    const next = Lod.lodLevelFor(sync.viewRatio, camera.turning, cube.lowQualityResolved);
    if (next !== sync.lodLevel) {
      sync.lodLevel = next;
    }
  }

  // A new owner may carry a different quality/turning state with the same
  // ratio: refresh the level too, not only the ratio.
  onScreenCubeChanged: {
    sync.updateViewRatio();
    sync.updateLodLevel();
  }
  onCameraControllerChanged: {
    sync.updateViewRatio();
    sync.updateLodLevel();
  }
  Component.onCompleted: {
    sync.updateViewRatio();
    sync.updateLodLevel();
  }

  Connections {
    target: sync.cameraController
    enabled: sync.cameraController !== null && sync.cameraController !== undefined

    function onRadiusChanged() {
      sync.updateViewRatio();
    }
    function onTurningChanged() {
      sync.updateLodLevel();
    }
  }

  Connections {
    target: sync.screenCube
    enabled: sync.screenCube !== null && sync.screenCube !== undefined

    function onSafeViewRadiusChanged() {
      sync.updateViewRatio();
    }
    function onLowQualityResolvedChanged() {
      sync.updateLodLevel();
    }
  }
}
