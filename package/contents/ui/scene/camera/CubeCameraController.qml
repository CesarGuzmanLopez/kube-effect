/*
    SPDX-FileCopyrightText: 2022 Vlad Zahorodnii <vlad.zahorodnii@kde.org>
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import QtQuick3D
import "../../domain/common/constants/core.js" as Constants

// qmllint: effect.* here is the KWin effect context of the hosting
// SceneEffect, the documented unbound usage for effect QML.
// qmllint disable unqualified

// Camera orbit: drag, wheel, the turn range and the close/distant states with
// their radius and azimuth formulas.
Item {
  id: root

  onBusyChanged: {
    if (root.busy) {
      root.touchIdle();
    }
  }
  readonly property bool busy: status.useMouse
  // Keeps a state transition out of `turning`: radius and rotation move
  // together and the fades must not pulse. Timer-bounded, so it self-clears.
  property bool transitionInhibit: false
  // Initial snap only: the open move must start at the close radius instead of
  // animating from the construction default.
  property bool instantSnap: false
  onStateChanged: {
    root.transitionInhibit = true;
    inhibitTimer.restart();
  }
  Timer {
    id: inhibitTimer
    interval: effect.animationDuration + 50
    onTriggered: root.transitionInhibit = false
  }
  Timer {
    id: idleTimer
    interval: 200
    repeat: true
    running: effect.activated
    onTriggered: root.idleTick()
  }

  // Retouches the idle clock on a pointer or key turn; a transition never does,
  // so the orbit waits Delay after the opening move.
  function touchIdle() {
    root.lastInteractMs = Date.now();
    root.lastIdleMs = 0;
    root.idleDriving = false;
  }

  // Idle orbit: after autoRotateDelay seconds without input the camera drifts
  // at autoRotateSpeed, one step per tick (a disabled animation cannot pile up
  // a jump) and clamped to the turn range.
  function idleTick() {
    const now = Date.now();
    if (!root.autoRotate || root.busy || !effect.activated || rotationAnimation.running) {
      // Keep the step base fresh across a blocked run.
      root.lastIdleMs = now;
      root.idleDriving = false;
      return;
    }
    if (root.lastInteractMs === 0) {
      root.lastInteractMs = now;
    }
    if ((now - root.lastInteractMs) / 1000 < Math.max(0, root.autoRotateDelay)) {
      root.lastIdleMs = now;
      root.idleDriving = false;
      return;
    }
    const dt = root.lastIdleMs > 0 ? Math.min(0.5, Math.max(0.05, (now - root.lastIdleMs) / 1000)) : 0.2;
    root.lastIdleMs = now;
    const euler = root.rotation.toEulerAngles();
    // deg/s = turns per 10 s * 36.
    const next = Constants.clampAzimuthRange(euler.y + root.autoRotateSpeed * 36 * dt, root.azimuthMin, root.azimuthMax);
    root.idleDriving = true;
    root.rotation = Quaternion.fromEulerAngles(euler.x, next, euler.z);
  }
  readonly property bool turning: root.busy || (rotationAnimation.running && !root.transitionInhibit && !root.idleDriving)

  required property Camera viewCamera
  // The solid every formula measures.
  required property Node solid
  // Quaternion override of Item.rotation; nothing renders this item, the states
  // and handlers drive the camera.
  property quaternion rotation: Quaternion.fromEulerAngles(0, 0, 0)
  property real radius: 2000
  property real xSpeed: 10
  property real ySpeed: 10
  property bool xInvert: false
  property bool yInvert: false
  // Zoom bounds from safeViewRadius (an unclamped wheel step would cross
  // clipNear).
  property real minRadius: 100
  property real maxRadius: 20000
  // idleDriving keeps the drift out of `turning`: faces do not fade and the
  // aquarium never reads a fast spin.
  property bool autoRotate: false
  property real autoRotateDelay: 5
  // Turns per 10 s (real value; 0.15 = slow drift).
  property real autoRotateSpeed: 0.15
  property bool idleDriving: false
  property double lastInteractMs: 0
  property double lastIdleMs: 0
  // Distant-state multiplier of safeViewRadius, already resolved (the
  // controller reads no config).
  property real distanceFactor: Constants.DISTANCE_FACTOR_DEFAULT
  // Turn range: null/null = free wrap (two-sided sheet, arc cylinders),
  // [-80, 80] for the flat one-desktop sheet. Drag clamps the raw sum so a pull
  // cannot teleport; arrows and states clamp via Constants.
  property var azimuthMin: null
  property var azimuthMax: null

  // Target yaw: the desktop azimuth through the range clamp.
  function targetAzimuth() {
    return Constants.clampAzimuthRange(solid.desktopAzimuth(solid.currentDesktop), root.azimuthMin, root.azimuthMax); // qmllint disable missing-property
  }

  // Distance at which a face of faceSize.height fills the screen vertically;
  // both state radii add it.
  function faceFit() {
    return 0.5 * solid.faceSize.height / Math.tan(0.5 * viewCamera.fieldOfView * Math.PI / 180); // qmllint disable missing-property
  }

  function closeRadius() {
    return solid.faceDistance + faceFit(); // qmllint disable missing-property
  }

  function distantRadius() {
    return solid.safeViewRadius * root.distanceFactor + faceFit(); // qmllint disable missing-property
  }

  // ScreenView arms this on the first painted frame (or a timeout): the opening
  // move would burn out before the first frame reaches the screen.
  property bool animationArmed: false
  onAnimationArmedChanged: {
    if (root.animationArmed) {
      root.openTransition();
    }
  }

  // The pose the user sees first: one face fills the screen, so the cube
  // opens from what still reads as the flat desktop.
  function holdClosePose() {
    // Set by hand: no state change fires at construction and a spin would
    // shake the aquarium.
    root.transitionInhibit = true;
    inhibitTimer.restart();
    root.instantSnap = true;
    root.radius = root.closeRadius();
    root.rotation = Quaternion.fromEulerAngles(0, root.targetAzimuth(), 0);
  }

  // The real opening move, once the close pose has reached the screen.
  function openTransition() {
    if (!effect.activated) {
      return;
    }
    root.holdClosePose();
    Qt.callLater(() => {
      // Re-arm the Behaviors in their own tick: assigning the target in the same
      // tick as `instantSnap = false` still reads the disabled flag.
      root.instantSnap = false;
      Qt.callLater(() => {
        if (!effect.activated) {
          return; // closed again before the first frame landed
        }
        root.radius = root.distantRadius();
        root.rotation = Quaternion.fromEulerAngles(0, root.targetAzimuth(), 0).times(Quaternion.fromEulerAngles(-20, 0, 0));
      });
    });
  }

  Component.onCompleted: {
    if (!effect.activated) {
      return;
    }
    root.holdClosePose();
    if (root.animationArmed) {
      root.openTransition();
    }
  }

  // Re-applies the live state's yaw and radius after a shape change: the
  // PropertyChanges bindings die on the first interaction.
  function resyncToState() {
    // Unarmed, a resync would jump to the distant radius unseen.
    if (!root.animationArmed) {
      return;
    }
    const euler = rotation.toEulerAngles();
    // Keep the current elevation (the distant pitch is already in euler.x);
    // re-aim the yaw.
    rotation = Quaternion.fromEulerAngles(euler.x, targetAzimuth(), 0);
    radius = state === "distant" ? distantRadius() : closeRadius();
  }

  // Live face azimuths: the same function that places the faces.
  function faceAzimuthList() {
    const out = [];
    for (let i = 0; i < solid.faceCount; ++i) { // qmllint disable missing-property
      out.push(solid.faceAzimuth(i)); // qmllint disable missing-property
    }
    return out;
  }

  // Arrow turn: limited ranges cycle real faces; open ranges with holes wrap to
  // the next real face; full grids keep the raw tick walk.
  function rotateBy(direction) {
    root.touchIdle();
    if (rotationAnimation.running)
      return;

    const eulerAngles = rotation.toEulerAngles();
    const next = Constants.arrowAzimuth(eulerAngles.y, direction, solid.angleTick, root.azimuthMin, root.azimuthMax, faceAzimuthList()); // qmllint disable missing-property
    rotation = Quaternion.fromEulerAngles(0, next - eulerAngles.y, 0).times(rotation);
  }

  function rotateToLeft() {
    rotateBy(-1);
  }

  function rotateToRight() {
    rotateBy(1);
  }

  // h/l: a small yaw nudge with the drag's range rule, no face snapping.
  function nudgeAzimuth(direction) {
    root.touchIdle();
    if (rotationAnimation.running)
      return;

    const euler = root.rotation.toEulerAngles();
    const azimuth = Constants.nudgeAzimuth(euler.y, direction, Constants.CAMERA_KEY_STEP_DEG, root.azimuthMin, root.azimuthMax);
    root.rotation = Quaternion.fromEulerAngles(euler.x, azimuth, 0);
  }

  // j/k: a small pitch nudge that keeps the azimuth.
  function nudgeElevation(direction) {
    root.touchIdle();
    if (rotationAnimation.running)
      return;

    const euler = root.rotation.toEulerAngles();
    const elevation = Constants.stepElevation(euler.x, direction, status.minElevation, status.maxElevation, Constants.CAMERA_KEY_STEP_DEG);
    root.rotation = Quaternion.fromEulerAngles(elevation, euler.y, 0);
  }

  // Zoom key: the wheel's bounds; the Behavior animates the new radius.
  function zoomBy(direction) {
    root.touchIdle();
    root.radius = Constants.stepZoom(root.radius, direction, root.minRadius, root.maxRadius, Constants.CAMERA_ZOOM_STEP);
  }

  function mousePressed(newPos) {
    root.forceActiveFocus();
    status.currentPos = newPos;
    status.lastPos = newPos;
    status.useMouse = true;
  }

  function mouseReleased() {
    status.useMouse = false;
  }

  function mouseMoved(newPos: vector2d) {
    status.currentPos = newPos;
  }

  function updateCamera() {
    const eulerRotation = root.rotation.toEulerAngles();
    const theta = (eulerRotation.x + 90) * Math.PI / 180;
    const phi = eulerRotation.y * Math.PI / 180;
    viewCamera.position = Qt.vector3d(radius * Math.sin(phi) * Math.sin(theta), radius * Math.cos(theta), radius * Math.cos(phi) * Math.sin(theta));
    viewCamera.rotation = root.rotation;
  }

  // close at rest, distant while active (the states below).
  state: effect.activated ? "distant" : "close"
  onRotationChanged: root.updateCamera()
  onRadiusChanged: root.updateCamera()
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
        root.radius: distantRadius()
        root.rotation: Quaternion.fromEulerAngles(0, targetAzimuth(), 0).times(Quaternion.fromEulerAngles(-20, 0, 0))
      }
    }
  ]

  DragHandler {
    id: dragHandler

    target: null
    acceptedModifiers: Qt.NoModifier
    onCentroidChanged: {
      root.mouseMoved(Qt.vector2d(centroid.position.x, centroid.position.y));
    }
    onActiveChanged: {
      if (dragHandler.active)
        root.mousePressed(Qt.vector2d(centroid.position.x, centroid.position.y));
      else
        root.mouseReleased();
    }
  }

  WheelHandler {
    id: wheelHandler

    orientation: Qt.Vertical
    target: null
    onWheel: event => {
      root.touchIdle();
      let delta = (event.inverted ? -1 : 1) * event.angleDelta.y * 0.01;
      // Proportional step, clamped: a fast wheel would cross clipNear.
      root.radius = Math.max(root.minRadius, Math.min(root.maxRadius, root.radius + root.radius * 0.1 * delta));
    }
  }

  TapHandler {
    onTapped: root.forceActiveFocus()
  }

  FrameAnimation {
    running: root.busy
    onTriggered: status.processInput(frameTime)
  }

  QtObject {
    id: status

    property bool useMouse: false
    property real minElevation: -30
    property real maxElevation: 30
    property vector2d lastPos: Qt.vector2d(0, 0)
    property vector2d currentPos: Qt.vector2d(0, 0)

    function processInput(dt) {
      if (useMouse) {
        // Every drag frame retouches the idle clock, so a long drag never
        // leaves the orbit armed after release.
        root.touchIdle();
        const eulerRotation = root.rotation.toEulerAngles();
        const pixelDelta = Qt.vector2d(lastPos.x - currentPos.x, lastPos.y - currentPos.y);
        lastPos = currentPos;
        let azimuthDelta = pixelDelta.x * root.xSpeed * dt;
        if (root.xInvert)
          azimuthDelta = -azimuthDelta;

        let azimuth;
        // != null catches undefined too: a not-yet-evaluated binding reads as
        // no range.
        if (root.azimuthMin != null && root.azimuthMax != null) {
          // Limited shape: clamp the raw sum, the drag never wraps.
          const target = eulerRotation.y + azimuthDelta;
          azimuth = Math.min(Number(root.azimuthMax), Math.max(Number(root.azimuthMin), target));
        } else {
          // Free turn for the two-sided sheet, drum and polygon.
          azimuth = (eulerRotation.y + azimuthDelta) % 360;
        }
        let elevationDelta = pixelDelta.y * root.ySpeed * dt;
        if (root.yInvert)
          elevationDelta = -elevationDelta;

        let elevation = eulerRotation.x + elevationDelta;
        if (elevation < minElevation)
          elevation = minElevation;
        else if (elevation > maxElevation)
          elevation = maxElevation;
        root.rotation = Quaternion.fromEulerAngles(elevation, azimuth, 0);
      }
    }
  }

  // The drift writes a target every 200 ms and would restart the easing: it
  // snaps while idleDriving, every other move keeps the Behavior.
  Behavior on rotation {
    enabled: !root.busy && !root.instantSnap && !root.idleDriving

    QuaternionAnimation {
      id: rotationAnimation

      duration: effect.animationDuration
      easing.type: Easing.OutCubic
    }
  }

  Behavior on radius {
    enabled: !root.instantSnap

    NumberAnimation {
      duration: effect.animationDuration
      easing.type: Easing.OutCubic
    }
  }
}
