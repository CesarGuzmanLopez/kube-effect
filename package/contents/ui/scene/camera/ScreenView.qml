/*
    SPDX-FileCopyrightText: 2022 Vlad Zahorodnii <vlad.zahorodnii@kde.org>
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import QtQuick3D
import org.kde.kwin as KWinComponents

import "../../domain/common/constants/core.js" as Constants
import "../../domain/common/geometry/layerGeometry.js" as LayerGeometry
import "../../domain/aquarium/atlantisConstants.js" as Atlantis
import "../background"
import "../debug"

// qmllint: effect.* and effect.configuration.* are KWin context properties
// read across nested loaders; org.kde.kwin resolves via tools/kwin-stub.
// qmllint disable unqualified

// Per-output scene: flag resolution, animated opacities, the View3D and the
// camera controller (formulas in CubeCameraController.qml, RAW kcfg wiring in
// ScreenCube.qml).
Item {
  id: root
  focus: true

  readonly property QtObject targetScreen: KWinComponents.SceneView.screen // qmllint disable missing-property
  // Refreshed imperatively: the per-screen API needs KWin 6.7, so a binding
  // would throw on older versions; the catch falls back to the global desktop.
  property QtObject currentDesktop: null

  function refreshCurrentDesktop() {
    try {
      root.currentDesktop = KWinComponents.Workspace.currentDesktopForScreen(root.targetScreen); // qmllint disable missing-property
    } catch (error) {
      root.currentDesktop = KWinComponents.Workspace.currentDesktop; // qmllint disable missing-property
    }
  }
  Component.onCompleted: root.refreshCurrentDesktop()
  onTargetScreenChanged: root.refreshCurrentDesktop()

  function switchTo(desktop) {
    // Null while the model is mid-sync; ignore clicks once deactivating.
    if (desktop === null || desktop === undefined || !effect.activated) {
      return;
    }
    try {
      KWinComponents.Workspace.setCurrentDesktopForScreen(desktop, root.targetScreen); // qmllint disable missing-property
    } catch (error) {
      KWinComponents.Workspace.currentDesktop = desktop; // qmllint disable missing-property
    }
    effect.deactivate();
  }
  function switchToSelected() {
    const eulerRotation = cameraController.rotation.toEulerAngles();
    switchTo(screenCube.desktopAt(eulerRotation.y));
  }

  // --- background flags ---
  // ScreenCube resolves the source once (an empty SkyBox paints the bundled
  // panorama) and the caps reuse it.
  readonly property string backgroundImageSource: screenCube.backgroundImageSource
  readonly property bool backgroundImageSet: root.backgroundImageSource.length > 0
  readonly property string backgroundVideoSource: Constants.videoSource(effect.configuration.BackgroundVideo)
  readonly property int backgroundMode: screenCube.backgroundMode
  readonly property bool equirectMapping: Constants.usesEquirectMapping(effect.configuration.BackgroundImageLayout)
  // BackgroundImageRotate (Bool, factory on): resolved ONCE here; the hull
  // takes it as a property instead of reading the key again.
  readonly property bool backgroundImageRotate: Constants.flag(effect.configuration.BackgroundImageRotate, true)
  // Only 3D SkyBox case: Image + equirect + rotate (the key defaults to true).
  readonly property bool skyBoxBackground: root.backgroundMode === Constants.Background.Image && root.equirectMapping && root.backgroundImageRotate && root.backgroundImageSet
  readonly property bool showFlatImage: root.backgroundMode === Constants.Background.Image && !root.skyBoxBackground

  // --- per-screen gating ----------------------------------------
  // One SceneView per output; main.qml captures the pointer output at
  // activation. An empty name means every screen.
  readonly property string sceneScreenName: {
    const screen = KWinComponents.SceneView.screen; // qmllint disable missing-property
    if (screen === null || screen === undefined) {
      return "";
    }
    // A non-string name would stringify to "undefined" and match no screen.
    const name = screen.name;
    return typeof name === "string" && name.length > 0 ? name : "";
  }
  readonly property bool cursorScreenOnly: Constants.flag(effect.configuration.CursorScreenOnly, true)
  readonly property bool drawOnThisScreen: Constants.drawOnScreen(root.cursorScreenOnly, effect.cursorScreenName, root.sceneScreenName)
  // Every output keeps its SceneView alive: one paints the cube, the rest stay
  // transparent and close it on click (exit MouseArea).
  visible: true

  // Frames painted (the animation driver runs only while the effect window
  // renders) and frames painted with the sky: KWin builds the SceneView
  // hidden, so the open move waits for paint.
  property int framesSeen: 0
  property int skyFrames: 0
  // The SkyBox warms a frame or two after the probe decodes; two painted sky
  // frames are enough to animate over.
  readonly property bool skySettled: !root.skyBoxBackground || root.skyFrames >= 2
  property bool openArmedByTimeout: false
  readonly property bool openArmed: (root.framesSeen >= 2 && root.skySettled) || root.openArmedByTimeout
  FrameAnimation {
    running: effect.visible === true && effect.activated === true && root.drawOnThisScreen && !root.openArmed
    onTriggered: {
      if (root.framesSeen < 2) {
        root.framesSeen++;
      }
      if (root.skyBoxBackground && hull.skyBoxImageReady) {
        root.skyFrames++;
      }
    }
  }
  // A compositor that paints nothing, or a panorama that never decodes, must
  // still open: arm the move anyway after 800 ms.
  Timer {
    interval: 800
    running: effect.visible === true && effect.activated === true && root.drawOnThisScreen && !root.openArmed
    onTriggered: {
      root.framesSeen = 2;
      root.openArmedByTimeout = true;
    }
  }
  // The heaviest interior builds (tank, flora) wait for the camera to finish
  // travelling, so the open move never competes with them.
  property bool openSettled: false
  Timer {
    interval: effect.animationDuration
    // `activated`, not `visible` (which lingers through the closing fade): a
    // cube closed mid-move never starts the tank.
    running: effect.activated === true && root.drawOnThisScreen && root.openArmed
    onTriggered: root.openSettled = true
  }

  // --- live camera state shared by hull, pile and HUD ---------------------
  readonly property bool cubeMoving: cameraController.turning

  // Only a fast user-driven spin shakes the tank (threshold spinDisturbance,
  // decay ~1 s); programmatic rotations never feed it.
  property real disturbance: 0

  // Previous quaternion sample and wall time (ms): the delta is an angular
  // speed (components, see spinSpeedDeg).
  property real spinPrevScalar: 1
  property real spinPrevX: 0
  property real spinPrevY: 0
  property real spinPrevZ: 0
  property real spinLastMs: 0
  // Scratch pair for spinSpeedDeg, mutated in place: no allocation per tick at
  // 62.5 Hz.
  property var spinPrevScratch: ({
      scalar: 1,
      x: 0,
      y: 0,
      z: 0
    })
  property var spinCurScratch: ({
      scalar: 1,
      x: 0,
      y: 0,
      z: 0
    })
  // Component arrays for spinSpeedDeg (same no-allocation rule).
  property var spinPrevArr: []
  property var spinCurArr: []
  function sampleSpin() {
    const now = Date.now();
    const q = cameraController.rotation;
    // Idle: refresh the baseline so the next gesture measures from now.
    if (!cameraController.turning && root.disturbance <= 0.001) {
      root.disturbance = 0;
      root.spinLastMs = now;
      root.spinPrevScalar = q.scalar;
      root.spinPrevX = q.x;
      root.spinPrevY = q.y;
      root.spinPrevZ = q.z;
      return;
    }
    const dtMs = root.spinLastMs > 0 ? now - root.spinLastMs : 0;
    const elapsed = dtMs > 0 ? Math.max(1, dtMs) / 1000 : 0;
    const prev = root.spinPrevScratch;
    prev.scalar = root.spinPrevScalar;
    prev.x = root.spinPrevX;
    prev.y = root.spinPrevY;
    prev.z = root.spinPrevZ;
    const cur = root.spinCurScratch;
    cur.scalar = q.scalar;
    cur.x = q.x;
    cur.y = q.y;
    cur.z = q.z;
    const speed = Atlantis.spinSpeedDeg(prev, cur, dtMs, root.spinPrevArr, root.spinCurArr);
    root.spinLastMs = now;
    root.spinPrevScalar = q.scalar;
    root.spinPrevX = q.x;
    root.spinPrevY = q.y;
    root.spinPrevZ = q.z;
    if (elapsed <= 0) {
      return;
    }
    const target = cameraController.turning && !cameraController.idleDriving ? Atlantis.spinDisturbance(speed) : 0;
    // Only the target is gated, so the decay always runs.
    root.disturbance = Math.max(root.disturbance * Math.exp(-elapsed / 0.9), target);
  }
  // 16 ms sampler; outputs that do not draw never sample.
  Timer {
    interval: 16
    repeat: true
    running: root.visible && effect.visible === true && effect.activated === true && root.drawOnThisScreen
    onTriggered: root.sampleSpin()
  }

  // [min, max] degrees, or [null, null] for free wrap; one evaluation so
  // controller, states and HUD agree.
  readonly property var azimuthRange: Constants.azimuthRangeFor(screenCube.shape, screenCube.faceCount, screenCube.cylinderMesh !== null || screenCube.globeMesh !== null)
  // Decomposed once per change, only with the overlay on and this screen
  // drawing; Cube reads .y, the HUD .x.
  readonly property vector3d debugEuler: screenCube.debugOverlay && root.drawOnThisScreen ? cameraController.rotation.toEulerAngles() : Qt.vector3d(0, 0, 0)

  // --- animated opacities -----------------------------
  // RotationTransparency (Bool, factory on): resolved once here; off keeps the
  // rest opacity during the turn (faces: FaceOpacity, layers: 1).
  readonly property bool rotationTransparency: Constants.flag(effect.configuration.RotationTransparency, true)
  // Rest key, or rotation key while the cube moves (wheel zoom is not a turn).
  // Star panels overlap only in projection, but a transparent fade would still
  // make QtQuick3D sort per object and pop while turning: the star feeds 100
  // regardless of RotationTransparency.
  readonly property real faceRotationOpacity: screenCube.shape === Constants.Shape.Star ? 100 : root.rotationTransparency ? effect.configuration.FaceRotationOpacity : effect.configuration.FaceOpacity
  property real faceOpacity: Constants.faceOpacity(effect.configuration.FaceOpacity, root.faceRotationOpacity, root.cubeMoving)
  Behavior on faceOpacity {
    NumberAnimation {
      duration: Constants.faceFadeDuration(effect.configuration.FaceFadeMs)
      easing.type: Easing.OutQuad
    }
  }
  // Own key (WindowLayerRotationOpacity); rest is 1, and the Mask threshold in
  // WindowLayers reads this value. RotationTransparency off keeps layers at 1.
  readonly property real layerRotationOpacity: root.rotationTransparency ? LayerGeometry.rotationOpacity(effect.configuration.WindowLayerRotationOpacity) : 1
  property real layerOpacity: Constants.faceOpacity(1, root.layerRotationOpacity, root.cubeMoving)
  Behavior on layerOpacity {
    NumberAnimation {
      duration: Constants.faceFadeDuration(effect.configuration.FaceFadeMs)
      easing.type: Easing.OutQuad
    }
  }
  // One dim amount for every path: hull veil, SkyBox probeExposure and the
  // video dome (1 - exposure), same 120 ms ramp.
  property real skyBoxExposure: Constants.skyBoxExposure(Constants.flag(effect.configuration.DimWhileRotating, false), root.cubeMoving, effect.configuration.DimWhileRotatingAmount)
  Behavior on skyBoxExposure {
    NumberAnimation {
      duration: 120
      easing.type: Easing.OutQuad
    }
  }
  readonly property real videoDomeVeil: 1 - root.skyBoxExposure

  // --- 2D hull ---
  HullBackground {
    id: hull
    anchors.fill: parent
    active: effect.visible
    backgroundMode: root.backgroundMode
    backgroundImageSource: root.backgroundImageSource
    backgroundVideoSource: root.backgroundVideoSource
    skyBoxBackground: root.skyBoxBackground
    showFlatImage: root.showFlatImage
    equirectMapping: root.equirectMapping
    backgroundImageRotate: root.backgroundImageRotate
    cubeMoving: root.cubeMoving
    drawOnThisScreen: root.drawOnThisScreen
    gradientYaw: root.backgroundMode === Constants.Background.Gradient && root.drawOnThisScreen ? cameraController.rotation.toEulerAngles().y : 0
  }

  DebugHud {
    solid: screenCube
    debugOverlay: screenCube.debugOverlay
    cameraRadius: cameraController.radius
    debugEuler: root.debugEuler
    backgroundMode: root.backgroundMode
    equirectMapping: root.equirectMapping
    skyBoxImageReady: hull.skyBoxImageReady
    videoWanted: hull.videoWanted
    videoReady: hull.videoReady
    videoPainted: hull.videoPainted
    videoItem: hull.videoItem
    cubeMoving: root.cubeMoving
    skyBoxExposure: root.skyBoxExposure
    sceneScreenName: root.sceneScreenName
    cursorScreenName: effect.cursorScreenName
    drawOnThisScreen: root.drawOnThisScreen
    faceOpacity: root.faceOpacity
    azimuthRange: root.azimuthRange
    aquariumText: screenCube.debugAquariumText
    modelText: screenCube.debugModelText
  }

  View3D {
    id: view
    anchors.fill: parent
    // The cube exists on the pointer output only; elsewhere the view is
    // hidden and paints nothing.
    visible: root.drawOnThisScreen
    renderMode: View3D.Offscreen

    // One SceneEnvironment for the whole lifetime: the mode toggles in place
    // and the window colour is never bound here (it outlives the effect).
    // The panorama re-decodes per activation (KWin destroys the SceneView).
    environment: SceneEnvironment {
      backgroundMode: hull.skyBoxImageReady ? SceneEnvironment.SkyBox : SceneEnvironment.Transparent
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
        source: hull.skyBoxImageReady && root.drawOnThisScreen ? root.backgroundImageSource : ""
        minFilter: Texture.Linear
        magFilter: Texture.Linear
        mipFilter: Texture.Linear
        generateMipmaps: true
      }
      probeExposure: root.skyBoxExposure
      Behavior on probeExposure {
        NumberAnimation {
          duration: 120
          easing.type: Easing.OutQuad
        }
      }
    }

    PerspectiveCamera {
      id: camera
      clipNear: 10.0
      clipFar: 100000.0
    }

    // The 360 video spheres (dome + dim veil), fed by the hull's loader.
    VideoDome {
      painted: hull.videoDomePainted
      veil: root.videoDomeVeil
      probeItem: hull.videoProbeItem
      viewCamera: camera
    }

    ScreenCube {
      id: screenCube

      faceOpacity: root.faceOpacity
      layerOpacity: root.layerOpacity
      currentDesktop: root.currentDesktop
      // Interior: RAW kwinrc values resolved in Interior.qml; the camera
      // quaternion drives the View frame and the billboard pose.
      interiorCameraRotation: cameraController.rotation
      floorCameraY: camera.position.y
      drawOnThisScreen: root.drawOnThisScreen
      interiorScreenVisible: root.drawOnThisScreen
      interiorSceneActive: effect.visible
      interiorOpenSettled: root.openSettled
      // Fast-spin disturbance 0..1 for the aquarium (slow drags stay at 0).
      interiorDisturbance: root.disturbance
      // Aquarium LOD: camera distance in solid radii.
      interiorViewRatio: cameraController.radius / screenCube.safeViewRadius
      // Face-grab LOD: the same distance ratio; a smaller capture only softens
      // the stretched face texture, while picking, layers and caps keep
      // faceSize.
      grabScale: LayerGeometry.grabScale(cameraController.radius / screenCube.safeViewRadius, screenCube.faceSize.width, screenCube.faceSize.height)
      interiorDebugDump: screenCube.debugOverlay
      mirrorYaw: screenCube.mirrorReflecting ? cameraController.rotation.toEulerAngles().y : 0
      faceSize: Qt.size(root.width, root.height)
      // Only the debug overlay reads it (debugEuler, gated on DebugOverlay).
      cameraYaw: root.debugEuler.y
      // Screen identity for DesktopView, explicit to avoid dynamic scope
      // through the Repeater3D.
      screenName: root.targetScreen !== null && root.targetScreen !== undefined ? root.targetScreen.name : "" // qmllint disable missing-property
      screenGeometry: root.targetScreen !== null && root.targetScreen !== undefined ? root.targetScreen.geometry : Qt.rect(0, 0, 0, 0) // qmllint disable missing-property
    }

    // States, turn range, zoom limits, arrows and resync live in
    // CubeCameraController.
    CubeCameraController {
      id: cameraController
      anchors.fill: parent
      viewCamera: camera
      solid: screenCube
      // Distant-state zoom factor, resolved here (the controller reads no config).
      distanceFactor: Constants.distanceFactor(Constants.presetPick(effect.configuration.Preset, "DistanceFactor", effect.configuration.DistanceFactor))
      xInvert: Constants.flag(effect.configuration.MouseInvertedX, true)
      yInvert: Constants.flag(effect.configuration.MouseInvertedY, true)
      azimuthMin: root.azimuthRange[0]
      azimuthMax: root.azimuthRange[1]
      // Zoom limits from safeViewRadius, positive by construction (the
      // displacement can be negative).
      minRadius: screenCube.safeViewRadius * 0.6
      maxRadius: screenCube.safeViewRadius * 8
      // Idle orbit: RAW keys, resolved delay in the controller.
      autoRotate: Constants.flag(effect.configuration.AutoRotate, false)
      autoRotateDelay: Constants.autoRotateDelay(effect.configuration.AutoRotateDelay)
      autoRotateSpeed: Constants.autoRotateSpeed(effect.configuration.AutoRotateSpeed)
      animationArmed: root.openArmed
    }
  }

  // Exit on the outputs that do not draw the cube: the desktop stays usable.
  MouseArea {
    anchors.fill: parent
    enabled: !root.drawOnThisScreen
    onClicked: effect.deactivate()
  }

  // Selection is a click: a press that moves more than 8 px is a rotation
  // (a MouseArea still reports clicked after the DragHandler turned).
  MouseArea {
    id: selectorArea
    anchors.fill: view
    enabled: root.drawOnThisScreen
    property real pressX: 0
    property real pressY: 0
    property bool dragged: false
    onPressed: mouse => {
      selectorArea.pressX = mouse.x;
      selectorArea.pressY = mouse.y;
      selectorArea.dragged = false;
    }
    onPositionChanged: mouse => {
      if (Math.abs(mouse.x - selectorArea.pressX) > 8 || Math.abs(mouse.y - selectorArea.pressY) > 8) {
        selectorArea.dragged = true;
      }
    }
    onReleased: mouse => {
      if (selectorArea.dragged) {
        return;
      }
      const hitResult = view.pick(mouse.x, mouse.y);
      if (hitResult.objectHit) {
        root.switchTo(hitResult.objectHit.desktop); // qmllint disable missing-property
      } else {
        root.switchToSelected();
      }
    }
  }

  // A lost key must not leave the view turning: focus loss clears every axis.
  // Item.activeFocus is not enough: a child taking focus (the drag handler
  // calls forceActiveFocus) clears it and it never comes back, so the guard
  // reads the window's focus item and counts anything inside the view.
  function viewHasFocus() {
    let item = root.Window.window !== null && root.Window.window !== undefined ? root.Window.window.activeFocusItem : null;
    while (item !== null && item !== undefined) {
      if (item === root) {
        return true;
      }
      item = item.parent;
    }
    return false;
  }
  Connections {
    target: root.Window.window
    function onActiveFocusItemChanged() {
      if (!root.viewHasFocus()) {
        cameraController.releaseKeys();
      }
    }
  }

  Keys.onEscapePressed: effect.deactivate()
  Keys.onLeftPressed: cameraController.rotateToLeft()
  Keys.onRightPressed: cameraController.rotateToRight()
  // hjkl and Up/Down are HELD state, not presses: the controller's tick drives
  // them, so a held key moves smoothly and the axes combine (a turn with a tilt
  // and a zoom). Auto-repeat is ignored on purpose, the tick decides the speed;
  // Ctrl/Alt/Meta combos stay untouched. `Keys` has no per-letter signals, so
  // the letters go through the generic handler and event.key.
  Keys.onPressed: event => {
    if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) {
      return;
    }
    // a/d are the desktop step, exactly like Left/Right (they repeat with the
    // key like the arrow handlers do).
    if (event.key === Qt.Key_A) {
      cameraController.rotateToLeft();
      event.accepted = true;
      return;
    }
    if (event.key === Qt.Key_D) {
      cameraController.rotateToRight();
      event.accepted = true;
      return;
    }
    if (event.isAutoRepeat) {
      return;
    }
    // w/s are the Up/Down held zoom.
    const heldKey = event.key === Qt.Key_W ? Qt.Key_Up : event.key === Qt.Key_S ? Qt.Key_Down : event.key;
    switch (heldKey) {
    case Qt.Key_H:
    case Qt.Key_L:
    case Qt.Key_K:
    case Qt.Key_J:
    case Qt.Key_Up:
    case Qt.Key_Down:
      cameraController.setKeyHeld(heldKey, true);
      event.accepted = true;
      break;
    default:
      break;
    }
  }
  // Release clears one axis; a lost key never leaves the view turning.
  Keys.onReleased: event => {
    if (event.isAutoRepeat) {
      return;
    }
    const heldKey = event.key === Qt.Key_W ? Qt.Key_Up : event.key === Qt.Key_S ? Qt.Key_Down : event.key;
    switch (heldKey) {
    case Qt.Key_H:
    case Qt.Key_L:
    case Qt.Key_K:
    case Qt.Key_J:
    case Qt.Key_Up:
    case Qt.Key_Down:
      cameraController.setKeyHeld(heldKey, false);
      event.accepted = true;
      break;
    default:
      break;
    }
  }
  Keys.onEnterPressed: root.switchToSelected()
  Keys.onReturnPressed: root.switchToSelected()
  Keys.onSpacePressed: root.switchToSelected()

  // A key held when the effect closes never reaches its release: clear the
  // whole held state so the next activation does not open already turning.
  Connections {
    target: effect
    function onActivatedChanged() {
      if (!effect.activated) {
        cameraController.releaseKeys();
      }
    }
  }

  // Shape re-sync: the states' bindings die on the first interaction, so
  // resyncToState rewrites rotation and radius from the live Cube inputs.
  Connections {
    target: screenCube
    function onFaceCountChanged() {
      cameraController.resyncToState();
    }
    function onCylinderActiveChanged() {
      cameraController.resyncToState();
    }
    function onGlobeActiveChanged() {
      cameraController.resyncToState();
    }
    function onGlobeRadiusChanged() {
      if (screenCube.globeActive) {
        cameraController.resyncToState();
      }
    }
    function onCylinderRadiusChanged() {
      if (screenCube.cylinderActive || screenCube.globeActive) {
        cameraController.resyncToState();
      }
    }
    function onFaceSizeChanged() {
      if (screenCube.cylinderActive || screenCube.globeActive) {
        cameraController.resyncToState();
      }
    }
  }

  Connections {
    target: KWinComponents.Workspace // qmllint disable missing-property
    // KWin 6.7+ appends the output argument; older signatures leave it
    // undefined and the refresh falls back to the global desktop.
    function onCurrentDesktopChanged(previous, current, screen) {
      if (screen !== undefined && screen !== root.targetScreen) {
        return;
      }
      root.refreshCurrentDesktop();
      // A desktop removal lands on a neighbour while open: re-aim.
      if (effect.activated) {
        cameraController.resyncToState();
      }
    }
  }

  // Diagnostic: 2px red perimeter at the screen edge, no fill.
  Rectangle {
    border.width: 2
    border.color: "red"
    color: "transparent"
    anchors.fill: parent
    visible: screenCube.diagnosticFrame && root.drawOnThisScreen
    z: 9999
  }
}
