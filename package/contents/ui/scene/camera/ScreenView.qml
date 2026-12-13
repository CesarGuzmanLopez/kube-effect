/*
    SPDX-FileCopyrightText: 2022 Vlad Zahorodnii <vlad.zahorodnii@kde.org>
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: CC0-1.0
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

// Scene root: flag resolution, animated opacities, the View3D (environment,
// camera, VideoDome, ScreenCube with the live bindings) and the camera
// controller (states and formulas live in CubeCameraController.qml).
// Static Cube wiring (RAW kcfg) lives in ScreenCube.qml.
Item {
  id: root
  focus: true

  readonly property QtObject targetScreen: KWinComponents.SceneView.screen // qmllint disable missing-property
  // Per-screen current desktop, refreshed imperatively: the per-screen
  // APIs exist only since KWin 6.7, so a binding would throw on 6.0-6.6;
  // the catch degrades to the global Workspace.currentDesktop.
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
    // desktopAt yields null while the model is mid-sync (guard in
    // Cube.desktopAt); ignore clicks once the effect is deactivating.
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

  // --- background flags (Constants.* keeps them pure and testable) -------
  // ScreenCube resolves the source once (Image + empty SkyBox paints the
  // included panorama, DEFAULT_PANORAMA_PATH) so the caps reuse it too.
  readonly property string backgroundImageSource: screenCube.backgroundImageSource
  readonly property bool backgroundImageSet: root.backgroundImageSource.length > 0
  readonly property string backgroundVideoSource: Constants.videoSource(effect.configuration.BackgroundVideo)
  readonly property int backgroundMode: screenCube.backgroundMode
  readonly property bool equirectMapping: Constants.usesEquirectMapping(effect.configuration.BackgroundImageLayout, root.backgroundImageSet)
  // Image + equirect + rotate = the only 3D SkyBox case; BackgroundImageRotate
  // defaults to true, so an unset value still rotates.
  readonly property bool skyBoxBackground: root.backgroundMode === Constants.Background.Image && root.equirectMapping && effect.configuration.BackgroundImageRotate !== false && root.backgroundImageSet
  readonly property bool showFlatImage: root.backgroundMode === Constants.Background.Image && !root.skyBoxBackground

  // --- per-screen gating ----------------------------------------
  // KWin creates one SceneView per output; main.qml captures the pointer
  // output at activation. An empty name draws on every screen, not nowhere.
  readonly property string sceneScreenName: {
    const screen = KWinComponents.SceneView.screen; // qmllint disable missing-property
    if (screen === null || screen === undefined) {
      return "";
    }
    // String(undefined) would be the literal "undefined", matching no screen.
    const name = screen.name;
    return typeof name === "string" && name.length > 0 ? name : "";
  }
  readonly property bool cursorScreenOnly: effect.configuration.CursorScreenOnly !== false
  readonly property bool drawOnThisScreen: Constants.drawOnScreen(root.cursorScreenOnly, effect.cursorScreenName, root.sceneScreenName)
  // Every output keeps its SceneView alive: the pointer screen paints the
  // whole cube, the others paint NOTHING (transparent) so their desktop keeps
  // showing through, and a click there closes the cube (exit MouseArea).
  visible: true

  // Frames this SceneView has PAINTED (the animation driver only runs while
  // the effect window renders) and frames painted with the sky on screen:
  // KWin builds the SceneView hidden, so the open move waits for paint.
  property int framesSeen: 0
  property int skyFrames: 0
  // The SkyBox environment warms a frame or two after the tiny probe
  // decodes; two painted sky frames mean it is warm enough to animate over.
  readonly property bool skySettled: !root.skyBoxBackground || root.skyFrames >= 2
  property bool openArmedByTimeout: false
  readonly property bool openArmed: (root.framesSeen >= 2 && root.skySettled) || root.openArmedByTimeout
  FrameAnimation {
    running: effect.visible === true && !root.openArmed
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
  // not keep the cube at the close pose: arm the move anyway after a frame's
  // worth of grace.
  Timer {
    interval: 800
    running: effect.visible === true && !root.openArmed
    onTriggered: {
      root.framesSeen = 2;
      root.openArmedByTimeout = true;
    }
  }
  // The heaviest interior builds (the Atlantis tank: a mesh per fish and
  // plant, three procedural sheets, the seeded flora) wait for the camera to
  // finish travelling, so the open move never competes with them.
  property bool openSettled: false
  Timer {
    interval: effect.animationDuration
    // `activated` (not `visible`: that lingers through the closing fade): a
    // cube closed mid-move never starts the tank on a scene about to go.
    running: effect.activated === true && root.openArmed
    onTriggered: root.openSettled = true
  }

  // --- live camera state shared by hull, pile and HUD ---------------------
  readonly property bool cubeMoving: cameraController.turning

  // Only a fast, USER-DRIVEN spin shakes the tank (threshold:
  // spinDisturbance, decay ~1 s); the target feeds only while
  // cameraController.turning, so programmatic rotations never panic it.
  property real disturbance: 0

  // Previous quaternion sample + wall time (ms): the delta becomes an
  // angular speed. Components, not a quaternion object: see spinSpeedDeg.
  property real spinPrevScalar: 1
  property real spinPrevX: 0
  property real spinPrevY: 0
  property real spinPrevZ: 0
  property real spinLastMs: 0
  // Reused pair for spinSpeedDeg: two literals per tick at 62.5 Hz is garbage
  // the sampler does not need. Mutated in place, never handed out.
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
  // Reused component arrays for spinSpeedDeg (same no-allocation rule).
  property var spinPrevArr: []
  property var spinCurArr: []
  function sampleSpin() {
    const now = Date.now();
    const q = cameraController.rotation;
    // Idle outputs do no maths: refresh the baseline so the next gesture
    // measures from now, not from minutes ago.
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
    // The last quaternion/time are updated every tick; only the TARGET is
    // gated, so the decay always runs and a programmatic animation never
    // feeds the shake.
    root.disturbance = Math.max(root.disturbance * Math.exp(-elapsed / 0.9), target);
  }
  // 16 ms sampler: no allocation per tick beyond the quaternion maths.
  // Non-drawing outputs never sample (one SceneView per output).
  Timer {
    interval: 16
    repeat: true
    running: root.visible && effect.visible === true && root.drawOnThisScreen
    onTriggered: root.sampleSpin()
  }

  // [min, max] degrees or [null, null] = free wrap; computed ONCE through
  // Constants.azimuthRangeFor so controller, states and HUD agree.
  readonly property var azimuthRange: Constants.azimuthRangeFor(screenCube.shape, screenCube.faceCount, screenCube.cylinderMesh !== null || screenCube.globeMesh !== null)
  // Quaternion decomposed ONCE per change, only while the overlay is on
  // AND this screen draws (gating); Cube reads .y, the HUD reads .x.
  readonly property vector3d debugEuler: effect.configuration.DebugOverlay === true && root.drawOnThisScreen ? cameraController.rotation.toEulerAngles() : Qt.vector3d(0, 0, 0)

  // --- animated opacities -----------------------------
  // Rest value, or rotation value while the cube moves (wheel zoom is not a
  // turn); the Behavior fades between both so a paused drag never strobes.
  // The star panels only overlap in projection (each panel owns its sector);
  // a transparent fade would still make QtQuick3D sort objects per object and
  // the pile would pop while turning, so the star keeps its faces opaque (100)
  // and only its rest value applies.
  property real faceOpacity: Constants.faceOpacity(effect.configuration.FaceOpacity, screenCube.shape === Constants.Shape.Star ? 100 : effect.configuration.FaceRotationOpacity, root.cubeMoving)
  Behavior on faceOpacity {
    NumberAnimation {
      duration: Constants.faceFadeDuration(effect.configuration.FaceFadeMs)
      easing.type: Easing.OutQuad
    }
  }
  // The window pile fades with its own key, WindowLayerRotationOpacity;
  // rest is HARD-CODED 1 (solid opaque quads at rest; the Mask threshold in
  // WindowLayers reads this value).
  property real layerOpacity: Constants.faceOpacity(1, LayerGeometry.rotationOpacity(effect.configuration.WindowLayerRotationOpacity), root.cubeMoving)
  Behavior on layerOpacity {
    NumberAnimation {
      duration: Constants.faceFadeDuration(effect.configuration.FaceFadeMs)
      easing.type: Easing.OutQuad
    }
  }
  // Dimming reaches every background through its own path: the 2D hull
  // through the veil, the SkyBox through probeExposure, the video dome
  // through 1 - exposure. Same amount, same 120 ms ramp.
  property real skyBoxExposure: Constants.skyBoxExposure(effect.configuration.DimWhileRotating === true, root.cubeMoving, effect.configuration.DimWhileRotatingAmount)
  Behavior on skyBoxExposure {
    NumberAnimation {
      duration: 120
      easing.type: Easing.OutQuad
    }
  }
  readonly property real videoDomeVeil: 1 - root.skyBoxExposure

  // --- the 2D hull (colour / gradient / flat image / video + dim veil) ----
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
    cubeMoving: root.cubeMoving
    drawOnThisScreen: root.drawOnThisScreen
    gradientYaw: root.backgroundMode === Constants.Background.Gradient && root.drawOnThisScreen ? cameraController.rotation.toEulerAngles().y : 0
  }

  DebugHud {
    solid: screenCube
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
    // The cube only exists on the pointer output: on the others this stays
    // hidden and the view paints nothing.
    visible: root.drawOnThisScreen
    renderMode: View3D.Offscreen

    // ONE SceneEnvironment for the whole lifetime: backgroundMode toggles
    // in place; never bind the window colour here (it outlives the effect).
    // The panorama re-decodes per activation (KWin destroys the SceneView).
    environment: SceneEnvironment {
      backgroundMode: hull.skyBoxImageReady ? SceneEnvironment.SkyBox : SceneEnvironment.Transparent
      lightProbe: Texture {
        source: hull.skyBoxImageReady && root.drawOnThisScreen ? root.backgroundImageSource : ""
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
      // Interior: RAW kwinrc values, resolved inside
      // Interior.qml; the camera quaternion drives the View frame and the
      // billboard pose (a quaternion binding, no per-frame decomposition).
      interiorCameraRotation: cameraController.rotation
      floorCameraY: camera.position.y
      drawOnThisScreen: root.drawOnThisScreen
      interiorScreenVisible: root.drawOnThisScreen
      interiorSceneActive: effect.visible
      interiorOpenSettled: root.openSettled
      // Fast-spin disturbance 0..1 for the aquarium (slow drags stay at 0).
      interiorDisturbance: root.disturbance
      // Aquarium LOD: camera distance in solid radii. The cube's own geometry
      // never reads it.
      interiorViewRatio: cameraController.radius / screenCube.safeViewRadius
      // Face-grab LOD: the same distance ratio. The grab texture is stretched
      // over the face plane, so a smaller capture only softens it; picking,
      // window layers and caps keep faceSize.
      grabScale: LayerGeometry.grabScale(cameraController.radius / screenCube.safeViewRadius, screenCube.faceSize.width, screenCube.faceSize.height)
      interiorDebugDump: effect.configuration.DebugOverlay === true
      mirrorYaw: screenCube.mirrorReflecting ? cameraController.rotation.toEulerAngles().y : 0
      faceSize: Qt.size(root.width, root.height)
      // Only the debug overlay reads cameraYaw (debugEuler, gated on the
      // DebugOverlay key).
      cameraYaw: root.debugEuler.y
      // Explicit screen identity for DesktopView: no dynamic scope
      // through Cube/Repeater3D into this root.
      screenName: root.targetScreen !== null && root.targetScreen !== undefined ? root.targetScreen.name : "" // qmllint disable missing-property
      screenGeometry: root.targetScreen !== null && root.targetScreen !== undefined ? root.targetScreen.geometry : Qt.rect(0, 0, 0, 0) // qmllint disable missing-property
    }

    // States, turn range, zoom limits, arrows and resync formulas live in
    // CubeCameraController; only the wiring stays here.
    CubeCameraController {
      id: cameraController
      anchors.fill: parent
      viewCamera: camera
      solid: screenCube
      // Distant-state zoom factor: resolved here, never raw in the controller.
      distanceFactor: Constants.distanceFactor(Constants.presetPick(effect.configuration.Preset, "DistanceFactor", effect.configuration.DistanceFactor))
      xInvert: effect.configuration.MouseInvertedX
      yInvert: effect.configuration.MouseInvertedY
      azimuthMin: root.azimuthRange[0]
      azimuthMax: root.azimuthRange[1]
      // Zoom limits relative to the solid: safeViewRadius is
      // positive by construction (the displacement can be negative, KCM
      // range -500..500).
      minRadius: screenCube.safeViewRadius * 0.6
      maxRadius: screenCube.safeViewRadius * 8
      // Idle orbit: RAW keys, resolved delay in the controller.
      autoRotate: effect.configuration.AutoRotate === true
      autoRotateDelay: Constants.autoRotateDelay(effect.configuration.AutoRotateDelay)
      autoRotateSpeed: Constants.autoRotateSpeed(effect.configuration.AutoRotateSpeed)
      animationArmed: root.openArmed
    }
  }

  // Exit on the outputs that do NOT show the cube: the desktop stays usable,
  // and the first click there puts the user back on it.
  MouseArea {
    anchors.fill: parent
    enabled: !root.drawOnThisScreen
    onClicked: effect.deactivate()
  }

  // Selection is a CLICK, never a drag: a MouseArea reports clicked even
  // after the DragHandler rotated with the same pointer. A press that moves
  // more than the threshold (8 px) is a rotation.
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

  Keys.onEscapePressed: effect.deactivate()
  Keys.onLeftPressed: cameraController.rotateToLeft()
  Keys.onRightPressed: cameraController.rotateToRight()
  Keys.onEnterPressed: root.switchToSelected()
  Keys.onReturnPressed: root.switchToSelected()
  Keys.onSpacePressed: root.switchToSelected()

  // Shape re-sync: the state bindings may be dead after any
  // interaction, so resyncToState rewrites rotation/radius from the live
  // Cube inputs. The cylinder/globe conditions keep polygon/sheet on their paths.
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
    // undefined and the refresh resolves the global current desktop.
    function onCurrentDesktopChanged(previous, current, screen) {
      if (screen !== undefined && screen !== root.targetScreen) {
        return;
      }
      root.refreshCurrentDesktop();
      // The current desktop can change while the effect is open (a removal
      // lands on a neighbour); re-aim explicitly.
      if (effect.activated) {
        cameraController.resyncToState();
      }
    }
  }
}
