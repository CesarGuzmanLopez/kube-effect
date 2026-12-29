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
// VideoDome, ScreenCube and CubeCameraController. Config-derived inputs arrive
// as properties; ScreenView is the single raw config reader.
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
  // Panorama wanted (Image + equirect + rotate): the light-probe Texture
  // loads from activation, in parallel with the hull probe that still
  // signals readiness (Texture exposes no status).
  property bool skyBoxWanted: false
  property bool videoDomePainted: false
  property var videoProbeItem: null
  property string backgroundImageSource: ""
  // Pre-baked cubemap (bundled default) or the image path (custom SkyBox).
  property string backgroundLightProbeSource: ""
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
  // hidden and paints nothing. sceneShown is the second gate: even if
  // KWin breaks the ScreenView root binding with an imperative show, the
  // View3D itself stays hidden while the cube is closed.
  visible: scene.drawOnThisScreen && effect.sceneShown === true
  renderMode: View3D.Offscreen

  // One SceneEnvironment for the whole lifetime: the mode toggles in place
  // and the window colour is never bound here (it outlives the effect).
  // The view persists between openings (main.qml sceneShown), so the
  // panorama decodes once per session, not once per activation.
  environment: SceneEnvironment {
    backgroundMode: scene.skyBoxImageReady ? SceneEnvironment.SkyBox : SceneEnvironment.Transparent
    // MSAA at High (4 samples) smooths the polygon silhouettes in motion
    // without the first-frame pipeline cost of VeryHigh (8 samples).
    // ProgressiveAA degrades while turning; ExtendedSceneEnvironment adds a
    // module and a pass.
    antialiasingMode: SceneEnvironment.MSAA
    antialiasingQuality: SceneEnvironment.High
    lightProbe: Texture {
      source: scene.skyBoxWanted && scene.drawOnThisScreen ? scene.backgroundLightProbeSource : ""
      positionU: scene.skyPhase
      tilingModeHorizontal: Texture.Repeat
      minFilter: Texture.Linear
      magFilter: Texture.Linear
      // No source mips: SceneEnvironment builds its PMREM chain from the
      // base level; a generated chain only cost first-frame time.
      mipFilter: Texture.None
      generateMipmaps: false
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
    interiorCameraRotation: controllerObj.orbitRotation
    floorCameraY: cameraObj.position.y
    drawOnThisScreen: scene.drawOnThisScreen
    interiorScreenVisible: scene.drawOnThisScreen
    interiorSceneActive: effect.sceneShown && !scene.expoActive && !scene.scaleActive && !cubeObj.propsHidden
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
    mirrorYaw: cubeObj.mirrorReflecting ? controllerObj.orbitRotation.toEulerAngles().y : 0
    faceSize: Qt.size(scene.width, scene.height)
    // Only the debug overlay reads it (debugEuler, gated on DebugOverlay).
    cameraYaw: scene.debugEuler.y
    // Screen identity for DesktopView, explicit to avoid dynamic scope
    // through the Repeater3D.
    screenName: scene.targetScreen?.name ?? ""
    screenGeometry: scene.targetScreen?.geometry ?? Qt.rect(0, 0, 0, 0)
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
