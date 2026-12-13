/*
    SPDX-FileCopyrightText: 2022 Vlad Zahorodnii <vlad.zahorodnii@kde.org>
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: CC0-1.0
*/

import QtQuick
import QtQuick3D
import "../../domain/common/constants/core.js" as Constants

// qmllint: effect.* here is the KWin effect context of the hosting
// SceneEffect, the documented unbound usage for effect QML.
// qmllint disable unqualified

// Orbit controller of the cube camera: drag, wheel, the turn range and the
// close/distant states with their radius/azimuth formulas. ScreenView passes
// only the solid and the camera.
Item {
  id: root

  onBusyChanged: {
    if (root.busy) {
      root.touchIdle();
    }
  }
  readonly property bool busy: status.useMouse
  // Inhibits "turning" during the open/close state transition (radius and
  // rotation move together; not a turn, so the fades must not pulse). The
  // timer window always self-clears, surviving an interrupting wheel zoom.
  property bool transitionInhibit: false
  // True only for the initial snap: the open animation must start at the
  // close radius; a Behavior on that frame would animate from the
  // construction default instead.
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

  // Any pointer or key turn retouches the idle clock; the open/close
  // transitions never do (the orbit starts Delay after the opening move).
  function touchIdle() {
    root.lastInteractMs = Date.now();
    root.lastIdleMs = 0;
    root.idleDriving = false;
  }

  // Slow orbit after the delay without input, through the rotation Behavior.
  // The step follows the real tick so a disabled animation/duration cannot
  // pile up one huge jump, and the target honours the turn range (the sheet
  // must never show its back face). A running turn owns the rotation: a 0 s
  // delay must not start the drift on top of the opening/arrow animation.
  function idleTick() {
    const now = Date.now();
    if (!root.autoRotate || root.busy || !effect.activated || rotationAnimation.running) {
      // Keep the step base fresh: the first drift tick after a blocked run
      // starts from the timer interval, not from a stale gap.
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
  // The solid the formulas measure (faceSize/faceDistance/safeViewRadius/
  // currentDesktop/desktopAzimuth/angleTick/faceAzimuth/faceCount).
  required property Node solid
  // Quaternion override of QQuickItem.rotation; this Item is never
  // rendered, states and handlers drive the camera.
  property quaternion rotation: Quaternion.fromEulerAngles(0, 0, 0)
  property real radius: 2000
  property real xSpeed: 10
  property real ySpeed: 10
  property bool xInvert: false
  property bool yInvert: false
  // Zoom bounds; ScreenView links them to solid.safeViewRadius so the limits
  // follow the solid size (unclamped wheel steps would cross clipNear).
  property real minRadius: 100
  property real maxRadius: 20000
  // Idle orbit: after autoRotateDelay seconds without input the camera
  // drifts at 6 deg/s until the next drag, wheel or arrow turn. idleDriving
  // keeps the drift out of `turning`, so faces do not fade and the aquarium
  // never reads it as a fast spin.
  property bool autoRotate: false
  property real autoRotateDelay: 5
  // Turns per 10 s (real value; 0.15 = slow drift).
  property real autoRotateSpeed: 0.15
  property bool idleDriving: false
  property double lastInteractMs: 0
  property double lastIdleMs: 0
  // Distant-state multiplier of safeViewRadius; ScreenView binds the
  // resolved Constants.distanceFactor (the controller reads no config).
  property real distanceFactor: Constants.DISTANCE_FACTOR_DEFAULT
  // Turn range: null/null = free wrap (two-sided sheet, arc cylinders);
  // [-80, 80] for the flat one-desktop sheet. Drag clamps the raw sum (a pull
  // crossing a bound would teleport); arrows/states clamp via Constants.
  property var azimuthMin: null
  property var azimuthMax: null

  // State target yaw: the desktop's azimuth through the range clamp;
  // an open range returns the angle verbatim (free turn).
  function targetAzimuth() {
    return Constants.clampAzimuthRange(solid.desktopAzimuth(solid.currentDesktop), root.azimuthMin, root.azimuthMax); // qmllint disable missing-property
  }

  // Camera distance that makes a face of faceSize.height fill the screen
  // vertically; both state radii sit on top of it.
  function faceFit() {
    return 0.5 * solid.faceSize.height / Math.tan(0.5 * viewCamera.fieldOfView * Math.PI / 180); // qmllint disable missing-property
  }

  function closeRadius() {
    return solid.faceDistance + faceFit(); // qmllint disable missing-property
  }

  function distantRadius() {
    return solid.safeViewRadius * root.distanceFactor + faceFit(); // qmllint disable missing-property
  }

  // ScreenView arms this on the frame the effect window actually paints
  // (plus a timeout, so a compositor that paints nothing still opens): the
  // opening move would burn out before the first frame reaches the screen.
  property bool animationArmed: false
  onAnimationArmedChanged: {
    if (root.animationArmed) {
      root.openTransition();
    }
  }

  // The pose the user sees first: one face fills the screen, so the cube
  // opens from what still reads as the flat desktop.
  function holdClosePose() {
    // Set manually: no state change fires at construction, so onStateChanged
    // cannot cover it (a spin would shake the aquarium and the water).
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
      // Re-arm the Behaviors in their own tick: assigning the target in the
      // same tick as `instantSnap = false` still reads the disabled flag and
      // snaps.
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

  // Re-apply the live state's yaw/radius after a shape change while the
  // effect stays open: the states' PropertyChanges bindings die on
  // the first interaction. Idempotent while alive; the next flip rebuilds them.
  function resyncToState() {
    // Unarmed, the close pose is all there is: a resync would jump to the
    // distant radius unseen.
    if (!root.animationArmed) {
      return;
    }
    const euler = rotation.toEulerAngles();
    // Keep the current elevation (the distant pitch is already in euler.x
    // after a settled transition); re-aim the yaw.
    rotation = Quaternion.fromEulerAngles(euler.x, targetAzimuth(), 0);
    radius = state === "distant" ? distantRadius() : closeRadius();
  }

  // Live face azimuths via solid.faceAzimuth, the same function places the
  // faces with: arrows cycle real faces.
  function faceAzimuthList() {
    const out = [];
    for (let i = 0; i < solid.faceCount; ++i) { // qmllint disable missing-property
      out.push(solid.faceAzimuth(i)); // qmllint disable missing-property
    }
    return out;
  }

  // Arrow turn: limited ranges cycle real faces; open ranges with holes
  // advance to the next real face with a full wrap; full grids keep the raw
  // tick walk.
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

  // close at rest, distant while the effect is active (the states below).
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
      // Proportional clamped step: an unclamped fast wheel would cross
      // clipNear.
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
        // Every drag frame retouches the idle clock: a long drag must not
        // leave the orbit armed right after the release.
        root.touchIdle();
        const eulerRotation = root.rotation.toEulerAngles();
        const pixelDelta = Qt.vector2d(lastPos.x - currentPos.x, lastPos.y - currentPos.y);
        lastPos = currentPos;
        let azimuthDelta = pixelDelta.x * root.xSpeed * dt;
        if (root.xInvert)
          azimuthDelta = -azimuthDelta;

        let azimuth;
        // != null catches undefined too: a not-yet-evaluated binding reads
        // as "no range" and never crashes the drag.
        if (root.azimuthMin != null && root.azimuthMax != null) {
          // Limited shape: clamp the raw sum between the bounds, the drag
          // never wraps (a hard pull must not reappear on the other side).
          const target = eulerRotation.y + azimuthDelta;
          azimuth = Math.min(Number(root.azimuthMax), Math.max(Number(root.azimuthMin), target));
        } else {
          // Two-sided sheet, drum and polygon: full turn, wrap kept.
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

  // The idle drift writes a new target every 200 ms: animating each step with
  // animationDuration would restart the easing and pulse the orbit, so the
  // drift snaps while idleDriving and every other move keeps the Behavior.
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
      id: radiusAnimation
      duration: effect.animationDuration
      easing.type: Easing.OutCubic
    }
  }
}
