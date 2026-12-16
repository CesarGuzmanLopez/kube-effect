/*
    SPDX-FileCopyrightText: 2022 Vlad Zahorodnii <vlad.zahorodnii@kde.org>
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import QtQuick3D

import "../../domain/common/constants/core.js" as Constants
import "../../domain/common/fisheye.js" as FisheyeMath
import "../../domain/common/geometry/gridLayout.js" as GridLayout

// qmllint: effect.* and the required solid's members resolve dynamically.
// qmllint disable missing-property unqualified

// Camera orbit state, formulas and the live camera pose. CubeCameraController
// adds the input/key/idle/inertia components, the state machine, Behaviors and
// the wall/open-pose helpers. All properties keep their original names so
// ScreenView/ScreenCube and the extracted helpers see the same controller API.
Item {
  id: root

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
  // Held keys: the tick writes rotation and radius straight through, so the
  // Behaviors and 'turning' stay out of it (same precedent as idleDriving).
  property bool keyDriving: false
  property double lastInteractMs: 0
  property double lastIdleMs: 0
  // Hold clock: a press stamps it, so the first tick integrates only the time
  // since the press and not the down-edge step as well.
  property double lastKeyMs: 0
  // Distant-state multiplier of safeViewRadius, already resolved (the
  // controller reads no config).
  property real distanceFactor: Constants.DISTANCE_FACTOR_DEFAULT
  // Fisheye (resolved in ScreenCube, passed by ScreenView). Plan B chosen in
  // Qt 6: ShaderEffect.fragmentShader is a QUrl to a precompiled .qsb and
  // cannot take inline GLSL, so the lens is a wide-angle camera: widen the
  // vertical FOV to FISHEYE_FOV_DEG and scale the pose radius by
  // tan(base/2)/tan(wide/2) so the projected framing (expo, wall, labels and
  // transitions) stays the same while edge perspective widens. Rollback flag:
  // fisheye=false (or FISHEYE_FOV_DEG=60) restores the stock camera.
  property bool fisheye: false
  property real baseFieldOfView: Constants.FISHEYE_BASE_FOV_DEG
  readonly property real effectiveFieldOfView: FisheyeMath.fisheyeFov(root.fisheye, root.baseFieldOfView)
  readonly property real wideAngleScale: FisheyeMath.fisheyeRadiusScale(root.fisheye, root.baseFieldOfView, root.effectiveFieldOfView)
  function applyFieldOfView() {
    if (root.viewCamera !== null && root.viewCamera !== undefined) {
      root.viewCamera.fieldOfView = root.effectiveFieldOfView;
    }
  }
  function cameraPoseRadius() {
    return root.radius * root.wideAngleScale;
  }
  onFisheyeChanged: root.applyFieldOfView()
  // UnfoldOnOpen (resolved in ScreenCube): open to a frontal wall framing
  // instead of the solid's distant orbit pose; close keeps the normal pose.
  property bool unfoldOnOpen: false
  // Expo/Grid: frame the planar grid frontally and block auto-rotate/input;
  // entering saves the previous pose and leaving restores it.
  property bool expoActive: false
  // WallMode (resolved in ScreenCube): frontal fixed camera aimed at the
  // selected grid cell; WallController owns pan/selection/wheel handlers.
  property bool wallMode: false
  // Per-output gate from ScreenView: non-painting outputs run no frame ticks.
  property bool drawOnThisScreen: true
  // Scale window overview pauses camera input and frame ticks.
  property bool scaleActive: false
  // MultiScreen follower: no own idle orbit or opening move; it receives the
  // shared pose (the leader publishes it).
  property bool followShared: false
  // Programmatic shared-pose writes: no echo into sharedState and no Behavior.
  property bool applyingShared: false
  // Keeps a state transition out of `turning`: radius and rotation move
  // together and the fades must not pulse. Timer-bounded, so it self-clears.
  property bool transitionInhibit: false
  // Initial snap only: the open move must start at the close radius instead of
  // animating from the construction default.
  property bool instantSnap: false
  // DragInertia / WheelRotate: resolved in ScreenCube, passed down here.
  property bool dragInertia: false
  property bool wheelRotate: false
  // Inertia angular velocity in deg/s and its driving flag.
  property real inertiaVelocity: 0
  property bool inertiaDriving: false
  // Wheel notches (120 units each) accumulated while WheelRotate is on.
  property real wheelAccum: 0
  // Middle-button pan in world px: shifts the camera in its own right/up
  // plane without changing yaw/pitch. Clamped to +/-0.5 * radius.
  property real panX: 0
  property real panY: 0
  // Turn range: null/null = free wrap (two-sided sheet, arc cylinders),
  // [-80, 80] for the flat one-desktop sheet. Drag clamps the raw sum so a pull
  // cannot teleport; arrows and states clamp via Constants.
  property var azimuthMin: null
  property var azimuthMax: null
  // Expo saved pose/pan.
  property quaternion savedExpoRotation: Qt.quaternion(1, 0, 0, 0)
  property real savedExpoRadius: 0
  property bool hasSavedExpoPose: false
  property real savedExpoPanX: 0
  property real savedExpoPanY: 0
  property bool hasSavedExpoPan: false
  // ScreenView arms this on the first painted frame (or a timeout): the opening
  // move would burn out before the first frame reaches the screen.
  property bool animationArmed: false
  // Bound by CubeCameraController from the live animation/wall/applier objects.
  property bool rotationAnimating: false
  property int wallSelectedIndex: -1
  property real wallTargetX: 0
  property real wallTargetY: 0
  property var wallController: null
  property var sharedPoseApplierRef: null

  // Pointer state used by CameraPointer and the controller.
  property QtObject status: QtObject {
    property bool useMouse: false
    property real minElevation: -30
    property real maxElevation: 30
    property vector2d lastPos: Qt.vector2d(0, 0)
    property vector2d currentPos: Qt.vector2d(0, 0)
    property bool dragMoved: false
    property real lastAngularVelocity: 0
    property double lastMoveMs: 0
  }
  readonly property bool busy: status.useMouse
  // keyDriving: a held key drives the pose frame by frame (see keyTick).
  // inertiaDriving: the post-release drag inertia drives yaw frame by frame.
  // Both count as turning (faces fade and the background dims like a drag)
  // and keep the Behavior from easing their writes.
  readonly property bool turning: !root.wallMode && (root.busy || root.keyDriving || root.inertiaDriving || (root.rotationAnimating && !root.transitionInhibit && !root.idleDriving && !root.keyDriving && !root.inertiaDriving))

  // Target yaw: the desktop azimuth through the range clamp.
  function targetAzimuth() {
    return Constants.clampAzimuthRange(root.solid.desktopAzimuth(root.solid.currentDesktop), root.azimuthMin, root.azimuthMax);
  }

  // Distance at which a face of faceSize.height fills the screen vertically;
  // both state radii add it. Framing formulas use baseFieldOfView (the stock
  // camera); Fisheye scales the pose radius once at updateCamera instead.
  function faceFit() {
    return 0.5 * root.solid.faceSize.height / Math.tan(0.5 * root.baseFieldOfView * Math.PI / 180);
  }

  function closeRadius() {
    if (root.wallMode) {
      // Multi-cell wall: frame the selected cell at ~72 % so neighbours show;
      // a single desktop keeps the full-screen faceFit framing.
      return GridLayout.wallFrameRadius(root.faceFit(), root.solid.faceCount);
    }
    return root.solid.faceDistance + faceFit();
  }

  function distantRadius() {
    return root.solid.safeViewRadius * root.distanceFactor + faceFit();
  }

  // Shared grid framing distance: fit the unified grid layout width/height
  // in the current viewport with one margin. UnfoldOnOpen and Expo expose the
  // same gridLayout dimensions, so both modes get the same framing.
  function gridRadius(margin) {
    const width = Math.max(1, Number(root.solid.unfoldWidth) || 1);
    const height = Math.max(1, Number(root.solid.unfoldHeight) || 1);
    const aspect = root.width > 0 && root.height > 0 ? root.width / root.height : 16 / 9;
    const halfFov = 0.5 * root.baseFieldOfView * Math.PI / 180;
    const fitV = 0.5 * height / Math.tan(halfFov);
    const fitH = 0.5 * width / (Math.tan(halfFov) * aspect);
    const rawMargin = Number(margin);
    const scale = Number.isFinite(rawMargin) && rawMargin > 0 ? rawMargin : 1.12;
    return Math.max(fitV, fitH) * scale;
  }

  // Unfolded wall framing distance (same grid fit as Expo).
  function unfoldRadius() {
    return root.gridRadius(1.12);
  }

  // Expo grid framing distance (same grid fit as UnfoldOnOpen).
  function expoRadius() {
    return root.gridRadius(1.12);
  }

  function openRadiusTarget() {
    if (root.wallMode) {
      return root.closeRadius();
    }
    return root.unfoldOnOpen ? root.unfoldRadius() : root.distantRadius();
  }

  function openRotationTarget() {
    if (root.wallMode || root.unfoldOnOpen) {
      return Quaternion.fromEulerAngles(0, 0, 0);
    }
    return Quaternion.fromEulerAngles(0, root.targetAzimuth(), 0).times(Quaternion.fromEulerAngles(-20, 0, 0));
  }

  // Live face azimuths: the same function that places the faces.
  function faceAzimuthList() {
    const out = [];
    for (let i = 0; i < root.solid.faceCount; ++i) {
      out.push(root.solid.faceAzimuth(i));
    }
    return out;
  }

  // Rotate a vector by a QML quaternion (scalar/x/y/z). Used to pan along
  // the camera's local right/up axes without touching its orientation.
  function rotatedVector(q, vx, vy, vz) {
    const qx = q.x;
    const qy = q.y;
    const qz = q.z;
    const qw = q.scalar;
    const tx = 2 * (qy * vz - qz * vy);
    const ty = 2 * (qz * vx - qx * vz);
    const tz = 2 * (qx * vy - qy * vx);
    return {
      x: vx + qw * tx + (qy * tz - qz * ty),
      y: vy + qw * ty + (qz * tx - qx * tz),
      z: vz + qw * tz + (qx * ty - qy * tx)
    };
  }

  // World px per screen px at the camera distance (vertical FOV).
  function panScale() {
    const height = root.height > 0 ? root.height : 1;
    return 2 * root.radius * Math.tan(0.5 * root.baseFieldOfView * Math.PI / 180) / height;
  }

  function updateCamera() {
    const poseRadius = root.cameraPoseRadius();
    if (root.wallMode && !root.expoActive) {
      root.viewCamera.position = Qt.vector3d(root.wallTargetX, root.wallTargetY, poseRadius);
      root.viewCamera.rotation = root.rotation;
      return;
    }
    const eulerRotation = root.rotation.toEulerAngles();
    const theta = (eulerRotation.x + 90) * Math.PI / 180;
    const phi = eulerRotation.y * Math.PI / 180;
    let x = poseRadius * Math.sin(phi) * Math.sin(theta);
    let y = poseRadius * Math.cos(theta);
    let z = poseRadius * Math.cos(phi) * Math.sin(theta);
    if (!root.expoActive && (root.panX !== 0 || root.panY !== 0)) {
      const right = root.rotatedVector(root.rotation, 1, 0, 0);
      const up = root.rotatedVector(root.rotation, 0, 1, 0);
      x += right.x * root.panX + up.x * root.panY;
      y += right.y * root.panX + up.y * root.panY;
      z += right.z * root.panX + up.z * root.panY;
    }
    root.viewCamera.position = Qt.vector3d(x, y, z);
    root.viewCamera.rotation = root.rotation;
  }
}
