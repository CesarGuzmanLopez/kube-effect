/*
    SPDX-FileCopyrightText: 2022 Vlad Zahorodnii <vlad.zahorodnii@kde.org>
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import QtQuick3D

import "../../domain/common/constants/core.js" as Constants

// qmllint: effect.* and the required solid's members resolve dynamically.
// qmllint disable missing-property unqualified

// Camera orbit: properties/formulas live in CameraControllerCore; this file
// wires the input/key/idle/inertia helpers, wall controller, open-pose/resync
// helpers, state machine and Behaviors. Each extracted helper keeps its own
// clock and calls back into this controller's public wrappers.
CameraControllerCore {
  id: root

  rotationAnimating: rotationAnimation.running
  sharedPoseApplierRef: sharedPoseApplier
  wallController: wall
  wallSelectedIndex: wall.selectedIndex
  wallTargetX: wall.targetX
  wallTargetY: wall.targetY

  onBusyChanged: {
    if (root.busy) {
      root.touchIdle();
    }
  }
  onStateChanged: {
    root.transitionInhibit = true;
    inhibitTimer.restart();
  }
  Timer {
    id: inhibitTimer
    interval: effect.animationDuration + 50
    onTriggered: root.transitionInhibit = false
  }
  onScaleActiveChanged: {
    if (root.scaleActive) {
      root.releaseKeys();
      root.cancelInertia();
      root.wheelAccum = 0;
      root.status.useMouse = false;
      root.keyDriving = false;
    }
  }
  onWallModeChanged: {
    root.cancelInertia();
    root.wheelAccum = 0;
    root.releaseKeys();
    if (!root.wallMode) {
      root.resyncToState();
      return;
    }
    if (!root.expoActive) {
      wall.syncFromDesktop(false);
      root.rotation = Quaternion.fromEulerAngles(0, 0, 0);
      root.radius = root.closeRadius();
    }
  }
  onExpoActiveChanged: {
    if (root.expoActive) {
      if (!root.hasSavedExpoPose) {
        root.savedExpoRotation = root.rotation;
        root.savedExpoRadius = root.radius;
        root.hasSavedExpoPose = true;
      }
      if (!root.hasSavedExpoPan) {
        root.savedExpoPanX = root.panX;
        root.savedExpoPanY = root.panY;
        root.hasSavedExpoPan = true;
      }
      // Left drag is ignored in expo: drop any live drag and centre the grid.
      root.cancelInertia();
      root.wheelAccum = 0;
      root.status.useMouse = false;
      root.idleDriving = false;
      root.panX = 0;
      root.panY = 0;
      root.rotation = Quaternion.fromEulerAngles(0, 0, 0);
      root.radius = root.expoRadius();
    } else {
      if (root.hasSavedExpoPose) {
        root.rotation = root.savedExpoRotation;
        root.radius = root.savedExpoRadius;
        root.hasSavedExpoPose = false;
      }
      if (root.hasSavedExpoPan) {
        root.panX = root.savedExpoPanX;
        root.panY = root.savedExpoPanY;
        root.hasSavedExpoPan = false;
      } else {
        root.panX = 0;
        root.panY = 0;
      }
    }
  }
  onAnimationArmedChanged: {
    if (root.animationArmed) {
      root.openTransition();
    }
  }
  Component.onCompleted: {
    // Capture the stock camera FOV before applying Fisheye so off is an exact
    // identity even if a future Qt changes PerspectiveCamera's default.
    const stockFov = Number(root.viewCamera !== null && root.viewCamera !== undefined ? root.viewCamera.fieldOfView : NaN);
    if (Number.isFinite(stockFov) && stockFov > 1 && stockFov < 179) {
      root.baseFieldOfView = stockFov;
    }
    root.applyFieldOfView();
    if (!effect.activated) {
      return;
    }
    if (root.followShared) {
      openPose.holdFollowerClose();
    } else {
      openPose.holdClosePose();
    }
    if (root.animationArmed) {
      openPose.openTransition();
    }
  }
  // Teardown: a held key must not survive its scene.
  Component.onDestruction: root.releaseKeys()

  function touchIdle() {
    motion.touchIdle();
  }
  function idleTick() {
    motion.idleTick();
  }
  function snapToNearestFace() {
    motion.snapToNearestFace();
  }
  function inertiaTick(dt) {
    motion.inertiaTick(dt);
  }
  function releaseKeys() {
    keys.releaseKeys();
  }
  function keyApply(stepDeg, zoomFactor) {
    keys.keyApply(stepDeg, zoomFactor);
  }
  function keyTick() {
    keys.keyTick();
  }
  function setKeyHeld(keyCode, down) {
    keys.setKeyHeld(keyCode, down);
  }
  function cancelInertia() {
    pointerInput.cancelInertia();
  }
  function mousePressed(newPos) {
    pointerInput.mousePressed(newPos);
  }
  function mouseReleased() {
    pointerInput.mouseReleased();
  }
  function mouseMoved(newPos) {
    pointerInput.mouseMoved(newPos);
  }
  function zoomBy(factor) {
    pointerInput.zoomBy(factor);
  }
  function applyPanDelta(dxPixels, dyPixels) {
    pointerInput.applyPanDelta(dxPixels, dyPixels);
  }
  function resetPan() {
    pointerInput.resetPan();
  }

  // Arrow turn: limited ranges cycle real faces; open ranges with holes wrap to
  // the next real face; full grids keep the raw tick walk.
  function rotateBy(direction) {
    root.touchIdle();
    root.cancelInertia();
    if (rotationAnimation.running || root.expoActive || root.wallMode || root.scaleActive) {
      return;
    }
    const eulerAngles = root.rotation.toEulerAngles();
    const next = Constants.arrowAzimuth(eulerAngles.y, direction, root.solid.angleTick, root.azimuthMin, root.azimuthMax, root.faceAzimuthList());
    root.rotation = Quaternion.fromEulerAngles(0, next - eulerAngles.y, 0).times(root.rotation);
  }
  function rotateToLeft() {
    root.rotateBy(-1);
  }
  function rotateToRight() {
    root.rotateBy(1);
  }

  // The pose the user sees first and the opening move live in
  // CameraOpenPose.qml; inhibitTransition is the shared timer reset.
  function inhibitTransition() {
    root.transitionInhibit = true;
    inhibitTimer.restart();
  }
  function holdClosePose() {
    openPose.holdClosePose();
  }
  function openTransition() {
    openPose.openTransition();
  }
  function resyncToState() {
    cameraResync.resyncToState();
  }

  CameraKeys {
    id: keys
    controller: root
  }
  CameraMotion {
    id: motion
    controller: root
  }
  CameraPointer {
    id: pointerInput
    anchors.fill: parent
    controller: root
  }
  CameraOpenPose {
    id: openPose
    cameraController: root
  }
  SharedPoseApplier {
    id: sharedPoseApplier
    cameraController: root
    wallController: wall
  }
  CameraResync {
    id: cameraResync
    cameraController: root
  }
  WallController {
    id: wall
    anchors.fill: parent
    solid: root.solid
    viewCamera: root.viewCamera
    cameraRoot: root
    active: root.wallMode && effect.activated === true && !root.scaleActive
    expoActive: root.expoActive
    wheelRotate: root.wheelRotate
    animationDuration: effect.animationDuration
  }

  // close at rest, distant while active (the states below).
  state: effect.activated ? "distant" : "close"
  onRotationChanged: root.updateCamera()
  onRadiusChanged: root.updateCamera()
  onPanXChanged: root.updateCamera()
  onPanYChanged: root.updateCamera()
  states: [
    State {
      name: "close"

      PropertyChanges {
        root.radius: closeRadius()
        root.rotation: Quaternion.fromEulerAngles(0, targetAzimuth(), 0)
      }
    },
    State {
      name: "distant"

      PropertyChanges {
        root.radius: root.openRadiusTarget()
        root.rotation: root.openRotationTarget()
      }
    }
  ]

  // The drift writes a target every 200 ms and would restart the easing: it
  // snaps while idleDriving, every other move keeps the Behavior.
  Behavior on rotation {
    enabled: !root.busy && !root.instantSnap && !root.idleDriving && !root.keyDriving && !root.inertiaDriving && !root.applyingShared

    QuaternionAnimation {
      id: rotationAnimation

      duration: effect.animationDuration
      easing.type: Easing.OutCubic
    }
  }

  Behavior on radius {
    enabled: !root.instantSnap && !root.keyDriving && !root.applyingShared

    NumberAnimation {
      duration: effect.animationDuration
      easing.type: Easing.OutCubic
    }
  }
}
