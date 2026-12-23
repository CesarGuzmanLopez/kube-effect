/*
    SPDX-FileCopyrightText: 2026 Cesar Guzman
    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick

// MultiScreen bridge between one output's camera controller and the shared
// state owned by main.qml. Publishes pose/wall to sharedState; applies changes
// from other outputs. The applying flags stop the echo.
Item {
  id: sync

  visible: false
  property var sharedState: null
  property var cameraController: null
  property bool multiScreen: false
  property bool active: false
  property bool followShared: false
  property bool applying: false

  function near(a, b) {
    return Math.abs(Number(a) - Number(b)) < 1e-3;
  }

  function publishPose() {
    if (!sync.multiScreen || !sync.active || sync.followShared || sync.sharedState == null || sync.cameraController == null || sync.applying || sync.cameraController.applyingShared) {
      return;
    }
    const shared = sync.sharedState;
    const camera = sync.cameraController;
    const euler = camera.orbitRotation.toEulerAngles();
    sync.applying = true;
    if (!sync.near(shared.yaw, euler.y)) {
      shared.yaw = euler.y;
    }
    if (!sync.near(shared.pitch, euler.x)) {
      shared.pitch = euler.x;
    }
    if (!sync.near(shared.radius, camera.radius)) {
      shared.radius = camera.radius;
    }
    if (!sync.near(shared.panX, camera.panX)) {
      shared.panX = camera.panX;
    }
    if (!sync.near(shared.panY, camera.panY)) {
      shared.panY = camera.panY;
    }
    // hasPose last: listeners read the pose when it flips.
    if (!shared.hasPose) {
      shared.hasPose = true;
    }
    sync.applying = false;
  }

  function applyFromShared() {
    if (!sync.multiScreen || !sync.active || sync.sharedState == null || sync.cameraController == null || sync.applying || sync.cameraController.applyingShared) {
      return;
    }
    const shared = sync.sharedState;
    if (!shared.hasPose) {
      return;
    }
    const camera = sync.cameraController;
    const euler = camera.orbitRotation.toEulerAngles();
    if (sync.near(euler.y, shared.yaw) && sync.near(euler.x, shared.pitch) && sync.near(camera.radius, shared.radius) && sync.near(camera.panX, shared.panX) && sync.near(camera.panY, shared.panY)) {
      return;
    }
    sync.applying = true;
    camera.sharedPoseApplierRef.applyPose(shared.yaw, shared.pitch, shared.radius, shared.panX, shared.panY);
    sync.applying = false;
  }

  function publishWall() {
    if (!sync.multiScreen || !sync.active || sync.followShared || sync.sharedState == null || sync.cameraController == null || sync.applying || sync.cameraController.applyingShared) {
      return;
    }
    const camera = sync.cameraController;
    if (!camera.wallMode) {
      return;
    }
    const shared = sync.sharedState;
    sync.applying = true;
    if (shared.wallSelectedIndex !== camera.wallSelectedIndex) {
      shared.wallSelectedIndex = camera.wallSelectedIndex;
    }
    if (!sync.near(shared.wallTargetX, camera.wallTargetX)) {
      shared.wallTargetX = camera.wallTargetX;
    }
    if (!sync.near(shared.wallTargetY, camera.wallTargetY)) {
      shared.wallTargetY = camera.wallTargetY;
    }
    sync.applying = false;
  }

  function applyWallFromShared() {
    if (!sync.multiScreen || !sync.active || sync.sharedState == null || sync.cameraController == null || sync.applying || sync.cameraController.applyingShared) {
      return;
    }
    const shared = sync.sharedState;
    const camera = sync.cameraController;
    if (!camera.wallMode || shared.wallSelectedIndex < 0) {
      return;
    }
    // The shared target is world px measured on the leader's output: resolve
    // the cell centre on this output so different face sizes agree.
    const point = camera.wallController != null ? camera.wallController.positionOf(shared.wallSelectedIndex) : null;
    const x = point != null ? point.x : shared.wallTargetX;
    const y = point != null ? point.y : shared.wallTargetY;
    if (shared.wallSelectedIndex === camera.wallSelectedIndex && sync.near(x, camera.wallTargetX) && sync.near(y, camera.wallTargetY)) {
      return;
    }
    sync.applying = true;
    camera.sharedPoseApplierRef.applyWall(shared.wallSelectedIndex, x, y);
    sync.applying = false;
  }

  onActiveChanged: {
    if (sync.active && sync.multiScreen) {
      if (!sync.followShared) {
        sync.publishPose();
      }
      sync.publishWall();
    }
  }
  onFollowSharedChanged: {
    if (sync.active && sync.multiScreen && !sync.followShared) {
      sync.publishPose();
      sync.publishWall();
    }
  }

  Connections {
    target: sync.cameraController
    enabled: sync.multiScreen && sync.active && sync.sharedState != null && sync.cameraController != null

    function onOrbitRotationChanged() {
      sync.publishPose();
    }
    function onRadiusChanged() {
      sync.publishPose();
    }
    function onPanXChanged() {
      sync.publishPose();
    }
    function onPanYChanged() {
      sync.publishPose();
    }
    function onWallSelectedIndexChanged() {
      sync.publishWall();
    }
    function onWallTargetXChanged() {
      sync.publishWall();
    }
    function onWallTargetYChanged() {
      sync.publishWall();
    }
  }

  Connections {
    target: sync.sharedState
    enabled: sync.multiScreen && sync.active && sync.sharedState != null && sync.cameraController != null

    function onHasPoseChanged() {
      sync.applyFromShared();
    }
    function onYawChanged() {
      sync.applyFromShared();
    }
    function onPitchChanged() {
      sync.applyFromShared();
    }
    function onRadiusChanged() {
      sync.applyFromShared();
    }
    function onPanXChanged() {
      sync.applyFromShared();
    }
    function onPanYChanged() {
      sync.applyFromShared();
    }
    function onWallSelectedIndexChanged() {
      sync.applyWallFromShared();
    }
    function onWallTargetXChanged() {
      sync.applyWallFromShared();
    }
    function onWallTargetYChanged() {
      sync.applyWallFromShared();
    }
  }
}
