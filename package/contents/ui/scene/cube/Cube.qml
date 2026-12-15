/*
    SPDX-FileCopyrightText: 2022 Vlad Zahorodnii <vlad.zahorodnii@kde.org>
    SPDX-FileCopyrightText: 2026 Cesar Guzman

    SPDX-License-Identifier: GPL-3.0-or-later
*/

import QtQuick
import org.kde.kwin as KWinComponents

import "../../domain/common/constants/core.js" as Constants
import "../../domain/common/lod.js" as Lod
import "../../domain/common/geometry/gridLayout.js" as GridLayout
import "../../domain/interior/globeGeometry.js" as GlobeGeo
import "../../views/interior"
import "../floor"

// qmllint: delegates and mesh holders are concrete components at runtime;
// KWin effects are unbound by upstream design.
// qmllint disable missing-property unqualified

// One desktop cube/solid: geometry/meshes/caps come from CubeLayer; this
// file wires the face deck, interior, floor and mirror and keeps the public
// Cube API that ScreenCube/ScreenView/camera consume.
CubeLayer {
  id: cube

  faceCount: faceDeck.delegateCount
  currentFaceIndex: faceDeck.computedCurrentFaceIndex
  wallLayoutData: GridLayout.gridLayout(cube.faceCount, cube.wallColsHint, cube.wallRowsHint, cube.faceSize, cube.faceGap)

  // KWin desktopGridWidth/desktopGridHeight hints; missing/garbage -> 0/sqrt.
  function wallGridHint(vertical) {
    try {
      const workspace = KWinComponents.Workspace;
      const raw = vertical ? workspace.desktopGridHeight : workspace.desktopGridWidth;
      const number = Number(raw);
      return Number.isFinite(number) && number > 0 ? Math.floor(number) : 0;
    } catch (error) {
      return 0;
    }
  }
  readonly property int wallColsHint: cube.wallMode ? cube.wallGridHint(false) : 0
  readonly property int wallRowsHint: cube.wallMode ? cube.wallGridHint(true) : 0

  // Interior raw config values arrive via aliases and Interior.qml
  // resolves them; the block only reads the geometry, never feeds it.
  // This quaternion is the live camera rotation (ScreenView binds it).
  property quaternion interiorCameraRotation: Qt.quaternion(1, 0, 0, 0)
  // Live camera height (px), bound by ScreenView: the floor hides itself
  // while the orbit dips below its plane.
  property real floorCameraY: 0
  property alias interiorSource: interiorBlock.sourceRaw
  property alias interiorModelFile: interiorBlock.modelFile
  property alias interiorModelExample: interiorBlock.modelExampleRaw
  property alias interiorModelScale: interiorBlock.modelScaleRaw
  property alias interiorModelClip: interiorBlock.modelClipRaw
  property alias interiorImage: interiorBlock.image
  property alias interiorObject: interiorBlock.objectRaw
  property alias interiorFrame: interiorBlock.frameRaw
  property alias interiorAnchorX: interiorBlock.anchorXRaw
  property alias interiorAnchorY: interiorBlock.anchorYRaw
  property alias interiorOffsetX: interiorBlock.offsetXRaw
  property alias interiorOffsetY: interiorBlock.offsetYRaw
  property alias interiorOffsetXUnits: interiorBlock.offsetXUnitsRaw
  property alias interiorOffsetYUnits: interiorBlock.offsetYUnitsRaw
  property alias interiorImageFacing: interiorBlock.facingRaw
  property alias interiorSide: interiorBlock.sideRaw
  property alias interiorSpin: interiorBlock.spin
  property alias interiorColor: interiorBlock.colorRaw
  property alias interiorLightYaw: interiorBlock.lightYawRaw
  property alias interiorLightPitch: interiorBlock.lightPitchRaw
  // Atlantis aquarium raw values (resolved inside Interior.qml).
  property alias interiorLowQuality: interiorBlock.lowQualityRaw
  readonly property bool lowQualityResolved: interiorBlock.lowQuality
  property alias interiorAtlantisFishOn: interiorBlock.atlantisFishOnRaw
  property alias interiorAtlantisFishCount: interiorBlock.atlantisFishCountRaw
  property alias interiorAtlantisFishSize: interiorBlock.atlantisFishSizeRaw
  property alias interiorAtlantisFishSpeed: interiorBlock.atlantisFishSpeedRaw
  property alias interiorAtlantisWaterOn: interiorBlock.atlantisWaterOnRaw
  property alias interiorAtlantisWaterLevel: interiorBlock.atlantisWaterLevelRaw
  property alias interiorAtlantisWaterOpacity: interiorBlock.atlantisWaterOpacityRaw
  property alias interiorAtlantisSeabedOn: interiorBlock.atlantisSeabedOnRaw
  property alias interiorAtlantisBubblesOn: interiorBlock.atlantisBubblesOnRaw
  property alias interiorAtlantisSeed: interiorBlock.atlantisSeedRaw
  property alias interiorAtlantisWaveAmplitude: interiorBlock.atlantisWaveAmplitudeRaw
  property alias interiorAtlantisWaveSpeed: interiorBlock.atlantisWaveSpeedRaw
  property alias interiorAtlantisWaterQuality: interiorBlock.atlantisWaterQualityRaw
  property alias interiorAtlantisBreachOn: interiorBlock.atlantisBreachOnRaw
  property alias interiorAtlantisBreachRate: interiorBlock.atlantisBreachRateRaw
  // Christmas snow globe raw values (resolved inside Interior.qml).
  property alias interiorChristmasTrees: interiorBlock.christmasTreesRaw
  property alias interiorChristmasGifts: interiorBlock.christmasGiftsRaw
  property alias interiorChristmasSnow: interiorBlock.christmasSnowRaw
  property alias interiorChristmasSnowman: interiorBlock.christmasSnowmanRaw
  property alias interiorChristmasSanta: interiorBlock.christmasSantaRaw
  property alias interiorChristmasLights: interiorBlock.christmasLightsRaw
  property alias interiorChristmasGround: interiorBlock.christmasGroundRaw
  property alias interiorChristmasSeed: interiorBlock.christmasSeedRaw
  property alias interiorChristmasLightMode: interiorBlock.christmasLightModeRaw
  // Solid geometry port the interior reads instead of knowing Cube.
  VolumePort {
    id: interiorVolume
    halfX: cube.isSheet ? cube.faceSize.width / 2 : cube.wallRadius
    halfY: cube.globeActive ? GlobeGeo.globeBandHalfHeight(cube.globeRadius, cube.globeCapShareResolved) : cube.wallHalfHeight
    halfZ: cube.isSheet ? cube.faceSize.width / 2 : cube.wallRadius
    isSheet: cube.isSheet
    facePlaneDistance: cube.isStar ? cube.starPanelRadius : cube.wallRadius
    sheetGap: cube.sheetGap
    shape: cube.shape
    globeActive: cube.globeActive
    globeRadius: cube.globeRadius
    globeCapShare: cube.globeCapShareResolved
    starPanelRadius: cube.starPanelRadius
    volumeClosed: cube.volumeClosed
    faceCount: cube.faceCount
    currentFaceIndex: cube.currentFaceIndex
    faceSize: cube.faceSize
    interiorCameraRotation: cube.interiorCameraRotation
    wallRadius: cube.wallRadius
    wallHalfHeight: cube.wallHalfHeight
    cylinderActive: cube.cylinderActive
    geometryCount: cube.geometryCount
    starPointPanels: cube.starPointPanels
    tankShape: cube.tankShape
    faceAzimuthSource: index => cube.faceAzimuth(index)
  }
  // Screen gate for the interior clocks (ScreenView.drawOnThisScreen).
  property bool drawOnThisScreen: true
  property alias interiorScreenVisible: interiorBlock.screenVisible
  property alias interiorSceneActive: interiorBlock.sceneActive
  property alias interiorOpenSettled: interiorBlock.openSettled
  property alias interiorViewRatio: interiorBlock.viewRatio
  property alias interiorDebugDump: interiorBlock.debugDump
  // Fast-spin disturbance from ScreenView: forwarded to the one Interior.
  property alias interiorDisturbance: interiorBlock.disturbance
  readonly property string interiorSummary: interiorBlock.summary
  // Debug HUD lines: aquarium sample and active model summary.
  readonly property string debugAquariumText: interiorBlock.debugAquariumText
  readonly property string debugModelText: interiorBlock.modelLoaderItem !== null && interiorBlock.debugDump ? interiorBlock.modelLoaderItem.debugSummary : ""
  Interior {
    id: interiorBlock
    volume: interiorVolume
    // Expo/Unfold/Fold/Burn show only the faces: hide the interior too; Glide
    // fades it with the rest of the solid.
    expoHidden: cube.propsHidden
    transitionOpacity: cube.transitionOpacity
  }
  // Floor: raw values via aliases; Floor.qml resolves them on first
  // contact and only reads faceSize. The reflection lives in FloorMirror.
  property alias floorEnabled: floorBlock.floorOn
  property alias floorDistance: floorBlock.distanceRaw
  property alias floorSize: floorBlock.sizeRaw
  property alias floorColor: floorBlock.colorRaw
  property alias floorIOR: floorBlock.iorRaw
  property alias floorOpacity: floorBlock.opacityRaw
  // Reflection selectors (resolved in ScreenView): what the mirror copies
  // besides the hull.
  property alias mirrorReflecting: floorMirror.reflecting
  property alias mirrorYaw: floorMirror.mirrorYaw
  property alias floorReflectWindows: floorMirror.reflectWindows
  property alias floorReflectInterior: floorMirror.reflectInterior
  Floor {
    id: floorBlock
    solid: cube
    expoHidden: cube.propsHidden
    opacityFactor: cube.transitionOpacity
    reflectHull: cube.reflectHullActive
  }
  // Mirror feed: FloorMirror reads each face live through faceNodeAt and
  // the SHARED grab Texture (one capture, two consumers). Hull and caps
  // always reflect; the two flags gate the window-quad and interior copies.
  FloorMirror {
    id: floorMirror
    facesSource: cube
    capsSource: cube.capsPairNode
    volume: interiorVolume
    interiorSource: interiorBlock
    mirrorOn: floorBlock.visible
    // Hidden outputs build no mirror subtree: no reflection cost on a
    // screen that does not paint.
    screenGate: cube.drawOnThisScreen
    expoHidden: cube.propsHidden
    transitionOpacity: cube.transitionOpacity
    reflectHull: cube.reflectHullActive
    reflectMetalness: Constants.reflectHullMetalness(floorBlock.ior)
    reflectRoughness: Constants.reflectHullRoughness(floorBlock.ior)
    planeY: floorBlock.planeY
    strength: floorBlock.strength
  }

  // LOD decisions that depend on the interior view ratio / quality.
  // WindowWobble: LOD switches it off far away / LowQuality.
  readonly property bool wobbleActive: cube.windowLayering && !cube.layersHidden && Lod.wobbleActiveFor(cube.windowWobble, cube.interiorViewRatio, cube.lowQualityResolved)
  // Label LOD (lod.js): hide far away / LowQuality far, fade alpha past
  // ratio 5; default resting view stays fully visible.
  readonly property bool labelLodVisible: Lod.labelVisibleFor(cube.desktopLabels, cube.interiorViewRatio, cube.lowQualityResolved)
  readonly property real labelLodAlpha: Lod.labelAlphaFor(1, cube.interiorViewRatio, cube.lowQualityResolved)
  // Pure layer LOD set (lod.js layerFacesFor integrates WindowLayerLodFaces,
  // the distance cut and LowQuality); recomputed only when its inputs change.
  readonly property var layerActiveFaces: Lod.layerFacesFor(cube.currentFaceIndex, cube.faceCount, cube.layerLodResolved, cube.interiorViewRatio, cube.lowQualityResolved)
  // Per-face LOD flag: a cost budget (each quad costs a capture per
  // frame), never an ordering rule. The expo hides every window layer.
  function layerFaceActive(index) {
    if (!cube.windowLayering || cube.layersHidden) {
      return false;
    }
    return cube.layerActiveFaces.indexOf(index) !== -1;
  }

  // Face deck API: the Repeater3D and live face accessors live there.
  function burnMaterialReady() {
    return faceDeck.burnMaterialReady();
  }
  function faceRepeaterCount() {
    return faceDeck.faceRepeaterCount();
  }
  function faceNodeAt(index) {
    return faceDeck.faceNodeAt(index);
  }
  function faceDesktop(index) {
    return faceDeck.faceDesktop(index);
  }
  function wallCellDesktop(index) {
    return faceDeck.wallCellDesktop(index);
  }
  function desktopAt(azimuth) {
    return faceDeck.desktopAt(azimuth);
  }
  function faceIndexForDesktop(desktop) {
    return faceDeck.faceIndexForDesktop(desktop);
  }
  function layerBoxSummary() {
    return faceDeck.layerBoxSummary();
  }

  CubeFaceDeck {
    id: faceDeck
    solid: cube
  }
}
