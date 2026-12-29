/*
    SPDX-FileCopyrightText: 2022 Vlad Zahorodnii <vlad.zahorodnii@kde.org>
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import org.kde.kwin as KWinComponents

import "../../domain/common/constants/core.js" as Constants
import "../overlay"

// qmllint: effect.* and effect.configuration.* are KWin context properties
// read across nested loaders; org.kde.kwin resolves via tools/kwin-stub.
// qmllint disable unqualified

// Per-output composition: config flags/opacities, wiring and aliases around
// ScreenWorkspace/ScreenModeController/ScreenBackground/ScreenScene.
Item {
  id: root
  focus: true

  // A persistent view outlives one activation, so re-arm the paint gate on
  // every rising edge (a fresh SceneView used to start from zero).
  property bool lastActivated: effect.activated === true
  onLastActivatedChanged: {
    if (lastActivated) {
      gate.framesSeen = 0;
      gate.skyFrames = 0;
      gate.openArmedByTimeout = false;
      gate.openSettled = false;
    }
  }

  readonly property QtObject targetScreen: KWinComponents.SceneView.screen // qmllint disable missing-property
  // Shared MultiScreen navigation state owned by main.qml (null when unused).
  property var sharedState: null
  // Scale window overview state: overlay shown, camera/expo/wall paused.
  property alias scaleActive: mode.scaleActive
  property bool activateWindowWarned: false
  readonly property bool isLeader: !effect.multiScreen || effect.leaderScreenName === "" || root.sceneScreenName === effect.leaderScreenName
  readonly property bool followShared: effect.multiScreen && !root.isLeader
  // Expo focus face index (0..faceCount-1; -1 outside expo).
  readonly property int expoFocusIndex: expoController.focusIndex
  readonly property alias currentDesktop: workspace.currentDesktop
  readonly property string currentActivityName: workspace.currentActivityName

  // Mode state/progress aliases owned by ScreenModeController.
  property alias transitionFallback: mode.transitionFallback
  property alias transitionProgress: mode.transitionProgress
  property alias unfoldProgress: mode.unfoldProgress
  property alias expoActive: mode.expoActive
  property alias expoProgress: mode.expoProgress

  // Gate state aliases owned by ScreenGate.
  property alias framesSeen: gate.framesSeen
  property alias skyFrames: gate.skyFrames
  property alias openArmedByTimeout: gate.openArmedByTimeout
  property alias openSettled: gate.openSettled
  readonly property bool openArmed: gate.openArmed
  // Clock reset hooks written by EffectEvents.
  property alias skyLastMs: background.skyLastMs
  property alias snowLastMs: overlays.snowLastMs
  property alias wobbleTime: overlays.wobbleTime
  property alias wobbleLastMs: overlays.wobbleLastMs

  // Scene aliases: ScreenScene owns the View3D/ScreenCube/CameraController.
  readonly property alias screenCube: scene.screenCube
  readonly property alias cameraController: scene.cameraController
  readonly property alias view: scene
  property alias faceOpacity: opacities.faceOpacity
  property alias layerOpacity: opacities.layerOpacity
  readonly property alias skyBoxExposure: opacities.skyBoxExposure
  readonly property alias videoDomeVeil: opacities.videoDomeVeil
  property alias disturbance: spinSampler.disturbance

  // Workspace helpers delegate to ScreenWorkspace.
  function handleWorkspaceDesktop() {
    workspace.handleWorkspaceDesktop();
  }
  function handleSharedDesktop() {
    workspace.handleSharedDesktop();
  }
  function switchToSelected() {
    workspace.switchToSelected();
  }
  function desktopList() {
    return workspace.desktopList();
  }
  function jumpToDesktopIndex(index) {
    return workspace.jumpToDesktopIndex(index);
  }
  Component.onCompleted: {
    workspace.refreshCurrentDesktop();
    effect.logTiming("screenview-built");
  }
  onTargetScreenChanged: workspace.refreshCurrentDesktop()

  // Mode controller wrappers.
  function warnTransitionOnce(reason) {
    mode.warnTransitionOnce(reason);
  }
  function startTransitionOpen() {
    mode.startTransitionOpen();
  }
  function startTransitionClose() {
    mode.startTransitionClose();
  }
  function startUnfold() {
    mode.startUnfold();
  }
  function foldUnfold() {
    mode.foldUnfold();
  }
  function applySharedExpo(active) {
    mode.applySharedExpo(active);
  }
  function toggleExpo() {
    mode.toggleExpo();
  }
  function resetExpo() {
    mode.resetExpo();
  }
  function applySharedScale(active) {
    mode.applySharedScale(active);
  }
  function toggleScale() {
    mode.toggleScale();
  }
  function activateScaleWindow(win) {
    if (win == null) {
      return;
    }
    try {
      KWinComponents.Workspace.activeWindow = win; // qmllint disable missing-property
    } catch (error) {
      if (!root.activateWindowWarned) {
        root.activateWindowWarned = true;
        console.warn("kube-effect: Workspace.activeWindow unavailable; cannot activate window from scale");
      }
    }
    effect.deactivate();
  }
  onOpenArmedChanged: {
    if (root.openArmed && effect.activated) {
      root.startUnfold();
      root.startTransitionOpen();
    }
  }

  // Expo focus/keyboard controller (grid nav/cycle/activate/exit; no config).
  ExpoController {
    id: expoController
    screenCube: root.screenCube
    cameraController: root.cameraController
    active: root.expoActive
    onSwitchToDesktop: desktop => workspace.switchTo(desktop)
    onJumpToIndex: index => root.jumpToDesktopIndex(index)
    onExitExpo: mode.setExpo(false)
  }

  WallInput {
    id: wallInput
    cameraController: root.cameraController
    onExitRequested: effect.deactivate()
    onExpoRequested: root.toggleExpo()
    onSwitchRequested: root.switchToSelected()
    onJumpRequested: index => root.jumpToDesktopIndex(index)
  }

  // --- per-screen gating (one SceneView per output) ---
  readonly property string sceneScreenName: {
    const screen = KWinComponents.SceneView.screen; // qmllint disable missing-property
    if (screen == null) {
      return "";
    }
    const name = screen.name;
    return typeof name === "string" && name.length > 0 ? name : "";
  }
  readonly property bool cursorScreenOnly: Constants.flag(effect.configuration.CursorScreenOnly, true)
  readonly property bool drawOnThisScreen: Constants.drawOnScreen(root.cursorScreenOnly, effect.cursorScreenName, root.sceneScreenName, effect.multiScreen)
  // Always visible on purpose (main.qml sceneShown): binding the root to
  // sceneShown left KWin compositing empty SceneView textures over the
  // desktop after close. Paint is gated lower (View3D and hull follow
  // sceneShown), so a closed cube renders transparent here.
  visible: true

  // --- live camera state shared by hull, pile and HUD ---------------------
  readonly property bool cubeMoving: root.cameraController.turning
  LodSync {
    id: lodSync
    cameraController: root.cameraController
    screenCube: root.screenCube
  }
  // Camera distance in solid radii and grab LOD (imperative, LodSync.qml).
  readonly property alias viewRatio: lodSync.viewRatio
  readonly property alias lodLevel: lodSync.lodLevel

  // Fast-spin tank disturbance sampler (SpinSampler.qml).
  SpinSampler {
    id: spinSampler
    cameraController: root.cameraController
    running: root.visible && effect.visible === true && effect.activated === true && root.drawOnThisScreen && !root.expoActive && !root.scaleActive
  }

  // [min, max] degrees, or [null, null] for free wrap.
  readonly property var azimuthRange: Constants.azimuthRangeFor(root.screenCube.shape, root.screenCube.faceCount, root.screenCube.cylinderActive || root.screenCube.globeActive)
  readonly property vector3d debugEuler: root.screenCube.debugOverlay && root.drawOnThisScreen ? root.cameraController.orbitRotation.toEulerAngles() : Qt.vector3d(0, 0, 0)

  // Mode controller wrapper: state and animations in ScreenModeController.
  ScreenModeController {
    id: mode
    screenCube: root.screenCube
    cameraController: root.cameraController
    expoController: expoController
    pointer: pointerLayer.pointer
    scaleView: scaleView
    sharedState: root.sharedState
    viewportWidth: root.width
    viewportHeight: root.height
  }
  ScreenWorkspace {
    id: workspace
    targetScreen: root.targetScreen
    cameraController: root.cameraController
    screenCube: root.screenCube
    expoActive: root.expoActive
    followShared: root.followShared
  }
  ScreenGate {
    id: gate
    drawOnThisScreen: root.drawOnThisScreen
    skyBoxBackground: background.skyBoxBackground
    skyBoxImageReady: background.skyBoxImageReady
  }
  ScreenOpacities {
    id: opacities
    shape: root.screenCube.shape
    cubeMoving: root.cubeMoving
    rotationTransparency: Constants.flag(effect.configuration.RotationTransparency, true)
    faceOpacityValue: effect.configuration.FaceOpacity
    faceRotationOpacityValue: effect.configuration.FaceRotationOpacity
    windowLayerRotationOpacityValue: effect.configuration.WindowLayerRotationOpacity
    faceFadeMsValue: effect.configuration.FaceFadeMs
    dimWhileRotating: Constants.flag(effect.configuration.DimWhileRotating, false)
    dimWhileRotatingAmount: effect.configuration.DimWhileRotatingAmount
  }
  ScreenBackground {
    id: background
    anchors.fill: parent
    screenCube: root.screenCube
    cameraController: root.cameraController
    drawOnThisScreen: root.drawOnThisScreen
    cubeMoving: root.cubeMoving
    gradientYaw: root.screenCube.backgroundMode === Constants.Background.Gradient && root.drawOnThisScreen ? root.cameraController.orbitRotation.toEulerAngles().y : 0
    debugEuler: root.debugEuler
    skyBoxExposure: root.skyBoxExposure
    faceOpacity: root.faceOpacity
    sceneScreenName: root.sceneScreenName
    azimuthRange: root.azimuthRange
    backgroundMode: root.screenCube.backgroundMode
    backgroundImageSource: root.screenCube.backgroundImageSource
    backgroundProbeSource: root.screenCube.backgroundProbeSource
    backgroundVideoSource: Constants.videoSource(effect.configuration.BackgroundVideo)
    equirectMapping: Constants.usesEquirectMapping(effect.configuration.BackgroundImageLayout)
    backgroundImageRotate: Constants.flag(effect.configuration.BackgroundImageRotate, true)
  }
  ScreenScene {
    id: scene
    anchors.fill: parent
    drawOnThisScreen: root.drawOnThisScreen
    expoActive: root.expoActive
    scaleActive: root.scaleActive
    followShared: root.followShared
    openSettled: root.openSettled
    unfoldProgress: root.unfoldProgress
    expoProgress: root.expoProgress
    expoFocusIndex: root.expoFocusIndex
    dropTargetNumber: pointerLayer.dropTargetNumber
    transitionOffsetX: mode.transitionOffsetX
    transitionOffsetY: mode.transitionOffsetY
    transitionScale: mode.transitionScale
    transitionOpacity: mode.transitionOpacity
    effectiveTransitionMode: mode.effectiveTransitionMode
    transitionProgress: root.transitionProgress
    faceOpacity: root.faceOpacity
    layerOpacity: root.layerOpacity
    wobbleTime: root.wobbleTime
    skyPhase: background.skyPhase
    skyBoxExposure: root.skyBoxExposure
    videoDomeVeil: root.videoDomeVeil
    skyBoxImageReady: background.skyBoxImageReady
    skyBoxWanted: background.skyBoxBackground
    videoDomePainted: background.videoDomePainted
    videoProbeItem: background.videoProbeItem
    backgroundImageSource: background.backgroundImageSource
    backgroundLightProbeSource: root.screenCube.backgroundLightProbeSource
    viewRatio: root.viewRatio
    lodLevel: root.lodLevel
    debugEuler: root.debugEuler
    debugOverlay: root.screenCube.debugOverlay
    disturbance: root.disturbance
    currentDesktop: root.currentDesktop
    targetScreen: root.targetScreen
    reflectHullProbeReady: background.skyBoxImageReady
    mouseInvertedX: Constants.flag(effect.configuration.MouseInvertedX, true)
    mouseInvertedY: Constants.flag(effect.configuration.MouseInvertedY, true)
    autoRotate: Constants.flag(effect.configuration.AutoRotate, false)
    autoRotateDelay: Constants.autoRotateDelay(effect.configuration.AutoRotateDelay)
    autoRotateSpeed: Constants.autoRotateSpeed(effect.configuration.AutoRotateSpeed)
    azimuthMin: root.azimuthRange[0]
    azimuthMax: root.azimuthRange[1]
    animationArmed: root.openArmed
  }
  ScreenOverlays {
    id: overlays
    anchors.fill: parent
    screenCube: root.screenCube
    drawOnThisScreen: root.drawOnThisScreen
    expoActive: root.expoActive
    scaleActive: root.scaleActive
    disturbance: root.disturbance
  }
  ScreenPointerLayer {
    id: pointerLayer
    anchors.fill: parent
    view: root.view
    cameraController: root.cameraController
    targetRoot: root
    drawOnThisScreen: root.drawOnThisScreen
    expoActive: root.expoActive
    scaleActive: root.scaleActive
    dragMoveOn: root.screenCube.windowDragMove === true
    requireCtrl: !root.expoActive
    windowModel: root.screenCube.windowModel
    screenGeometry: root.screenCube.screenGeometry
    screenName: root.screenCube.screenName
    activity: root.currentActivityName
    onFaceClicked: desktop => workspace.switchTo(desktop)
    onEmptyClicked: root.switchToSelected()
    onFaceHovered: desktop => expoController.hover(desktop)
    onExitRequested: effect.deactivate()
  }

  // Fullscreen 2D Scale window overview.
  ScaleView {
    id: scaleView
    anchors.fill: parent
    active: root.scaleActive && root.drawOnThisScreen
    desktop: root.currentDesktop
    activity: root.currentActivityName
    screenName: effect.multiScreen ? "" : root.sceneScreenName
    windowModel: root.screenCube.windowModel
    onCloseRequested: mode.setScale(false)
    onWindowActivated: win => root.activateScaleWindow(win)
  }

  // All key handling uses generic Keys.onPressed/onReleased (see check-qml-keys).
  SceneKeys {
    id: keysHandler
    screenView: root
    screenCube: root.screenCube
    cameraController: root.cameraController
    expoController: expoController
    wallInput: wallInput
    scaleView: scaleView
  }
  Keys.onPressed: event => {
    if (keysHandler.handlePress(event.key, event.modifiers, event.isAutoRepeat)) {
      event.accepted = true;
    }
  }
  Keys.onReleased: event => {
    // KWin consumes the shortcut's presses but forwards its release here
    // while the view is visible: that ends the one-toggle-per-press hold.
    effect.shortcutReleased(event.key);
    if (keysHandler.handleRelease(event.key, event.isAutoRepeat)) {
      event.accepted = true;
    }
  }

  // Per-output bridges: no state or policy of their own; the logic lives in
  // the components above.
  SharedPoseSync {
    sharedState: root.sharedState
    cameraController: root.cameraController
    multiScreen: effect.multiScreen
    active: effect.activated
    followShared: root.followShared
  }
  SharedModeSync {
    sharedState: root.sharedState
    screenView: root
    scaleView: scaleView
    multiScreen: effect.multiScreen
  }
  CubeResync {
    cube: root.screenCube
    controller: root.cameraController
    sceneView: root
  }
  WorkspaceSync {
    sceneView: root
    targetScreen: root.targetScreen
    multiScreen: effect.multiScreen
  }
  WallModeSync {
    cameraController: root.cameraController
    screenCube: root.screenCube
    workspace: workspace
    followShared: root.followShared
  }
  EffectEvents {
    screenView: root
    screenCube: root.screenCube
    cameraController: root.cameraController
    pointer: pointerLayer.pointer
  }
}
