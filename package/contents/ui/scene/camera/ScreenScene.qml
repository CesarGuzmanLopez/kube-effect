/*
    SPDX-FileCopyrightText: 2022 Vlad Zahorodnii <vlad.zahorodnii@kde.org>
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import QtQuick3D

import "../../domain/common/geometry/layerGeometry.js" as LayerGeometry
import "../../domain/common/lod.js" as Lod
import "../background"

// qmllint: targetScreen is the KWin screen wrapper; effect is the KWin effect
// context; ScreenCube/CubeCameraController are concrete QML components.
// qmllint disable unqualified missing-property

// The 3D View3D scene of one ScreenView: environment/light probe, camera,
// VideoDome, ScreenCube and CubeCameraController. Extracted from ScreenView so
// the per-output composition stays small; config-derived inputs arrive as
// properties (ScreenView remains the single raw config reader).
View3D {
  id: scene

  property bool drawOnThisScreen: true
  property bool expoActive: false
  property bool scaleActive: false
  property bool followShared: false
  property bool openSettled: false
  property real unfoldProgress: 0
  property real expoProgress: 0
  property int expoFocusIndex: -1
  property int dropTargetNumber: -1
  property real transitionOffsetX: 0
  property real transitionOffsetY: 0
  property real transitionScale: 1
  property real transitionOpacity: 1
  property int effectiveTransitionMode: 0
  property real transitionProgress: 1
  property real faceOpacity: 1
  property real layerOpacity: 1
  property real wobbleTime: 0
  property real skyPhase: 0
  property real skyBoxExposure: 1
  property real videoDomeVeil: 0
  property bool skyBoxImageReady: false
  property bool videoDomePainted: false
  property var videoProbeItem: null
  property string backgroundImageSource: ""
  property real viewRatio: 1
  property int lodLevel: 0
  property vector3d debugEuler: Qt.vector3d(0, 0, 0)
  property bool debugOverlay: false
  property real disturbance: 0
  property var currentDesktop: null
  property var targetScreen: null
  property bool reflectHullProbeReady: false
  property bool mouseInvertedX: true
  property bool mouseInvertedY: true
  property bool autoRotate: false
  property real autoRotateDelay: 5
  property real autoRotateSpeed: 0.15
  property var azimuthMin: null
  property var azimuthMax: null
  property bool animationArmed: false

  readonly property alias screenCube: cubeObj
  readonly property alias cameraController: controllerObj

  // The cube exists on the pointer output only; elsewhere the view is
  // hidden and paints nothing.
  visible: scene.drawOnThisScreen
  renderMode: View3D.Offscreen

  // One SceneEnvironment for the whole lifetime: the mode toggles in place
  // and the window colour is never bound here (it outlives the effect).
  // The panorama re-decodes per activation (KWin destroys the SceneView).
  environment: SceneEnvironment {
    backgroundMode: scene.skyBoxImageReady ? SceneEnvironment.SkyBox : SceneEnvironment.Transparent
    // MSAA at VeryHigh (8 samples, Qt docs) smooths the polygon silhouettes
    // in motion; ProgressiveAA degrades while turning and
    // ExtendedSceneEnvironment adds a module and a pass. Measured on a
    // 1600x900 nested compositor, 3 faces and the cube open: High 4x =
    // 0.58 ms renderTime / 16.6 ms frameTime, VeryHigh 8x = 0.70 ms /
    // 16.9 ms (NoAA bracket 0.66 ms), so 8x costs ~0.1 ms of renderTime and
    // holds 60 fps.
    antialiasingMode: SceneEnvironment.MSAA
    antialiasingQuality: SceneEnvironment.VeryHigh
    lightProbe: Texture {
      source: scene.skyBoxImageReady && scene.drawOnThisScreen ? scene.backgroundImageSource : ""
      positionU: scene.skyPhase
      tilingModeHorizontal: Texture.Repeat
      minFilter: Texture.Linear
      magFilter: Texture.Linear
      mipFilter: Texture.Linear
      generateMipmaps: true
    }
    probeExposure: scene.skyBoxExposure
    Behavior on probeExposure {
      NumberAnimation {
        duration: 120
        easing.type: Easing.OutQuad
      }
    }
  }

  PerspectiveCamera {
    id: cameraObj
    clipNear: 10.0
    clipFar: 100000.0
  }

  // The 360 video spheres (dome + dim veil), fed by the hull's loader.
  VideoDome {
    painted: scene.videoDomePainted
    veil: scene.videoDomeVeil
    probeItem: scene.videoProbeItem
    viewCamera: cameraObj
    spinPhase: scene.skyPhase
  }

  ScreenCube {
    id: cubeObj

    // Glide/Slide/Zoom transition moves/scales the whole solid node; off = identity.
    x: scene.transitionOffsetX
    y: scene.transitionOffsetY
    scale: Qt.vector3d(scene.transitionScale, scene.transitionScale, scene.transitionScale)
    faceOpacity: scene.faceOpacity * scene.transitionOpacity
    layerOpacity: scene.layerOpacity * scene.transitionOpacity
    // Whole-solid props (caps, floor, mirror, interior) fade with Glide and
    // hide on Fold/Burn/Unfold/Expo.
    transitionOpacity: scene.transitionOpacity
    currentDesktop: scene.currentDesktop
    // Open/close transition state (effective mode after Burn fallback).
    transitionEffectiveMode: scene.effectiveTransitionMode
    transitionProgress: scene.transitionProgress
    // WindowWobble clock (advanced by the shared FrameAnimation).
    wobbleTime: scene.wobbleTime
    // WindowDragMove hovered desktop (-1 = none); also works in expo.
    dropTargetNumber: scene.dropTargetNumber
    // Interior: RAW kwinrc values resolved in Interior.qml; the camera
    // quaternion drives the View frame and the billboard pose.
    interiorCameraRotation: controllerObj.rotation
    floorCameraY: cameraObj.position.y
    drawOnThisScreen: scene.drawOnThisScreen
    interiorScreenVisible: scene.drawOnThisScreen
    interiorSceneActive: effect.visible && !scene.expoActive && !scene.scaleActive && !cubeObj.propsHidden
    interiorOpenSettled: scene.openSettled
    // Fast-spin disturbance 0..1 for the aquarium (slow drags stay at 0).
    interiorDisturbance: scene.disturbance
    // Aquarium LOD: camera distance in solid radii.
    interiorViewRatio: controllerObj.radius / cubeObj.safeViewRadius
    // Face-grab LOD: the same distance ratio; a smaller capture only softens
    // the stretched face texture, while picking, layers and caps keep
    // faceSize.
    grabScale: Lod.grabScaleFor(LayerGeometry.grabScale(scene.viewRatio, cubeObj.faceSize.width, cubeObj.faceSize.height), scene.lodLevel)
    interiorDebugDump: scene.debugOverlay
    unfoldProgress: scene.unfoldProgress
    expoActive: scene.expoActive
    expoProgress: scene.expoProgress
    expoFocusIndex: scene.expoActive ? scene.expoFocusIndex : -1
    wallSelectedIndex: cubeObj.wallMode && !scene.expoActive ? controllerObj.wallSelectedIndex : -1
    // ReflectHull needs the scene's HDRI light probe: without an image
    // background the fake reflection stays off.
    reflectHullProbeReady: scene.reflectHullProbeReady
    mirrorYaw: cubeObj.mirrorReflecting ? controllerObj.rotation.toEulerAngles().y : 0
    faceSize: Qt.size(scene.width, scene.height)
    // Only the debug overlay reads it (debugEuler, gated on DebugOverlay).
    cameraYaw: scene.debugEuler.y
    // Screen identity for DesktopView, explicit to avoid dynamic scope
    // through the Repeater3D.
    screenName: scene.targetScreen !== null && scene.targetScreen !== undefined ? scene.targetScreen.name : ""
    screenGeometry: scene.targetScreen !== null && scene.targetScreen !== undefined ? scene.targetScreen.geometry : Qt.rect(0, 0, 0, 0)
  }

  // States, turn range, zoom limits, arrows and resync live in
  // CubeCameraController.
  CubeCameraController {
    id: controllerObj
    anchors.fill: parent
    viewCamera: cameraObj
    solid: cubeObj
    // Distant-state zoom factor, resolved once in ScreenCube.
    distanceFactor: cubeObj.distanceFactor
    xInvert: scene.mouseInvertedX
    yInvert: scene.mouseInvertedY
    azimuthMin: scene.azimuthMin
    azimuthMax: scene.azimuthMax
    // Zoom limits from safeViewRadius, positive by construction (the
    // displacement can be negative).
    minRadius: cubeObj.safeViewRadius * 0.6
    maxRadius: cubeObj.safeViewRadius * 8
    // Idle orbit: RAW keys, resolved delay in the controller.
    autoRotate: scene.autoRotate
    autoRotateDelay: scene.autoRotateDelay
    autoRotateSpeed: scene.autoRotateSpeed
    dragInertia: cubeObj.dragInertia
    wheelRotate: cubeObj.wheelRotate
    animationArmed: scene.animationArmed
    unfoldOnOpen: cubeObj.unfoldOnOpen
    // Fisheye (Plan B in Qt 6): the camera widens its FOV and scales its
    // pose radius to preserve framing; off keeps the stock 60 deg camera.
    fisheye: cubeObj.fisheye
    expoActive: scene.expoActive
    wallMode: cubeObj.wallMode
    drawOnThisScreen: scene.drawOnThisScreen
    scaleActive: scene.scaleActive
    followShared: scene.followShared
  }
}
