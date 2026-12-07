/*
    SPDX-FileCopyrightText: 2022 Vlad Zahorodnii <vlad.zahorodnii@kde.org>
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: CC0-1.0
*/

import QtQuick
import QtQuick3D
import "constants.js" as Constants

// qmllint: effect.* here is the KWin effect context of the hosting
// SceneEffect, the documented unbound usage for effect QML.
// qmllint disable unqualified

// Orbit controller of the cube camera: drag + wheel + focus, the
// turn range, and the close/distant STATES with their radius/azimuth formulas.
// ScreenView only passes cube, camera and the limits.
Item {
  id: root

  readonly property bool busy: status.useMouse
  // "Cube is moving" signal: drag or a rotation Behavior's animation — never
  // the wheel zoom (not a turn) and never the open/close STATE transition,
  // which moves rotation AND radius together. Keying the fade on it made every
  // open pulse the faces, the window pile and the skybox for the whole
  // transition (the layered pile even flipped Blend/Mask twice).
  // The open/close STATE transition animates radius and rotation together: it
  // is not a turn, so it must not key the fades (faces, window pile, skybox).
  // The inhibit window is sized to the animation and ALWAYS self-clears; a
  // distance test against the state radius would stay stuck if a wheel zoom
  // interrupted the transition.
  property bool transitionInhibit: false
  // True only for the initial snap: the open animation must START at the
  // close radius, and a Behavior on the same frame would animate from the
  // construction default instead (the "inverse zoom" the user saw).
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
  readonly property bool turning: root.busy || (rotationAnimation.running && !root.transitionInhibit)

  required property Camera viewCamera
  // The solid the formulas measure (faceSize/faceDistance/safeViewRadius/
  // currentDesktop/desktopAzimuth/angleTick/faceAzimuth/faceCount).
  required property Node solid
  // "final": intentional quaternion override of QQuickItem.rotation (this
  // Item is never rendered; the states/handlers below drive the camera).
  final property quaternion rotation: Quaternion.fromEulerAngles(0, 0, 0)
  property real radius: 2000
  property real xSpeed: 10
  property real ySpeed: 10
  property bool xInvert: false
  property bool yInvert: false
  // Zoom bounds: ScreenView links them to solid.safeViewRadius so
  // the limits follow the solid size; unclamped wheel steps cross clipNear.
  property real minRadius: 100
  property real maxRadius: 20000
  // Distant-state multiplier of safeViewRadius; ScreenView binds the
  // resolved Constants.distanceFactor (the controller reads no config).
  property real distanceFactor: Constants.DISTANCE_FACTOR_DEFAULT
  // Turn range: null/null = free wrap (two-sided sheet, every
  // cylinder with the arc mesh); [-80, 80] only for the flat sheet with one
  // desktop. The drag clamps the raw sum (no wrap — a pull crossing a bound
  // would teleport); arrows/states clamp via Constants.clampAzimuthRange.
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

  // KWin builds the SceneView when the effect activates, so the FIRST state
  // is applied at construction with no transition: the cube used to appear
  // already at the distant view (the "inverse zoom" jump on open). Start from
  // the close radius/pitch and flip to the live target one event loop later so
  // the Behavior animates the real opening move.
  //
  // That construction happens while the effect window is still hidden, and
  // the first painted frame is one to three hundred milliseconds away
  // (textures, environment light probe, pipelines). Running the move inside
  // that hole spent the whole animation before a single frame reached the
  // screen: the cube jump-cut from the close pose to the distant one.
  // ScreenView arms this on the frame the effect window actually paints (plus
  // a timeout, so a compositor that paints nothing still opens).
  property bool animationArmed: false
  onAnimationArmedChanged: {
    if (root.animationArmed) {
      root.openTransition();
    }
  }

  // The pose the user sees first: one face fills the screen, so the cube
  // opens from what still reads as the flat desktop.
  function holdClosePose() {
    // The opening move must not read as a user spin: it would shake the
    // aquarium and wave the water on every open (the state never changes at
    // construction, so onStateChanged cannot cover it).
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
    // Before the open move is armed the close pose is all there is: a resync
    // (desktop change, shape change) would jump to the distant radius unseen.
    if (!root.animationArmed) {
      return;
    }
    const euler = rotation.toEulerAngles();
    // Keep the current elevation (the distant pitch is already in euler.x
    // after a settled transition); re-aim the yaw.
    rotation = Quaternion.fromEulerAngles(euler.x, targetAzimuth(), 0);
    radius = state === "distant" ? distantRadius() : closeRadius();
  }

  // The live face azimuths from Cube.faceAzimuth (the same function the
  // delegate places faces with): arrows cycle REAL faces.
  function faceAzimuthList() {
    const out = [];
    for (let i = 0; i < solid.faceCount; ++i) { // qmllint disable missing-property
      out.push(solid.faceAzimuth(i)); // qmllint disable missing-property
    }
    return out;
  }

  // Arrow turn (+): limited ranges cycle the real
  // faces; open ranges with holes (three-slot drum) advance to the next REAL
  // face with a full wrap; full grids keep the raw tick walk.
  function rotateBy(direction) {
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
      let delta = (event.inverted ? -1 : 1) * event.angleDelta.y * 0.01;
      // Relative step, clamped: the zoom is proportional, so a fast
      // wheel crosses clipNear without limits.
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
        const eulerRotation = root.rotation.toEulerAngles();
        const pixelDelta = Qt.vector2d(lastPos.x - currentPos.x, lastPos.y - currentPos.y);
        lastPos = currentPos;
        let azimuthDelta = pixelDelta.x * root.xSpeed * dt;
        if (root.xInvert)
          azimuthDelta = -azimuthDelta;

        let azimuth;
        // != null catches undefined too (a not-yet-evaluated binding must
        // read as "no range", never crash the drag branch).
        if (root.azimuthMin != null && root.azimuthMax != null) {
          // Limited shape: the drag NEVER wraps — clamp the raw
          // sum between the bounds so a hard pull cannot reappear on the
          // other side.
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

  Behavior on rotation {
    enabled: !root.busy && !root.instantSnap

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
